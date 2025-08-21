#!/bin/bash

# AIRI 快速构建脚本 - 一键构建最新标签的Docker镜像
# 使用方法: ./build-latest.sh [web|tamagotchi|docs|all]

set -e

# 颜色定义
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

# 默认目标
TARGET=${1:-web}

echo -e "${BLUE}🚀 AIRI 自动构建工具${NC}"
echo "目标: $TARGET"
echo ""

# 检查是否在Git仓库中
if ! git rev-parse --git-dir > /dev/null 2>&1; then
    echo -e "${RED}❌ 错误: 当前目录不是Git仓库${NC}"
    exit 1
fi

# 获取当前本地最新标签
LOCAL_TAG=$(git describe --tags --abbrev=0 2>/dev/null || echo "")
echo -e "${BLUE}📍 本地最新标签: ${LOCAL_TAG:-'无标签'}${NC}"

# 拉取远程更新
echo -e "${YELLOW}🔄 正在拉取远程更新...${NC}"
git fetch --tags origin > /dev/null 2>&1 || {
    echo -e "${RED}❌ 拉取远程更新失败${NC}"
    exit 1
}

# 获取远程最新标签
REMOTE_TAG=$(git describe --tags --abbrev=0 origin/$(git rev-parse --abbrev-ref HEAD) 2>/dev/null || git describe --tags --abbrev=0 2>/dev/null || echo "")
echo -e "${BLUE}☁️  远程最新标签: ${REMOTE_TAG:-'无标签'}${NC}"

# 检查Docker镜像是否已存在的函数
check_image_exists() {
    local tag="$1"
    local target="$2"
    local image_name="airi-${target}:${tag}"
    
    if docker images --format "table {{.Repository}}:{{.Tag}}" | grep -q "^${image_name}$"; then
        return 0  # 镜像存在
    else
        return 1  # 镜像不存在
    fi
}

# 比较版本和决定构建策略
SHOULD_BUILD=false
SHOULD_UPDATE=false

if [ "$LOCAL_TAG" = "$REMOTE_TAG" ] && [ -n "$LOCAL_TAG" ]; then
    echo -e "${GREEN}✅ 本地版本已是最新 ($LOCAL_TAG)${NC}"
    LATEST_TAG="$LOCAL_TAG"
    
    # 检查是否已构建过此版本的镜像
    if check_image_exists "$LATEST_TAG" "$TARGET"; then
        echo -e "${GREEN}🐳 Docker镜像已存在: airi-${TARGET}:${LATEST_TAG}${NC}"
        echo -e "${BLUE}ℹ️  跳过构建，使用现有镜像${NC}"
        SHOULD_BUILD=false
    else
        echo -e "${YELLOW}🔨 镜像不存在，需要构建${NC}"
        SHOULD_BUILD=true
    fi
elif [ -n "$REMOTE_TAG" ] && [ "$LOCAL_TAG" != "$REMOTE_TAG" ]; then
    echo -e "${YELLOW}🆕 发现新标签版本: $REMOTE_TAG${NC}"
    echo -e "${YELLOW}🔄 正在更新到最新版本...${NC}"
    
    # 拉取最新代码
    git pull origin $(git rev-parse --abbrev-ref HEAD) > /dev/null 2>&1 || {
        echo -e "${RED}❌ 拉取最新代码失败${NC}"
        exit 1
    }
    
    LATEST_TAG="$REMOTE_TAG"
    SHOULD_BUILD=true
    SHOULD_UPDATE=true
    echo -e "${GREEN}✅ 已更新到最新标签版本: $LATEST_TAG${NC}"
elif [ -n "$REMOTE_TAG" ]; then
    echo -e "${BLUE}🔄 更新代码但无新标签${NC}"
    
    # 仅拉取代码更新，不触发构建
    git pull origin $(git rev-parse --abbrev-ref HEAD) > /dev/null 2>&1 || {
        echo -e "${RED}❌ 拉取最新代码失败${NC}"
        exit 1
    }
    
    LATEST_TAG="$REMOTE_TAG"
    SHOULD_BUILD=false
    echo -e "${GREEN}✅ 代码已更新，但无新标签，跳过构建${NC}"
else
    echo -e "${YELLOW}⚠️  未找到标签，使用当前提交构建${NC}"
    LATEST_TAG=$(git rev-parse --short HEAD)
    SHOULD_BUILD=true
fi

echo -e "${GREEN}📦 目标版本: $LATEST_TAG${NC}"
echo ""

# 根据策略决定是否构建
if [ "$SHOULD_BUILD" = true ]; then
    echo -e "${GREEN}🚀 开始构建 Docker 镜像...${NC}"
    echo ""
    # 调用详细构建脚本
    exec ./scripts/docker-auto-build.sh "$TARGET" "$@"
else
    echo -e "${BLUE}✨ 无需构建，操作完成${NC}"
    
    # 显示现有镜像信息
    if check_image_exists "$LATEST_TAG" "$TARGET"; then
        echo -e "${GREEN}📋 现有镜像信息:${NC}"
        docker images --format "table {{.Repository}}\t{{.Tag}}\t{{.Size}}\t{{.CreatedAt}}" | grep "airi-${TARGET}" | head -1
    fi
    
    echo ""
    echo -e "${BLUE}💡 提示: 如需强制重新构建，请删除现有镜像后重试${NC}"
    echo -e "${BLUE}   命令: docker rmi airi-${TARGET}:${LATEST_TAG}${NC}"
fi