# Nix integration for Quintessence Livebook GUI
# This file provides Nix flake integration for the Livebook environment

{ config, lib, pkgs, ... }:

let
  # Elixir and Erlang versions
  elixir = pkgs.elixir_1_15;
  erlang = pkgs.erlangR25;

  # Livebook package
  livebook = pkgs.beam.packages.erlangR25.livebook;

  # Custom Livebook configuration
  livebookConfig = pkgs.writeText "livebook.config" ''
    # Livebook Configuration for Quintessence GUI
    port: 8080
    name: "Quintessence GUI"
    home: "livebook"
    css_path: "livebook/custom.css"
  '';

  # Custom CSS for Quintessence branding
  customCss = pkgs.writeText "custom.css" ''
    /* Quintessence GUI Custom CSS */
    :root {
      --quintessence-primary: #6366f1;
      --quintessence-secondary: #8b5cf6;
      --quintessence-background: #0f172a;
      --quintessence-surface: #1e293b;
      --quintessence-text: #f1f5f9;
    }

    body {
      font-family: 'Inter', sans-serif;
      background: linear-gradient(135deg, var(--quintessence-background) 0%, #1e1b4b 100%);
      color: var(--quintessence-text);
    }

    .domain-selector {
      background: var(--quintessence-surface);
      border: 2px solid #475569;
      border-radius: 12px;
      padding: 24px;
    }
  '';

in
{
  # Livebook service configuration
  services.livebook = {
    enable = true;
    port = 8080;
    home = "/var/lib/livebook";
    password = "quintessence"; # Should be changed in production
    environment = {
      MIX_ENV = "dev";
      QUINTESSENCE_GUI = "true";
      LIVEBOOK_HOME = "/var/lib/livebook";
    };
  };

  # Development shell configuration
  devShells.livebook = pkgs.mkShell {
    name = "quintessence-livebook";

    buildInputs = with pkgs; [
      elixir
      erlang
      livebook
      # Additional dependencies for creative domains
      python311Packages.jupyter
      python311Packages.numpy
      python311Packages.pandas
      python311Packages.scikit-learn
      python311Packages.matplotlib
      # CAD and engineering tools (simulated)
      openscad
      freecad
      # Audio tools
      ardour
      # Image processing
      gimp
      inkscape
    ];

    shellHook = ''
      echo "🎨 Quintessence Livebook Development Environment"
      echo "Available commands:"
      echo "  livebook server  - Start Livebook server"
      echo "  mix livebook.server - Start with Elixir integration"
      echo "  jupyter notebook  - Start Jupyter notebook"
      echo ""
      echo "Open http://localhost:8080 for the unified GUI"
    '';
  };

  # Package definition for Quintessence Livebook
  packages.livebook-env = pkgs.buildEnv {
    name = "quintessence-livebook-env";
    paths = [
      elixir
      erlang
      livebook
      # Include custom configuration files
      (pkgs.runCommand "livebook-config" {} ''
        mkdir -p $out/livebook
        cp ${livebookConfig} $out/livebook/livebook.config
        cp ${customCss} $out/livebook/custom.css
      '')
    ];
  };

  # System packages for creative domains
  environment.systemPackages = with pkgs; [
    # Core development
    elixir
    erlang
    livebook

    # Data science and ML
    python311Packages.jupyter
    python311Packages.numpy
    python311Packages.pandas
    python311Packages.scikit-learn
    python311Packages.matplotlib
    python311Packages.seaborn

    # Engineering and CAD
    openscad
    freecad
    blender

    # Creative arts
    ardour
    gimp
    inkscape
    krita

    # Utilities
    git
    tmux
    neovim
  ];

  # User configuration
  users.users.livebook = {
    isSystemUser = true;
    group = "livebook";
    home = "/var/lib/livebook";
    createHome = true;
  };

  users.groups.livebook = {};

  # Service configuration for production
  systemd.services.livebook = {
    description = "Quintessence Livebook GUI Service";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];

    serviceConfig = {
      Type = "simple";
      User = "livebook";
      Group = "livebook";
      WorkingDirectory = "/var/lib/livebook";
      ExecStart = "${livebook}/bin/livebook server --port 8080 --home /var/lib/livebook";
      Restart = "always";
      RestartSec = "10";

      # Security settings
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectHome = true;
      ProtectSystem = "strict";
      ReadWritePaths = "/var/lib/livebook";
    };

    environment = {
      MIX_ENV = "prod";
      QUINTESSENCE_GUI = "true";
      LIVEBOOK_HOME = "/var/lib/livebook";
      SECRET_KEY_BASE = "CHANGE_THIS_IN_PRODUCTION";
    };
  };

  # Nginx reverse proxy configuration (optional)
  services.nginx = {
    enable = true;
    virtualHosts."quintessence.local" = {
      locations."/" = {
        proxyPass = "http://127.0.0.1:8080";
        proxyWebsockets = true;
        extraConfig = ''
          proxy_set_header Host $host;
          proxy_set_header X-Real-IP $remote_addr;
          proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
          proxy_set_header X-Forwarded-Proto $scheme;
        '';
      };
    };
  };

  # Firewall configuration
  networking.firewall = {
    allowedTCPPorts = [ 8080 ]; # Livebook port
  };

  # Backup configuration
  services.baculaFileDaemon = {
    enable = true;
  };

  services.baculaFileDaemon.extraConfig = ''
    FileSet {
      Name = "livebook"
      Include {
        Options {
          signature = MD5
          compression = GZIP
        }
        File = /var/lib/livebook
      }
    }
  '';
}