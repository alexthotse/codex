defmodule QuintessenceTUI.MixProject do
  use Mix.Project

  def project do
    [
      app: :quintessence_tui,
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
      mod: {QuintessenceTUI.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:termite, "~> 0.1.0"},
      # AI Integration libraries (to be implemented)
      # {:codex_client, "~> 0.1.0"},
      # {:claude_code_client, "~> 0.1.0"},
      # {:qwen_cli_client, "~> 0.1.0"},
      # {:gemini_cli_client, "~> 0.1.0"},
      # {:solo_killer_client, "~> 0.1.0"},
    ]
  end
end
