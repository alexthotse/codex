<h1 align="center">Quintessence</h1>

<p align="center"><strong>The Ultimate Creative Hub</strong><br />Multi-Domain Creative Environment - Code • Data • Design • Engineering • Arts</p>

<p align="center">
  <strong>Quintessence</strong> is the ultimate creative hub, seamlessly integrating multiple creative domains into a unified, AI-powered environment:
  <br />
  <strong>Data Science & ML</strong> • <strong>Engineering & CAD</strong> • <strong>Creative Arts</strong> • <strong>Software Development</strong>
  <br />
  <br />
  <strong>🎨 Unified Creative Platform</strong>: Livebook-powered GUI as the primary interface, with CLI and TUI for specialized workflows.
</p>

<p align="center">
  <img src="./.github/quintessence-overview.png" alt="Quintessence Overview" width="80%" />
  </p>

---

## Quickstart

### Prerequisites

- **Nix** with flakes enabled
- **Elixir** 1.18+
- **Erlang/OTP** 25+
- **tmux** (optional, for AI-assisted workflow)

### Launch Quintessence GUI

**The fastest way to get started:**

```bash
# Launch the complete Quintessence environment
just q

# Or use individual components:
just q-h    # GUI (Livebook) - Primary Interface
just q-t    # TUI (Terminal UI)
just q-c    # CLI (Command Line)
```

**Access the GUI at: http://localhost:8080**

### Local AI Models (Optional)

For enhanced privacy and offline capability, set up local AI models:

```bash
# Initialize local model environment
just local-models-setup

# Pull popular models
just local-models-pull llama2:7b
just local-models-pull codellama:13b

# Check status
just local-models-status
```

**Supported Providers**: Ollama, LM Studio, VLLM, Jai, and more. See [Local Models Guide](./docs/LOCAL_MODELS.md) for complete setup.

### Traditional Setup (Alternative)

1. **Clone and enter the project**:
   ```shell
   git clone <repository-url>
   cd quintessence
   ```

2. **Start Livebook for interactive development**:
   ```shell
   ./scripts/livebook_setup.sh
   ```

3. **Set up tmux for AI-assisted workflow** (optional):
   ```shell
   ./scripts/tmux_setup.sh
   ```

### Development Workflow

1. **Launch GUI**: Use `just q` for the complete environment or `just q-h` for GUI-only
2. **Choose Your Domain**: Select from Software Development, Data Science, Engineering, Creative Arts, or Multi-Domain
3. **Interactive Development**: Use Livebook notebooks for real-time coding, testing, and collaboration
4. **AI Assistance**: Access AI assistants tailored to each creative domain
5. **Cross-Domain Work**: Seamlessly switch between domains with context preservation
6. **Real-Time Collaboration**: Work with team members across all creative domains
7. **Monitoring**: Comprehensive dashboards for system insights and performance tracking

### Creative Domain Overview

- **Data Science Hub**: `quintessence_data` - Jupyter integration, ML pipelines, advanced analytics
- **Engineering Studio**: `quintessence_engineering` - CAD tools, simulation engines, prototyping
- **Creative Arts Hub**: `quintessence_arts` - Digital audio workstation, 3D modeling, image processing
- **Multi-Domain Integration**: Unified project management and cross-domain collaboration

### Project Structure

```
quintessence/
├── backend-core/              # Core Elixir backend services
│   └── quintessence_elixir/   # Phoenix/Elixir application with OTP
│       └── livebook/          # Interactive development notebooks
├── quintessence_cli/          # Minimal CLI interface with Termite
│   ├── lib/                   # CLI core logic
│   └── mix.exs                # CLI project configuration
├── quintessence_tui/          # Full TUI with AI integrations
│   ├── lib/                   # TUI application logic
│   ├── ports/                 # Hexagonal architecture ports
│   ├── infrastructure/        # AI adapter implementations
│   └── mix.exs                # TUI project configuration
├── quintessence_gui/          # Advanced GUI development environment
│   ├── lib/                   # GUI application logic
│   ├── livebook/              # Specialized engineering notebooks
│   └── mix.exs                # GUI project configuration
├── creative-domains/          # Multi-domain creative capabilities
│   ├── data-science/          # Data science and ML tools
│   ├── engineering/           # CAD and simulation tools
│   ├── creative-arts/         # Digital arts and media tools
│   └── multi-domain/          # Cross-domain integration
├── scripts/                   # Development and deployment scripts
└── docs/                      # Documentation
```

