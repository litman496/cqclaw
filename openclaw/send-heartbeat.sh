#!/bin/bash
# Telegram 和飞书心跳测试脚本
# 每 2 分钟发送一次

cd /workspaces/openclaw-qw

# 获取当前时间
TIME=$(date +"%Y-%m-%d %H:%M:%S")
COUNTER=$(cat /tmp/heartbeat-counter 2>/dev/null || echo 0)
COUNTER=$((COUNTER + 1))
echo $COUNTER > /tmp/heartbeat-counter

MESSAGE="❤️ 心跳测试 #${COUNTER} - 时间：${TIME}"

# 发送到 Telegram
docker exec openclaw-gateway node openclaw.mjs message send \
  --channel telegram \
  --target 8476625938 \
  -m "$MESSAGE"

# 发送到飞书
docker exec openclaw-gateway node openclaw.mjs message send \
  --channel feishu \
  --target ou_3af7d30731f372e319503565ddd5c361 \
  -m "$MESSAGE"

echo "[$(date)] 心跳发送成功：$MESSAGE"
