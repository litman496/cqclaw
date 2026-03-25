#!/bin/bash
# One API + OpenClaw 模型额度监控与自动切换脚本
# 功能：
# 1. 定期检查各模型额度使用情况（通过阿里云 API）
# 2. 额度不足时通过 One API 自动切换渠道
# 3. 发送通知到 Telegram/飞书

set -e

# ==================== 配置区域 ====================

# One API 配置
ONE_API_URL="http://127.0.0.1:3000"
ONE_API_TOKEN=""  # 从 One API 管理面板获取

# 阿里云百炼 API 配置
DASHSCOPE_API_KEY="sk-035096e7f0e246d385b3d8b202d8490c"
DASHSCOPE_API_URL="https://dashscope.aliyuncs.com/api/v1"

# OpenClaw 配置
OPENCLAW_CONFIG="/workspaces/openclaw/config/openclaw.json"
OPENCLAW_CONFIG_BACKUP="/workspaces/openclaw/config/openclaw.json.monitor-bak"

# 额度阈值（百分比）
QUOTA_WARNING_THRESHOLD=80    # 警告阈值
QUOTA_CRITICAL_THRESHOLD=95   # 切换阈值

# 检查间隔（秒）
CHECK_INTERVAL=300  # 5 分钟

# 日志文件
LOG_FILE="/tmp/model-monitor.log"

# 免费额度配置（每个模型 100 万 tokens）
FREE_QUOTA_PER_MODEL=1000000

# ==================== 可用模型列表 ====================
# 精选 26 个文本对话模型（7 个推荐 + 19 个备用）
# 每个模型有 100 万 tokens 免费额度（开通后 90 天内有效）
AVAILABLE_MODELS=(
    # 推荐模型（7 个）- 优先使用
    "qwen3.5-flash"           # ¥0.2/¥2 - 速度快，性价比高
    "qwen-flash"              # ¥0.15/¥1.5 - 最便宜
    "qwen-turbo"              # ¥0.3/¥0.6 - 极速
    "qwen3.5-plus"            # ¥0.8/¥4.8 - 高性能
    "qwen-plus"               # ¥0.8/¥2 - 均衡
    "qwen-max"                # ¥2.4/¥9.6 - 旗舰
    "qwen2.5-72b-instruct"    # 开源大模型

    # 备用模型（19 个）- 按价格从低到高
    "qwen3.5-flash-2026-02-23"
    "qwen-flash-2025-07-28"
    "qwen-turbo-latest"
    "qwen3.5-35b-a3b"
    "qwen3.5-27b"
    "qwen3.5-plus-2026-02-15"
    "qwen3.5-122b-a10b"
    "qwen3.5-397b-a17b"
    "qwen-long-latest"
    "qwen3-14b"
    "qwen3-32b"
    "qwen2.5-32b-instruct"
    "qwen2.5-14b-instruct"
    "qwen2.5-7b-instruct"
    "qwen2-72b-instruct"
    "qwq-plus"
    "qwen-coder-plus"
    "deepseek-v3.2"
    "kimi-k2.5"
)

# 默认首选模型
DEFAULT_MODEL="qwen3.5-flash"

# ==================== 日志函数 ====================

log() {
    local level="$1"
    shift
    local message="$*"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$timestamp] [$level] $message" | tee -a "$LOG_FILE"
}

info() { log "INFO" "$@"; }
warn() { log "WARN" "$@"; }
error() { log "ERROR" "$@"; }

# ==================== 通知函数 ====================

send_notification() {
    local title="$1"
    local message="$2"
    local level="${3:-info}"

    info "发送通知：$title - $message"

    # 发送到 Telegram 和飞书（通过 OpenClaw）
    if command -v docker &> /dev/null && docker ps | grep -q openclaw-gateway; then
        local emoji="🔔"
        case "$level" in
            warning) emoji="⚠️" ;;
            error) emoji="❌" ;;
            success) emoji="✅" ;;
        esac

        docker exec openclaw-gateway node openclaw.mjs message send \
            --channel telegram \
            --target 8476625938 \
            -m "$emoji $title

