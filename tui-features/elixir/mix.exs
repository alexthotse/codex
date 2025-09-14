defmodule TUIFeatures.MixProject do
  use Mix.Project

  def project do
    [
      app: :tui_features,
      version: "0.1.0",
      elixir: "~> 1.18",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      elixirc_paths: elixirc_paths(Mix.env())
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {TUIFeatures.Application, []}
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # JSON serialization/deserialization
      {:jason, "~> 1.4"},

      # HTTP client for MCP communication
      {:req, "~> 0.5"},

      # WebSocket client for real-time communication
      {:websockex, "~> 0.4"},

      # UUID generation
      {:uuid, "~> 1.1"},

      # Process supervision and OTP patterns
      {:gen_stage, "~> 1.2"},

      # Configuration management
      {:vapor, "~> 0.10"},

      # Logging
      {:logger_json, "~> 5.1"},

      # Testing
      {:mox, "~> 1.1", only: :test},
      {:stream_data, "~> 1.1", only: :test},

      # Development tools
      {:dialyxir, "~> 1.4", only: [:dev], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},
      # Interactive development with Livebook
      {:livebook, "~> 0.12", only: :dev}
    ]
  end
end
