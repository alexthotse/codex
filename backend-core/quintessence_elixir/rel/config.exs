# Production release configuration for Quintessence GUI
# This file configures the production deployment of the Livebook-based GUI

# Import environment-specific configuration
import_config "#{config_env()}.exs"

# Configure the main application
config :quintessence_elixir, QuintessenceElixir.Application,
  env: :prod

# Phoenix configuration for production
config :phoenix, :serve_endpoints, true

# Livebook production configuration
config :livebook,
  port: System.get_env("LIVEBOOK_PORT", "8080") |> String.to_integer(),
  home: System.get_env("LIVEBOOK_HOME", "/var/lib/livebook"),
  password: System.get_env("LIVEBOOK_PASSWORD", "CHANGE_THIS_IN_PRODUCTION"),
  secret_key_base: System.get_env("SECRET_KEY_BASE"),
  environment: :prod,
  # Disable automatic startup in production (use systemd)
  auto_start: false

# Database configuration (if needed)
config :quintessence_elixir, QuintessenceElixir.Repo,
  adapter: Ecto.Adapters.Postgres,
  url: System.get_env("DATABASE_URL"),
  pool_size: String.to_integer(System.get_env("POOL_SIZE", "10")),
  ssl: true

# Redis configuration for caching (optional)
config :redix,
  host: System.get_env("REDIS_HOST", "localhost"),
  port: String.to_integer(System.get_env("REDIS_PORT", "6379")),
  password: System.get_env("REDIS_PASSWORD")

# Logging configuration
config :logger,
  level: :info,
  format: "[$level] $message\n",
  metadata: [:request_id]

# Error tracking (optional)
config :sentry,
  dsn: System.get_env("SENTRY_DSN"),
  environment_name: :prod,
  enable_source_code_context: true,
  root_source_code_path: File.cwd!(),
  tags: %{
    env: "production"
  }

# Performance monitoring
config :telemetry,
  instrumentation: [
    {QuintessenceElixir, :request, []},
    {Phoenix, :endpoint, []}
  ]

# SSL configuration for HTTPS
config :quintessence_elixir, QuintessenceElixirWeb.Endpoint,
  http: [port: String.to_integer(System.get_env("PORT", "4000"))],
  url: [host: System.get_env("HOST", "localhost"), port: 443],
  cache_static_manifest: "priv/static/cache_manifest.json",
  server: true,
  root: ".",
  version: Application.spec(:quintessence_elixir, :vsn)

# Configure SSL if certificates are available
if System.get_env("SSL_CERT_PATH") && System.get_env("SSL_KEY_PATH") do
  config :quintessence_elixir, QuintessenceElixirWeb.Endpoint,
    https: [
      port: 443,
      cipher_suite: :strong,
      certfile: System.get_env("SSL_CERT_PATH"),
      keyfile: System.get_env("SSL_KEY_PATH")
    ]
end

# Email configuration (optional)
config :swoosh, :api_client, Swoosh.ApiClient.Finch

config :quintessence_elixir, QuintessenceElixir.Mailer,
  adapter: Swoosh.Adapters.SMTP,
  relay: System.get_env("SMTP_RELAY", "localhost"),
  username: System.get_env("SMTP_USERNAME"),
  password: System.get_env("SMTP_PASSWORD"),
  ssl: true,
  auth: :always

# File upload configuration
config :quintessence_elixir, :uploads,
  path: System.get_env("UPLOAD_PATH", "/var/lib/quintessence/uploads"),
  max_file_size: String.to_integer(System.get_env("MAX_FILE_SIZE", "10000000")), # 10MB
  allowed_extensions: ~w(.jpg .jpeg .png .gif .pdf .doc .docx .xls .xlsx .zip .livemd)

# Backup configuration
config :quintessence_elixir, :backup,
  enabled: true,
  schedule: System.get_env("BACKUP_SCHEDULE", "0 2 * * *"), # Daily at 2 AM
  path: System.get_env("BACKUP_PATH", "/var/lib/quintessence/backups"),
  retention_days: String.to_integer(System.get_env("BACKUP_RETENTION", "30"))

# Monitoring and metrics
config :quintessence_elixir, :monitoring,
  enabled: true,
  prometheus_port: String.to_integer(System.get_env("PROMETHEUS_PORT", "9090")),
  health_check_endpoint: "/health",
  metrics_interval: String.to_integer(System.get_env("METRICS_INTERVAL", "30000")) # 30 seconds

# Security configuration
config :quintessence_elixir, :security,
  secret_key_base: System.get_env("SECRET_KEY_BASE"),
  signing_salt: System.get_env("SIGNING_SALT", "generate_a_random_salt"),
  encryption_salt: System.get_env("ENCRYPTION_SALT", "generate_a_random_salt"),
  # Rate limiting
  rate_limiting: [
    enabled: true,
    max_requests: String.to_integer(System.get_env("RATE_LIMIT_REQUESTS", "100")),
    window_seconds: String.to_integer(System.get_env("RATE_LIMIT_WINDOW", "60"))
  ]

# AI/ML configuration for production
config :quintessence_elixir, :ai,
  enabled: true,
  provider: System.get_env("AI_PROVIDER", "openai"),
  api_key: System.get_env("AI_API_KEY"),
  model: System.get_env("AI_MODEL", "gpt-4"),
  max_tokens: String.to_integer(System.get_env("AI_MAX_TOKENS", "4000")),
  temperature: String.to_float(System.get_env("AI_TEMPERATURE", "0.7"))

# CDN configuration (optional)
if System.get_env("CDN_URL") do
  config :quintessence_elixir, :cdn,
    enabled: true,
    url: System.get_env("CDN_URL"),
    region: System.get_env("CDN_REGION", "us-east-1")
end

# Clustering configuration (for horizontal scaling)
config :quintessence_elixir, :clustering,
  enabled: System.get_env("CLUSTERING_ENABLED", "false") == "true",
  cookie: System.get_env("ERLANG_COOKIE", "generate_a_secure_cookie"),
  nodes: System.get_env("CLUSTER_NODES", "") |> String.split(",") |> Enum.map(&String.trim/1) |> Enum.reject(& &1 == "")

# Cache configuration
config :quintessence_elixir, :cache,
  adapter: System.get_env("CACHE_ADAPTER", "memory"),
  ttl: String.to_integer(System.get_env("CACHE_TTL", "3600")), # 1 hour
  max_size: String.to_integer(System.get_env("CACHE_MAX_SIZE", "1000")) # 1000 entries
