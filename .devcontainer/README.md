# Dev Container Configuration

This directory contains the VS Code Dev Container configuration for pptxflow.

## What's Included

The dev container provides a complete development environment with:

### System Dependencies
- **Ubuntu 24.04** base image
- **LibreOffice 7+** for PPTX to PNG conversion
- **FFmpeg** for video/audio processing
- **Build tools** (gcc, make, etc.)

### Python Tools
- **Python 3.13.6** (installed via mise)
- **mise** - Multi-language version manager
- **uv** - Fast Python package installer

### VS Code Extensions
- **Ruff** - Python linter and formatter
- **Pylance** - Python language server with pyright
- **Python** - Python language support
- **Even Better TOML** - TOML language support
- **YAML** - YAML language support
- **GitHub Actions** - GitHub Actions support

## Files

- **`devcontainer.json`** - Main configuration file
- **`Dockerfile`** - Custom container image definition
- **`post-create.sh`** - Script run after container creation
- **`README.md`** - This file

## First Time Setup

When you first open the project in a dev container:

1. **Container Build** (~3-5 minutes)
   - Pulls Ubuntu 24.04 base image
   - Installs system dependencies (LibreOffice, FFmpeg)
   - Sets up non-root user
   - Installs mise and uv

2. **Post-Create Setup** (~3-5 minutes)
   - Installs Python 3.13.6 with mise
   - Installs all Python dependencies with uv
   - Warms up type checker caches
   - Verifies all installations

Total first-time setup: **~5-10 minutes**

Subsequent container starts: **~10-30 seconds**

## Features

### Port Forwarding
- **Port 50021** - VOICEVOX Engine (if running)

### Mounted Volumes
- SSH keys from host (~/.ssh) for git operations
- Git config from host (~/.gitconfig)
- Project workspace at `/workspaces/pptxflow`

### Environment Variables
- `PYTHONUNBUFFERED=1` - Real-time Python output
- `PYTHONDONTWRITEBYTECODE=1` - Don't create .pyc files

## Usage

### Starting the Container

**From VS Code:**
1. Open the project folder
2. Press `F1` or `Cmd+Shift+P`
3. Select `Dev Containers: Reopen in Container`

**From Command Line:**
```bash
# Open in VS Code with dev container
code --folder-uri "vscode-remote://dev-container+$(pwd | sed 's/\//\%2F/g')/workspaces/pptxflow"
```

### Rebuilding the Container

If you modify the Dockerfile or devcontainer.json:

1. Press `F1` or `Cmd+Shift+P`
2. Select `Dev Containers: Rebuild Container`

### Running Commands

All commands run inside the container automatically when you use VS Code's integrated terminal.

```bash
# Run tests
pytest

# Format code
ruff format src tests

# Type check
pyright

# Run the application
python -m pptxflow
```

## Customization

### Adding System Packages

Edit `Dockerfile` and add to the `apt-get install` section:

```dockerfile
RUN apt-get update && apt-get install -y \
    # ... existing packages ...
    your-package-name \
    && rm -rf /var/lib/apt/lists/*
```

### Adding Python Dependencies

Add to `pyproject.toml` dependencies section, then rebuild:

```bash
uv add your-package-name
```

### Adding VS Code Extensions

Edit `devcontainer.json` extensions section:

```json
"extensions": [
  "existing.extension",
  "your.extension-id"
]
```

## Troubleshooting

### Container won't start

1. Check Docker is running: `docker ps`
2. Try rebuilding: `Dev Containers: Rebuild Container`
3. Check Docker logs: `docker logs pptxflow-devcontainer`

### Missing dependencies

1. Rebuild the container: `Dev Containers: Rebuild Container`
2. Or run manually: `uv sync --all-extras`

### LibreOffice or FFmpeg not found

These are installed during container build. Try:
1. Rebuilding the container
2. Checking Dockerfile for errors
3. Running `soffice --version` and `ffmpeg -version` to verify

### Permission issues

The container runs as user `vscode` (UID 1000). If you have permission issues:
1. Check file ownership in the container
2. Ensure mounted volumes have correct permissions

## Resources

- [VS Code Dev Containers Documentation](https://code.visualstudio.com/docs/devcontainers/containers)
- [Dev Container Specification](https://containers.dev/)
- [Docker Documentation](https://docs.docker.com/)
