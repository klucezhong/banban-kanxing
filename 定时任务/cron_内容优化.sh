#!/bin/bash
# 板凳看星 - 内容优化定时脚本
# 设置方式：crontab -e
# 0 9 */2 * * /home/peipei/.openclaw/workspace/星座项目/定时任务/cron_内容优化.sh

PROJECT_DIR="/home/peipei/.openclaw/workspace/星座项目"
DRAFT_DIR="$PROJECT_DIR/文章草稿"
LOG_FILE="$PROJECT_DIR/logs/优化日志.txt"

mkdir -p "$PROJECT_DIR/logs"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

log "========== 开始内容优化检查 =========="

# 找到最新三篇文章
LATEST_FORTUNE=$(ls -t "$DRAFT_DIR"/今日运势-*.md 2>/dev/null | head -1)
LATEST_PERSONALITY=$(ls -t "$DRAFT_DIR"/星座性格-*.md 2>/dev/null | head -1)
LATEST_COMPAT=$(ls -t "$DRAFT_DIR"/情感配对-*.md 2>/dev/null | head -1)

log "今日运势最新：$LATEST_FORTUNE"
log "星座性格最新：$LATEST_PERSONALITY"
log "情感配对最新：$LATEST_COMPAT"

# 检查清单
echo ""
echo "【检查清单】"
echo "1. 星象日期是否正确？"
echo "2. 每个星座描述是否差异化？"
echo "3. 有没有热点文案重复问题？"
echo "4. 星座性格是否张冠李戴？"
echo "5. 配对分析有没有具体场景？"
echo ""
echo "请人工检查上述文件，手动优化或重新生成"

log "========== 优化检查完成 =========="
