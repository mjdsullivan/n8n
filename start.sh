#!/bin/bash
# Startup script for n8n + Ollama + FastMCP Server

set -e

# Check for docker-compose or docker compose
if ! command -v docker-compose &> /dev/null; then
    if docker compose version &> /dev/null 2>&1; then
        alias docker-compose='docker compose'
        shopt -s expand_aliases
    else
        echo "❌ Error: Neither 'docker-compose' nor 'docker compose' found"
        echo ""
        if [[ "$OSTYPE" == "darwin"* ]]; then
            echo "On macOS, install Docker Desktop which includes Docker Compose:"
            echo "   https://www.docker.com/products/docker-desktop"
        else
            echo "Please install Docker Compose:"
            echo "   https://docs.docker.com/compose/install/"
        fi
        exit 1
    fi
fi

echo "🚀 Starting n8n + Ollama + FastMCP Server"
echo ""

# Check if venv exists
if [ ! -d "venv" ]; then
    echo "❌ Virtual environment not found. Please run ./setup.sh first."
    exit 1
fi

# Check if .env exists
if [ ! -f .env ]; then
    echo "⚠️  .env file not found. Copying from .env.example..."
    cp .env.example .env
    echo "✅ .env file created. Please review and update it with your settings."
    echo ""
fi

# Load environment variables
source .env

# Start Docker services
echo "📦 Starting Docker services..."
docker-compose up -d

# Wait for services to be ready
echo "⏳ Waiting for services to start..."
sleep 5

# Check if Ollama model is downloaded
OLLAMA_MODEL=${OLLAMA_MODEL:-qwen2.5:7b}

echo ""
echo "🤖 Checking Ollama model..."
if ! docker exec ollama ollama list | grep -q "$OLLAMA_MODEL"; then
    echo "📥 Downloading Ollama model: $OLLAMA_MODEL"
    echo "   This may take several minutes..."
    docker exec ollama ollama pull "$OLLAMA_MODEL"
else
    echo "✅ Ollama model $OLLAMA_MODEL is already downloaded"
fi

# Start FastMCP server
echo ""
echo "🐍 Starting FastMCP server..."
source venv/bin/activate

# Check if already running
if [ -f .pids/mcp_server.pid ]; then
    OLD_PID=$(cat .pids/mcp_server.pid)
    if ps -p $OLD_PID > /dev/null 2>&1; then
        echo "⚠️  FastMCP server is already running (PID: $OLD_PID)"
        echo "   Run ./stop.sh first to restart it"
    else
        # PID file exists but process is dead, remove it
        rm .pids/mcp_server.pid
        nohup python mcp_server.py > logs/mcp_server.log 2>&1 &
        echo $! > .pids/mcp_server.pid
        echo "✅ FastMCP server started (PID: $!)"
    fi
else
    nohup python mcp_server.py > logs/mcp_server.log 2>&1 &
    echo $! > .pids/mcp_server.pid
    echo "✅ FastMCP server started (PID: $!)"
fi

echo ""
echo "✅ All services are running!"
echo ""
echo "Services:"
echo "  - n8n:        http://localhost:${N8N_PORT:-5678}"
echo "  - Ollama:     http://localhost:${OLLAMA_PORT:-11434}"
echo "  - FastMCP:    Port ${MCP_SERVER_PORT:-8000}"
echo ""
echo "Useful commands:"
echo "  ./status.sh  - Check service status"
echo "  ./logs.sh    - View logs"
echo "  ./stop.sh    - Stop all services"
echo ""
