# syntax=docker/dockerfile:1
FROM ubuntu:24.04

# Avoid interactive prompts during build
ENV DEBIAN_FRONTEND=noninteractive

# Set locale
ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

# Install system dependencies
RUN apt-get update && apt-get install -y \
    # Basic tools
    curl \
    wget \
    git \
    ca-certificates \
    gnupg \
    lsb-release \
    build-essential \
    # LibreOffice for PPTX to PNG conversion
    libreoffice \
    libreoffice-calc \
    libreoffice-impress \
    libreoffice-draw \
    # FFmpeg for video/audio processing
    ffmpeg \
    # Python build dependencies
    libssl-dev \
    zlib1g-dev \
    libbz2-dev \
    libreadline-dev \
    libsqlite3-dev \
    llvm \
    libncurses5-dev \
    libncursesw5-dev \
    xz-utils \
    tk-dev \
    libffi-dev \
    liblzma-dev \
    python3-openssl \
    # Additional utilities
    sudo \
    vim \
    less \
    && rm -rf /var/lib/apt/lists/*

# Create a non-root user
ARG USERNAME=vscode
ARG USER_UID=1000
ARG USER_GID=$USER_UID

RUN groupadd --gid $USER_GID $USERNAME \
    && useradd --uid $USER_UID --gid $USER_GID -m $USERNAME \
    && echo $USERNAME ALL=\(root\) NOPASSWD:ALL > /etc/sudoers.d/$USERNAME \
    && chmod 0440 /etc/sudoers.d/$USERNAME

# Switch to non-root user
USER $USERNAME
WORKDIR /home/$USERNAME

# Install mise (multi-language version manager)
RUN curl https://mise.run | sh

# Add mise to PATH
ENV PATH="/home/${USERNAME}/.local/bin:/home/${USERNAME}/.local/share/mise/shims:${PATH}"

# Configure mise
RUN echo 'eval "$(mise activate bash)"' >> /home/${USERNAME}/.bashrc

# Install uv (fast Python package installer)
RUN curl -LsSf https://astral.sh/uv/install.sh | sh

# Add uv to PATH
ENV PATH="/home/${USERNAME}/.cargo/bin:${PATH}"

# Set working directory for the project
WORKDIR /workspaces/pptxflow

# Verify installations
RUN mise --version && uv --version && ffmpeg -version && soffice --version

# Default command
CMD ["/bin/bash"]
