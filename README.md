# pptxflow

PowerPoint presentations to videos with TTS (Text-to-Speech) and subtitles.

Convert your PowerPoint presentations into professional videos with automated narration and synchronized subtitles.

## Features

- **PPTX to Video**: Convert PowerPoint slides to video format
- **TTS Integration**: NijiVoice Japanese TTS with word-level timestamps (MVP v0.1.0)
- **Subtitle Generation**: Automatic SRT subtitle creation with precise word-level timing
- **Batch Processing**: Efficient parallel processing with progress tracking
- **Caching**: Smart caching to speed up repeated conversions
- **Modular Pipeline**: Run individual stages or complete end-to-end pipeline
- **Extensible Architecture**: Plugin-based TTS engine system for future integrations

## Requirements

### System Dependencies

- **Python**: 3.10 or higher (3.13.6 recommended)
- **LibreOffice**: 7.0+ (for PPTX to PNG conversion)
- **FFmpeg**: 4.4+ (for video/audio processing)

### Development Tools

- **mise**: Multi-language version manager ([installation guide](https://mise.jdx.dev/getting-started.html))
- **uv**: Fast Python package installer ([installation guide](https://docs.astral.sh/uv/))

## Quick Start

### Option 1: Using Dev Container (Recommended)

The easiest way to get started is using VS Code Dev Containers. All dependencies are pre-installed:

**Requirements:**
- [Docker Desktop](https://www.docker.com/products/docker-desktop)
- [VS Code](https://code.visualstudio.com/)
- [Dev Containers extension](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers)

**Steps:**
1. Clone the repository
2. Open in VS Code
3. Click "Reopen in Container" when prompted (or use Command Palette: `Dev Containers: Reopen in Container`)
4. Wait for the container to build and setup (~5-10 minutes first time)
5. Start coding! All tools are ready (Python, LibreOffice, FFmpeg, uv, mise)

### Option 2: Local Installation

### 1. Install System Dependencies

**Ubuntu/Debian:**
```bash
sudo apt-get update
sudo apt-get install -y libreoffice ffmpeg
```

**macOS:**
```bash
brew install --cask libreoffice
brew install ffmpeg
```

### 2. Install Development Tools

**mise:**
```bash
curl https://mise.run | sh
```

**uv:**
```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
```

### 3. Setup Project Environment

```bash
# Clone the repository
git clone https://github.com/cuzic/pptxflow.git
cd pptxflow

# Install Python version with mise
mise install

# Install dependencies with uv
uv sync

# Install with TTS engine support (optional)
uv sync --extra google  # Google Cloud TTS
uv sync --extra polly   # Amazon Polly
uv sync --extra all     # All TTS engines
```

### 4. Activate Virtual Environment

```bash
# mise will activate .venv automatically when you cd into the directory
# Or manually activate:
source .venv/bin/activate
```

### 5. Verify Installation

```bash
pptxflow --version
pptxflow --help
```

## Usage

### Basic Pipeline

Convert a PPTX file to video with one command:

```bash
pptxflow pipeline \
  --pptx presentation.pptx \
  --config config.yaml \
  --output video.mp4
```

### Individual Stages

Run specific processing stages:

```bash
# Stage 1: Export PNG slides
pptxflow export-png --pptx input.pptx --out-dir out/slides_png

# Stage 2: Extract SRT from speaker notes
pptxflow extract-srt --pptx input.pptx --out-dir out/srt

# Stage 3: Synthesize audio with TTS
pptxflow synth-audio --srt-dir out/srt --out-dir out/audio --config config.yaml

# Stage 4: Resolve SRT timing with audio
pptxflow resolve-srt \
  --srt-dir out/srt \
  --audio-dir out/audio \
  --out-dir out/srt_resolved

# Stage 5: Build individual slide videos
pptxflow build-slide \
  --image out/slides_png/slide_001.png \
  --audio out/audio/slide_001.mp3 \
  --srt out/srt_resolved/slide_001.srt \
  --out out/video/slide_001.mp4

# Stage 6: Concatenate all videos
pptxflow concat --video-dir out/video --output final.mp4
```

## Configuration

Create a `config.yaml` file:

```yaml
# TTS Engine Configuration
engine:
  type: nijivoice  # MVP v0.1.0: nijivoice

  nijivoice:
    api_key: ${NIJIVOICE_API_KEY}
    base_url: https://api.nijivoice.com/api/platform/v1
    voice_id: "1"
    speed: 1.0

# Audio Settings
audio:
  format: mp3
  bitrate: 128k
  sample_rate: 44100

# Video Settings
video:
  fps: 30
  codec: libx264
  preset: medium
  crf: 23

# Subtitle Settings
subtitle:
  font: Arial
  font_size: 24
  color: white
  bg_color: black@0.5
  position: bottom

# Cache Settings
cache:
  enabled: true
  dir: out/cache
  ttl: 86400  # 24 hours

# Retry Settings
retry:
  max_retries: 3
  base_delay: 1.0

# Parallel Processing
parallel:
  max_workers: 4
```

## TTS Engine Setup

### NijiVoice (Primary - MVP v0.1.0)

NijiVoice is a Japanese TTS service that provides high-quality voice synthesis with word-level timestamps, making it ideal for precise subtitle synchronization.

**Setup:**

1. Sign up for NijiVoice account at [NijiVoice Platform](https://nijivoice.com/)
2. Obtain your API key from the dashboard
3. Set the API key as an environment variable:

```bash
export NIJIVOICE_API_KEY="your-api-key-here"
```

4. Configure voice settings in `config.yaml`:

```yaml
engine:
  type: nijivoice
  nijivoice:
    api_key: ${NIJIVOICE_API_KEY}
    voice_id: "1"  # See NijiVoice documentation for available voices
    speed: 1.0
```

**Features:**
- Word-level timestamp support for precise subtitle alignment
- High-quality Japanese voice synthesis
- Multiple voice actor options
- Speed and pitch control

### Future TTS Engines (v0.2.0+)

The architecture supports extensible TTS engine integration. Future versions will include:

<details>
<summary><strong>Google Cloud TTS</strong></summary>

1. Create a Google Cloud project
2. Enable the Text-to-Speech API
3. Create a service account and download JSON key
4. Set environment variable:

```bash
export GOOGLE_APPLICATION_CREDENTIALS="/path/to/service-account.json"
```
</details>

<details>
<summary><strong>Amazon Polly</strong></summary>

1. Create an AWS account
2. Configure AWS credentials:

```bash
aws configure
# Or set environment variables:
export AWS_ACCESS_KEY_ID="your-access-key"
export AWS_SECRET_ACCESS_KEY="your-secret-key"
export AWS_DEFAULT_REGION="us-east-1"
```
</details>

<details>
<summary><strong>VOICEVOX</strong></summary>

Run VOICEVOX Engine locally with Docker:

```bash
docker pull voicevox/voicevox_engine:cpu-ubuntu20.04-latest
docker run --rm -p 50021:50021 voicevox/voicevox_engine:cpu-ubuntu20.04-latest
```
</details>

## Development

### Install Development Dependencies

```bash
uv sync --all-extras
```

### Run Tests

```bash
# Run all tests
pytest

# Run with coverage
pytest --cov

# Run specific test file
pytest tests/unit/test_config.py

# Run with parallel execution
pytest -n 4
```

### Code Quality

```bash
# Format code with ruff (replaces black + isort)
ruff format src tests

# Lint code with ruff
ruff check src tests

# Fix auto-fixable issues
ruff check --fix src tests

# Type check with pyright (recommended)
pyright

# Type check with mypy (alternative)
mypy src

# Run all checks
ruff check src tests && ruff format --check src tests && pyright
```

### Project Structure

```
pptxflow/
├── .mise.toml              # mise configuration
├── pyproject.toml          # Project metadata and dependencies
├── uv.lock                 # Lock file (generated by uv)
├── README.md               # This file
├── config.yaml.example     # Example configuration
├── docs/                   # Documentation
├── src/                    # Source code
│   └── pptxflow/
│       ├── __init__.py
│       ├── __main__.py
│       ├── cli.py
│       ├── stages/         # Processing stages
│       ├── engines/        # TTS engines
│       └── utils/          # Utilities
└── tests/                  # Test code
    ├── unit/
    └── integration/
```

## Documentation

Detailed documentation is available in the `docs/` directory:

- [Requirements](docs/requirements.md) - Project requirements and scope
- [Architecture](docs/architecture.md) - System architecture and design
- [Technical Stack](docs/technical-stack.md) - Technologies and libraries
- [Stage Processing](docs/stage-processing.md) - Detailed stage specifications
- [Configuration](docs/config-spec.md) - Configuration reference
- [Deployment](docs/deployment.md) - Deployment guide

## License

MIT License - see LICENSE file for details

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## Authors

pptxflow contributors
