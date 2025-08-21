# AIRI Docker 部署指南

本文档介绍如何使用 Docker 构建和运行 AIRI 项目的不同版本。

## 前置要求

- Docker 20.10+
- Docker Compose 2.0+
- 至少 8GB 可用内存（用于构建过程）
- 至少 10GB 可用磁盘空间

## 快速开始

### 🚀 一键自动构建（推荐）

使用自动构建脚本，基于最新Git标签构建Docker镜像：

```bash
# 构建Web版本（默认）
./build-latest.sh

# 构建指定版本
./build-latest.sh web          # Web版本
./build-latest.sh tamagotchi   # 桌面版本
./build-latest.sh docs         # 文档站点
./build-latest.sh all          # 所有版本

# 高级选项
./build-latest.sh web --push --registry my-registry.com
./build-latest.sh all --clean --verbose
```

### 1. 构建 Web 版本

```bash
# 使用构建脚本
./scripts/docker-build.sh web

# 或者直接使用 Docker
docker build --target web -t airi-web .
```

### 2. 运行 Web 版本

```bash
# 使用运行脚本
./scripts/docker-run.sh web

# 或者直接使用 Docker
docker run -d -p 3000:80 --name airi-web airi-web
```

访问 http://localhost:3000 查看应用。

### 3. 使用 Docker Compose

```bash
# 启动生产环境
docker-compose up -d airi-web

# 启动开发环境
docker-compose up -d airi-dev

# 启动文档站点
docker-compose up -d airi-docs
```

## 可用的构建目标

### Web 版本 (默认)
- **目标**: `web`
- **基础镜像**: nginx:alpine
- **端口**: 80
- **用途**: 生产环境的 Web 应用

### Tamagotchi 桌面版本
- **目标**: `tamagotchi`
- **基础镜像**: ubuntu:22.04
- **用途**: 桌面应用程序
- **注意**: 需要 X11 转发才能显示 GUI

### 文档站点
- **Dockerfile**: `Dockerfile.docs`
- **基础镜像**: nginx:alpine
- **端口**: 80
- **用途**: 项目文档

## 构建脚本使用

### docker-build.sh

```bash
# 构建所有版本
./scripts/docker-build.sh all

# 构建特定版本
./scripts/docker-build.sh web
./scripts/docker-build.sh tamagotchi
./scripts/docker-build.sh docs

# 使用自定义标签
./scripts/docker-build.sh web --tag my-custom-tag

# 推送到注册表
./scripts/docker-build.sh web --push

# 清理构建缓存
./scripts/docker-build.sh web --clean
```

### docker-run.sh

```bash
# 运行 Web 版本
./scripts/docker-run.sh web

# 运行开发环境
./scripts/docker-run.sh dev

# 使用自定义端口
./scripts/docker-run.sh web --port 8080

# 后台运行
./scripts/docker-run.sh web --detach

# 停止容器
./scripts/docker-run.sh stop airi-web

# 查看日志
./scripts/docker-run.sh logs airi-web
```

## Docker Compose 服务

### airi-web
生产环境的 Web 应用
```bash
docker-compose up -d airi-web
```

### airi-dev
开发环境，包含热重载
```bash
docker-compose up -d airi-dev
```
访问:
- Web 应用: http://localhost:5173
- 文档: http://localhost:5174

### airi-tamagotchi
桌面应用程序（需要 X11 转发）
```bash
# 在 Linux 上
export DISPLAY=:0
xhost +local:docker
docker-compose up airi-tamagotchi
```

### airi-docs
文档站点
```bash
docker-compose up -d airi-docs
```
访问: http://localhost:4173

## 环境变量

### 构建时变量
- `NODE_OPTIONS`: Node.js 选项（默认: `--max-old-space-size=4096`）
- `RUST_LOG`: Rust 日志级别

### 运行时变量
- `PORT`: Web 服务端口（默认: 80）
- `DISPLAY`: X11 显示（仅 Tamagotchi 版本）

## 故障排除

### 构建失败

