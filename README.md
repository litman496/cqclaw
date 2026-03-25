# OpenClaw + One API 部署配置

## 目录结构

```
openclaw/          ← GitHub 仓库
├── openclaw/      ← OpenClaw 配置
│   ├── docker-compose.yml
│   ├── model-monitor.sh
│   ├── keep-alive.sh
│   └── ...
├── oneapi/        ← One API 配置
│   ├── docker-compose.yml
│   └── README.md
└── README.md      ← 本文件
```

## 快速部署

### 1. 部署 One API

```bash
cd oneapi
docker compose up -d
```

### 2. 部署 OpenClaw

```bash
cd openclaw
docker compose up -d
```

## 文档

- `openclaw/DEPLOYMENT.md` - OpenClaw 详细部署说明
- `openclaw/MODEL-MONITOR.md` - 模型监控脚本说明
- `oneapi/README.md` - One API 使用说明

---

**部署时间**: 2026-03-26
