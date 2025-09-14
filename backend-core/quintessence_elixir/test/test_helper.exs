ExUnit.start()

# Configure test environment
Application.put_env(:quintessence_elixir, :test_mode, true)

# Set up test-specific configuration
Application.put_env(:quintessence_elixir, QuintessenceElixir.ConfigManager, %{
  server: %{host: "localhost", port: 8080, max_connections: 10},
  session: %{timeout: 300, max_sessions: 10, cleanup_interval: 60},
  task: %{max_concurrent: 5, timeout: 30, retry_attempts: 1},
  model: %{default_provider: "mock", timeout: 10, max_tokens: 1000},
  persistence: %{save_interval: 60, max_backups: 5, compress_backups: false},
  security: %{
    allowed_commands: ["ls", "cat", "echo"],
    allowed_paths: ["/tmp", "./test"],
    max_execution_time: 10,
    sandbox_enabled: false
  },
  metrics: %{retention_seconds: 300, collection_interval: 5, export_enabled: false},
  logging: %{level: :warn, format: :text}
})
