#!/bin/bash
# Logs viewer script for n8n + Ollama + FastMCP Server

SERVICE=$1
FOLLOW=${2:-false}

show_usage() {
    echo "Usage: ./logs.sh [SERVICE] [--follow|-f]"
    echo ""
    echo "Services:"
    echo "  all      - Show all logs (default)"
    echo "  n8n      - Show n8n logs only"
    echo "  ollama   - Show Ollama logs only"
    echo "  qdrant   - Show Qdrant logs only"
    echo "  mcp      - Show FastMCP server logs only"
    echo "  docker   - Show all Docker logs only"
    echo ""
    echo "Options:"
    echo "  --follow, -f  - Follow log output (live tail)"
    echo ""
    echo "Examples:"
    echo "  ./logs.sh               # Show all logs"
    echo "  ./logs.sh n8n           # Show n8n logs"
    echo "  ./logs.sh ollama -f     # Follow Ollama logs"
    echo "  ./logs.sh mcp --follow  # Follow FastMCP logs"
    echo ""
}

# Check for help flag
if [ "$SERVICE" = "-h" ] || [ "$SERVICE" = "--help" ]; then
    show_usage
    exit 0
fi

# Check for follow flag
if [ "$SERVICE" = "-f" ] || [ "$SERVICE" = "--follow" ]; then
    FOLLOW=true
    SERVICE="all"
elif [ "$2" = "-f" ] || [ "$2" = "--follow" ]; then
    FOLLOW=true
fi

# Default to all if no service specified
SERVICE=${SERVICE:-all}

echo "📜 Viewing logs for: $SERVICE"
echo ""

case $SERVICE in
    n8n)
        if [ "$FOLLOW" = true ]; then
            docker-compose logs -f n8n
        else
            docker-compose logs --tail=100 n8n
        fi
        ;;
    ollama)
        if [ "$FOLLOW" = true ]; then
            docker-compose logs -f ollama
        else
            docker-compose logs --tail=100 ollama
        fi
        ;;
    qdrant)
        if [ "$FOLLOW" = true ]; then
            docker-compose logs -f qdrant
        else
            docker-compose logs --tail=100 qdrant
        fi
        ;;
    mcp)
        if [ -f logs/mcp_server.log ]; then
            if [ "$FOLLOW" = true ]; then
                tail -f logs/mcp_server.log
            else
                tail -100 logs/mcp_server.log
            fi
        else
            echo "❌ FastMCP server log file not found"
            echo "   The server may not have been started yet"
        fi
        ;;
    docker)
        if [ "$FOLLOW" = true ]; then
            docker-compose logs -f
        else
            docker-compose logs --tail=100
        fi
        ;;
    all)
        echo "=== Docker Services Logs ==="
        echo ""
        docker-compose logs --tail=50
        echo ""
        echo "=== FastMCP Server Logs ==="
        echo ""
        if [ -f logs/mcp_server.log ]; then
            tail -50 logs/mcp_server.log
        else
            echo "❌ FastMCP server log file not found"
        fi

        if [ "$FOLLOW" = true ]; then
            echo ""
            echo "Following all logs... (Ctrl+C to stop)"
            echo ""
            if [ -f logs/mcp_server.log ]; then
                tail -f logs/mcp_server.log &
                MCP_TAIL_PID=$!
            fi
            docker-compose logs -f &
            DOCKER_TAIL_PID=$!

            # Trap Ctrl+C to kill both tail processes
            trap "kill $MCP_TAIL_PID $DOCKER_TAIL_PID 2>/dev/null; exit" INT
            wait
        fi
        ;;
    *)
        echo "❌ Unknown service: $SERVICE"
        echo ""
        show_usage
        exit 1
        ;;
esac
