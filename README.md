# n8n + Ollama + FastMCP Server

This project sets up n8n workflow automation with Ollama (local LLM) running in Docker, plus a FastMCP server for file operations running locally.

## Components

- **n8n**: Workflow automation platform (runs in Docker)
  - Direct access to your Mac filesystem mounted as volumes
- **PostgreSQL**: Database for n8n (runs in Docker, persisted storage)
- **Ollama**: Local LLM inference server with Qwen 2.5 7B (runs in Docker)
- **Qdrant**: Vector database for AI/RAG workflows (runs in Docker, persisted storage)
- **FastMCP Server**: File operations server with directory access control (runs locally, optional)
- **LM Studio**: Desktop GUI for running LLMs (optional - install separately)

## Prerequisites

- **Docker** and **Docker Compose**
- **Python 3.13+** (required for FastMCP server)
  - The setup script will **automatically install** Python 3.13 if not found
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

Edit `.env` to configure your settings:

```bash
# Edit the .env file
nano .env  # or use your preferred editor
```

Important settings to configure:
- Port numbers for n8n, Ollama, and FastMCP server
- Read-only directories (RO_DIRECTORIES)
- Read-write directories (RW_DIRECTORIES)
- Ollama model to use (default: qwen2.5:7b)
- Timezone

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
- **FastMCP Server**: Running in stdio mode (configured port in .env)
- **LM Studio** (optional): Install from https://lmstudio.ai (provides API on localhost:1234)

## FastMCP Server Features

The MCP server provides the following tools:

### `read_file(file_path: str) -> str`
Read contents of a file (must be in RO or RW directories).

### `list_directory(directory_path: str, pattern: Optional[str]) -> List[str]`
List files in a directory with optional glob pattern filtering.

### `write_file(file_path: str, content: str, create_dirs: bool = False) -> str`
Write content to a file (must be in RW directories).

### `run_command(command: str, working_directory: Optional[str], timeout: int = 30) -> dict`
Execute shell commands (working directory must be in RW directories).

### `get_access_info() -> dict`
Get information about configured directory access permissions.

## Directory Access Control

Configure directory access in `.env`:

- **RO_DIRECTORIES**: Comma-separated list of read-only directories
- **RW_DIRECTORIES**: Comma-separated list of read-write directories

Example:
```env
RO_DIRECTORIES=/Users/matt/Github
RW_DIRECTORIES=/Users/matt/Github/n8n,/Users/matt/Documents/workspace
```

## Access n8n

1. Open http://localhost:5678
2. Set up your n8n account
3. Use Ollama in workflows via HTTP requests to http://ollama:11434 (from within n8n container)

## File Access from n8n

n8n has **direct access** to your Mac filesystem via mounted volumes:

### Mounted Directories

- **`/mnt/user`** - Your entire home directory (`/Users/matt`) - **READ ONLY**
  - Access any file: `/mnt/user/Documents/myfile.txt`
  - Read code: `/mnt/user/Desktop/notes.txt`

- **`/mnt/workspace`** - Your Github directory (`/Users/matt/Github`) - **READ/WRITE**
  - Read files: `/mnt/workspace/n8n/README.md`
  - Write files: `/mnt/workspace/output/data.json`
  - Modify code: `/mnt/workspace/myproject/config.yml`

### Using Files in n8n Workflows

**Read a file:**
1. Add "Read Binary Files" node
2. File path: `/mnt/user/Documents/notes.txt` (read-only)
3. Or: `/mnt/workspace/n8n/data.json` (read-write area)

**Write a file:**
1. Add "Write Binary File" node
2. File path: `/mnt/workspace/output/result.txt`
3. Only works in `/mnt/workspace` (read-write access)

**Execute commands:**
1. Add "Execute Command" node
2. Command: `ls /mnt/user/Downloads`
3. Or: `cat /mnt/workspace/README.md`

**List files:**
1. Add "Execute Command" node
2. Command: `find /mnt/workspace -name "*.py"`
3. Or: `ls -la /mnt/user/Documents`

## Using Services from n8n Workflows

### LLM Services

