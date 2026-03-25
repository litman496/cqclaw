#!/bin/bash
# Codespace 防休眠脚本
# 每 5 分钟模拟一次活动（防止 30 分钟闲置休眠）

echo "🔒 启动 Codespace 防休眠服务..."

while true; do
  # 模拟活动：访问当前目录
  ls -la /workspaces/openclaw-qw > /dev/null 2>&1
  
  # 记录日志
  echo "[$(date)] Keep-alive signal sent" >> /tmp/keep-alive.log
  
  # 等待 5 分钟
  sleep 300
done
