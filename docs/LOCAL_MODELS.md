# Local Models Support in Quintessence

Quintessence provides comprehensive support for running AI models locally, offering privacy, offline capability, and enhanced performance while maintaining full compatibility with cloud-based AI services.

## 🚀 Quick Start

```bash
# Initialize local model environment
just local-models-setup

# List available models
just local-models-list

# Pull a model (e.g., Llama 2 7B)
just local-models-pull llama2:7b

# Check status of all providers
just local-models-status
```

## 🏗️ Supported Providers

### Ollama 🐪
**Best for:** General purpose, easy setup, good performance
- **Installation:** Automatic via Nix or manual install
- **Models:** 1000+ models available
- **API:** REST API on port 11434
- **GPU Support:** Yes (CUDA, ROCm)

### LM Studio 🎭
**Best for:** User-friendly interface, Windows/Linux/Mac
- **Installation:** Download from lmstudio.ai
- **Models:** Download from HuggingFace integration
- **API:** OpenAI-compatible on port 1234
- **GPU Support:** Yes

### VLLM ⚡
**Best for:** High-performance inference, large models
- **Installation:** Via Nix or pip
- **Models:** Optimized for large language models
- **API:** OpenAI-compatible on port 8000
- **GPU Support:** Yes (multi-GPU)

### Jai 🎨
**Best for:** GPU-accelerated inference, research
- **Installation:** Via Nix or custom install
- **Models:** Focus on efficiency and speed
- **API:** REST API on port 8080
- **GPU Support:** Yes

## 📦 Installation & Setup

### Using Nix (Recommended)

```bash
# Enter development environment with all tools
nix develop

# Or use specific commands
just local-models-setup
```

### Manual Installation

#### Ollama
```bash
# Linux/macOS
curl -fsSL https://ollama.ai/install.sh | sh

# Windows
# Download from https://ollama.ai/download
```

#### LM Studio
```bash
# Download from https://lmstudio.ai/
# Install and run the application
```

#### VLLM
```bash
# Install with pip
pip install vllm

# Or use Nix
nix develop .#vllm
```

## 🎯 Model Management

### Listing Models
```bash
# List all models across providers
just local-models-list

# Check provider status
just local-models-status
```

### Downloading Models
```bash
# Ollama models
just local-models-pull llama2:7b
just local-models-pull codellama:13b
just local-models-pull mistral:7b

# Popular models to try
just local-models-pull llama2:13b-chat      # General purpose
just local-models-pull codellama:7b         # Code generation
just local-models-pull mistral:7b-instruct  # Fast inference
just local-models-pull orca-mini:7b         # Compact model
```

### Switching Providers
```bash
# Set active provider
just local-models-switch ollama
just local-models-switch lmstudio
just local-models-switch vllm
just local-models-switch jai
```

### Managing Models
```bash
# Remove a model
just local-models-remove llama2:7b

# Start all providers
just local-models-start

# Stop all providers
just local-models-stop
```

## 🔧 Configuration

### Environment Variables

```bash
# Ollama configuration
export OLLAMA_HOST=http://localhost:11434
export OLLAMA_MODELS=/path/to/models

# LM Studio configuration
export LMSTUDIO_HOST=http://localhost:1234

# VLLM configuration
export VLLM_HOST=http://localhost:8000

# GPU configuration
export CUDA_VISIBLE_DEVICES=0,1  # For multi-GPU
```

### Model Parameters

```elixir
# In your Elixir code
options = %{
  temperature: 0.7,
  top_p: 0.9,
  top_k: 40,
  max_tokens: 2048,
  stream: false,
  stop: ["\n", "###"]
}
```

## 💻 Usage in Code

### Basic Usage

```elixir
# Initialize a provider
{:ok, _} = QuintessenceElixir.AI.ML.Models.LocalModelManager.init_provider(:ollama)

# Generate text
{:ok, result} = QuintessenceElixir.AI.ML.Models.LocalModelManager.generate_text(
  "Explain quantum computing in simple terms",
  %{temperature: 0.7, max_tokens: 500}
)

# Use specific provider and model
{:ok, result} = QuintessenceElixir.AI.ML.Models.LocalModelManager.generate_with_provider(
  :ollama,
  "llama2:7b",
  "Write a Python function to calculate fibonacci numbers",
  %{temperature: 0.3}
)
```

### Streaming Responses

```elixir
# Stream generation
{:ok, stream} = QuintessenceElixir.AI.ML.Models.LocalModelManager.generate_stream(
  :ollama,
  "llama2:7b",
  "Tell me a story about AI",
  %{stream: true}
)

# Process stream
Enum.each(stream, fn chunk ->
  IO.write(chunk.response)
end)
```

### Provider-Specific Usage

```elixir
# Ollama
{:ok, models} = QuintessenceElixir.AI.ML.Models.Providers.Ollama.list_models()
{:ok, _} = QuintessenceElixir.AI.ML.Models.Providers.Ollama.pull_model("llama2:7b")

# LM Studio
{:ok, models} = QuintessenceElixir.AI.ML.Models.Providers.LMStudio.list_models()

# VLLM
{:ok, models} = QuintessenceElixir.AI.ML.Models.Providers.VLLM.list_models()
```

## 🎨 Livebook Integration

Local models are fully integrated with Quintessence's Livebook interface:

1. **Open Livebook**: `just start-livebook`
2. **Navigate to**: `unified-gui.livemd`
3. **Select Domain**: Choose from available creative domains
4. **Model Selection**: Use the local model selector in the AI settings
5. **Real-time Generation**: See model outputs in real-time

