# One API 部署说明

## 目录结构

```
oneapi/
├── docker-compose.yml    # Docker Compose 配置
├── .env                  # 环境变量
└── data/                 # 数据目录（自动创建）
```

## 快速启动

### 1. 启动 One API

```bash
cd /workspaces/oneapi
docker compose up -d
```

### 2. 查看初始密码

```bash
docker logs one-api 2>&1 | grep "初始管理员密码"
```

### 3. 访问管理面板

打开浏览器访问：http://127.0.0.1:3000/

默认账号：`root`
初始密码：查看上一步日志

### 4. 配置阿里云百炼渠道

1. 登录管理面板
2. 进入 **渠道管理** → **添加渠道**
3. 选择渠道类型：**Aliyun DashScope**
4. 填写配置：
   - 渠道名称：`aliyun-bailian`
   - API Key：`sk-035096e7f0e246d385b3d8b202d8490c`
   - 模型：选择需要使用的模型
5. 保存

### 5. 配置模型负载均衡

1. 进入 **模型管理** → **编辑模型**
2. 添加模型映射（如 `qwen3.5-flash`）
3. 设置多个渠道（如果配置了多个账号）
4. 启用负载均衡

## 常用命令

```bash
# 启动
docker compose up -d

# 停止
docker compose down

# 查看日志
docker logs -f one-api

# 重启
docker compose restart

# 查看状态
docker compose ps
```

## API 使用

### 兼容 OpenAI 格式

```bash
curl http://127.0.0.1:3000/v1/chat/completions \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "qwen3.5-flash",
    "messages": [{"role": "user", "content": "Hello"}]
  }'
```

### 模型自动切换

One API 会自动在以下情况切换模型：
- 当前模型配额用尽
- 当前渠道故障
- 启用负载均衡时轮询

## 注意事项

1. **初始密码**：首次启动后务必查看日志获取初始密码
2. **修改密钥**：生产环境请修改 `SESSION_SECRET`
3. **数据备份**：定期备份 `data/` 目录
4. **网络配置**：One API 使用独立网络，OpenClaw 需要配置相同网络才能访问

## 相关文档

- [One API GitHub](https://github.com/songquanpeng/one-api)
- [One API 文档](https://doc.emokserver.com/)
