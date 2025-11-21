# n8n + Ollama + Postgres + Qdrant + FastMCP Server

This project sets up n8n workflow automation with Ollama (local LLM), Postgres, and Qdrant running in Docker, plus a FastMCP server for file operations running locally.

## Components

- **n8n**: Workflow automation platform (runs in Docker)
  - Direct access to your Mac filesystem mounted as volumes
- **PostgreSQL**: Database for n8n (runs in Docker, persisted storage)
- **Ollama**: Local LLM inference server with Qwen 2.5 7B (runs in Docker)
- **Qdrant**: Vector database for AI/RAG workflows (runs in Docker, persisted storage)
- **FastMCP Server**: File operations server with directory access control (runs locally via stdio or web/SSE)
- **Anthropic Monitoring**: Scripts to check Anthropic API key usage (`scripts/monitoring/`)
  - Includes n8n workflow sample for automated monitoring
  - Optional - only needed if using Anthropic APIs

## Prerequisites

- **Docker** and **Docker Compose**
- **Python 3.13+** (required for FastMCP server)
  - Version configurable via `PYTHON_VERSION` in `.env` (defaults to 3.13.1)
  - The setup script will **automatically install** Python if not found
  - **No Homebrew required!** Uses `uv` (fast Python installer) or `pyenv`
  - Or install manually:
    - With Homebrew: `brew install python@3.13`
    - Download from: https://www.python.org/downloads/

## Quick Start

### 1. Initial Setup

Run the setup script to create a Python virtual environment and install dependencies:

```bash
./setup.sh
```

This will:
- Check for Python 3.13+ (auto-installs via pyenv if not found)
- Create a Python virtual environment (isolated from system Python)
- Install all required Python dependencies
- Copy `.env.example` to `.env` if it doesn't exist
- Make all shell scripts executable

**Note:** If Python 3.13+ is not found, the script will automatically:
1. Install `uv` (modern Python installer, no Homebrew needed)
2. Use `uv` to install Python 3.13.1 and create the virtual environment
3. Falls back to `pyenv` if `uv` fails (installs without Homebrew if needed)
4. **No manual intervention required!**

### 2. Configure Environment

Copy `.env.example` to `.env` (if not done by setup) and configure:
- Ports, MCP transport (`stdio`/`web`), directory permissions
- Ollama model, Python version, API keys

See `.env.example` for all available settings and defaults.

### 3. Start All Services

Start everything with a single command:

```bash
./start.sh
```

This will:
- Start PostgreSQL, n8n, Ollama, and Qdrant in Docker containers
- Download the configured Ollama model (if not already present)
- Start the FastMCP server in the background

### 4. Verify Everything is Running

```bash
./status.sh
```

This shows the status of all services and their URLs.

### 5. Access Services

- **n8n**: http://localhost:5678
- **Ollama API**: http://localhost:11434
- **Qdrant Dashboard**: http://localhost:6333/dashboard
- **PostgreSQL**: localhost:5432 (user: n8n, db: n8n)
- **FastMCP Server**:
  - stdio mode (default): For local MCP clients like Claude Desktop
  - web mode: http://localhost:8000 (API), http://localhost:8001 (SSE streaming)

## FastMCP Server

**Documentation:** https://github.com/jlowin/fastmcp

The MCP server provides file operations (`read_file`, `write_file`, `list_directory`), command execution (`run_command`), and access control (`get_access_info`).

**Configure in `.env`:**
```env
MCP_RO_DIRECTORIES=/Users/matt/Github                    # Read-only access
MCP_RW_DIRECTORIES=/Users/matt/Github/n8n                # Read-write access
MCP_TRANSPORT=web                                        # "stdio" or "web"
```

## Access n8n

1. Open http://localhost:5678
2. Set up your n8n account
3. Use Ollama in workflows via HTTP requests to http://ollama:11434 (from within n8n container)

## File Access from n8n

**n8n Documentation:** https://docs.n8n.io/

n8n has direct filesystem access via mounted volumes (see `docker-compose.yml:44-45`):

- **`/mnt/user`** → `/Users/matt` (read-only)
- **`/mnt/workspace`** → `/Users/matt/Github` (read-write)

Use n8n's "Read/Write Binary Files" and "Execute Command" nodes with these paths.

## Using Services from n8n Workflows

