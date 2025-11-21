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
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from fastapi.middleware.cors import CORSMiddleware
import uvicorn
import threading
import asyncio

# Load environment variables
load_dotenv()

# Initialize FastMCP server
mcp = FastMCP("File Operations Server")

# Create a separate FastAPI app for simple HTTP endpoints
http_app = FastAPI(title="MCP Server HTTP Wrapper")

# Add CORS middleware
http_app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Request models for HTTP endpoints
class RunCommandRequest(BaseModel):
    command: str
    working_directory: Optional[str] = None
    timeout: int = 30

class ReadFileRequest(BaseModel):
    file_path: str

class WriteFileRequest(BaseModel):
    file_path: str
    content: str
    create_dirs: bool = False

class ListDirectoryRequest(BaseModel):
    directory_path: str
    pattern: Optional[str] = None

# Configuration
MCP_SERVER_PORT = int(os.getenv("MCP_SERVER_PORT", "8000"))
MCP_STREAMABLE_PORT = int(os.getenv("MCP_STREAMABLE_PORT", "8001"))
MCP_TRANSPORT = os.getenv("MCP_TRANSPORT", "stdio").lower()  # "stdio" or "web"
MCP_RO_DIRECTORIES = [d.strip() for d in os.getenv("MCP_RO_DIRECTORIES", "").split(",") if d.strip()]
MCP_RW_DIRECTORIES = [d.strip() for d in os.getenv("MCP_RW_DIRECTORIES", "").split(",") if d.strip()]


def normalize_path(path: str) -> Path:
    """Normalize and resolve a path."""
    return Path(path).expanduser().resolve()


def check_read_access(path: str) -> bool:
    """Check if path is accessible for reading."""
    normalized = normalize_path(path)

    # Check if path is within any RO or RW directory
    for ro_dir in MCP_RO_DIRECTORIES:
        ro_path = normalize_path(ro_dir)
        try:
            normalized.relative_to(ro_path)
            return True
        except ValueError:
            continue

    for rw_dir in MCP_RW_DIRECTORIES:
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
    for rw_dir in MCP_RW_DIRECTORIES:
        rw_path = normalize_path(rw_dir)
        try:
            normalized.relative_to(rw_path)
            return True
        except ValueError:
            continue

    return False


def _read_file_impl(file_path: str) -> str:
    """
    Internal implementation of read_file.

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
    return _read_file_impl(file_path)


def _list_directory_impl(directory_path: str, pattern: Optional[str] = None) -> List[str]:
    """
    Internal implementation of list_directory.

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
    return _list_directory_impl(directory_path, pattern)


def _write_file_impl(file_path: str, content: str, create_dirs: bool = False) -> str:
    """
    Internal implementation of write_file.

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
    return _write_file_impl(file_path, content, create_dirs)


def _run_command_impl(command: str, working_directory: Optional[str] = None, timeout: int = 30) -> dict:
    """
    Internal implementation of run_command.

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
        cwd = MCP_RW_DIRECTORIES[0] if MCP_RW_DIRECTORIES else None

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
    return _run_command_impl(command, working_directory, timeout)


def _get_access_info_impl() -> dict:
    """
    Internal implementation of get_access_info.

    Returns:
        Dictionary with RO and RW directory configurations
    """
    return {
        "read_only_directories": MCP_RO_DIRECTORIES,
        "read_write_directories": MCP_RW_DIRECTORIES,
        "server_port": MCP_SERVER_PORT
    }


@mcp.tool()
def get_access_info() -> dict:
    """
    Get information about configured directory access.

    Returns:
        Dictionary with RO and RW directory configurations
    """
    return _get_access_info_impl()