You have **two local LLM options** plus Claude API:

#### Ollama (Qwen 2.5 7B) - Included in Stack
From within n8n: `http://ollama:11434`

```bash
# Test from host
curl http://localhost:11434/api/generate -d '{
  "model": "qwen2.5:7b",
  "prompt": "Why is the sky blue?"
}'
```

#### LM Studio (Optional - Desktop App)
1. Download from https://lmstudio.ai
2. Install and run on your Mac
3. Load any model from their library (browse hundreds of models)
4. Start the local server (usually localhost:1234)
5. From n8n, use: `http://host.docker.internal:1234`

#### Claude API
Use your Anthropic API key (already configured in environment).

**All support OpenAI-compatible API format** for easy integration with n8n!

### Qdrant (Vector Database)
From within n8n, use: `http://qdrant:6333`

Access dashboard from host: http://localhost:6333/dashboard

Example - Create a collection:
```bash
curl -X PUT http://localhost:6333/collections/my_collection \
  -H 'Content-Type: application/json' \
  -d '{
    "vectors": {
      "size": 1536,
      "distance": "Cosine"
    }
  }'
```

### PostgreSQL
From within n8n, use:
- Host: `postgres`
- Port: `5432`
- Database: `n8n`
- User: `n8n`
- Password: (configured in .env)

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

## Troubleshooting

### Python version error during setup
The setup script will automatically install Python 3.13 (no Homebrew needed). If this fails:

```bash
# Option 1: Install via uv (recommended, no Homebrew needed)
curl -LsSf https://astral.sh/uv/install.sh | sh
uv python install 3.13.1

# Option 2: Install via pyenv (no Homebrew needed)
curl https://pyenv.run | bash
export PYENV_ROOT="$HOME/.pyenv"
export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init -)"
pyenv install 3.13.1
pyenv local 3.13.1

# Option 3: Use Homebrew (if you have it)
brew install python@3.13

# Option 4: Download from Python.org
# Visit: https://www.python.org/downloads/

# Verify installation
python3.13 --version
```

### Package installation fails (fastmcp not found)
Ensure you're using Python 3.13+ and have activated the virtual environment:

```bash
source venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt
```

### Ollama model download fails
Ensure you have enough disk space. Models can be 4-8GB each.

### n8n can't connect to Ollama
Use `http://ollama:11434` (service name) from within n8n, not `localhost`.

### MCP server permission errors
Check that the paths in your `.env` file are correct and that the directories exist.

## File Structure

```
.
├── docker-compose.yml       # Docker services configuration
├── .env                     # Environment configuration (gitignored)
├── .env.example             # Example environment file
├── mcp_server.py            # FastMCP server implementation
├── requirements.txt         # Python dependencies
├── setup.sh                 # Initial setup script (with auto Python install)
├── start.sh                 # Start all services
├── stop.sh                  # Stop all services
├── status.sh                # Check service status
├── logs.sh                  # View logs
├── .gitignore               # Git ignore rules
├── .python-version          # pyenv Python version (gitignored, auto-created)
├── venv/                    # Python virtual environment (gitignored)
├── mcp_server.log           # FastMCP server logs (gitignored)
├── mcp_server.pid           # FastMCP server PID file (gitignored)
└── README.md                # This file
```

## Data Persistence

All data is persisted in Docker volumes:

- **postgres_data**: n8n's workflow and execution data
- **qdrant_data**: Vector embeddings and collections
- **ollama_data**: Downloaded LLM models
- **n8n_data**: n8n configuration and credentials

To backup your data:
```bash
docker-compose down
docker run --rm -v n8n_postgres_data:/data -v $(pwd):/backup alpine tar czf /backup/backup.tar.gz /data
```

To remove all data (fresh start):
```bash
docker-compose down -v
```

## Performance Notes for M2 Mac

- **qwen2.5:7b**: Best balance of speed and quality (~4.5GB)
- **llama3.1:8b**: Very good performance, widely used (~4.7GB)
- **mistral:7b**: Fastest option, still high quality (~4.1GB)

All models will use Apple Metal acceleration automatically in the Ollama Docker container.