| Service | From n8n Container | From Host | Documentation |
|---------|-------------------|-----------|---------------|
| **Ollama** | `http://ollama:11434` | `http://localhost:11434` | [ollama.com/docs](https://github.com/ollama/ollama/blob/main/docs/api.md) |
| **Claude API** | Direct API calls | Direct API calls | [docs.anthropic.com](https://docs.anthropic.com) |
| **Qdrant** | `http://qdrant:6333` | `http://localhost:6333` | [qdrant.tech/docs](https://qdrant.tech/documentation/) |
| **PostgreSQL** | `postgres:5432` | `localhost:5432` | [postgresql.org/docs](https://www.postgresql.org/docs/) |
| **MCP (web mode)** | `http://host.docker.internal:8000` | `http://localhost:8000` (API)<br>`http://localhost:8001` (SSE) | [fastmcp](https://github.com/jlowin/fastmcp) |

Ollama supports OpenAI-compatible API format.

## Management Scripts

### Core Commands

```bash
# Start all services (Docker + FastMCP)
./start.sh

# Stop all services
./stop.sh

# Check status of all services
./status.sh

# View logs
./logs.sh [SERVICE] [--follow]
```

### Viewing Logs

The `logs.sh` script provides flexible log viewing:

```bash
# View all logs (last 50 lines from each service)
./logs.sh

# View specific service logs
./logs.sh n8n
./logs.sh ollama
./logs.sh mcp

# Follow logs in real-time
./logs.sh n8n --follow
./logs.sh ollama -f
./logs.sh all -f

# View only Docker logs
./logs.sh docker
```

### Ollama Management

```bash
# List downloaded models
docker exec -it ollama ollama list

# Pull a new model
docker exec -it ollama ollama pull <model-name>

# Remove a model
docker exec -it ollama ollama rm <model-name>

# Test model interactively
docker exec -it ollama ollama run qwen2.5:7b "Hello, how are you?"
```

### Advanced Docker Commands

If you need to manage Docker services directly:

```bash
# Start only Docker services
docker-compose up -d

# Stop only Docker services
docker-compose down

# Restart a specific service
docker-compose restart n8n
docker-compose restart ollama

# View Docker service details
docker-compose ps
```

### Anthropic API Monitoring

Monitor your Anthropic API usage to track costs:

```bash
# Run usage check manually
cd scripts/monitoring
./check_anthropic_usage.sh

# Or run the Python script directly (requires venv activated)
source venv/bin/activate
python3 scripts/monitoring/anthropic_usage.py
```

**Automated Monitoring with n8n:**
- Import the workflow: `workflow_samples/anthropic_usage_monitor_workflow_mcp.json`
- Runs daily at 9 AM (configurable)
- Checks usage against threshold ($40 default)
- Sends alerts via webhook or email if exceeded
- Requires `ANTHROPIC_API_KEY_ADMIN` in `.env`

## Troubleshooting

| Issue | Solution |
|-------|----------|
| **Python 3.13+ not found** | Run `./setup.sh` - auto-installs via `uv` or `pyenv`. Manual: [python.org/downloads](https://www.python.org/downloads/) |
| **Package install fails** | `source venv/bin/activate && pip3 install -r requirements.txt` |
| **Ollama model download fails** | Check disk space (4-8GB per model). See [Ollama docs](https://github.com/ollama/ollama/blob/main/docs/faq.md) |
| **n8n can't connect to Ollama** | Use `http://ollama:11434` not `localhost` (Docker networking) |
| **MCP permission errors** | Verify `.env` paths exist and are correct |
| **Docker issues** | See [Docker docs](https://docs.docker.com/get-started/), run `docker-compose ps` |

## Project Structure

Clean, organized directory layout for n8n + MCP + Anthropic monitoring.

```
n8n/
├── docker-compose.yml              # Docker services configuration
├── .env                           # Environment configuration (gitignored)
├── .env.example                   # Example environment file
│   ├── PYTHON_VERSION=3.13.1     # Configurable Python version
│   ├── Port configurations
│   ├── MCP directory permissions
│   └── API keys
│
├── mcp_server.py                  # FastMCP server implementation
├── requirements.txt               # Python dependencies (pinned versions)
│
├── setup.sh                       # Initial setup (auto Python 3.13+ install)
├── start.sh                       # Start all services
├── stop.sh                        # Stop all services
├── status.sh                      # Check service status
├── logs.sh                        # View logs
│
├── logs/                          # All application logs
│   ├── mcp_server.log            # MCP server output
│   └── anthropic-monitor.log     # Monitoring logs
│
├── .pids/                         # All process IDs
│   └── mcp_server.pid            # MCP server process
│
├── scripts/                       # Utility scripts
│   └── monitoring/               # Monitoring tools
│       ├── anthropic_usage.py    # Check Anthropic API usage
│       └── check_anthropic_usage.sh  # Wrapper script (executable)
│
├── workflow_samples/              # Example n8n workflows
│   └── anthropic_usage_monitor_workflow_mcp.json
│
├── n8n-local-files/              # n8n file storage
├── venv/                         # Python virtual environment (gitignored)
├── .python-version               # pyenv Python version (auto-created)
├── .gitignore                    # Git ignore rules
└── README.md                     # This file
```

### Key Features

1. **Centralized Logs** - All logs in `logs/` directory
2. **Centralized PIDs** - All process IDs in `.pids/` directory
3. **Organized Scripts** - Monitoring tools in `scripts/monitoring/`
4. **Clean Root** - No scattered log/pid files
5. **Configurable Python** - Version specified in `.env`
6. **Pinned Dependencies** - Locked versions in `requirements.txt`

## Data Persistence

**Docker volumes** (see [Docker volumes docs](https://docs.docker.com/storage/volumes/)):
- `postgres_data`, `qdrant_data`, `ollama_data`, `n8n_data`

```bash
# Remove all data (fresh start)
docker-compose down -v
```

## Performance Notes

**Recommended models for M2 Mac** (Metal acceleration enabled):
- `qwen2.5:7b` (4.5GB) - Best balance
- `llama3.1:8b` (4.7GB) - Popular, reliable
- `mistral:7b` (4.1GB) - Fastest

See [Ollama model library](https://ollama.com/library) for more options.
