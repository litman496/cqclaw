#!/bin/bash
# 后台定时执行心跳脚本

COUNTER=0
while true; do
  COUNTER=$((COUNTER + 1))
  echo "[$(date)] 执行心跳 #$COUNTER" >> /tmp/heartbeat.log
  /workspaces/openclaw-qw/send-heartbeat.sh >> /tmp/heartbeat.log 2>&1
  echo "[$(date)] 等待 120 秒..." >> /tmp/heartbeat.log
  sleep 120
done
