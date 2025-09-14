import Config

# Configure the CLI application
config :quintessence_cli,
  # CLI-specific configuration
  prompt_initial: "{[quintessence] >}",
  prompt_running: "{[state_of_program] >}",
  enable_colors: true

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
