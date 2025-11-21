#!/bin/bash
# Stop script for n8n + Ollama + FastMCP Server

echo "🛑 Stopping n8n + Ollama + FastMCP Server"
echo ""

# Stop FastMCP server
if [ -f .pids/mcp_server.pid ]; then
    PID=$(cat .pids/mcp_server.pid)
    if ps -p $PID > /dev/null 2>&1; then
        echo "🐍 Stopping FastMCP server (PID: $PID)..."
        kill $PID
        rm .pids/mcp_server.pid
        echo "✅ FastMCP server stopped"
    else
        echo "⚠️  FastMCP server not running (stale PID file)"
        rm .pids/mcp_server.pid
    fi
else
    echo "⚠️  FastMCP server not running (no PID file)"
fi

# Stop Docker services
echo "📦 Stopping Docker services..."
docker-compose down

echo ""
echo "✅ All services stopped"
echo ""
