# AIRI Docker 构建 Makefile
# 提供便捷的Docker构建和管理命令

.PHONY: help build build-web build-tamagotchi build-docs build-all clean push test run stop

# 默认目标
.DEFAULT_GOAL := help

# 变量定义
LATEST_TAG := $(shell git describe --tags --abbrev=0 2>/dev/null || git rev-parse --short HEAD)
REGISTRY ?= 
PUSH ?= false
VERBOSE ?= false

# 颜色定义
GREEN := \033[0;32m
BLUE := \033[0;34m
YELLOW := \033[1;33m
NC := \033[0m

help: ## 显示帮助信息
	@echo "$(BLUE)AIRI Docker 构建工具$(NC)"
	@echo ""
	@echo "$(GREEN)可用命令:$(NC)"
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "  $(YELLOW)%-15s$(NC) %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@echo ""
	@echo "$(GREEN)变量:$(NC)"
	@echo "  $(YELLOW)REGISTRY$(NC)    Docker镜像仓库地址"
	@echo "  $(YELLOW)PUSH$(NC)        是否推送镜像 (true/false)"
	@echo "  $(YELLOW)VERBOSE$(NC)     详细输出 (true/false)"
	@echo ""
	@echo "$(GREEN)示例:$(NC)"
	@echo "  make build-web"
	@echo "  make build-all PUSH=true REGISTRY=ghcr.io/username"
	@echo "  make clean"

info: ## 显示构建信息
	@echo "$(BLUE)构建信息:$(NC)"
	@echo "  版本标签: $(LATEST_TAG)"
	@echo "  Git提交: $$(git rev-parse HEAD)"
	@echo "  仓库地址: $(REGISTRY)"
	@echo "  推送镜像: $(PUSH)"
	@echo "  详细输出: $(VERBOSE)"

build: build-web ## 构建默认目标（Web版本）

build-web: ## 构建Web版本
	@echo "$(GREEN)🚀 构建Web版本...$(NC)"
	@./scripts/docker-auto-build.sh web $(if $(filter true,$(PUSH)),--push) $(if $(REGISTRY),--registry $(REGISTRY)) $(if $(filter true,$(VERBOSE)),--verbose)

build-tamagotchi: ## 构建Tamagotchi桌面版本
	@echo "$(GREEN)🚀 构建Tamagotchi版本...$(NC)"
	@./scripts/docker-auto-build.sh tamagotchi $(if $(filter true,$(PUSH)),--push) $(if $(REGISTRY),--registry $(REGISTRY)) $(if $(filter true,$(VERBOSE)),--verbose)

build-docs: ## 构建文档站点
	@echo "$(GREEN)🚀 构建文档站点...$(NC)"
	@./scripts/docker-auto-build.sh docs $(if $(filter true,$(PUSH)),--push) $(if $(REGISTRY),--registry $(REGISTRY)) $(if $(filter true,$(VERBOSE)),--verbose)

build-all: ## 构建所有版本
	@echo "$(GREEN)🚀 构建所有版本...$(NC)"
	@./scripts/docker-auto-build.sh all $(if $(filter true,$(PUSH)),--push) $(if $(REGISTRY),--registry $(REGISTRY)) $(if $(filter true,$(VERBOSE)),--verbose)

clean: ## 清理Docker缓存和未使用的镜像
	@echo "$(YELLOW)🧹 清理Docker缓存...$(NC)"
	@docker builder prune -f
	@docker image prune -f
	@echo "$(GREEN)✅ 清理完成$(NC)"

clean-all: ## 清理所有Docker资源（危险操作）
	@echo "$(YELLOW)⚠️  警告: 这将删除所有未使用的Docker资源$(NC)"
	@read -p "确认继续? (y/N): " confirm && [ "$$confirm" = "y" ] || exit 1
	@docker system prune -af --volumes
	@echo "$(GREEN)✅ 深度清理完成$(NC)"

push: ## 推送已构建的镜像到仓库
	@if [ -z "$(REGISTRY)" ]; then \
		echo "$(YELLOW)⚠️  请设置REGISTRY变量$(NC)"; \
		echo "示例: make push REGISTRY=ghcr.io/username"; \
		exit 1; \
	fi
	@echo "$(GREEN)📤 推送镜像到 $(REGISTRY)...$(NC)"
	@for target in web tamagotchi docs; do \
		if docker images | grep -q "airi-$$target"; then \
			echo "推送 airi-$$target..."; \
			docker tag "airi-$$target:$(LATEST_TAG)" "$(REGISTRY)/airi-$$target:$(LATEST_TAG)"; \
			docker tag "airi-$$target:latest" "$(REGISTRY)/airi-$$target:latest"; \
			docker push "$(REGISTRY)/airi-$$target:$(LATEST_TAG)"; \
			docker push "$(REGISTRY)/airi-$$target:latest"; \
		fi; \
	done
	@echo "$(GREEN)✅ 推送完成$(NC)"

test: ## 测试构建的镜像
	@echo "$(GREEN)🧪 测试Docker镜像...$(NC)"
	@if docker images | grep -q "airi-web"; then \
		echo "测试Web版本..."; \
		docker run --rm -d -p 3001:80 --name airi-web-test airi-web:$(LATEST_TAG); \
		sleep 5; \
		if curl -f http://localhost:3001 > /dev/null 2>&1; then \
			echo "$(GREEN)✅ Web版本测试通过$(NC)"; \
		else \
			echo "$(YELLOW)❌ Web版本测试失败$(NC)"; \
		fi; \
		docker stop airi-web-test; \
	else \
		echo "$(YELLOW)⚠️  未找到airi-web镜像，请先构建$(NC)"; \
	fi

run: ## 运行Web版本（开发模式）
	@echo "$(GREEN)🚀 启动Web版本...$(NC)"
	@docker run -d -p 3000:80 --name airi-web-dev airi-web:$(LATEST_TAG)
	@echo "$(GREEN)✅ Web版本已启动: http://localhost:3000$(NC)"

stop: ## 停止运行的容器
	@echo "$(YELLOW)🛑 停止容器...$(NC)"
	@docker ps -q --filter "name=airi-" | xargs -r docker stop
	@docker ps -aq --filter "name=airi-" | xargs -r docker rm
	@echo "$(GREEN)✅ 容器已停止$(NC)"

logs: ## 查看容器日志
	@echo "$(BLUE)📋 容器日志:$(NC)"
	@docker ps --filter "name=airi-" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
	@echo ""
	@for container in $$(docker ps -q --filter "name=airi-"); do \
		name=$$(docker inspect --format='{{.Name}}' $$container | sed 's/^\///'); \
		echo "$(YELLOW)=== $$name 日志 ===$(NC)"; \
		docker logs --tail 20 $$container; \
		echo ""; \
	done

status: ## 查看Docker状态
	@echo "$(BLUE)📊 Docker状态:$(NC)"
	@echo ""
	@echo "$(GREEN)运行中的容器:$(NC)"
	@docker ps --filter "name=airi-" --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}" || echo "无运行中的AIRI容器"
	@echo ""
	@echo "$(GREEN)可用的镜像:$(NC)"
	@docker images | grep airi- || echo "无AIRI镜像"
	@echo ""
	@echo "$(GREEN)磁盘使用:$(NC)"
	@docker system df

# 开发相关命令
dev-setup: ## 设置开发环境
	@echo "$(GREEN)🔧 设置开发环境...$(NC)"
	@chmod +x build-latest.sh scripts/docker-auto-build.sh
	@echo "$(GREEN)✅ 开发环境设置完成$(NC)"

dev-build: ## 快速开发构建（仅Web版本）
	@echo "$(GREEN)⚡ 快速构建Web版本...$(NC)"
	@./build-latest.sh web

dev-run: dev-build ## 构建并运行开发版本
	@$(MAKE) stop
	@$(MAKE) run

# 生产相关命令
prod-build: ## 生产环境构建（所有版本）
	@$(MAKE) build-all PUSH=true REGISTRY=$(REGISTRY)

prod-deploy: ## 生产环境部署
	@echo "$(GREEN)🚀 生产环境部署...$(NC)"
	@docker-compose -f docker-compose.yml -f docker-compose.prod.yml up -d
	@echo "$(GREEN)✅ 生产环境部署完成$(NC)"