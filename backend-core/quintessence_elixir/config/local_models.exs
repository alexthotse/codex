# Local Models Configuration for Quintessence
# This file contains the default configuration for local AI model providers
# Copy this file to your project root and modify as needed

import Config

config :quintessence_elixir, :local_models,
  # Global settings
  enabled: true,
  default_provider: :ollama,
  fallback_providers: [:lm_studio, :vllm, :jai],
  auto_discovery: true,
  health_check_interval: 30_000,  # 30 seconds
  performance_monitoring: true,
  cache_enabled: true,
  cache_dir: Path.join(System.user_home!(), ".cache/quintessence/models"),
  log_level: :info,
  max_concurrent_requests: 10,
  request_timeout: 300_000,      # 5 minutes
  stream_timeout: 600_000,       # 10 minutes
  model_registry_enabled: true,

  # Provider-specific configurations
  providers: %{
    # Ollama - Primary recommended provider
    ollama: %{
      enabled: true,
      host: "http://localhost:11434",
      port: 11434,
      timeout: 300_000,
      stream_timeout: 600_000,
      retry_attempts: 3,
      retry_delay: 1000,
      gpu_accelerated: true,
      gpu_devices: "auto",  # "auto", "0", "0,1" for multi-GPU
      max_memory: nil,      # nil for auto, or "4GB", "8GB", etc.
      model_cache_dir: Path.join(System.user_home!(), ".ollama/models"),
      auto_start: true,
      health_check_interval: 30_000,
      custom_options: %{
        # Ollama-specific options
        num_ctx: 4096,      # Context window size
        num_thread: -1,     # Number of threads (-1 for auto)
        num_gpu: -1,        # Number of GPU layers (-1 for auto)
        low_vram: false,    # Low VRAM mode
        f16_kv: true,       # Use f16 for KV cache
        logits_all: false,  # Return all logits
        vocab_only: false,  # Only load vocabulary
        use_mmap: true,     # Use memory mapping
        use_mlock: false    # Lock model in memory
      }
    },

    # LM Studio - User-friendly GUI provider
    lm_studio: %{
      enabled: false,  # Set to true after installing LM Studio
      host: "http://localhost:1234",
      port: 1234,
      api_key: nil,    # LM Studio doesn't require API key by default
      timeout: 300_000,
      stream_timeout: 600_000,
      retry_attempts: 3,
      retry_delay: 1000,
      gpu_accelerated: true,
      gpu_devices: "auto",
      max_memory: nil,
      model_cache_dir: Path.join(System.user_home!(), "LM Studio/models"),
      auto_start: false,  # LM Studio is manually started
      health_check_interval: 30_000,
      custom_options: %{
        # LM Studio-specific options
        local_model_path: nil,  # Path to local models
        remote_model_path: nil, # Path to downloaded models
        context_length: 4096,
        threads: 4,
        gpu_layers: 0
      }
    },

    # VLLM - High-performance inference
    vllm: %{
      enabled: false,  # Set to true after installing VLLM
      host: "http://localhost:8000",
      port: 8000,
      timeout: 300_000,
      stream_timeout: 600_000,
      retry_attempts: 3,
      retry_delay: 1000,
      gpu_accelerated: true,
      gpu_devices: "auto",
      max_memory: nil,
      model_cache_dir: Path.join(System.user_home!(), ".cache/vllm"),
      auto_start: false,
      health_check_interval: 30_000,
      custom_options: %{
        # VLLM-specific options
        model_name: nil,           # Model to load at startup
        tensor_parallel_size: 1,   # Tensor parallelism
        pipeline_parallel_size: 1, # Pipeline parallelism
        max_num_seqs: 256,         # Maximum number of sequences
        max_num_batched_tokens: 4096, # Maximum batch size
        gpu_memory_utilization: 0.9,   # GPU memory utilization
        block_size: 16,            # Block size for paged attention
        swap_space: 4,             # CPU swap space in GB
        max_model_len: 4096,       # Maximum model length
        quantization: nil          # Quantization method
      }
    },

    # Jai - GPU-accelerated inference
    jai: %{
      enabled: false,  # Set to true after installing Jai
      host: "http://localhost:8080",
      port: 8080,
      api_key: nil,
      timeout: 300_000,
      stream_timeout: 600_000,
      retry_attempts: 3,
      retry_delay: 1000,
      gpu_accelerated: true,
      gpu_devices: "auto",
      max_memory: nil,
      model_cache_dir: Path.join(System.user_home!(), ".cache/jai"),
      auto_start: false,
      health_check_interval: 30_000,
      custom_options: %{
        # Jai-specific options
        model_path: nil,
        device: "auto",     # "auto", "cpu", "cuda", "cuda:0"
        precision: "auto",  # "auto", "float32", "float16", "int8"
        max_batch_size: 1,
        max_seq_len: 2048,
        cache_dir: nil
      }
    },

    # Text Generation WebUI - Flexible web interface
    text_generation_webui: %{
      enabled: false,
      host: "http://localhost:5000",
      port: 5000,
      timeout: 300_000,
      stream_timeout: 600_000,
      retry_attempts: 3,
      retry_delay: 1000,
      gpu_accelerated: true,
      gpu_devices: "auto",
      max_memory: nil,
      model_cache_dir: Path.join(System.user_home!(), "text-generation-webui/models"),
      auto_start: false,
      health_check_interval: 30_000,
      custom_options: %{
        api_server: true,
        api_streaming: true,
        model_name: nil,
        lora_dir: nil
      }
    },

    # KoboldAI - Another web UI option
    koboldai: %{
      enabled: false,
      host: "http://localhost:5001",
      port: 5001,
      timeout: 300_000,
      stream_timeout: 600_000,
      retry_attempts: 3,
      retry_delay: 1000,
      gpu_accelerated: true,
      gpu_devices: "auto",
      max_memory: nil,
      model_cache_dir: Path.join(System.user_home!(), "KoboldAI/models"),
      auto_start: false,
      health_check_interval: 30_000,
      custom_options: %{
        model: nil,
        model_backend: "transformers",
        use_gpu: true
      }
    }
  }

# Environment-specific overrides
import_config "#{config_env()}.exs"
