defmodule QuintessenceElixir.MixProject do
  use Mix.Project

  def project do
    [
      app: :quintessence_elixir,
      version: "0.1.0",
      elixir: "~> 1.18",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {QuintessenceElixir.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:jason, "~> 1.4"},
      {:plug, "~> 1.16"},
      {:cowboy, "~> 2.12"},
      {:gen_stage, "~> 1.2"},
      # HTTP client for local model providers
      {:httpoison, "~> 2.0"},
      {:hackney, "~> 1.18"},
      # AI/ML Dependencies
      {:axon, "~> 0.6"},
      {:nx, "~> 0.7"},
      {:exla, "~> 0.7"},
      {:tokenizers, "~> 0.4"},
      {:bumblebee, "~> 0.5"},
      {:scholar, "~> 0.3"},
      # Additional utilities
      {:flow, "~> 1.2"},
      {:cachex, "~> 4.0"},
      {:poolboy, "~> 1.5"},
      # Performance and monitoring
      {:benchee, "~> 1.1", only: [:dev, :test]},
      {:benchee_html, "~> 1.0", only: [:dev, :test]},
      {:telemetry, "~> 1.2"},
      {:telemetry_poller, "~> 1.0"},
      {:telemetry_metrics, "~> 1.0"},
      # Interactive development with Livebook
      {:livebook, "~> 0.13", only: :dev},
      # OpenSWE additional dependencies
      {:timex, "~> 3.7"},
      {:uuid, "~> 1.1"},
      # Security and Sandboxing Dependencies
      {:nerves, "~> 1.10", only: [:dev, :test]},
      {:nerves_runtime, "~> 0.13"},
      {:nerves_pack, "~> 0.7"},
      {:shoehorn, "~> 0.9"},
      {:ring_logger, "~> 0.10"},
      # Additional security utilities
      {:cloak, "~> 1.1"},
      {:pbkdf2_elixir, "~> 2.0"},
      {:guardian, "~> 2.3"},
      {:joken, "~> 2.6"}
    ]
  end
end
