#!/usr/bin/env python3
"""
FastMCP Server for File Operations
Provides read, run, and write operations with configurable directory access control.
"""

import os
import subprocess
from pathlib import Path
from typing import List, Optional
from dotenv import load_dotenv
from fastmcp import FastMCP

# Load environment variables
load_dotenv()

# Initialize FastMCP server
mcp = FastMCP("File Operations Server")

# Configuration
MCP_SERVER_PORT = int(os.getenv("MCP_SERVER_PORT", "8000"))
RO_DIRECTORIES = [d.strip() for d in os.getenv("RO_DIRECTORIES", "").split(",") if d.strip()]
RW_DIRECTORIES = [d.strip() for d in os.getenv("RW_DIRECTORIES", "").split(",") if d.strip()]


def normalize_path(path: str) -> Path:
    """Normalize and resolve a path."""
    return Path(path).expanduser().resolve()


def check_read_access(path: str) -> bool:
    """Check if path is accessible for reading."""
    normalized = normalize_path(path)

    # Check if path is within any RO or RW directory
    for ro_dir in RO_DIRECTORIES:
        ro_path = normalize_path(ro_dir)
        try:
            normalized.relative_to(ro_path)
            return True
        except ValueError:
            continue

    for rw_dir in RW_DIRECTORIES:
        rw_path = normalize_path(rw_dir)
        try:
            normalized.relative_to(rw_path)
            return True
        except ValueError:
            continue

    return False


def check_write_access(path: str) -> bool:
    """Check if path is accessible for writing."""
    normalized = normalize_path(path)

    # Only RW directories allow writing
    for rw_dir in RW_DIRECTORIES:
        rw_path = normalize_path(rw_dir)
        try:
            normalized.relative_to(rw_path)
            return True
        except ValueError:
            continue

    return False


@mcp.tool()
def read_file(file_path: str) -> str:
    """
    Read the contents of a file.

    Args:
        file_path: Path to the file to read

    Returns:
        The contents of the file as a string

    Raises:
        PermissionError: If the file is not in an accessible directory
        FileNotFoundError: If the file does not exist
    """
    if not check_read_access(file_path):
        raise PermissionError(f"Read access denied for {file_path}. Path must be within configured RO or RW directories.")

    path = normalize_path(file_path)

    if not path.exists():
        raise FileNotFoundError(f"File not found: {file_path}")

    if not path.is_file():
        raise ValueError(f"Path is not a file: {file_path}")

    with open(path, 'r', encoding='utf-8') as f:
        return f.read()


@mcp.tool()
def list_directory(directory_path: str, pattern: Optional[str] = None) -> List[str]:
    """
    List files and directories in a given path.

    Args:
        directory_path: Path to the directory to list
        pattern: Optional glob pattern to filter results (e.g., "*.py")

    Returns:
        List of file and directory names

    Raises:
        PermissionError: If the directory is not in an accessible directory
        FileNotFoundError: If the directory does not exist
    """
    if not check_read_access(directory_path):
        raise PermissionError(f"Read access denied for {directory_path}. Path must be within configured RO or RW directories.")

    path = normalize_path(directory_path)

    if not path.exists():
        raise FileNotFoundError(f"Directory not found: {directory_path}")

    if not path.is_dir():
        raise ValueError(f"Path is not a directory: {directory_path}")

    if pattern:
        items = [str(p.relative_to(path)) for p in path.glob(pattern)]
    else:
        items = [p.name for p in path.iterdir()]

    return sorted(items)


@mcp.tool()
def write_file(file_path: str, content: str, create_dirs: bool = False) -> str:
    """
    Write content to a file.

    Args:
        file_path: Path to the file to write
        content: Content to write to the file
        create_dirs: If True, create parent directories if they don't exist

    Returns:
        Success message with the file path

    Raises:
        PermissionError: If the file is not in a writable directory
    """
    if not check_write_access(file_path):
        raise PermissionError(f"Write access denied for {file_path}. Path must be within configured RW directories.")

    path = normalize_path(file_path)

    if create_dirs:
        path.parent.mkdir(parents=True, exist_ok=True)

    with open(path, 'w', encoding='utf-8') as f:
        f.write(content)

    return f"Successfully wrote to {file_path}"


@mcp.tool()
def run_command(command: str, working_directory: Optional[str] = None, timeout: int = 30) -> dict:
    """
    Run a shell command and return the output.

    Args:
        command: The command to run
        working_directory: Optional directory to run the command in (must be in RW directories)
        timeout: Command timeout in seconds (default: 30)

    Returns:
        Dictionary with stdout, stderr, and return_code

    Raises:
        PermissionError: If working_directory is not in a writable directory
        TimeoutError: If command exceeds timeout
    """
    # If working_directory is specified, check write access
    if working_directory:
        if not check_write_access(working_directory):
            raise PermissionError(f"Execute access denied for {working_directory}. Path must be within configured RW directories.")
        cwd = str(normalize_path(working_directory))
    else:
        # Default to first RW directory if available
        cwd = RW_DIRECTORIES[0] if RW_DIRECTORIES else None

    try:
        result = subprocess.run(
            command,
            shell=True,
            cwd=cwd,
            capture_output=True,
            text=True,
            timeout=timeout
        )

        return {
            "stdout": result.stdout,
            "stderr": result.stderr,
            "return_code": result.returncode,
            "success": result.returncode == 0
        }
    except subprocess.TimeoutExpired:
        raise TimeoutError(f"Command timed out after {timeout} seconds")


@mcp.tool()
def get_access_info() -> dict:
    """
    Get information about configured directory access.

    Returns:
        Dictionary with RO and RW directory configurations
    """
    return {
        "read_only_directories": RO_DIRECTORIES,
        "read_write_directories": RW_DIRECTORIES,
        "server_port": MCP_SERVER_PORT
    }


if __name__ == "__main__":
    print(f"Starting FastMCP server on port {MCP_SERVER_PORT}")
    print(f"Read-Only Directories: {RO_DIRECTORIES}")
    print(f"Read-Write Directories: {RW_DIRECTORIES}")
    mcp.run(transport="stdio")
