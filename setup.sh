#!/bin/bash
# Setup script for n8n + Ollama + FastMCP Server

set -e

echo "🔧 Setting up n8n + Ollama + FastMCP Server"
echo ""

# Check Python version
echo "🐍 Checking Python version..."

# Try to find Python 3.13+ (prefer explicit versions)
PYTHON_CMD=""
for cmd in python3.13 python3.14 python3.15 python3; do
    if command -v $cmd &> /dev/null; then
        PYTHON_VERSION=$($cmd -c 'import sys; print(".".join(map(str, sys.version_info[:2])))')
        PYTHON_MAJOR=$($cmd -c 'import sys; print(sys.version_info.major)')
        PYTHON_MINOR=$($cmd -c 'import sys; print(sys.version_info.minor)')

        if [ "$PYTHON_MAJOR" -ge 3 ] && [ "$PYTHON_MINOR" -ge 13 ]; then
            PYTHON_CMD=$cmd
            echo "   Found Python $PYTHON_VERSION ($cmd)"
            echo "✅ Python version check passed"
            break
        fi
    fi
done

if [ -z "$PYTHON_CMD" ]; then
    echo "⚠️  Python 3.13+ not found"
    if command -v python3 &> /dev/null; then
        CURRENT_VERSION=$(python3 -c 'import sys; print(".".join(map(str, sys.version_info[:2])))')
        echo "   Current default Python version: $CURRENT_VERSION"
    fi
    echo ""
    echo "🔧 Attempting to install Python 3.13..."
    echo ""

    # Try uv first (no Homebrew needed, very fast)
    if ! command -v uv &> /dev/null; then
        echo "📥 Installing uv (Python installer)..."
        curl -LsSf https://astral.sh/uv/install.sh | sh

        # Add uv to PATH for this session
        export PATH="$HOME/.cargo/bin:$PATH"
    fi

    if command -v uv &> /dev/null; then
        echo "📥 Installing Python 3.13.1 via uv (this may take a few minutes)..."
        uv python install 3.13.1

        # Use uv to create venv with Python 3.13
        echo "🐍 Creating Python virtual environment with Python 3.13.1..."
        uv venv venv --python 3.13.1

        # Activate and verify
        source venv/bin/activate
        PYTHON_CMD="python3"
        PYTHON_VERSION=$(python3 -c 'import sys; print(".".join(map(str, sys.version_info[:2])))')
        echo "✅ Python $PYTHON_VERSION installed and venv created successfully via uv"

        # Skip the venv creation later since we already did it
        VENV_CREATED=true
    else
        # Fall back to pyenv
        echo "⚠️  uv installation failed, trying pyenv..."

        # Check if pyenv is installed
        if ! command -v pyenv &> /dev/null; then
            echo "📥 Installing pyenv..."
            if command -v brew &> /dev/null; then
                brew install pyenv
            else
                # Install pyenv without Homebrew
                echo "   Installing pyenv via git (no Homebrew)..."
                curl https://pyenv.run | bash

                # Add pyenv to PATH for this session
                export PYENV_ROOT="$HOME/.pyenv"
                export PATH="$PYENV_ROOT/bin:$PATH"
                eval "$(pyenv init -)"
            fi
        fi

        # Add pyenv to PATH for this session if needed
        if ! command -v pyenv &> /dev/null; then
            export PYENV_ROOT="$HOME/.pyenv"
            export PATH="$PYENV_ROOT/bin:$PATH"
            eval "$(pyenv init -)"
        fi

        if command -v pyenv &> /dev/null; then
            # Install Python 3.13
            echo "📥 Installing Python 3.13.1 via pyenv (this may take a few minutes)..."
            pyenv install 3.13.1 --skip-existing

            # Set local Python version for this directory
            pyenv local 3.13.1

            # Update PYTHON_CMD to use pyenv's Python
            PYTHON_CMD="$(pyenv which python3)"
            PYTHON_VERSION=$($PYTHON_CMD -c 'import sys; print(".".join(map(str, sys.version_info[:2])))')
            echo "✅ Python $PYTHON_VERSION installed successfully via pyenv"
        else
            echo "❌ Error: Failed to install Python 3.13 automatically"
            echo ""
            echo "Please install Python 3.13 manually:"
            echo "   1. Download from: https://www.python.org/downloads/"
            echo "   2. Or use Homebrew: brew install python@3.13"
            echo "   3. Then run this script again"
            exit 1
        fi
    fi
fi

echo ""

# Check if .env exists
if [ ! -f .env ]; then
    echo "⚠️  .env file not found. Copying from .env.example..."
    cp .env.example .env
    echo "✅ .env file created."
    echo ""
    echo "📝 Please review .env and update with your settings:"
    echo "   - Port numbers"
    echo "   - Directory paths for RO/RW access"
    echo ""
    read -p "Press Enter to continue after reviewing .env..."
fi

# Create Python virtual environment (skip if already created by uv)
if [ "$VENV_CREATED" != "true" ]; then
    echo "🐍 Creating Python virtual environment with $PYTHON_CMD..."
    if [ ! -d "venv" ]; then
        $PYTHON_CMD -m venv venv
        echo "✅ Virtual environment created"
    else
        echo "✅ Virtual environment already exists"
    fi
fi

# Activate venv and install dependencies
echo "📦 Installing Python dependencies..."
source venv/bin/activate

# Use uv if available (much faster), otherwise use pip
if command -v uv &> /dev/null; then
    echo "   Using uv for faster installation..."
    uv pip install -r requirements.txt
else
    pip install --upgrade pip
    pip install -r requirements.txt
fi
echo "✅ Python dependencies installed"

# Make scripts executable
echo "🔐 Making scripts executable..."
chmod +x start.sh stop.sh status.sh logs.sh

echo ""
echo "✅ Setup complete!"
echo ""
echo "Next steps:"
echo "  1. Review and update .env file with your settings"
echo "  2. Run ./start.sh to start all services"
echo "  3. Run ./status.sh to check service status"
echo ""
