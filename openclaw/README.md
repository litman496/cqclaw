# OpenClaw Docker 配置目录

此目录包含 OpenClaw Gateway 的所有配置和数据。

## 目录结构

```
openclaw-data/
├── docker-compose.yml    # Docker Compose 配置
├── .env                  # Docker Compose 环境变量（不包含敏感信息）
├── config/
│   ├── openclaw.json     # 主配置文件
│   ├── .env              # API 密钥（敏感！权限 600）
│   └── canvas/           # Canvas 数据
└── workspace/            # Agent 工作区
```

## 快速开始

### 启动服务
```bash
cd ~/openclaw-data
docker compose up -d
```

### 停止服务
```bash
docker compose down
```

### 查看日志
```bash
docker compose logs -f
```

### 重启服务
```bash
docker compose restart
```

### 查看状态
```bash
docker compose ps
```

## 配置 API 密钥

编辑 `config/.env` 文件，添加你的 API 密钥：

```bash
nano config/.env
```

示例（阿里云百炼 DashScope）：
```
DASHSCOPE_API_KEY=sk-your-api-key-here
```

然后重启：
```bash
docker compose restart
```

## 访问 Control UI

打开浏览器访问：http://127.0.0.1:18789/

Token 在 `config/openclaw.json` 中的 `gateway.auth.token` 字段。

## 健康检查

```bash
# 简单检查
curl http://127.0.0.1:18789/healthz

# 详细检查
docker compose exec openclaw-gateway node openclaw.mjs health
```
