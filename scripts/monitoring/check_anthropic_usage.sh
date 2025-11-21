#!/bin/bash

# Get the directory where this script is located
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Get the project root (two levels up from scripts/monitoring/)
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Check if venv exists in project root, if not create it
if [ ! -d "$PROJECT_ROOT/venv" ]; then
    echo "Creating virtual environment..." >&2
    cd "$PROJECT_ROOT"
    python3 -m venv venv

    # Activate and install requirements
    source venv/bin/activate
    pip3 install -r requirements.txt
else
    # Just activate existing venv
    source "$PROJECT_ROOT/venv/bin/activate"
fi

# Run the Python script from its location
cd "$SCRIPT_DIR"
python3 anthropic_usage.py