## Key Features

### 🖥️ **Quintessence CLI**
- **Minimal Interface**: Clean, distraction-free command-line experience
- **Termite Integration**: Lightweight terminal rendering with dynamic prompts
- **State-Aware Prompts**: Context-sensitive prompts showing {[quintessence] >} and {[state_of_program] >}
- **Essential Operations**: Core functionality without visual complexity

### 🖥️ **Quintessence TUI**
- **Full Terminal UI**: Rich, interactive terminal-based development environment
- **Multi-AI Integration**: Support for Codex, Claude Code, Qwen-CLI, Gemini-CLI, and Solo Killer
- **Termite Rendering**: High-performance terminal graphics and layouts
- **Hexagonal Architecture**: Clean separation of concerns with ports and adapters

### 🖼️ **Quintessence GUI (Primary Interface)**
- **Unified Creative Platform**: Livebook-powered interface combining all creative domains
- **Interactive Domain Studios**: Specialized notebooks for Software, Data Science, Engineering, Creative Arts
- **Real-Time Collaboration**: Cross-domain teamwork with live synchronization
- **AI-Powered Assistance**: Context-aware AI assistants for each creative domain
- **Professional Monitoring**: Comprehensive dashboards and performance analytics

### 📊 **Data Science Hub**
- **Jupyter Integration**: Seamless notebook environment with AI assistance
- **ML Pipelines**: Automated machine learning workflows and model training
- **Advanced Analytics**: Statistical analysis, data visualization, and predictive modeling
- **Big Data Processing**: Distributed computing for large-scale data analysis

### 🔧 **Engineering Studio**
- **CAD Integration**: Computer-aided design tools and 3D modeling
- **Simulation Engines**: Physics simulation, structural analysis, and prototyping
- **Technical Design**: Circuit design, PCB layout, and system architecture
- **Manufacturing Prep**: CAM tools, material optimization, and production planning

### 🎨 **Creative Arts Hub**
- **Digital Audio Workstation**: Professional music production and audio editing
- **3D Modeling Suite**: Advanced 3D modeling, texturing, and rendering
- **Image Processing**: Professional photo editing and digital art tools
- **Visual Effects**: Motion graphics, compositing, and post-production

### 🔄 **Multi-Domain Integration**
- **Unified Project Management**: Cross-domain project coordination and version control
- **Collaborative Workflows**: Real-time collaboration across creative domains
- **Asset Management**: Centralized media and project asset management
- **Workflow Automation**: Intelligent task automation and dependency management

### 🚀 **AI-Assisted Development**
- **Multi-Modal AI Support**: Choose the right AI tool for each task
- **Context7 MCP Server**: Enhanced AI context and library documentation
- **Smart Code Completion**: AI-powered suggestions and refactoring
- **Interactive Development**: Livebook integration for exploratory programming

### 🤖 **Local Model Support**
- **Privacy-First AI**: Run models locally with complete data privacy
- **Offline Capability**: Work without internet connectivity
- **Multi-Provider Support**: Ollama, LM Studio, VLLM, Jai, and more
- **GPU Acceleration**: Optimized performance with GPU support
- **Unified Interface**: Single API for all local model providers
- **Automatic Fallback**: Seamless switching between local and cloud models
- **Performance Monitoring**: Real-time metrics and resource usage tracking

### 🏗️ **Robust Architecture**
- **OTP Supervisors**: Fault-tolerant process management across all components
- **Elixir Concurrency**: Lightweight processes for scalability
- **Phoenix Framework**: Modern web capabilities in GUI component
- **Hexagonal Design**: Clean architecture patterns in TUI component

