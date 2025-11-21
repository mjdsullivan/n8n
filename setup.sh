#!/bin/bash
# Setup script for n8n + postgres + Qdrant + Ollama + FastMCP Server

set -e

echo "🔧 Setting up n8n + postgres + Qdrant + Ollama (via docker compose) + FastMCP Server locally"
echo ""

# Load Python version from .env if it exists, otherwise use default
if [ -f .env ] && grep -q "PYTHON_VERSION" .env; then
    PYTHON_VERSION=$(grep "PYTHON_VERSION" .env | cut -d '=' -f2)
elif [ -f .env.example ] && grep -q "PYTHON_VERSION" .env.example; then
    PYTHON_VERSION=$(grep "PYTHON_VERSION" .env.example | cut -d '=' -f2)
else
    PYTHON_VERSION="3.13.1"
fi

# Extract major.minor version from full version (e.g., 3.13.1 -> 3.13)
PYTHON_MIN_VERSION=$(echo $PYTHON_VERSION | cut -d '.' -f1,2)
PYTHON_MIN_MAJOR=$(echo $PYTHON_VERSION | cut -d '.' -f1)
PYTHON_MIN_MINOR=$(echo $PYTHON_VERSION | cut -d '.' -f2)

# Check Python version
echo "🐍 Checking Python version..."

# Try to find Python ${PYTHON_MIN_VERSION}+ (prefer explicit versions)
PYTHON_CMD=""
for cmd in python${PYTHON_MIN_VERSION} python3 python; do
    if command -v $cmd &> /dev/null; then
        PYTHON_CURRENT_VERSION=$($cmd -c 'import sys; print(".".join(map(str, sys.version_info[:2])))')
        PYTHON_MAJOR=$($cmd -c 'import sys; print(sys.version_info.major)')
        PYTHON_MINOR=$($cmd -c 'import sys; print(sys.version_info.minor)')

        if [ "$PYTHON_MAJOR" -ge "$PYTHON_MIN_MAJOR" ] && [ "$PYTHON_MINOR" -ge "$PYTHON_MIN_MINOR" ]; then
            PYTHON_CMD=$cmd
            echo "   Found Python $PYTHON_CURRENT_VERSION ($cmd)"
            echo "✅ Python version check passed"
            break
        fi
    fi
done

if [ -z "$PYTHON_CMD" ]; then
    echo "⚠️  Python ${PYTHON_MIN_VERSION}+ not found"
    if command -v python3 &> /dev/null; then
        CURRENT_VERSION=$(python3 -c 'import sys; print(".".join(map(str, sys.version_info[:2])))')
        echo "   Current default Python version: $CURRENT_VERSION"
    fi
    echo ""
    echo "🔧 Attempting to install Python ${PYTHON_VERSION}..."
    echo ""

    # Try uv first (no Homebrew needed, very fast)
    if ! command -v uv &> /dev/null; then
        echo "📥 Installing uv (Python installer)..."
        curl -LsSf https://astral.sh/uv/install.sh | sh

        # Add uv to PATH for this session
        export PATH="$HOME/.cargo/bin:$PATH"
    fi

    if command -v uv &> /dev/null; then
        echo "📥 Installing Python ${PYTHON_VERSION} via uv (this may take a few minutes)..."
        uv python install ${PYTHON_VERSION}

        # Use uv to create venv with Python ${PYTHON_VERSION}
        echo "🐍 Creating Python virtual environment with Python ${PYTHON_VERSION}..."
        uv venv venv --python ${PYTHON_VERSION}

        # Activate and verify
        source venv/bin/activate
        PYTHON_CMD="python3"
        PYTHON_CURRENT_VERSION=$(python3 -c 'import sys; print(".".join(map(str, sys.version_info[:2])))')
        echo "✅ Python $PYTHON_CURRENT_VERSION installed and venv created successfully via uv"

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
            # Install Python ${PYTHON_VERSION}
            echo "📥 Installing Python ${PYTHON_VERSION} via pyenv (this may take a few minutes)..."
            pyenv install ${PYTHON_VERSION} --skip-existing

            # Set local Python version for this directory
            pyenv local ${PYTHON_VERSION}

            # Update PYTHON_CMD to use pyenv's Python
            PYTHON_CMD="$(pyenv which python3)"
            PYTHON_CURRENT_VERSION=$($PYTHON_CMD -c 'import sys; print(".".join(map(str, sys.version_info[:2])))')
            echo "✅ Python $PYTHON_CURRENT_VERSION installed successfully via pyenv"
        else
            echo "❌ Error: Failed to install Python ${PYTHON_VERSION} automatically"
            echo ""
            echo "Please install Python ${PYTHON_VERSION} manually:"
            echo "   1. Download from: https://www.python.org/downloads/"
            echo "   2. Or use Homebrew: brew install python@${PYTHON_MIN_VERSION}"
            echo "   3. Then run this script again"
            exit 1
        fi
    fi
fi

echo ""

# Check if .env exists
if [ ! -f .env ]; then
    echo ""
    echo "❌ ERROR: .env file not found!"
    echo ""
    echo "📝 Please create a .env file by copying from .env.example:"
    echo "   cp .env.example .env"
    echo ""
    echo "Then update the .env file with your settings:"
    echo "   - Port numbers"
    echo "   - Directory paths for RO/RW access"
    echo ""
    read -p "Would you like me to create .env from .env.example now? (y/n) " -n 1 -r
    echo ""
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        cp .env.example .env
        echo "✅ .env file created."
        echo ""
        echo "📝 Please review and update .env with your settings before continuing."
        echo ""
        read -p "Press Enter to continue after reviewing .env..."
    else
        echo "❌ Setup cannot continue without .env file. Exiting."
        exit 1
    fi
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

# Use uv if available (much faster), otherwise use pip3
if command -v uv &> /dev/null; then
    echo "   Using uv for faster installation..."
    uv pip install -r requirements.txt
else
    pip3 install --upgrade pip
    pip3 install -r requirements.txt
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