# HTTP endpoints for easy integration with n8n
@http_app.post("/api/run-command")
async def http_run_command(request: RunCommandRequest):
    """
    HTTP endpoint to run commands via the MCP server.
    This allows n8n and other tools to easily call the MCP server.
    """
    try:
        result = _run_command_impl(
            command=request.command,
            working_directory=request.working_directory,
            timeout=request.timeout
        )
        return result
    except PermissionError as e:
        raise HTTPException(status_code=403, detail=str(e))
    except TimeoutError as e:
        raise HTTPException(status_code=408, detail=str(e))
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@http_app.post("/api/read-file")
async def http_read_file(request: ReadFileRequest):
    """
    HTTP endpoint to read file contents via the MCP server.
    This allows n8n and other tools to easily read files with proper access control.
    """
    try:
        content = _read_file_impl(request.file_path)
        return {
            "success": True,
            "file_path": request.file_path,
            "content": content
        }
    except PermissionError as e:
        raise HTTPException(status_code=403, detail=str(e))
    except FileNotFoundError as e:
        raise HTTPException(status_code=404, detail=str(e))
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e))
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@http_app.post("/api/write-file")
async def http_write_file(request: WriteFileRequest):
    """
    HTTP endpoint to write file contents via the MCP server.
    This allows n8n and other tools to easily write files with proper access control.
    """
    try:
        result = _write_file_impl(
            file_path=request.file_path,
            content=request.content,
            create_dirs=request.create_dirs
        )
        return {
            "success": True,
            "message": result,
            "file_path": request.file_path
        }
    except PermissionError as e:
        raise HTTPException(status_code=403, detail=str(e))
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@http_app.post("/api/list-directory")
async def http_list_directory(request: ListDirectoryRequest):
    """
    HTTP endpoint to list directory contents via the MCP server.
    This allows n8n and other tools to easily list directories with proper access control.
    """
    try:
        items = _list_directory_impl(
            directory_path=request.directory_path,
            pattern=request.pattern
        )
        return {
            "success": True,
            "directory_path": request.directory_path,
            "items": items,
            "count": len(items)
        }
    except PermissionError as e:
        raise HTTPException(status_code=403, detail=str(e))
    except FileNotFoundError as e:
        raise HTTPException(status_code=404, detail=str(e))
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e))
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@http_app.get("/api/access-info")
async def http_get_access_info():
    """
    HTTP endpoint to get access control information.
    Shows which directories are configured for read-only and read-write access.
    """
    try:
        info = _get_access_info_impl()
        return info
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@http_app.get("/api/health")
async def health_check():
    """Health check endpoint"""
    return {
        "status": "healthy",
        "server": "MCP Server HTTP Wrapper",
        "transport": MCP_TRANSPORT,
        "port": MCP_SERVER_PORT
    }


if __name__ == "__main__":
    import threading
    import asyncio
    
    print(f"Starting FastMCP server with {MCP_TRANSPORT} transport")
    print(f"Read-Only Directories: {MCP_RO_DIRECTORIES}")
    print(f"Read-Write Directories: {MCP_RW_DIRECTORIES}")

    if MCP_TRANSPORT == "web":
        print(f"HTTP API will listen on port {MCP_SERVER_PORT}")
        print(f"MCP Streamable HTTP on port {MCP_STREAMABLE_PORT}")
        print(f"Available endpoints:")
        print(f"  - POST http://localhost:{MCP_SERVER_PORT}/api/run-command")
        print(f"  - GET  http://localhost:{MCP_SERVER_PORT}/api/health")
        print(f"  - MCP  http://localhost:{MCP_STREAMABLE_PORT}/mcp")

        # Run MCP streamable HTTP on configured port
        def run_mcp():
            asyncio.run(mcp.run_streamable_http_async(host="0.0.0.0", port=MCP_STREAMABLE_PORT))
        
        threading.Thread(target=run_mcp, daemon=True).start()
        
        # Run REST API on port 8000
        uvicorn.run(http_app, host="0.0.0.0", port=MCP_SERVER_PORT)
    elif MCP_TRANSPORT == "stdio":
        mcp.run(transport="stdio")
    else:
        raise ValueError(f"Invalid MCP_TRANSPORT value: {MCP_TRANSPORT}. Must be 'stdio' or 'web'.")