$message" 2>/dev/null || warn "Telegram 通知发送失败"

        docker exec openclaw-gateway node openclaw.mjs message send \
            --channel feishu \
            --target ou_3af7d30731f372e319503565ddd5c361 \
            -m "$emoji $title

$message" 2>/dev/null || warn "飞书通知发送失败"
    else
        warn "Docker 容器未运行，跳过通知发送"
    fi
}

# ==================== 模型额度查询 ====================

get_model_usage() {
    local model="$1"
    
    # 调用阿里云百炼 API 查询使用量
    local response
    response=$(curl -s -X GET \
        "$DASHSCOPE_API_URL/usage?model=$model&start_date=$(date -d '30 days ago' '+%Y-%m-%d')&end_date=$(date '+%Y-%m-%d')" \
        -H "Authorization: Bearer $DASHSCOPE_API_KEY" \
        -H "Content-Type: application/json" 2>/dev/null)
    
    if echo "$response" | jq -e '.output' > /dev/null 2>&1; then
        echo "$response"
    else
        echo ""
    fi
}

# 检查模型额度使用率
declare -A QUOTA_CACHE
check_quota() {
    local model="$1"
    
    # 检查缓存
    if [ -n "${QUOTA_CACHE[$model]}" ]; then
        echo "${QUOTA_CACHE[$model]}"
        return
    fi
    
    # 查询近 30 天使用量
    local usage
    usage=$(get_model_usage "$model")
    
    if [ -z "$usage" ]; then
        QUOTA_CACHE[$model]=0
        echo "0"
        return
    fi
    
    # 解析使用量（tokens）
    local total_tokens
    total_tokens=$(echo "$usage" | jq -r '.output.total_tokens // 0' 2>/dev/null)
    
    # 计算使用率（基于 100 万免费额度）
    local usage_percent=$((total_tokens * 100 / FREE_QUOTA_PER_MODEL))
    
    # 限制最大值为 100
    if [ "$usage_percent" -gt 100 ]; then
        usage_percent=100
    fi
    
    # 缓存结果
    QUOTA_CACHE[$model]=$usage_percent
    echo "$usage_percent"
}

# 获取模型剩余免费额度
get_free_quota_remaining() {
    local model="$1"
    local usage_percent=$(check_quota "$model")
    local remaining_percent=$((100 - usage_percent))
    local remaining_tokens=$((FREE_QUOTA_PER_MODEL * remaining_percent / 100))
    echo "$remaining_tokens"
}

# ==================== One API 相关函数 ====================

# 检查 One API 是否可用
check_oneapi_health() {
    local response
    response=$(curl -s -o /dev/null -w "%{http_code}" "$ONE_API_URL/api/status" 2>/dev/null)
    if [ "$response" = "200" ]; then
        return 0
    else
        return 1
    fi
}

# 从 One API 获取渠道状态
get_channel_status() {
    if [ -z "$ONE_API_TOKEN" ]; then
        warn "ONE_API_TOKEN 未配置，跳过 One API 渠道检查"
        return 1
    fi
    
    local response
    response=$(curl -s -X GET \
        "$ONE_API_URL/api/channel" \
        -H "Authorization: Bearer $ONE_API_TOKEN" 2>/dev/null)
    
    echo "$response"
}

# 禁用 One API 渠道
disable_channel() {
    local channel_id="$1"
    
    if [ -z "$ONE_API_TOKEN" ]; then
        warn "ONE_API_TOKEN 未配置，跳过 One API 渠道禁用"
        return 1
    fi
    
    curl -s -X PUT \
        "$ONE_API_URL/api/channel/$channel_id" \
        -H "Authorization: Bearer $ONE_API_TOKEN" \
        -H "Content-Type: application/json" \
        -d '{"status":0}' 2>/dev/null
    
    info "One API 渠道 $channel_id 已禁用"
}