### 🚀 **Creative Innovation Hub**
Quintessence represents the convergence of creative technologies at the bleeding edge of multi-domain innovation:

- **AI-Powered Creativity**: Machine learning enhanced design, composition, and artistic creation
- **Cross-Domain Synthesis**: Seamless integration between data science, engineering, and creative arts
- **Real-time Collaboration**: Multi-user creative environments with live synchronization
- **Intelligent Automation**: AI-driven workflow optimization and creative assistance
- **Immersive Experiences**: VR/AR integration for enhanced creative workflows
- **Sustainable Creation**: Energy-efficient creative tools and eco-conscious design
- **Universal Accessibility**: Inclusive creative tools for all skill levels and abilities

See our [**Creative Domains Guide**](./docs/CREATIVE_DOMAINS.md) for comprehensive creative capabilities and workflows.

## Configuration

The system uses Elixir's Config system for application configuration. Key configuration areas:

- **Application Settings**: `config/config.exs`
- **Environment-specific Configs**: `config/{dev,test,prod}.exs`
- **Runtime Configuration**: Environment variables and system settings
- **MCP Server Integration**: Context7 and AI tool configurations

For detailed configuration options, see [Configuration Guide](./docs/ARCHITECTURE_ELIXIR.md).

---

## Documentation

### 🖼️ **GUI & Interface Guides**
- [**Quintessence GUI Guide**](./docs/QUINTESSENCE_GUI.md) - Complete guide to the unified creative interface
- [**Livebook Integration**](./docs/LIVEBOOK_INTEGRATION.md) - Interactive development with Livebook

### 🏛️ **Architecture & Design**
- [**Elixir Architecture**](./docs/ARCHITECTURE_ELIXIR.md) - System design and component overview
- [**Implementation Plan**](./docs/IMPLEMENTATION_PLAN.md) - Development roadmap and milestones
- [**Migration Guide**](./docs/ELIXIR_MIGRATION.md) - Complete migration from Rust/Node.js to Elixir

### 🚀 **Creative Domain Guides**
- [**Creative Domains Guide**](./docs/CREATIVE_DOMAINS.md) - Comprehensive creative capabilities overview
- [**Data Science Integration**](./docs/DATA_SCIENCE_INTEGRATION.md) - ML and data science tools
- [**Engineering Studio**](./docs/ENGINEERING_STUDIO.md) - CAD and technical design tools
- [**Creative Arts Hub**](./docs/CREATIVE_ARTS_HUB.md) - Digital arts and media tools
- [**Multi-Domain Workflow**](./docs/MULTI_DOMAIN_WORKFLOW.md) - Cross-domain collaboration
- [**TMUX Team Guide**](./scripts/TMUX_TEAM_GUIDE.md) - AI-assisted creative workflow
- [**Getting Started**](./docs/getting-started.md) - Quick start guide for new creators

### 🔧 **Technical Documentation**
- [**Configuration**](./docs/config.md) - Application configuration and environment setup
- [**Local Models Guide**](./docs/LOCAL_MODELS.md) - Comprehensive local AI model setup and usage
- [**Monitoring & Observability**](./backend-core/quintessence_elixir/livebook/monitoring.livemd) - System monitoring guide
- [**API Reference**](./docs/api-reference.md) - API documentation and examples

### 🤝 **Contributing & Development**
- [**Contributing Guide**](./docs/contributing.md) - How to contribute to the project
- [**Development Setup**](./docs/development-setup.md) - Detailed development environment setup
- [**Testing Guide**](./docs/testing.md) - Testing strategies and best practices

### 📚 **Additional Resources**
- [**FAQ**](./docs/faq.md) - Frequently asked questions
- [**Troubleshooting**](./docs/troubleshooting.md) - Common issues and solutions
- [**Performance Guide**](./docs/performance.md) - Performance optimization and benchmarking

---

## License

This repository is licensed under the [Apache-2.0 License](LICENSE).

