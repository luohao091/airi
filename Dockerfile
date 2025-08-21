# Multi-stage Dockerfile for AIRI project
# Stage 1: Build environment with Rust and Node.js
FROM ubuntu:22.04 as builder

# Set environment variables
ENV DEBIAN_FRONTEND=noninteractive
ENV RUSTUP_HOME=/usr/local/rustup
ENV CARGO_HOME=/usr/local/cargo
ENV PATH=/usr/local/cargo/bin:$PATH
ENV NODE_VERSION=24.1.0
ENV PNPM_VERSION=10.14.0

# Install system dependencies
RUN apt-get update && apt-get install -y \
    curl \
    wget \
    build-essential \
    pkg-config \
    libssl-dev \
    libglib2.0-dev \
    libgtk-3-dev \
    libjavascriptcoregtk-4.1-dev \
    libwebkit2gtk-4.1-dev \
    libayatana-appindicator3-dev \
    librsvg2-dev \
    libsoup2.4-dev \
    ca-certificates \
    git \
    && rm -rf /var/lib/apt/lists/*

# Install Node.js
RUN curl -fsSL https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-x64.tar.xz | tar -xJ -C /usr/local --strip-components=1

# Enable corepack and install pnpm
RUN corepack enable && corepack prepare pnpm@${PNPM_VERSION} --activate

# Install Rust with specific nightly version
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain nightly-2025-05-25
RUN rustup component add rustfmt clippy rust-analyzer
RUN rustup target add x86_64-unknown-linux-gnu

# Set working directory
WORKDIR /app

# Copy all source code
COPY . .

# Install dependencies
RUN pnpm install --frozen-lockfile
RUN cargo fetch

# Build the project
RUN pnpm run build:packages
RUN NODE_OPTIONS="--max-old-space-size=4096" pnpm run build:web

# Stage 2: Runtime environment for web version
FROM nginx:alpine as web

# Copy built web assets
COPY --from=builder /app/apps/stage-web/dist /usr/share/nginx/html

# Copy nginx configuration
COPY <<EOF /etc/nginx/conf.d/default.conf
server {
    listen 80;
    server_name localhost;
    root /usr/share/nginx/html;
    index index.html;
    
    # Handle client-side routing
    location / {
        try_files \$uri \$uri/ /index.html;
    }
    
    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header Referrer-Policy "no-referrer-when-downgrade" always;
    add_header Content-Security-Policy "default-src 'self' http: https: data: blob: 'unsafe-inline'" always;
}
EOF

EXPOSE 80

# Stage 3: Build Tamagotchi desktop app (for development/testing)
FROM builder as tamagotchi-builder

WORKDIR /app

# Build the tamagotchi app
RUN cd apps/stage-tamagotchi && pnpm run build

# Create a minimal runtime image for the built binary
FROM ubuntu:22.04 as tamagotchi

# Install runtime dependencies
RUN apt-get update && apt-get install -y \
    libgtk-3-0 \
    libwebkit2gtk-4.1-0 \
    libayatana-appindicator3-1 \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Copy the built application
COPY --from=tamagotchi-builder /app/apps/stage-tamagotchi/src-tauri/target/release/app /usr/local/bin/airi

# Create a non-root user
RUN useradd -m -s /bin/bash airi
USER airi

CMD ["/usr/local/bin/airi"]

# Default stage is web
FROM web as default