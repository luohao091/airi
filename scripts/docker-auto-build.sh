#!/bin/bash

# AIRI 自动构建脚本 - 基于最新Git标签构建Docker镜像
# 使用方法: ./scripts/docker-auto-build.sh [target] [options]

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 默认配置
DEFAULT_TARGET="web"
DEFAULT_REGISTRY=""
PUSH_TO_REGISTRY=false
CLEAN_CACHE=false
VERBOSE=false

# 函数：显示帮助信息
show_help() {
    echo "AIRI 自动构建脚本 - 基于最新Git标签构建Docker镜像"
    echo ""
    echo "使用方法:"
    echo "  $0 [target] [options]"
    echo ""
    echo "目标 (target):"
    echo "  web         构建Web版本 (默认)"
    echo "  tamagotchi  构建Tamagotchi桌面版本"
    echo "  docs        构建文档站点"
    echo "  all         构建所有版本"
    echo ""
    echo "选项:"
    echo "  --registry REGISTRY   Docker镜像仓库地址"
    echo "  --push                推送镜像到仓库"
    echo "  --clean               构建前清理缓存"
    echo "  --verbose             显示详细输出"
    echo "  --help                显示此帮助信息"
    echo ""
    echo "示例:"
    echo "  $0 web --push                    # 构建web版本并推送"
    echo "  $0 all --registry my-registry    # 构建所有版本到指定仓库"
    echo "  $0 tamagotchi --clean --verbose  # 清理缓存并详细构建桌面版本"
}

# 函数：日志输出
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 函数：获取最新Git标签
get_latest_tag() {
    local latest_tag
    
    # 获取最新的标签
    latest_tag=$(git describe --tags --abbrev=0 2>/dev/null || echo "")
    
    if [ -z "$latest_tag" ]; then
        log_warning "未找到Git标签，使用commit hash作为版本"
        latest_tag=$(git rev-parse --short HEAD)
    fi
    
    echo "$latest_tag"
}

# 函数：检查Git仓库状态
check_git_status() {
    if ! git rev-parse --git-dir > /dev/null 2>&1; then
        log_error "当前目录不是Git仓库"
        exit 1
    fi
    
    # 检查是否有未提交的更改
    if ! git diff-index --quiet HEAD --; then
        log_warning "检测到未提交的更改，建议先提交代码"
        read -p "是否继续构建? (y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            log_info "构建已取消"
            exit 0
        fi
    fi
}

# 函数：构建Docker镜像
build_docker_image() {
    local target=$1
    local tag=$2
    local image_name="airi-${target}"
    local full_tag="${image_name}:${tag}"
    
    if [ -n "$DEFAULT_REGISTRY" ]; then
        full_tag="${DEFAULT_REGISTRY}/${full_tag}"
    fi
    
    log_info "开始构建 ${target} 版本..."
    log_info "镜像标签: ${full_tag}"
    
    # 构建参数
    local build_args=()
    build_args+=("--target" "$target")
    build_args+=("--tag" "$full_tag")
    
    # 添加latest标签
    local latest_tag="${image_name}:latest"
    if [ -n "$DEFAULT_REGISTRY" ]; then
        latest_tag="${DEFAULT_REGISTRY}/${latest_tag}"
    fi
    build_args+=("--tag" "$latest_tag")
    
    # 添加构建时间标签
    local build_time=$(date +"%Y%m%d-%H%M%S")
    local time_tag="${image_name}:${tag}-${build_time}"
    if [ -n "$DEFAULT_REGISTRY" ]; then
        time_tag="${DEFAULT_REGISTRY}/${time_tag}"
    fi
    build_args+=("--tag" "$time_tag")
    
    # 添加构建参数
    build_args+=("--build-arg" "BUILD_VERSION=${tag}")
    build_args+=("--build-arg" "BUILD_TIME=${build_time}")
    build_args+=("--build-arg" "GIT_COMMIT=$(git rev-parse HEAD)")
    
    if [ "$VERBOSE" = true ]; then
        build_args+=("--progress=plain")
    fi
    
    # 选择Dockerfile
    local dockerfile="Dockerfile"
    if [ "$target" = "docs" ]; then
        dockerfile="Dockerfile.docs"
    fi
    build_args+=("--file" "$dockerfile")
    
    # 执行构建
    if [ "$VERBOSE" = true ]; then
        log_info "执行命令: docker build ${build_args[*]} ."
    fi
    
    if docker build "${build_args[@]}" .; then
        log_success "${target} 版本构建成功"
        log_info "创建的镜像标签:"
        echo "  - $full_tag"
        echo "  - $latest_tag"
        echo "  - $time_tag"
        
        # 推送镜像
        if [ "$PUSH_TO_REGISTRY" = true ] && [ -n "$DEFAULT_REGISTRY" ]; then
            log_info "推送镜像到仓库..."
            docker push "$full_tag"
            docker push "$latest_tag"
            docker push "$time_tag"
            log_success "镜像推送完成"
        fi
        
        return 0
    else
        log_error "${target} 版本构建失败"
        return 1
    fi
}

