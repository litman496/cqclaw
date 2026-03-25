# OpenClaw 阿里云百炼模型额度监控与自动切换

## 概述

本系统提供阿里云百炼（DashScope）模型额度监控和自动切换功能，当主模型免费额度不足时自动切换到备用模型。

## 🎁 免费额度说明

**每个模型有 100 万 tokens 的免费额度！**（有效期：开通后 90 天内）

### 模型配置

| 类别 | 模型数量 | 免费额度 | 说明 |
|------|---------|---------|------|
| **监控脚本支持** | **26 个** | **2600 万 tokens** | 实际使用的模型 |
| **推荐模型** | 7 个 | 700 万 tokens | 优先使用 |
| **备用模型** | 19 个 | 1900 万 tokens | 自动切换 |
| 阿里云全部文本模型 | 106 个 | 1.06 亿 tokens | 全部可用 |
| 阿里云全部模型 | 216 个 | - | 含图像/视频/语音 |

### 推荐模型（7 个）

| 模型 | 价格 | 特点 | 适用场景 |
|------|------|------|---------|
| **qwen3.5-flash** | ¥0.2/¥2 | ⚡ 速度快，性价比高 | 日常对话、快速响应 |
| **qwen-flash** | ¥0.15/¥1.5 | 💰 最便宜 | 批量处理、低成本 |
| **qwen-turbo** | ¥0.3/¥0.6 | ⚡ 极速 | 简单任务 |
| **qwen3.5-plus** | ¥0.8/¥4.8 | 🚀 高性能 | 复杂任务 |
| **qwen-plus** | ¥0.8/¥2 | 💪 均衡 | 通用场景 |
| **qwen-max** | ¥2.4/¥9.6 | 👑 旗舰 | 高难度任务 |
| **qwen2.5-72b-instruct** | - | 📚 开源大模型 | 专业场景 |

### 备用模型（19 个）

qwen3.5-flash-2026-02-23, qwen-flash-2025-07-28, qwen-turbo-latest, qwen3.5-35b-a3b, qwen3.5-27b, qwen3.5-plus-2026-02-15, qwen3.5-122b-a10b, qwen3.5-397b-a17b, qwen-long-latest, qwen3-14b, qwen3-32b, qwen2.5-32b-instruct, qwen2.5-14b-instruct, qwen2.5-7b-instruct, qwen2-72b-instruct, qwq-plus, qwen-coder-plus, deepseek-v3.2, kimi-k2.5

## 文件说明

| 文件 | 说明 |
|------|------|
| `model-monitor.sh` | 模型额度监控脚本（26 个模型） |
| `keep-alive.sh` | Codespace 防休眠脚本 |
| `send-heartbeat.sh` | 心跳通知脚本 |
| `config/openclaw.json` | OpenClaw 主配置文件 |

## 使用方法

### 查看模型状态

```bash
./model-monitor.sh status
```

### 执行一次额度检查

```bash
./model-monitor.sh run
```

### 启动守护进程（持续监控）

```bash
# 前台运行
./model-monitor.sh daemon

# 后台运行
nohup ./model-monitor.sh daemon > /tmp/model-monitor.log 2>&1 &
```

### 手动切换模型

```bash
./model-monitor.sh switch qwen3.5-plus
```

### 查看帮助

```bash
./model-monitor.sh help
```

## 配置说明

### 额度阈值

```bash
QUOTA_WARNING_THRESHOLD=80    # 警告阈值（80% 发送通知）
QUOTA_CRITICAL_THRESHOLD=95   # 切换阈值（95% 自动切换）
CHECK_INTERVAL=300            # 检查间隔（300 秒 = 5 分钟）
FREE_QUOTA_PER_MODEL=1000000  # 每个模型免费额度（100 万 tokens）
```

### 当前配置

- **主模型**: `qwen3.5-flash`
- **备用模型**: 19 个（在 openclaw.json 中配置）
- **监控模型**: 26 个
- **检查间隔**: 5 分钟
- **警告阈值**: 80%
- **切换阈值**: 95%

## 通知方式

当额度达到阈值或模型切换时，会自动发送通知到：
- **Telegram**: Bot 推送
- **飞书**: 企业应用消息

## 日志查看

```bash
# 监控脚本日志
tail -f /tmp/model-monitor.log
```

## 注意事项

1. **免费额度有效期**: 大部分模型免费额度有效期为**开通后 90 天内**

2. **额度计算**: 脚本通过查询近 30 天使用量计算使用率

3. **配置备份**: 每次切换模型前会自动备份配置

4. **Docker 依赖**: 通知发送需要 `openclaw-gateway` 容器运行

5. **地域限制**: 大部分免费额度仅限**中国内地**部署模式

## 相关文档

- [OpenClaw 官方文档](https://docs.openclaw.ai)
- [阿里云百炼 API 文档](https://help.aliyun.com/zh/dashscope/)
- [百炼免费活动](https://developer.aliyun.com/article/1708352)
