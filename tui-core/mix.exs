defmodule TUICore.MixProject do
  use Mix.Project

  def project do
    [
      app: :tui_core,
      version: "0.1.0",
      elixir: "~> 1.18",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:termite, "~> 0.1.0"},
      # Additional dependencies for TUI functionality
      {:ratatouille, "~> 0.5.0"},  # Alternative TUI library if Termite is not available
      # Interactive development with Livebook
      {:livebook, "~> 0.12", only: :dev}
    ]
  end
end