### Livebook Features
- **Model Comparison**: Compare outputs from different local models
- **Performance Metrics**: Monitor inference speed and resource usage
- **Batch Processing**: Process multiple prompts efficiently
- **Fine-tuning Interface**: Access model fine-tuning tools

## 📊 Performance & Monitoring

### Performance Metrics

```elixir
# Get performance statistics
{:ok, stats} = QuintessenceElixir.AI.ML.Models.LocalModelManager.check_all_providers()

# Monitor specific provider
{:ok, status} = QuintessenceElixir.AI.ML.Models.LocalModelManager.get_provider_status(:ollama)
```

### GPU Acceleration

```bash
# Check GPU availability
nvidia-smi  # For NVIDIA GPUs
rocm-smi    # For AMD GPUs

# Monitor GPU usage during inference
watch -n 1 nvidia-smi
```

### Benchmarking

```bash
# Run performance benchmarks
just backend-test --only local_models

# Compare local vs cloud performance
just benchmark-local-vs-cloud
```

## 🔄 Fallback System

Quintessence automatically falls back between local and cloud models:

```elixir
# Automatic fallback configuration
config = %{
  primary_provider: :ollama,
  fallback_providers: [:lm_studio, :openai, :anthropic],
  fallback_on_error: true,
  performance_threshold: 5000  # ms
}
```

## 🛠️ Troubleshooting

### Common Issues

#### Ollama Not Starting
```bash
# Check if Ollama is installed
ollama --version

# Start Ollama service
just local-models-start

# Check logs
journalctl -u ollama -f
```

#### GPU Not Detected
```bash
# Check GPU status
nvidia-smi

# Install GPU drivers
# For NVIDIA: Install CUDA toolkit
# For AMD: Install ROCm

# Set GPU environment
export CUDA_VISIBLE_DEVICES=0
```

#### Model Download Fails
```bash
# Check internet connection
curl -I https://registry.ollama.ai

# Try different model
just local-models-pull llama2:7b-chat

# Check disk space
df -h
```

#### Port Conflicts
```bash
# Check what's using ports
lsof -i :11434  # Ollama
lsof -i :1234   # LM Studio
lsof -i :8000   # VLLM

# Change default ports in configuration
export OLLAMA_HOST=http://localhost:11435
```

### Logs and Debugging

```bash
# View Ollama logs
ollama logs

# View application logs
tail -f backend-core/quintessence_elixir/log/*.log

# Debug mode
export QUINTESSENCE_DEBUG=1
just start-backend
```

## 📚 Advanced Usage

### Custom Model Configuration

```elixir
# Register custom local model
model_info = %{
  name: "my-custom-model",
  type: :text_generation,
  framework: :custom,
  parameters: 7_000_000_000,
  local_path: "/path/to/model",
  gpu_accelerated: true
}

{:ok, _} = QuintessenceElixir.AI.ML.Models.ModelRegistry.register_local_model(
  model_info,
  :ollama,
  %{host: "http://localhost:11434"}
)
```

### Multi-Provider Setup

```elixir
# Initialize multiple providers
providers = [:ollama, :lm_studio, :vllm]

Enum.each(providers, fn provider ->
  {:ok, _} = QuintessenceElixir.AI.ML.Models.LocalModelManager.init_provider(
    provider,
    %{}  # provider-specific config
  )
end)
```

### Model Fine-tuning

```elixir
# Access fine-tuning interface (future feature)
{:ok, tuner} = QuintessenceElixir.AI.ML.Models.LocalModelManager.get_fine_tuner(:ollama)

# Fine-tune model
{:ok, fine_tuned_model} = QuintessenceElixir.AI.ML.Models.FineTuner.fine_tune(
  tuner,
  "base-model",
  training_data,
  %{epochs: 3, learning_rate: 2e-5}
)
```

## 🔐 Security Considerations

### Local Model Security
- Models run locally with no data sent to external servers
- GPU memory isolation prevents data leakage
- Local firewall rules apply to model servers

### Best Practices
```bash
# Run models in isolated environment
just local-models-start  # Uses Nix isolation

# Monitor resource usage
htop  # Monitor CPU/memory
nvidia-smi  # Monitor GPU

# Secure API endpoints
# Configure authentication for production use
```

## 🤝 Contributing

### Adding New Providers

1. **Create Provider Module**
```elixir
defmodule QuintessenceElixir.AI.ML.Models.Providers.NewProvider do
  use QuintessenceElixir.AI.ML.Models.LocalModelProvider

  # Implement required callbacks
  @impl true
  def list_models do
    # Provider-specific implementation
  end
end
```

2. **Update Factory**
```elixir
# In LocalModelProvider
def create_provider(:new_provider, config) do
  {:ok, QuintessenceElixir.AI.ML.Models.Providers.NewProvider}
end
```

3. **Add to Nix Flake**
```nix
# In flake.nix
newProvider = pkgs.python3Packages.new-provider;
```

### Testing

```bash
# Run local model tests
mix test --only local_models

# Test specific provider
mix test test/providers/ollama_test.exs
```

## 📄 License

Local model support in Quintessence is available under the same license as the main project.

## 🆘 Support

- **Documentation**: See main README.md
- **Issues**: GitHub Issues
- **Discussions**: GitHub Discussions
- **Community**: Discord/Forum links

---

**Note**: Local model performance depends on your hardware. For best results, use a machine with sufficient RAM (16GB+) and optionally a GPU.