#!/bin/bash

# AIRI 快速构建脚本 - 一键构建最新标签的Docker镜像
# 使用方法: ./build-latest.sh [web|tamagotchi|docs|all]

set -e

# 颜色定义
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

# 默认目标
TARGET=${1:-web}

echo -e "${BLUE}🚀 AIRI 自动构建工具${NC}"
echo "目标: $TARGET"
echo ""

# 获取最新Git标签
LATEST_TAG=$(git describe --tags --abbrev=0 2>/dev/null || git rev-parse --short HEAD)
echo -e "${GREEN}📦 构建版本: $LATEST_TAG${NC}"
echo ""

# 调用详细构建脚本
exec ./scripts/docker-auto-build.sh "$TARGET" "$@"