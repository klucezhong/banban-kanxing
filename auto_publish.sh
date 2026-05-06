#!/bin/bash
# 板凳看星 - 自动推送脚本（带随机延迟）
# 用法: auto_publish.sh [运势|性格|配对]
# 自动在设定的时间窗口内随机延迟后执行

set -e

TYPE=$1

# 随机延迟范围（分钟）
case $TYPE in
    "运势") MAX_DELAY=25; SEED_MIN=15; SEED_MAX=40 ;;  # 7:15-7:40
    "性格") MAX_DELAY=20; SEED_MIN=30; SEED_MAX=50 ;;  # 19:30-19:50
    "配对") MAX_DELAY=30; SEED_MIN=15; SEED_MAX=45 ;;  # 11:15-11:45
    *) echo "未知类型: $TYPE"; exit 1 ;;
esac

# 计算实际延迟秒数（在窗口内随机）
WINDOW_SIZE=$((SEED_MAX - SEED_MIN))
RANDOM_OFFSET=$((RANDOM % (WINDOW_SIZE + 1)))
ACTUAL_MINUTE=$((SEED_MIN + RANDOM_OFFSET))
DELAY=$((ACTUAL_MINUTE * 60))

echo "[$(date '+%H:%M:%S')] $TYPE 发布时间窗口: $(date -d "+$SEED_MIN minutes" '+%H:%M')-$(date -d "+$SEED_MAX minutes" '+%H:%M')"
echo "[$(date '+%H:%M:%S')] $TYPE 实际延迟: $ACTUAL_MINUTE 分钟"
sleep $DELAY

echo "[$(date '+%H:%M:%S')] 开始发布 $TYPE..."

DATE=$(date +%Y%m%d)
PROJECT_DIR="/home/peipei/.openclaw/workspace/星座项目"
DRAFT_DIR="$PROJECT_DIR/文章草稿"
SKILL_SCRIPT="/home/peipei/.openclaw/workspace/skills/wechat-article-publisher/scripts/publish_wechat.py"
LOG_FILE="$PROJECT_DIR/logs/$(date +%Y%m).log"

mkdir -p "$DRAFT_DIR"
mkdir -p "$PROJECT_DIR/logs"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

log "========== 板凳看星 自动推送 =========="
log "类型: $TYPE"
log "实际执行时间: $(date '+%Y-%m-%d %H:%M:%S')"

# 根据类型设置文件名
case $TYPE in
    "运势")
        FILENAME="今日运势-$DATE.md"
        COVER_FILE="封面-今日运势.jpg"
        ;;
    "性格")
        FILENAME="星座性格-$DATE.md"
        COVER_FILE="封面-星座性格.jpg"
        ;;
    "配对")
        FILENAME="情感配对-$DATE.md"
        COVER_FILE="封面-情感配对.jpg"
        ;;
esac

DRAFT_FILE="$DRAFT_DIR/$FILENAME"

# 检查草稿文件是否存在
if [ ! -f "$DRAFT_FILE" ]; then
    log "⚠️ 草稿文件不存在: $DRAFT_FILE"
    exit 1
fi

log "推送文件: $DRAFT_FILE"
log "封面文件: $DRAFT_DIR/$COVER_FILE"

# 推送参数
ORIGINAL_FLAG="--original"
COLLECTION_FLAG="--collection 星座运势"
SOURCE_FLAG="--source 个人观点，仅供参考"

log "正在推送..."
result=$(python3 "$SKILL_SCRIPT" "$DRAFT_FILE" --cover-image "$DRAFT_DIR/$COVER_FILE" $ORIGINAL_FLAG $COLLECTION_FLAG $SOURCE_FLAG 2>&1)
log "结果: $result"

if echo "$result" | grep -q '"success":true'; then
    log "✅ $TYPE 文章推送成功！"
else
    log "❌ 推送失败，请检查日志"
fi

log "========== 完成 =========="