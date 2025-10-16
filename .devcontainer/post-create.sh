#!/bin/bash
set -e

echo "🚀 Running post-create setup..."

# Activate mise
eval "$(mise activate bash)"

# Install Python version from .mise.toml
echo "📦 Installing Python 3.13.6 with mise..."
mise install

# Install dependencies with uv
echo "📦 Installing Python dependencies with uv..."
uv sync --all-extras

# Verify installations
echo "✅ Verifying installations..."
echo "Python: $(python --version)"
echo "uv: $(uv --version)"
echo "mise: $(mise --version)"
echo "ffmpeg: $(ffmpeg -version | head -n 1)"
echo "LibreOffice: $(soffice --version)"

# Run type checks to warm up caches
echo "🔍 Warming up type checker caches..."
pyright || true
ruff check src tests || true

echo "✨ Setup complete! You can now start development."
echo ""
echo "Quick start:"
echo "  - Run tests: pytest"
echo "  - Format code: ruff format src tests"
echo "  - Lint code: ruff check src tests"
echo "  - Type check: pyright"
