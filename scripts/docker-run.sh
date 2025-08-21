#!/bin/bash

# AIRI Docker Run Script
# This script helps run different versions of AIRI using Docker

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to show usage
show_usage() {
    echo "Usage: $0 [OPTIONS] [COMMAND]"
    echo ""
    echo "Commands:"
    echo "  web         Run web version (default)"
    echo "  tamagotchi  Run desktop tamagotchi version"
    echo "  docs        Run documentation site"
    echo "  dev         Run development environment"
    echo "  stop        Stop all running containers"
    echo "  logs        Show logs from running containers"
    echo ""
    echo "Options:"
    echo "  -p, --port PORT  Set custom port (default: 3000 for web, 4173 for docs)"
    echo "  -d, --detach     Run in background"
    echo "  -h, --help       Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 web                    # Run web version on port 3000"
    echo "  $0 -p 8080 web           # Run web version on port 8080"
    echo "  $0 -d docs               # Run docs in background"
    echo "  $0 dev                   # Start development environment"
}

# Default values
COMMAND="web"
PORT=""
DETACH=false
REGISTRY="ghcr.io/moeru-ai"
TAG="latest"

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -p|--port)
            PORT="$2"
            shift 2
            ;;
        -d|--detach)
            DETACH=true
            shift
            ;;
        -h|--help)
            show_usage
            exit 0
            ;;
        web|tamagotchi|docs|dev|stop|logs)
            COMMAND="$1"
            shift
            ;;
        *)
            print_error "Unknown option: $1"
            show_usage
            exit 1
            ;;
    esac
done

# Function to check if Docker is running
check_docker() {
    if ! docker info >/dev/null 2>&1; then
        print_error "Docker is not running. Please start Docker and try again."
        exit 1
    fi
}

# Function to run web version
run_web() {
    local port=${PORT:-3000}
    local detach_flag=""
    
    if [ "$DETACH" = true ]; then
        detach_flag="-d"
    fi
    
    print_info "Starting AIRI web version on port ${port}..."
    docker run --rm ${detach_flag} -p "${port}:80" --name airi-web "${REGISTRY}/airi-web:${TAG}"
    
    if [ "$DETACH" = false ]; then
        print_success "AIRI web version is running at http://localhost:${port}"
    else
        print_success "AIRI web version started in background at http://localhost:${port}"
    fi
}

# Function to run tamagotchi version
run_tamagotchi() {
    print_info "Starting AIRI tamagotchi (desktop) version..."
    print_warning "Note: This requires X11 forwarding for GUI display"
    
    if [ -z "$DISPLAY" ]; then
        print_error "DISPLAY environment variable is not set"
        print_info "For X11 forwarding, try: export DISPLAY=:0"
        exit 1
    fi
    
    docker run --rm \
        -e DISPLAY="$DISPLAY" \
        -v /tmp/.X11-unix:/tmp/.X11-unix:rw \
        --name airi-tamagotchi \
        "${REGISTRY}/airi-tamagotchi:${TAG}"
}

# Function to run docs
run_docs() {
    local port=${PORT:-4173}
    local detach_flag=""
    
    if [ "$DETACH" = true ]; then
        detach_flag="-d"
    fi
    
    print_info "Starting AIRI documentation site on port ${port}..."
    docker run --rm ${detach_flag} -p "${port}:80" --name airi-docs "${REGISTRY}/airi-docs:${TAG}"
    
    if [ "$DETACH" = false ]; then
        print_success "AIRI documentation is running at http://localhost:${port}"
    else
        print_success "AIRI documentation started in background at http://localhost:${port}"
    fi
}

# Function to run development environment
run_dev() {
    print_info "Starting AIRI development environment..."
    docker-compose --profile dev up
}

# Function to stop all containers
stop_containers() {
    print_info "Stopping all AIRI containers..."
    docker stop airi-web airi-docs airi-tamagotchi 2>/dev/null || true
    docker-compose down
    print_success "All AIRI containers stopped"
}

# Function to show logs
show_logs() {
    print_info "Showing logs from AIRI containers..."
    echo ""
    echo "=== Web Container Logs ==="
    docker logs airi-web 2>/dev/null || echo "Web container not running"
    echo ""
    echo "=== Docs Container Logs ==="
    docker logs airi-docs 2>/dev/null || echo "Docs container not running"
    echo ""
    echo "=== Tamagotchi Container Logs ==="
    docker logs airi-tamagotchi 2>/dev/null || echo "Tamagotchi container not running"
}

# Main execution
check_docker

print_info "AIRI Docker Runner"
print_info "Command: ${COMMAND}"

case $COMMAND in
    web)
        run_web
        ;;
    tamagotchi)
        run_tamagotchi
        ;;
    docs)
        run_docs
        ;;
    dev)
        run_dev
        ;;
    stop)
        stop_containers
        ;;
    logs)
        show_logs
        ;;
    *)
        print_error "Invalid command: ${COMMAND}"
        show_usage
        exit 1
        ;;
esac