1. **内存不足错误**
   ```
   ERROR: failed to build: JavaScript heap out of memory
   ```
   解决方案：增加 Docker 内存限制或使用更大的机器。

2. **依赖安装失败**
   ```
   ERROR: failed to solve: process "/bin/sh -c pnpm install" did not complete successfully
   ```
   解决方案：检查网络连接，清理 Docker 缓存后重试。

3. **Rust 编译失败**
   确保系统有足够的内存和磁盘空间。

### 运行时问题

1. **端口冲突**
   ```
   Error: Port 3000 is already in use
   ```
   解决方案：使用不同的端口或停止占用端口的服务。

2. **Tamagotchi GUI 不显示**
   确保正确设置了 X11 转发：
   ```bash
   export DISPLAY=:0
   xhost +local:docker
   ```

### 清理

```bash
# 停止所有容器
docker-compose down

# 删除镜像
docker rmi airi-web airi-tamagotchi airi-docs

# 清理构建缓存
docker builder prune

# 清理所有未使用的资源
docker system prune -a
```

## 🤖 自动构建脚本

### 脚本说明

项目提供了两个自动构建脚本：

1. **`build-latest.sh`** - 快速构建脚本
2. **`scripts/docker-auto-build.sh`** - 完整功能脚本

### 功能特性

- ✅ 自动获取最新Git标签作为版本号
- ✅ 支持多种构建目标（web、tamagotchi、docs、all）
- ✅ 自动生成多个镜像标签（版本号、latest、时间戳）
- ✅ 支持推送到Docker仓库
- ✅ 构建缓存管理
- ✅ 详细的构建日志和错误处理
- ✅ Git状态检查和警告

### 使用示例

```bash
# 基本使用
./build-latest.sh                    # 构建web版本
./build-latest.sh tamagotchi         # 构建桌面版本
./build-latest.sh all                # 构建所有版本

# 推送到仓库
./build-latest.sh web --push --registry ghcr.io/username

# 清理缓存并详细输出
./build-latest.sh docs --clean --verbose

# 查看帮助
./build-latest.sh --help
```

### 镜像标签规则

自动构建会为每个镜像创建以下标签：

- `airi-{target}:{git-tag}` - 基于Git标签的版本
- `airi-{target}:latest` - 最新版本
- `airi-{target}:{git-tag}-{timestamp}` - 带时间戳的版本

例如：
```
airi-web:v1.0.0
airi-web:latest
airi-web:v1.0.0-20240115-143022
```

## 🔄 CI/CD 自动化

### GitHub Actions

项目包含GitHub Actions工作流（`.github/workflows/docker-build.yml`），支持：

- 📦 标签推送时自动构建
- 🚀 多平台构建（linux/amd64, linux/arm64）
- 📤 自动推送到GitHub Container Registry
- 🎯 手动触发构建
- 📊 构建状态和摘要报告

### 触发条件

1. **自动触发**：推送版本标签（如 `v1.0.0`）
2. **手动触发**：在GitHub Actions页面手动运行

### 使用GitHub Container Registry

```bash
# 拉取镜像
docker pull ghcr.io/username/airi/airi-web:latest

# 运行镜像
docker run -d -p 3000:80 ghcr.io/username/airi/airi-web:latest
```

## 性能优化

### 构建优化
- 使用 `.dockerignore` 减少构建上下文
- 利用多阶段构建减少最终镜像大小
- 使用 Docker 缓存加速重复构建

### 运行时优化
- 为生产环境使用 nginx 提供静态文件服务
- 配置适当的缓存头
- 使用健康检查确保服务可用性

## 生产部署建议

1. **使用具体的镜像标签**而不是 `latest`
2. **配置健康检查**
3. **设置资源限制**
4. **使用 secrets 管理敏感信息**
5. **配置日志收集**
6. **设置监控和告警**

## 支持

如果遇到问题，请：
1. 检查 Docker 和 Docker Compose 版本
2. 查看容器日志：`docker logs <container-name>`
3. 检查系统资源使用情况
4. 参考项目的 GitHub Issues

---

更多信息请参考项目的主要 README 文件和贡献指南。