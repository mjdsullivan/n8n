#!/bin/bash
# Status check script for n8n + Ollama + FastMCP Server

# Load environment variables if .env exists
if [ -f .env ]; then
    source .env
fi

echo "📊 Service Status"
echo ""

# Check Docker services
echo "Docker Services:"
echo "---------------"
docker-compose ps

echo ""
echo "Container Health:"
echo "---------------"

# Check n8n
if docker ps | grep -q "n8n"; then
    N8N_STATUS="✅ Running"
    N8N_PORT=${N8N_PORT:-5678}
    N8N_URL="http://localhost:$N8N_PORT"
else
    N8N_STATUS="❌ Not running"
    N8N_URL="N/A"
fi

# Check Ollama
if docker ps | grep -q "ollama"; then
    OLLAMA_STATUS="✅ Running"
    OLLAMA_PORT=${OLLAMA_PORT:-11434}
    OLLAMA_URL="http://localhost:$OLLAMA_PORT"

    # Check if model is loaded
    OLLAMA_MODEL=${OLLAMA_MODEL:-qwen2.5:7b}
    if docker exec ollama ollama list 2>/dev/null | grep -q "$OLLAMA_MODEL"; then
        OLLAMA_MODEL_STATUS="✅ Model $OLLAMA_MODEL available"
    else
        OLLAMA_MODEL_STATUS="⚠️  Model $OLLAMA_MODEL not found"
    fi
else
    OLLAMA_STATUS="❌ Not running"
    OLLAMA_URL="N/A"
    OLLAMA_MODEL_STATUS="N/A"
fi

# Check FastMCP server
if [ -f .pids/mcp_server.pid ]; then
    PID=$(cat .pids/mcp_server.pid)
    if ps -p $PID > /dev/null 2>&1; then
        MCP_STATUS="✅ Running (PID: $PID)"
        MCP_PORT=${MCP_SERVER_PORT:-8000}
    else
        MCP_STATUS="❌ Not running (stale PID)"
        MCP_PORT="N/A"
    fi
else
    MCP_STATUS="❌ Not running"
    MCP_PORT="N/A"
fi

echo "n8n:        $N8N_STATUS"
echo "            URL: $N8N_URL"
echo ""
echo "Ollama:     $OLLAMA_STATUS"
echo "            URL: $OLLAMA_URL"
echo "            $OLLAMA_MODEL_STATUS"
echo ""
echo "FastMCP:    $MCP_STATUS"
echo "            Port: $MCP_PORT (stdio mode)"
echo ""

# Quick access URLs
if [ "$N8N_STATUS" = "✅ Running" ] || [ "$OLLAMA_STATUS" = "✅ Running" ]; then
    echo "Quick Access:"
    echo "------------"
    [ "$N8N_STATUS" = "✅ Running" ] && echo "n8n:    $N8N_URL"
    [ "$OLLAMA_STATUS" = "✅ Running" ] && echo "Ollama: $OLLAMA_URL"
    echo ""
fi