# 函数：清理Docker缓存
clean_docker_cache() {
    log_info "清理Docker构建缓存..."
    docker builder prune -f
    log_success "缓存清理完成"
}

# 函数：显示构建信息
show_build_info() {
    local tag=$1
    
    echo ""
    log_info "=== 构建信息 ==="
    echo "Git标签/版本: $tag"
    echo "Git提交: $(git rev-parse HEAD)"
    echo "构建时间: $(date)"
    echo "Docker版本: $(docker --version)"
    if [ -n "$DEFAULT_REGISTRY" ]; then
        echo "镜像仓库: $DEFAULT_REGISTRY"
    fi
    echo "推送到仓库: $PUSH_TO_REGISTRY"
    echo ""
}

# 主函数
main() {
    local target="$DEFAULT_TARGET"
    
    # 解析命令行参数
    while [[ $# -gt 0 ]]; do
        case $1 in
            web|tamagotchi|docs|all)
                target="$1"
                shift
                ;;
            --registry)
                DEFAULT_REGISTRY="$2"
                shift 2
                ;;
            --push)
                PUSH_TO_REGISTRY=true
                shift
                ;;
            --clean)
                CLEAN_CACHE=true
                shift
                ;;
            --verbose)
                VERBOSE=true
                shift
                ;;
            --help)
                show_help
                exit 0
                ;;
            *)
                log_error "未知参数: $1"
                show_help
                exit 1
                ;;
        esac
    done
    
    # 检查Docker是否可用
    if ! command -v docker &> /dev/null; then
        log_error "Docker未安装或不可用"
        exit 1
    fi
    
    # 检查Git状态
    check_git_status
    
    # 获取最新标签
    local latest_tag
    latest_tag=$(get_latest_tag)
    
    # 显示构建信息
    show_build_info "$latest_tag"
    
    # 清理缓存
    if [ "$CLEAN_CACHE" = true ]; then
        clean_docker_cache
    fi
    
    # 构建镜像
    local build_success=true
    
    if [ "$target" = "all" ]; then
        log_info "构建所有版本..."
        
        for build_target in web tamagotchi docs; do
            if ! build_docker_image "$build_target" "$latest_tag"; then
                build_success=false
            fi
            echo ""
        done
    else
        if ! build_docker_image "$target" "$latest_tag"; then
            build_success=false
        fi
    fi
    
    # 显示最终结果
    echo ""
    if [ "$build_success" = true ]; then
        log_success "所有构建任务完成！"
        
        echo ""
        log_info "=== 下一步操作 ==="
        echo "查看构建的镜像:"
        echo "  docker images | grep airi"
        echo ""
        echo "运行镜像:"
        if [ "$target" = "web" ] || [ "$target" = "all" ]; then
            echo "  docker run -d -p 3000:80 --name airi-web airi-web:$latest_tag"
        fi
        if [ "$target" = "docs" ] || [ "$target" = "all" ]; then
            echo "  docker run -d -p 4173:80 --name airi-docs airi-docs:$latest_tag"
        fi
        echo ""
        echo "使用docker-compose:"
        echo "  docker-compose up -d"
        
        exit 0
    else
        log_error "部分构建任务失败，请检查错误信息"
        exit 1
    fi
}

# 执行主函数
main "$@"