# OpenClaw + One API 部署说明

## 目录结构

```
/workspaces/
├── oneapi/             # One API 配置和数据
│   ├── docker-compose.yml
│   ├── .env
│   ├── data/          # One API 数据（SQLite 数据库）
│   └── README.md
│
├── openclaw/          # OpenClaw 配置和脚本
│   ├── docker-compose.yml
│   ├── .env
│   ├── config/        # OpenClaw 配置
│   ├── workspace/     # OpenClaw 工作区
│   ├── model-monitor.sh  # 模型监控脚本
│   ├── keep-alive.sh     # 防休眠脚本
│   └── README.md
│
└── openclaw-qw/       # 原始目录（可删除）
```

## 服务说明

### One API (端口 3000)

- **功能**: 模型网关，支持负载均衡、自动切换、多渠道管理
- **访问地址**: http://127.0.0.1:3000
- **默认账号**: `root`
- **默认密码**: `123456`

### OpenClaw Gateway (端口 18789)

- **功能**: OpenClaw 网关，提供 AI 对话服务
- **访问地址**: http://127.0.0.1:18789
- **Control UI**: http://127.0.0.1:18789/
- **Token**: 在 `config/openclaw.json` 中的 `gateway.auth.token`

## 快速启动

### 1. 启动 One API

```bash
cd /workspaces/oneapi
docker compose up -d
```

### 2. 启动 OpenClaw

```bash
cd /workspaces/openclaw
docker compose up -d
```

### 3. 查看状态

```bash
docker compose ps  # 在对应目录执行
```

## One API 配置步骤

### 1. 登录管理面板

访问 http://127.0.0.1:3000/
- 账号：`root`
- 密码：`123456`

**首次登录请修改密码！**

### 2. 添加渠道

1. 进入 **渠道管理** → **添加渠道**
2. 配置如下：
   - 渠道名称：`aliyun-bailian`
   - 渠道类型：`Aliyun DashScope`
   - API Key：`sk-035096e7f0e246d385b3d8b202d8490c`
   - 模型：选择需要使用的模型（如 `qwen3.5-flash`）
3. 保存

### 3. 配置模型

1. 进入 **模型管理**
2. 确保需要的模型已启用
3. 可以设置模型价格、倍率等

### 4. 获取 API Token

1. 进入 **用户设置** → **API Token**
2. 复制 Token，用于监控脚本配置

## 监控脚本配置

编辑 `/workspaces/openclaw/model-monitor.sh`：

```bash
# 修改 One API Token
ONE_API_TOKEN="your-token-here"
```

### 启动监控

```bash
# 后台运行
cd /workspaces/openclaw
nohup ./model-monitor.sh daemon > /tmp/model-monitor.log 2>&1 &

# 查看状态
./model-monitor.sh status

# 查看 One API 状态
./model-monitor.sh oneapi
```

## 防休眠配置

```bash
# 启动防休眠服务（5 分钟一次）
cd /workspaces/openclaw
nohup ./keep-alive.sh &

# 查看日志
tail -f /tmp/keep-alive.log
```

## 常用命令

### One API

```bash
cd /workspaces/oneapi

# 启动
docker compose up -d

# 停止
docker compose down

# 查看日志
docker logs -f one-api

# 重启
docker compose restart
```

### OpenClaw

```bash
cd /workspaces/openclaw

# 启动
docker compose up -d

# 停止
docker compose down

# 查看日志
docker logs -f openclaw-gateway

# 重启
docker compose restart
```

### 监控脚本

```bash
cd /workspaces/openclaw

# 执行一次检查
./model-monitor.sh run

# 启动守护进程
./model-monitor.sh daemon

# 查看状态
./model-monitor.sh status

# 检查 One API
./model-monitor.sh oneapi

# 手动切换模型
./model-monitor.sh switch qwen3.5-plus

# 停止监控
pkill -f model-monitor.sh
```

## 自动切换逻辑

1. **监控脚本** 每 5 分钟检查一次模型额度使用率
2. 当使用率达到 80% 时，发送警告通知
3. 当使用率达到 95% 时：
   - 修改 `openclaw.json` 配置
   - 重启 OpenClaw Gateway
   - 发送切换通知
4. **One API** 实时负载均衡和故障切换

## 注意事项

1. **首次启动**: One API 默认账号密码请在首次登录后修改
2. **网络配置**: OpenClaw 和 One API 使用同一网络 `oneapi-oneapi-network`
3. **数据备份**: 定期备份 `/workspaces/oneapi/data/` 目录
4. **额度监控**: 监控脚本通过阿里云 API 查询使用量，非 One API 内置功能

## 故障排除

### One API 无法访问

```bash
docker logs one-api
docker compose restart
```

### OpenClaw 无法连接 One API

```bash
# 检查网络
docker network inspect oneapi-oneapi-network

# 重启容器
docker restart openclaw-gateway one-api
```

### 监控脚本不工作

```bash
# 检查日志
tail -f /tmp/model-monitor.log

# 手动执行
./model-monitor.sh run
```

## 相关文档

- [One API GitHub](https://github.com/songquanpeng/one-api)
- [OpenClaw 文档](https://docs.openclaw.ai)
- [阿里云百炼 API](https://help.aliyun.com/zh/dashscope/)