# 启用 One API 渠道
enable_channel() {
    local channel_id="$1"
    
    if [ -z "$ONE_API_TOKEN" ]; then
        warn "ONE_API_TOKEN 未配置，跳过 One API 渠道启用"
        return 1
    fi
    
    curl -s -X PUT \
        "$ONE_API_URL/api/channel/$channel_id" \
        -H "Authorization: Bearer $ONE_API_TOKEN" \
        -H "Content-Type: application/json" \
        -d '{"status":1}' 2>/dev/null
    
    info "One API 渠道 $channel_id 已启用"
}

# ==================== 配置管理 ====================

backup_config() {
    if [ -f "$OPENCLAW_CONFIG" ]; then
        cp "$OPENCLAW_CONFIG" "$OPENCLAW_CONFIG_BACKUP"
        info "配置已备份：$OPENCLAW_CONFIG_BACKUP"
    fi
}

get_current_model() {
    if [ -f "$OPENCLAW_CONFIG" ]; then
        jq -r '.agents.defaults.model.primary // "unknown"' "$OPENCLAW_CONFIG" 2>/dev/null
    else
        echo "unknown"
    fi
}

get_current_fallbacks() {
    if [ -f "$OPENCLAW_CONFIG" ]; then
        jq -r '.agents.defaults.model.fallbacks // [] | join(",")' "$OPENCLAW_CONFIG" 2>/dev/null
    else
        echo ""
    fi
}

# ==================== 主监控循环 ====================

