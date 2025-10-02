FROM debian:trixie

# Install basic build tools and packaging tools
RUN apt-get update && apt-get install -y \
    build-essential \
    devscripts \
    debhelper \
    wget \
    curl \
    git \
    ca-certificates \
    fakeroot \
    dh-make \
    lintian \
    python3 \
    python3-venv \
    python3-pip \
    cmake \
    libgmp-dev \
    libmpfr-dev \
    libmpc-dev \
    && rm -rf /var/lib/apt/lists/*

# Install rust
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
RUN . /root/.cargo/env
RUN export PATH="/root/.cargo/bin:$PATH"

# Install meson and ninja
RUN python3 -m venv venv
RUN . venv/bin/activate && pip3 install meson ninja
# RUN pip3 install meson ninja

# Create folders for source and build
RUN mkdir -p /src /build

WORKDIR /src
