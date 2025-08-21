#!/bin/bash

# AIRI Docker Build Script
# This script helps build different versions of AIRI using Docker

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
    echo "Usage: $0 [OPTIONS] [TARGET]"
    echo ""
    echo "Targets:"
    echo "  web         Build web version (default)"
    echo "  tamagotchi  Build desktop tamagotchi version"
    echo "  docs        Build documentation site"
    echo "  all         Build all versions"
    echo ""
    echo "Options:"
    echo "  -t, --tag TAG    Set custom tag for the image"
    echo "  -p, --push       Push image to registry after build"
    echo "  -c, --clean      Clean build cache before building"
    echo "  -h, --help       Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 web                    # Build web version"
    echo "  $0 -t v1.0.0 web         # Build web version with custom tag"
    echo "  $0 -c all                # Clean build and build all versions"
}

# Default values
TARGET="web"
TAG="latest"
PUSH=false
CLEAN=false
REGISTRY="ghcr.io/moeru-ai"

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -t|--tag)
            TAG="$2"
            shift 2
            ;;
        -p|--push)
            PUSH=true
            shift
            ;;
        -c|--clean)
            CLEAN=true
            shift
            ;;
        -h|--help)
            show_usage
            exit 0
            ;;
        web|tamagotchi|docs|all)
            TARGET="$1"
            shift
            ;;
        *)
            print_error "Unknown option: $1"
            show_usage
            exit 1
            ;;
    esac
done

# Function to clean build cache
clean_cache() {
    print_info "Cleaning Docker build cache..."
    docker builder prune -f
    docker system prune -f
    print_success "Build cache cleaned"
}

# Function to build image
build_image() {
    local target=$1
    local dockerfile=$2
    local image_name="${REGISTRY}/airi-${target}:${TAG}"
    
    print_info "Building ${target} version..."
    print_info "Image: ${image_name}"
    
    if [ "$target" = "tamagotchi" ]; then
        docker build --target tamagotchi -t "${image_name}" -f "${dockerfile}" .
    elif [ "$target" = "docs" ]; then
        docker build -t "${image_name}" -f "${dockerfile}" .
    else
        docker build --target web -t "${image_name}" -f "${dockerfile}" .
    fi
    
    print_success "${target} version built successfully"
    
    if [ "$PUSH" = true ]; then
        print_info "Pushing ${image_name}..."
        docker push "${image_name}"
        print_success "${image_name} pushed successfully"
    fi
}

# Main execution
print_info "Starting AIRI Docker build process..."
print_info "Target: ${TARGET}"
print_info "Tag: ${TAG}"

# Clean cache if requested
if [ "$CLEAN" = true ]; then
    clean_cache
fi

# Build based on target
case $TARGET in
    web)
        build_image "web" "Dockerfile"
        ;;
    tamagotchi)
        build_image "tamagotchi" "Dockerfile"
        ;;
    docs)
        build_image "docs" "Dockerfile.docs"
        ;;
    all)
        build_image "web" "Dockerfile"
        build_image "tamagotchi" "Dockerfile"
        build_image "docs" "Dockerfile.docs"
        ;;
    *)
        print_error "Invalid target: ${TARGET}"
        show_usage
        exit 1
        ;;
esac

print_success "Build process completed!"

# Show next steps
echo ""
print_info "Next steps:"
case $TARGET in
    web)
        echo "  Run: docker run -p 3000:80 ${REGISTRY}/airi-web:${TAG}"
        echo "  Or:  docker-compose up airi-web"
        ;;
    tamagotchi)
        echo "  Run: docker run --rm -e DISPLAY=\$DISPLAY -v /tmp/.X11-unix:/tmp/.X11-unix ${REGISTRY}/airi-tamagotchi:${TAG}"
        echo "  Or:  docker-compose --profile desktop up airi-tamagotchi"
        ;;
    docs)
        echo "  Run: docker run -p 4173:80 ${REGISTRY}/airi-docs:${TAG}"
        echo "  Or:  docker-compose --profile docs up airi-docs"
        ;;
    all)
        echo "  Web:        docker-compose up airi-web"
        echo "  Desktop:    docker-compose --profile desktop up airi-tamagotchi"
        echo "  Docs:       docker-compose --profile docs up airi-docs"
        ;;
esac