check_and_switch() {
    local current_model=$(get_current_model)
    # 移除 provider 前缀
    current_model=${current_model#modelstudio/}
    
    info "当前模型：$current_model"
    
    # 检查当前模型的使用情况
    local usage_percent
    usage_percent=$(check_quota "$current_model")
    
    info "模型 $current_model 使用率：${usage_percent}%"
    
    if [ "$usage_percent" -ge "$QUOTA_CRITICAL_THRESHOLD" ]; then
        warn "模型 $current_model 使用率已达 ${usage_percent}%，超过临界阈值 ${QUOTA_CRITICAL_THRESHOLD}%"
        
        # 查找下一个可用模型
        local found_current=false
        local next_model=""
        
        for model in "${AVAILABLE_MODELS[@]}"; do
            if [ "$found_current" = true ]; then
                local model_usage
                model_usage=$(check_quota "$model")
                if [ "$model_usage" -lt "$QUOTA_CRITICAL_THRESHOLD" ]; then
                    next_model="$model"
                    break
                fi
            fi
            if [ "$model" = "$current_model" ]; then
                found_current=true
            fi
        done
        
        if [ -n "$next_model" ]; then
            switch_model "$next_model" "额度不足 (${usage_percent}%)"
        else
            # 所有模型都超过阈值，切换回默认模型
            warn "所有模型使用率都超过阈值，切换回默认模型 $DEFAULT_MODEL"
            switch_model "$DEFAULT_MODEL" "所有模型额度不足"
        fi
        
    elif [ "$usage_percent" -ge "$QUOTA_WARNING_THRESHOLD" ]; then
        warn "模型 $current_model 使用率已达 ${usage_percent}%，超过警告阈值 ${QUOTA_WARNING_THRESHOLD}%"
        send_notification "额度警告" "模型 $current_model 使用率已达 ${usage_percent}%
建议关注使用情况" "warning"
    else
        info "模型 $current_model 使用率正常：${usage_percent}%"
    fi
}

switch_model() {
    local new_model="$1"
    local reason="$2"
    
    info "切换模型：从 $(get_current_model) -> $new_model (原因：$reason)"
    
    backup_config
    
    # 创建临时文件
    local temp_config=$(mktemp)
    
    # 更新主模型
    jq --arg model "modelstudio/$new_model" \
       '.agents.defaults.model.primary = $model' \
       "$OPENCLAW_CONFIG" > "$temp_config" && mv "$temp_config" "$OPENCLAW_CONFIG"
    
    # 更新 fallbacks（排除当前模型）
    local fallbacks=()
    for m in "${AVAILABLE_MODELS[@]}"; do
        if [ "$m" != "$new_model" ]; then
            fallbacks+=("modelstudio/$m")
        fi
    done
    
    jq --argjson fallbacks "$(printf '%s\n' "${fallbacks[@]}" | jq -R . | jq -s .)" \
       '.agents.defaults.model.fallbacks = $fallbacks' \
       "$OPENCLAW_CONFIG" > "$temp_config" && mv "$temp_config" "$OPENCLAW_CONFIG"
    
    info "配置已更新：$OPENCLAW_CONFIG"
    
    # 发送通知
    send_notification "模型已切换" "从 $(get_current_model) 切换到 $new_model
原因：$reason" "warning"
    
    # 重启 Docker 容器使配置生效
    restart_gateway
}

restart_gateway() {
    info "重启 OpenClaw Gateway..."
    docker restart openclaw-gateway 2>/dev/null || warn "重启 Gateway 失败"
    sleep 3
    info "Gateway 重启完成"
}

run_once() {
    info "========== 开始额度检查 =========="
    check_and_switch
    info "========== 额度检查完成 =========="
}

run_daemon() {
    info "启动模型监控守护进程，检查间隔：${CHECK_INTERVAL}秒"
    send_notification "模型监控已启动" "监控间隔：${CHECK_INTERVAL}秒
警告阈值：${QUOTA_WARNING_THRESHOLD}%
切换阈值：${QUOTA_CRITICAL_THRESHOLD}%" "success"
    
    while true; do
        run_once
        sleep "$CHECK_INTERVAL"
    done
}

# ==================== 入口 ====================

usage() {
    echo "用法：$0 [command]"
    echo ""
    echo "命令:"
    echo "  run       执行一次额度检查"
    echo "  daemon    启动守护进程（持续监控）"
    echo "  switch    手动切换到指定模型"
    echo "  status    显示当前模型状态"
    echo "  oneapi    检查 One API 状态"
    echo "  help      显示帮助信息"
    echo ""
    echo "示例:"
    echo "  $0 run"
    echo "  $0 daemon"
    echo "  $0 switch qwen3.5-plus"
    echo "  $0 status"
    echo "  $0 oneapi"
}

show_status() {
    echo "========== 模型状态 =========="
    echo "当前模型：$(get_current_model)"
    echo "备用模型：$(get_current_fallbacks)"
    echo ""
    echo "可用模型列表 (免费额度 100 万 tokens/模型):"
    for model in "${AVAILABLE_MODELS[@]}"; do
        local usage=$(check_quota "$model")
        local remaining=$(get_free_quota_remaining "$model")
        echo "  - $model: ${usage}% (剩余约 ${remaining} tokens)"
    done
    echo "=============================="
}

check_oneapi() {
    echo "========== One API 状态 =========="
    if check_oneapi_health; then
        echo "One API 状态：✅ 运行中"
        echo "One API 地址：$ONE_API_URL"
    else
        echo "One API 状态：❌ 无法连接"
        echo "One API 地址：$ONE_API_URL"
    fi
    echo "================================"
}

case "${1:-run}" in
    run)
        run_once
        ;;
    daemon)
        run_daemon
        ;;
    switch)
        if [ -z "$2" ]; then
            error "请指定要切换的模型"
            exit 1
        fi
        switch_model "$2" "手动切换"
        ;;
    status)
        show_status
        ;;
    oneapi)
        check_oneapi
        ;;
    help|--help|-h)
        usage
        ;;
    *)
        error "未知命令：$1"
        usage
        exit 1
        ;;
esac
