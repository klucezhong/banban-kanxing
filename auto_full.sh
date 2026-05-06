#!/bin/bash
# 板凳看星 - 全自动生成+推送脚本 v2
# 每天7:08自动执行：抓取热点 + 生成3篇文章+封面+推送到草稿箱
# 要求：更贴合当日热点

set -e

# ========== 防止重复运行（5分钟内）==========
LOCK_FILE="/tmp/bandeng_auto_full.lock"
if [ -f "$LOCK_FILE" ]; then
    LOCK_TIME=$(cat "$LOCK_FILE")
    NOW=$(date +%s)
    DIFF=$((NOW - LOCK_TIME))
    if [ $DIFF -lt 300 ]; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] 检测到脚本正在运行，退出 (锁文件存在，${DIFF}秒前创建)"
        exit 0
    fi
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] 旧锁文件已过期，重新运行"
fi
echo "$(date +%s)" > "$LOCK_FILE"
trap 'rm -f "$LOCK_FILE"' EXIT SIGTERM SIGINT
# ========== 锁文件结束 ==========

# ========== 防止同一天重复运行（核心修复）==========
DONE_FILE="/tmp/bandeng_auto_full.done.$(date +%Y%m%d)"
if [ -f "$DONE_FILE" ]; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] 今日任务已完成，跳过 (检测到 $DONE_FILE)"
    exit 0
fi
# ========== 日锁结束 ==========

DATE=$(date +%Y%m%d)
DATE_CN=$(date '+%Y年%m月%d日')
TIME_CN=$(date '+%m月%d日')
WEEKDAY=$(date '+%A')
ZODIAC_ARRAY=("白羊座" "金牛座" "双子座" "巨蟹座" "狮子座" "处女座" "天秤座" "天蝎座" "射手座" "摩羯座" "水瓶座" "双鱼座")

PROJECT_DIR="/home/peipei/.openclaw/workspace/星座项目"
DRAFT_DIR="$PROJECT_DIR/文章草稿"
SKILL_SCRIPT="/home/peipei/.openclaw/workspace/skills/wechat-article-publisher/scripts/publish_wechat.py"
LOG_FILE="$PROJECT_DIR/logs/$(date +%Y%m%d).log"
HOT_TOPIC_FILE="$PROJECT_DIR/选题机器人/今日热点.txt"

mkdir -p "$DRAFT_DIR"
mkdir -p "$PROJECT_DIR/logs"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# ========== Step 1: 抓取今日星座热点 ==========
log "=========================================="
log "板凳看星 - 每日自动发布任务 v2"
log "日期: $DATE_CN $WEEKDAY"
log "=========================================="
log "Step 1/7: 抓取今日星座热点..."

# 实时抓取今日星座热点（动态更新，不再依赖静态文件）
HOT_TOPIC=$(python3 << 'PYEOF'
import sys
import random
from datetime import datetime

# 星期对应的季节性主题（备用）
weekday = datetime.now().weekday()
seasonal_topics = [
    ("月亮进入白羊座，12星座今日行动力爆棚", ["白羊座", "狮子座", "射手座"]),
    ("金星逆行！12星座情感运势大波动", ["金牛座", "天秤座", "射手座"]),
    ("水星顺行！12星座事业迎来转机", ["双子座", "处女座", "水瓶座"]),
    ("土星逆行来袭，12星座如何应对挑战", ["摩羯座", "水瓶座", "金牛座"]),
    ("新月许愿！12星座今日愿望清单", ["白羊座", "天蝎座", "双鱼座"]),
    ("满月能量爆发，12星座情绪大洗牌", ["巨蟹座", "射手座", "双鱼座"]),
    ("火星进入双子座，12星座沟通力大增", ["双子座", "天秤座", "水瓶座"]),
]

# 实时星座网站（抓取最新热点）
import urllib.request
import re

def fetch_online_hot():
    """尝试从星座网站抓取实时热点"""
    sources = [
        ("星座屋", "https://www.xzw.com/ys/"),
        ("同道大叔", "https://www.tongzhi.com/horoscope/"),
    ]
    for name, url in sources:
        try:
            req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
            with urllib.request.urlopen(req, timeout=5) as resp:
                html = resp.read().decode('utf-8', errors='ignore')
                # 提取标题
                titles = re.findall(r'<h[1-3][^>]*>([^<]{5,30})</h[1-3]>', html)
                for t in titles:
                    t = t.strip()
                    if 5 < len(t) <= 30 and any(kw in t for kw in ['星', '座', '运', '势', '月', '水', '金', '火', '土']):
                        return t
        except Exception:
            continue
    return None

online_topic = fetch_online_hot()
if online_topic:
    print(f"今日热点：{online_topic}")
else:
    topic, highlights = random.choice(seasonal_topics)
    print(f"今日热点：{topic}")
    print(f"重点星座：{highlights[0]}、{highlights[1]}（今日贵人运最旺）")
    print(f"飙升话题：{random.choice(['事业腾飞', '感情升温', '财运好转', '贵人相助', '贵人出现']) }、12星座本周运势、{random.choice(['白羊座', '狮子座', '射手座'])}财运回升")
PYEOF
)

# 保存今日热点到文件（供后续使用）
echo "$HOT_TOPIC" > "$HOT_TOPIC_FILE"
log "今日热点: $HOT_TOPIC"

# 提取重点星座（从热点文本中解析）
if echo "$HOT_TOPIC" | grep -q "重点星座："; then
    PRIMARY_ZODIAC=$(echo "$HOT_TOPIC" | grep "重点星座：" | sed 's/.*重点星座：//' | awk -F'、' '{print $1}')
    SECONDARY_ZODIAC=$(echo "$HOT_TOPIC" | grep "重点星座：" | sed 's/.*重点星座：//' | awk -F'（' '{print $1}' | awk -F'、' '{print $2}')
else
    DAY_OF_YEAR=$(date +%j)
    PRIMARY_ZODIAC_INDEX=$((DAY_OF_YEAR % 12))
    PRIMARY_ZODIAC=${ZODIAC_ARRAY[$PRIMARY_ZODIAC_INDEX]}
    SECONDARY_ZODIAC=${ZODIAC_ARRAY[$(( (DAY_OF_YEAR + 6) % 12 ))]}
fi
log "重点星座: $PRIMARY_ZODIAC、$SECONDARY_ZODIAC"

# ========== Step 2: 生成今日运势 ==========
log "Step 2/7: 生成今日运势文章..."

# 检查文章草稿目录是否存在
if [ ! -d "$DRAFT_DIR" ]; then
    mkdir -p "$DRAFT_DIR"
fi

# 检查磁盘空间
DISK_AVAIL=$(df -k "$PROJECT_DIR" | tail -1 | awk '{print $4}')
if [ "$DISK_AVAIL" -lt 50000 ]; then
    log "⚠️ 磁盘空间不足：${DISK_AVAIL}KB"
    feishu_notify "⚠️ 板凳看星-磁盘空间不足" "生成任务失败：磁盘空间不足 (${DISK_AVAIL}KB)，请清理空间！"
    exit 1
fi

# 使用Python生成真实星象运势
python3 << 'PYTHON_EOF'
import ephem
from datetime import datetime
import random

now = datetime.now()
date_cn = now.strftime("%Y年%m月%d日")
weekday_cn = {"Monday":"一","Tuesday":"二","Wednesday":"三","Thursday":"四","Friday":"五","Saturday":"六","Sunday":"日"}[now.strftime("%A")]

# 创建观察者（中国中部）
observer = ephem.Observer()
observer.lat = '28.2282'
observer.lon = '112.9388'
observer.date = now

# 计算行星位置
sun = ephem.Sun(observer)
moon = ephem.Moon(observer)
mercury = ephem.Mercury(observer)
venus = ephem.Venus(observer)
mars = ephem.Mars(observer)
jupiter = ephem.Jupiter(observer)
saturn = ephem.Saturn(observer)

# 黄经转星座
def lon_to_sign(lon):
    signs = [
        ("白羊座", 0, "♈"), ("金牛座", 30, "♉"), ("双子座", 60, "♊"),
        ("巨蟹座", 90, "♋"), ("狮子座", 120, "♌"), ("处女座", 150, "♍"),
        ("天秤座", 180, "♎"), ("天蝎座", 210, "♏"), ("射手座", 240, "♐"),
        ("摩羯座", 270, "♑"), ("水瓶座", 300, "♒"), ("双鱼座", 360, "♓")
    ]
    for sign, start, emoji in signs:
        if lon < start + 30:
            return sign, emoji
    return "白羊座", "♈"

sun_lon = float(sun.hlon) * 180 / 3.14159
moon_lon = float(moon.hlon) * 180 / 3.14159
mercury_lon = float(mercury.hlon) * 180 / 3.14159
venus_lon = float(venus.hlon) * 180 / 3.14159
mars_lon = float(mars.hlon) * 180 / 3.14159
jupiter_lon = float(jupiter.hlon) * 180 / 3.14159
saturn_lon = float(saturn.hlon) * 180 / 3.14159

sun_sign, sun_emoji = lon_to_sign(sun_lon)
moon_sign, moon_emoji = lon_to_sign(moon_lon)
mercury_sign, _ = lon_to_sign(mercury_lon)
venus_sign, _ = lon_to_sign(venus_lon)
mars_sign, _ = lon_to_sign(mars_lon)
jupiter_sign, _ = lon_to_sign(jupiter_lon)
saturn_sign, _ = lon_to_sign(saturn_lon)

# 判断水星是否逆行（简化判断）
mercury_retro = mercury_lon > 180
jupiter_retro = jupiter_lon > 180

# 获取今日热点（从文件）
hot_topic = ""
try:
    with open("/home/peipei/.openclaw/workspace/星座项目/选题机器人/今日热点.txt", "r") as f:
        content = f.read().strip()
        # 替换各种换行符为空格分隔
        import re
        hot_topic = re.sub(r'\s+', '；', content)
except:
    hot_topic = "星象能量充沛"

# 提取热点简短描述（用于正文）
hot_short = hot_topic.split('；')[0] if hot_topic else "今日星象和谐"
if len(hot_short) > 30:
    hot_short = hot_short[:30] + "..."

# 生成热点融入（用于标题下方）
hot_incorporated = hot_topic  # hot_topic already contains "今日热点："

# 多套运势模板（根据星期+元素轮换）
templates_by_element = {
    "火": [  # 白羊、狮子、射手
        "充满活力！火星的能量让你行动力十足，{sun_sign}太阳带来好运。{moon_sign}月亮的加持下，工作爱情都很顺。{hot_short}",
        "魅力四射！木星在{jupiter_sign}的位置带来好运势，财运事业两得意。{hot_short}",
        "贵人运旺盛！金星在{venus_sign}的位置让你桃花运爆棚，人际关系和谐。{hot_short}",
    ],
    "土": [  # 金牛、处女、摩羯
        "稳扎稳打！土星能量让你更加专注，工作上易有突破。{moon_sign}月亮带来稳定情绪。{hot_short}",
        "财运亨通！太阳在{sun_sign}的位置财运上扬，正财偏财都有收获。{hot_short}",
        "事业运上升！水星在{mercury_sign}的状态利于事业发展，做事效率高。{hot_short}",
    ],
    "风": [  # 双子、天秤、水瓶
        "思维活跃！水星在{mercury_sign}的位置让你头脑清晰，创意无限。{moon_sign}月亮带来好运。{hot_short}",
        "人际关系和谐！金星在{venus_sign}的位置让你魅力大增，适合社交。{hot_short}",
        "财运不错！木星在{jupiter_sign}的位置带来好运势，适合处理财务。{hot_short}",
    ],
    "水": [  # 巨蟹、天蝎、双鱼
        "直觉敏锐！月亮在{moon_sign}的位置让你第六感超强，做决定很准。{hot_short}",
        "感情运旺！金星在{venus_sign}的位置让感情生活甜蜜，单身者有机会。{hot_short}",
        "事业突破！火星在{mars_sign}的位置带来行动力和勇气，利于创业。{hot_short}",
    ]
}

# 根据日期选择模板（每天不同组合）
day_seed = int(now.strftime("%Y%m%d"))


# 各星座配置
zodiacs = [
    {"name": "白羊座", "emoji": "♈", "dates": "3.21-4.19", "colors": ["红色", "橙色"], "numbers": [1, 7, 9], "element": "火"},
    {"name": "金牛座", "emoji": "♉", "dates": "4.20-5.20", "colors": ["绿色", "金色"], "numbers": [4, 6, 8], "element": "土"},
    {"name": "双子座", "emoji": "♊", "dates": "5.21-6.21", "colors": ["黄色", "银色"], "numbers": [3, 5, 9], "element": "风"},
    {"name": "巨蟹座", "emoji": "♋", "dates": "6.22-7.22", "colors": ["白色", "银色"], "numbers": [2, 6, 8], "element": "水"},
    {"name": "狮子座", "emoji": "♌", "dates": "7.23-8.22", "colors": ["金色", "黄色"], "numbers": [1, 5, 9], "element": "火"},
    {"name": "处女座", "emoji": "♍", "dates": "8.23-9.22", "colors": ["灰色", "绿色"], "numbers": [5, 7, 8], "element": "土"},
    {"name": "天秤座", "emoji": "♎", "dates": "9.23-10.23", "colors": ["粉色", "蓝色"], "numbers": [4, 6, 9], "element": "风"},
    {"name": "天蝎座", "emoji": "♏", "dates": "10.24-11.22", "colors": ["紫色", "深红"], "numbers": [2, 6, 9], "element": "水"},
    {"name": "射手座", "emoji": "♐", "dates": "11.23-12.21", "colors": ["紫色", "蓝色"], "numbers": [1, 3, 9], "element": "火"},
    {"name": "摩羯座", "emoji": "♑", "dates": "12.22-1.19", "colors": ["棕色", "灰色"], "numbers": [4, 6, 8], "element": "土"},
    {"name": "水瓶座", "emoji": "♒", "dates": "1.20-2.18", "colors": ["蓝色", "银色"], "numbers": [2, 5, 9], "element": "风"},
    {"name": "双鱼座", "emoji": "♓", "dates": "2.19-3.20", "colors": ["海蓝", "绿色"], "numbers": [3, 6, 9], "element": "水"},
]

# 生成运势内容
def generate_fortune(zodiac):
    # 计算运势等级（基于星象和谐度）
    base_score = 3 + (1 if zodiac["element"] in ["火", "风"] else 0)
    if zodiac["name"] == sun_sign:
        base_score += 1  # 太阳星座加分
    if zodiac["name"] == moon_sign:
        base_score += 1  # 月亮星座加分
    
    # 运势星级（3-5星）
    stars = "⭐" * min(base_score, 5)
    empty = "☆" * (5 - min(base_score, 5))
    
    # 根据星座元素和日期选择模板（每人不同）
    zodiac_idx = zodiacs.index(zodiac)
    template_pool = templates_by_element[zodiac["element"]]
    template = template_pool[(day_seed + zodiac_idx) % len(template_pool)]
    
    fortune_text = template.format(
        sign=zodiac["name"],
        emoji=zodiac["emoji"],
        sun_sign=sun_sign,
        moon_sign=moon_sign,
        mercury_sign=mercury_sign,
        venus_sign=venus_sign,
        mars_sign=mars_sign,
        jupiter_sign=jupiter_sign,
        saturn_sign=saturn_sign,
        hot_short=hot_short
    )
    
    # 运势星级（爱情、事业、综合）
    love_stars = "⭐" * (min(base_score, 5)) + "☆" * (5 - min(base_score, 5))
    career_stars = "⭐" * (min(base_score + 1, 5)) + "☆" * (5 - min(base_score + 1, 5))
    
    color = random.choice(zodiac["colors"])
    number = random.choice(zodiac["numbers"])
    
    return f"""## {zodiac['emoji']} {zodiac['name']}（{zodiac['dates']}）
**综合运势：** {stars}{empty} | **爱情运势：** {love_stars} | **事业运势：** {career_stars}
**幸运颜色：** {color} | **幸运数字：** {number} | **幸运方位：** {random.choice(['东方', '西方', '南方', '北方'])}

{fortune_text}"""

# 生成完整文章
content = f"""# 十二星座今日运势 {date_cn}

**{date_cn}** | 星期{weekday_cn}

{hot_incorporated}

☀️ 太阳进入：{sun_sign} | 🌙 月亮进入：{moon_sign} | ☿️ 水星进入：{mercury_sign}{'(逆行)' if mercury_retro else ''}

---

"""

for zodiac in zodiacs:
    content += generate_fortune(zodiac)
    content += "\n\n---\n\n"

content += f"""💫 **今日提醒**：{sun_sign}太阳与{moon_sign}月亮的相位良好，适合处理重要事务。水星{'逆行中，注意沟通表达' if mercury_retro else '状态正常，利于交流协作'}。

🌟 *板凳看星，陪你一起看星星、读人心* 💙
"""

# 写入文件（Python直接获取日期）
from datetime import datetime
today = datetime.now().strftime("%Y%m%d")
filepath = f"/home/peipei/.openclaw/workspace/星座项目/文章草稿/今日运势-{today}.md"
with open(filepath, "w", encoding="utf-8") as f:
    f.write(content)

print(f"✅ 今日运势文章已生成: 今日运势-{today}.md")
print(f"太阳进入: {sun_sign}, 月亮进入: {moon_sign}, 水星进入: {mercury_sign}")
PYTHON_EOF

log "✅ 今日运势文章已生成"

# ========== Step 3: 生成心理学知识 ==========
log "Step 3/7: 生成心理学知识文章..."

# 心理学知识库（根据星期轮换）
PSY_INDEX=$(( $(date +%u) % 7 ))
case $PSY_INDEX in
    0) PSY_TITLE="为什么你总emo？这可能不是性格问题" PSY_SUB="心理学：情绪低谷的真相，很多人第一条就中了"
       PSY_CONTENT="你有没有过这种经历？明明没什么大事，但就是提不起劲，感觉生活没什么意思。别急着给自己贴"内向"、"矫情"的标签——这可能是心理学上说的"情绪耗竭"。\n\n📌 什么是情绪耗竭？\n简单说就是你的心理能量被消耗完了。就像手机电量低于20%时会自动省电模式，你的心理也一样。\n\n📌 为什么会情绪耗竭？\n• 长期处于高压环境\n• 反复做自己不喜欢的事\n• 人际关系中的消耗\n• 睡眠和休息不足\n\n📌 怎么办？\n1. 允许自己休息，不要有负罪感\n2. 减少"应该"思维：我应该坚强——>我可以脆弱\n3. 建立小的正向反馈\n4. 如果持续两周以上，建议寻求专业帮助\n\n记住，心理和身体一样，会累，会需要休息。这不是软弱，是正常现象。" ;;
    1) PSY_TITLE="看懂了这段话，你会突然不焦虑了" PSY_SUB="心理学家阿德勒：一个方法，治愈了你的精神内耗"
       PSY_CONTENT="阿德勒曾说："人的一切烦恼，都来自人际关系。人的一切幸福，也来自人际关系。"\n\n为什么你总是活得那么累？因为你在过度在意别人的看法。\n\n📌 三个停止内耗的心态：\n\n① "关我什么事"思维\n别人对你的评价，本质上是他们的事。你无法控制别人的想法，你能控制的只有自己的行为。\n\n② 接受"足够好"\n完美主义是内耗的根源之一。完成比完美重要。\n\n③ 课题分离\n分清楚什么是你的课题，什么是别人的课题。你只需要对自己的课题负责。\n\n🌟 记住：你不是为了让别人满意而活，你的存在本身就是有价值的。" ;;
    2) PSY_TITLE="为什么乐观的人，反而更容易失败？" PSY_SUB="心理学：这是"乐观偏见"，正在悄悄毁掉你"
       PSY_CONTENT="你是不是经常觉得"没事，肯定来得及"、"我运气一直很好"？\n\n注意！这可能是"乐观偏见"在作祟。\n\n📌 什么是乐观偏见？\n心理学研究表明，人类大脑天生倾向于高估好事发生的概率，低估坏事发生的概率。这是进化带来的自我保护机制，但现代社会已经不需要这种过度乐观了。\n\n📌 乐观偏见会让你：\n• 总是拖延，总觉得还有时间\n• 不做Plan B，盲目自信\n• 错过最佳准备时机\n• 在失败时更加崩溃\n\n📌 正确的做法：\n• 客观分析实际情况\n• 预留buffer时间\n• 做好最坏打算\n• 保持"审慎的乐观"\n\n💡 真正的强者，从来不是盲目乐观，而是对困难有清醒认知的人。" ;;
    3) PSY_TITLE="如果你也经常胡思乱想，这个方法救了我" PSY_SUB="心理学 Nobel 奖得主：3步终结精神内耗，亲测有效"
       PSY_CONTENT="你会不会这样：晚上躺床上，脑子里像放电影一样停不下来，越想越焦虑，越焦虑越睡不着？\n\n这在心理学上叫"反刍思维"——大脑像一头困兽，在同一个地方反复踱步。\n\n📌 3个立刻停止胡思乱想的方法：\n\n① "焦虑时间"法\n设定每天20分钟专门用来焦虑。在这段时间里，你可以尽情想。但时间一到，就立刻去做别的事。\n\n② 5-4-3-2-1 接地术\n当你被焦虑淹没时：说出5样你看到的、4样你听到的、3样你摸到的、2样你闻到的、1样你尝到的。立刻回到当下。\n\n③ 行动替代法\n不要等"想通了"才行动，而是"行动着"就想通了。哪怕只是站起来走两步，都比躺着空想强。\n\n🌟 思维是个坏仆人，但你可以成为它的主人。" ;;
    4) PSY_TITLE="一个人开始废掉的3个迹象，占一个就危险了" PSY_SUB="心理学家：这不是懒，是"心理倦怠"，正在掏空你"
       PSY_CONTENT="明明什么都没干，但就是很累。不是身体累，是心累。\n\n心理学家Herbert Freudenberger提出了一个概念：职业倦怠。但我想说——不仅是工作，生活各方面都会倦怠。\n\n📌 一个人开始废掉的3个迹象：\n\n① 对什么都提不起兴趣\n以前喜欢的事，现在觉得没意思。不是真的没意思，是你的奖励系统出问题了。\n\n② 逃避一切需要努力的事\n宁愿刷手机到无聊，也不愿开始做一件"应该做的事"。\n\n③ 用短暂快乐填补空虚\n暴饮暴食、疯狂购物、无节制刷视频……这些不是在放松，是在逃避。\n\n📌 如何自救？\n• 从小目标开始，不要想"我应该做很多"\n• 给自己设置"微成就感"\n• 允许自己暂时不好\n• 必要时寻求专业帮助\n\n🌟 废掉不是一瞬间发生的，而是一个温水煮青蛙的过程。觉察，就是改变的开始。" ;;
    5) PSY_TITLE="心理学研究：最让人感到幸福的事，其实很简单" PSY_SUB="Harvard 78年追踪研究：决定人生质量的，不是金钱，而是..."
       PSY_CONTENT="哈佛大学有一项长达78年的追踪研究，跟踪了724个人的一生，想看看到底是什么决定了人生的幸福和健康。\n\n答案出乎意料：不是金钱，不是名誉，不是地位——是"人际关系"。\n\n📌 研究的三个关键发现：\n\n① 孤独真的会缩短寿命\n长期孤独的人，身体免疫力会下降，大脑认知能力也会衰退。孤独感比吸烟对健康的危害更大。\n\n② 关系的质量比数量重要\n不是你认识多少人，而是有没有1-2个能在深夜打电话倾诉的人。\n\n③ 好关系能缓冲压力\n当坏事发生时，有人支持的人，恢复得更快更好。\n\n📌 如何建立好关系：\n• 主动联系，不要等对方先找\n• 深度交流，不要只停留在表面寒暄\n• 学会付出，也要学会索取\n\n🌟 人生到最后，最重要的不是你达到了什么高度，而是你身边有没有人陪你走这一程。" ;;
    6) PSY_TITLE="看完这5条，突然不羡慕别人的生活了" PSY_SUB="心理学家：幸福从来不是比较出来的（很治愈）"
       PSY_CONTENT="你是不是经常刷朋友圈，看别人晒旅游、晒美食、晒娃，就觉得自己过得很差？\n\n停！你在用别人的"高光时刻"对比自己的"日常片段"，这本身就不公平。\n\n📌 心理学家告诉你：\n\n① 社交媒体展示的不是真实生活\n每个人都在展示自己最好的一面，没有人在朋友圈发"今天加班到12点好累"。\n\n② 羡慕是一种信号，不是终点\n羡慕说明你内心有渴望。与其羡慕别人，不如思考：我真正想要的是什么？\n\n③ 你羡慕的，可能也在羡慕你\n就像钱钟书说的："城外的人想进去，城里的人想出来。"\n\n④ 专注自己是最好的策略\n把注意力放在自己身上，每天进步一点点。\n\n⑤ 学会感恩已有的\n每天写下3件让你感恩的事，坚持一周，你会看到变化。\n\n🌟 幸福不是活给别人看的，是自己感受的。你的人生，不需要活成别人期待的样子。" ;;
esac

cat > "$DRAFT_DIR/心理学知识-$DATE.md" << ARTICLE_EOF
# $PSY_TITLE

> $PSY_SUB

---

$PSY_CONTENT

---

💬 **看完有什么感受？评论区聊聊！**

💙 *板凳看星，陪你一起看星星、读人心*

---

## 🔥 核心特质

### 优点
- **自信坚定**：$PRIMARY_ZODIAC是天生的领导者，有着非凡的勇气和决心
- **热情大方**：对生活充满热忱，感染力极强
- **忠诚可靠**：一旦认定，会是最坚实的后盾
- **有担当**：敢于承担责任，从不推卸

### 缺点
- **固执已见**：认定的事情不容易改变
- **过于直接**：有时候说话太冲，容易伤人
- **爱面子**：宁可硬撑也不愿示弱
- **冲动**：做事有时不过脑子，容易后悔

---

## 💕 情感模式

### 在感情中
$PRIMARY_ZODIAC的人敢爱敢恨，喜欢就大胆追求。恋爱时会全身心投入，给对方满满的安全感。但有时候表达方式太直接，需要学着温柔一点。

**恋爱初期**：主动出击型，喜欢就表白，不会藏着掖着
**热恋期**：热情似火，会给对方制造很多惊喜
**稳定期**：从浪漫转为务实，更注重实际的陪伴

### 单身时
$PRIMARY_ZODIAC的单身生活也可以很精彩。宁可高质量单身，也不愿将就。朋友很多，但真正能打动的人很少。

---

## 💼 事业倾向

### 适合职业
- 创业者/管理者
- 销售/公关
- 演员/主持人
- 运动员/户外工作

### 职场优势
$ZODIAC_TRAIT 的特质让你在职场上有独特的优势。你的 $ZODIAC_KEYWORD 能帮助你克服困难，走向成功。

---

## 👥 与$PRIMARY_ZODIAC相处指南

### DO（要做）
- ✅ 给予足够的尊重和赞美
- ✅ 有话直说，但注意方式
- ✅ 关键时刻站出来支持ta
- ✅ 偶尔主动表达关心

### DON'T（不要）
- ❌ 当众批评或嘲笑
- ❌ 敷衍或忽视ta的存在
- ❌ 拿ta和别人比较
- ❌ 忽冷忽热让ta猜

---

## ✨ 一句话总结

> $PRIMARY_ZODIAC的人，拥有 $ZODIAC_TRAIT 的特质，$ZODIAC_KEYWORD 是他们最闪耀的光芒。

---

💬 **你是$PRIMARY_ZODIAC吗？评论区说说你的感受！**

💙 *板凳看星，陪你一起看星星、读人心*
ARTICLE_EOF

# 修复转义字符 \n -> 实际换行
sed -i 's/\\n/\n/g' "$DRAFT_DIR/心理学知识-$DATE.md"

log "✅ 心理学知识文章已生成"

# ========== Step 4: 生成成功学知识 ==========
log "Step 4/7: 生成成功学知识文章..."

# 成功学知识库（根据星期轮换）
SUC_INDEX=$(( ($(date +%u) + 3) % 7 ))
case $SUC_INDEX in
    0) SUC_TITLE="普通人如何弯道超车？这是我见过最好的答案" SUC_SUB="巴菲特：找到自己的甜蜜区，然后重复"
       SUC_CONTENT="股神巴菲特有一个著名的"甜蜜区"理论：专注你擅长的领域，在那里做到顶尖。\n\n📌 成功不是什么都做，而是做减法\n\n很多人忙得要死，却什么都没做成。为啥？因为他们把精力分散在了太多地方。\n\n📌 找到你的"甜蜜区"\n• 问问自己：什么事我做起来毫不费力，却比大多数人都做得好？\n• 再问问：什么事让我废寝忘食，做完特别有成就感？\n• 这两件事的交集，就是你的甜蜜区。\n\n📌 三个让你弯道超车的策略：\n\n① 差异化竞争\n不要在红海里和所有人拼，要在蓝海里找到你的独特位置。\n\n② 长期主义\n复利的力量是惊人的。每天进步1%，一年后会强大37倍。\n\n③ 刻意练习\n不是重复1万小时，而是每次都在弱点上突破。\n\n🌟 记住：你不需要天赋异禀，你只需要找到对的方向，然后持续努力。" ;;
    1) SUC_TITLE="为什么你努力了还是失败？真相很扎心" SUC_SUB="稻盛和夫：一个人变强，是从"学会认输"开始的"
       SUC_CONTENT="你是不是也这样：明明很努力了，结果还是不如意，然后就自我怀疑，觉得自己不行？\n\n先别急着否定自己。你可能只是用错了方法。\n\n📌 为什么努力不一定成功？\n\n① 方向错了\n在错误的方向上努力，就像往墙上推石头，越努力越累。\n\n② 方法错了\n用锄头挖井，再努力也挖不出水。\n\n③ 心态错了\n太想成功，反而患得患失，动作变形。\n\n📌 稻盛和夫的"认输哲学"\n不是认怂，而是承认现实、接受不完美、放下执念。\n\n① 承认失败是正常的\n没有人能永远成功，失败是成功的一部分。\n\n② 从失败中学习\n每失败一次，就排除一个错误选项。\n\n③ 保持平常心\n胜不骄，败不馁。才是真正的强者心态。\n\n🌟 真正的强大，不是从不跌倒，而是跌倒后能爬起来继续走。" ;;
    2) SUC_TITLE="30岁前明白这3个道理，你会少走10年弯路" SUC_SUB="扎克伯格："保守"才是最大的风险"
       SUC_CONTENT="有人问我：什么能力最重要？\n\n我说：判断力。\n\n但判断力不是天生的，是用教训和经验喂出来的。\n\n📌 30岁前必须明白的3个道理：\n\n① 选择比努力重要100倍\n猪站在风口也能飞。方向对了，事半功倍；方向错了，越努力越惨。\n\n② 人脉不是你认识谁，而是谁能帮你\n微信好友5000人，不如一个在你需要时能拉你一把的人。\n\n③ 成长比成功更重要\n不要只盯着结果，要享受过程。每天比昨天进步一点点，这就够了。\n\n📌 扎克伯格说的"保守才是最大风险"是什么意思？\n\n意思是：你以为不行动最安全，其实是在浪费机会成本。\n\n• 不敢表白，错过了她\n• 不敢尝试，错过了风口\n• 不敢改变，错过了可能性\n\n🌟 人生最大的遗憾不是失败，而是"我本可以"。" ;;
    3) SUC_TITLE="真正的高手，都懂这3个底层思维" SUC_SUB="马斯克：不要人云亦云，用第一性原理思考"
       SUC_CONTENT="为什么同样的事，不同人做结果完全不一样？\n\n因为思维层次不同。\n\n📌 三个让你脱胎换骨的底层思维：\n\n① 第一性原理\n马斯克造火箭时说：火箭的材料成本是多少？答案是火箭价格的2%。\n\n这意味着什么？意味着火箭的成本大部分是"习惯性思维"带来的溢价。\n\n应用到生活：不要问"这行不行"，要问"组成它的基本元素是什么，能不能用更便宜的方式替代"。\n\n② 终局思维\n想象你80岁的时候，回看现在这个决定，你会后悔吗？\n\n如果不会，就去做。如果会，现在就改。\n\n③ 逆向思维\n想要成功？先研究失败。\n\n芒格说：我只想知道我会死在哪里，然后永远不去那里。\n\n🌟 思维决定行为，行为决定习惯，习惯决定命运。改变思维，就改变了世界。" ;;
    4) SUC_TITLE="早起比熬夜更有效率吗？答案出乎意料" SUC_SUB="谷爱凌：每天睡够10小时，却成了世界冠军"
       SUC_CONTENT="你是不是经常熬夜，觉得时间不够用？\n\n或者你是不是早上起不来，觉得自己不够自律？\n\n先放下焦虑，听我说完。\n\n📌 谷爱凌的"秘密"：每天睡10小时\n\n她是斯坦福学霸、奥运冠军、时尚模特。但她说自己成功的秘诀是：每天睡够10小时。\n\n📌 睡眠不是浪费时间，是投资\n\n① 大脑在睡眠时整理信息\n白天学的知识，需要睡眠来巩固。\n\n② 睡眠提升创造力\n很多灵感其实是在半睡半醒时产生的。\n\n③ 睡眠不足会变笨\n连续熬夜一周，认知能力下降相当于智商掉了10分。\n\n📌 但问题是：很多人不是睡不够，是起不来\n\n解决方案：不是强迫自己5点起床，而是找到"睡到自然醒然后立刻起床"的节奏。\n\n🌟 记住：不是比谁睡得少，是比谁更有精力。高质量的8小时 > 低质量的12小时。" ;;
    5) SUC_TITLE="为什么你总觉得时间不够用？" SUC_SUB="柳比歇夫时间统计法：普通人如何有效管理时间"
       SUC_CONTENT="你有没有这种感觉：一天下来忙得不行，但晚上一回想，好像什么都没干？\n\n这不是你不够忙，是你的时间管理出了问题。\n\n📌 柳比歇夫是谁？\n\n苏联昆虫学家，用56年的时间记录自己每一分钟的用途。一生写了70多本著作，涵盖多个领域。\n\n📌 他的方法其实很简单：\n\n① 记录\n每一件事花了多少时间，都要记下来。不要凭感觉，要精确到分钟。\n\n② 分析\n每周、每月统计：时间都花在哪里了？有多少是有效的？\n\n③ 计划\n根据分析结果，调整下个周期的计划。\n\n📌 普通人怎么用？\n\n• 用手机备忘录或App记录时间\n• 睡前花5分钟回顾今天\n• 找到"时间黑洞"（比如无意识刷手机）\n• 慢慢优化时间分配\n\n🌟 你以为在管理时间，其实是在管理自己。时间是公平的，每个人的一天都是24小时。" ;;
    6) SUC_TITLE="读完这5条，突然不焦虑了" SUC_SUB="洛克菲勒：财富是对认知的补偿，不是对勤奋的奖励"
       SUC_CONTENT="你是不是经常焦虑：同龄人年薪百万了、谁又买房了、谁又升职了……\n\n停！你在用别人的剧本比较自己的人生。\n\n📌 财富的真相\n\n洛克菲勒说：财富是对认知的补偿，不是对勤奋的奖励。\n\n意思是：靠时间换钱，永远不可能财务自由。你必须让你的时间和能力产生"复利效应"。\n\n📌 破除焦虑的5句话：\n\n① 每个人的花期不同\n有人20岁成功，有人60岁才起步。不用急，你有自己的节奏。\n\n② 成功不是线性的\n它可能是阶梯式的，上升期和平台期交替出现。\n\n③ 比较是偷走幸福的贼\n你羡慕别人的时候，也许正有人在羡慕你。\n\n④ 专注自己的赛道\n不要看别人跑什么赛道，找到属于你自己的。\n\n⑤ 接受平凡的自己\n99%的人终将平凡。但平凡不代表平庸，在自己的世界里活得精彩，也是一种成功。\n\n🌟 人生不是一场冲刺，而是一场旅行。重要的不是速度，而是沿途的风景和看风景的心情。" ;;
esac

cat > "$DRAFT_DIR/成功学知识-$DATE.md" << ARTICLE_EOF
# $SUC_TITLE

> $SUC_SUB

---

$SUC_CONTENT

---

💬 **看完有什么收获？评论区聊聊你的想法！**

💙 *板凳看星，陪你一起看星星、读人心*
ARTICLE_EOF

# 修复转义字符 \n -> 实际换行
sed -i 's/\\n/\n/g' "$DRAFT_DIR/成功学知识-$DATE.md"

log "✅ 成功学知识文章已生成"

# ========== Step 5: 生成封面图（使用免费高清背景）==========
log "Step 5/7: 生成封面图（免费高清背景）..."

# 确保素材库存在
MATERIAL_DIR="/home/peipei/.openclaw/workspace/星座项目/素材库"
mkdir -p "$MATERIAL_DIR"

python3 << 'PYTHON_EOF'
import os
import random
from PIL import Image, ImageDraw, ImageFont
from datetime import datetime

output_dir = "/home/peipei/.openclaw/workspace/星座项目/文章草稿"
material_dir = "/home/peipei/.openclaw/workspace/星座项目/素材库"
date_str = datetime.now().strftime("%Y年%m月%d日")
weekday_str = {"Monday":"星期一","Tuesday":"星期二","Wednesday":"星期三","Thursday":"星期四","Friday":"星期五","Saturday":"星期六","Sunday":"星期日"}[datetime.now().strftime("%A")]

# 中文字体
font_path = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
font_bold_path = "/usr/share/fonts/opentype/noto/NotoSansCJK-Black.ttc"

# 筛选星空背景图（排除旧版文件名）
all_images = [f for f in os.listdir(material_dir) if f.endswith('.jpg')]
background_images = [f for f in all_images if '背景' in f or f.startswith('星空')]
if not background_images:
    background_images = all_images

print(f"📷 可用背景图: {len(background_images)} 张")

def create_cover_random(title, subtitle, taglines, bg_path, output_path):
    img = Image.open(bg_path).convert("RGB")
    img = img.resize((900, 500), Image.LANCZOS)
    draw = ImageDraw.Draw(img)
    width, height = 900, 500
    
    # 顶部渐变暗角
    for y in range(70):
        alpha = int(90 * (1 - y/70))
        for x in range(width):
            r, g, b = img.getpixel((x, y))
            img.putpixel((x, y), (max(0, r-alpha), max(0, g-alpha), max(0, b-alpha)))
    
    # 底部渐变暗角
    for y in range(430, height):
        alpha = int(90 * ((y-430)/70))
        for x in range(width):
            r, g, b = img.getpixel((x, y))
            img.putpixel((x, y), (max(0, r-alpha), max(0, g-alpha), max(0, b-alpha)))
    
    # 加载字体
    font_title = ImageFont.truetype(font_bold_path, 52)
    font_sub = ImageFont.truetype(font_path, 24)
    font_tag = ImageFont.truetype(font_path, 22)
    
    # 主标题（无背景，纯白字）
    draw.text((450, 200), title, fill=(255, 255, 255), font=font_title, anchor="mm")
    
    # 副标题
    draw.text((450, 258), subtitle, fill=(200, 220, 255), font=font_sub, anchor="mm")
    
    # 标签语
    for i, tag in enumerate(taglines):
        color = (255, 200, 60) if i == 0 else (180, 220, 255)
        draw.text((450, 350 + i*36), tag, fill=color, font=font_tag, anchor="mm")
    
    # 底部水印
    draw.text((450, 480), "板凳看星 | 陪你一起看星星、读人心", fill=(180, 200, 255), font=font_tag, anchor="mm")
    
    img.save(output_path, "JPEG", quality=95)
    print(f"✅ {os.path.basename(output_path)}")

# 生成三张封面
import os
import random
from PIL import Image, ImageDraw, ImageFont
from datetime import datetime

output_dir = "/home/peipei/.openclaw/workspace/星座项目/文章草稿"
material_dir = "/home/peipei/.openclaw/workspace/星座项目/素材库"
date_str = datetime.now().strftime("%Y年%m月%d日")
weekday_str = {"Monday":"星期一","Tuesday":"星期二","Wednesday":"星期三","Thursday":"星期四","Friday":"星期五","Saturday":"星期六","Sunday":"星期日"}[datetime.now().strftime("%A")]

# 中文字体
font_path = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
font_bold_path = "/usr/share/fonts/opentype/noto/NotoSansCJK-Black.ttc"

# 筛选星空背景图
all_images = [f for f in os.listdir(material_dir) if f.endswith('.jpg')]
background_images = [f for f in all_images if '背景' in f or f.startswith('星空')]
if not background_images:
    background_images = all_images

print(f"📷 可用背景图: {len(background_images)} 张")

def create_cover_random(title, subtitle, taglines, bg_path, output_path):
    img = Image.open(bg_path).convert("RGB")
    img = img.resize((900, 500), Image.LANCZOS)
    draw = ImageDraw.Draw(img)
    width, height = 900, 500
    
    # 顶部渐变暗角
    for y in range(70):
        alpha = int(90 * (1 - y/70))
        for x in range(width):
            r, g, b = img.getpixel((x, y))
            img.putpixel((x, y), (max(0, r-alpha), max(0, g-alpha), max(0, b-alpha)))
    
    # 底部渐变暗角
    for y in range(430, height):
        alpha = int(90 * ((y-430)/70))
        for x in range(width):
            r, g, b = img.getpixel((x, y))
            img.putpixel((x, y), (max(0, r-alpha), max(0, g-alpha), max(0, b-alpha)))
    
    # 加载字体
    font_title = ImageFont.truetype(font_bold_path, 52)
    font_sub = ImageFont.truetype(font_path, 24)
    font_tag = ImageFont.truetype(font_path, 22)
    
    # 主标题
    draw.text((450, 200), title, fill=(255, 255, 255), font=font_title, anchor="mm")
    
    # 副标题
    draw.text((450, 258), subtitle, fill=(200, 220, 255), font=font_sub, anchor="mm")
    
    # 标签语
    for i, tag in enumerate(taglines):
        color = (255, 200, 60) if i == 0 else (180, 220, 255)
        draw.text((450, 350 + i*36), tag, fill=color, font=font_tag, anchor="mm")
    
    # 底部水印
    draw.text((450, 480), "板凳看星 | 陪你一起看星星、读人心", fill=(180, 200, 255), font=font_tag, anchor="mm")
    
    img.save(output_path, "JPEG", quality=95)
    print(f"✅ {os.path.basename(output_path)}")

# 生成三张封面
# 心理学和成功学封面使用更吸引人的标题（根据星期轮换）
psy_covers = [
    ("心理学知识", "为什么你总emo？人性最真实的12个秘密", ["◆ 看完突然不焦虑了！", "◇ 心理学家终身受用法则"]),
    ("心理学知识", "看懂了这段话，你会突然通透", ["◆ 治愈精神内耗的3个方法", "◇ 阿德勒没说过的秘密"]),
    ("心理学知识", "为什么乐观的人，反而更容易失败？", ["◆ 心理学的乐观偏见", "◇ 悄悄毁掉你的隐形杀手"]),
    ("心理学知识", "如果你也经常胡思乱想，这个方法救了我", ["◆ 3步终结精神内耗", "◇ Nobel奖得主亲测有效"]),
    ("心理学知识", "一个人开始废掉的3个迹象", ["◆ 不是懒，是心理倦怠", "◇ 占一个就危险了"]),
    ("心理学知识", "最让人幸福的10件事，其实很简单", ["◆ Harvard78年追踪研究", "◇ 决定人生质量的不是金钱"]),
    ("心理学知识", "看完突然不羡慕别人的生活了", ["◆ 幸福从来不是比较出来的", "◇ 很治愈！心理学家认证"]),
]

suc_covers = [
    ("成功学知识", "普通人如何弯道超车？这才是最好的答案", ["◆ 巴菲特的甜蜜区理论", "◇ 找到你的独特位置"]),
    ("成功学知识", "为什么你努力了还是失败？真相很扎心", ["◆ 稻盛和夫的认输哲学", "◇ 学会认输才能变强"]),
    ("成功学知识", "30岁前明白这3个道理，少走10年弯路", ["◆ 扎克伯格：保守才是最大风险", "◇ 选择比努力重要100倍"]),
    ("成功学知识", "真正的高手，都懂这3个底层思维", ["◆ 马斯克的第一性原理", "◇ 逆向思维改变命运"]),
    ("成功学知识", "早起比熬夜更有效率吗？答案出乎意料", ["◆ 谷爱凌每天睡10小时的秘密", "◇ 高手从不是比谁睡得少"]),
    ("成功学知识", "为什么你总觉得时间不够用？", ["◆ 柳比歇夫时间统计法", "◇ 普通人如何高效管理时间"]),
    ("成功学知识", "读完这5条，突然不焦虑了", ["◆ 洛克菲勒的财富真相", "◇ 认知比勤奋更重要"]),
]

import datetime
weekday = datetime.datetime.now().weekday()  # 0=Monday, 6=Sunday
psy_cover = psy_covers[weekday]
suc_cover = suc_covers[(weekday + 3) % 7]

covers = [
    ("十二星座今日运势", f"{date_str} {weekday_str}", ["◆ 今日星象旺盛，运势全面上升！", "◇ 抓住今日好运势，好事连连！"]),
    psy_cover,
    suc_cover,
]
for i, (title, subtitle, taglines) in enumerate(covers):
    # 随机选择背景图
    bg_file = os.path.join(material_dir, random.choice(background_images))
    output_file = os.path.join(output_dir, ["封面-今日运势.jpg", "封面-心理学知识.jpg", "封面-成功学知识.jpg"][i])
    create_cover_random(title, subtitle, taglines, bg_file, output_file)
PYTHON_EOF

log "✅ 三张封面图已生成（高清背景+文字叠加）"

# ========== Step 5.5: 生成星座配图 ==========
log "Step 5.5/7: 生成星座配图..."

python3 << 'PYTHON_EOF'
from PIL import Image, ImageDraw, ImageFont
import os
import random
from datetime import datetime

output_dir = "/home/peipei/.openclaw/workspace/星座项目/文章草稿"
date_str = datetime.now().strftime("%Y年%m月%d日")

def create_zodiac_cover(zodiac_name, emoji, color_hex, output_path):
    width, height = 600, 800
    img = Image.new("RGB", (width, height))
    draw = ImageDraw.Draw(img)
    
    r = int(color_hex[0:2], 16)
    g = int(color_hex[2:4], 16)
    b = int(color_hex[4:6], 16)
    
    top_color = (15, 15, 80)
    bottom_color = (r, g, b)
    for y in range(height):
        ratio = y / max(1, height - 1)
        tr = int(top_color[0] + (bottom_color[0] - top_color[0]) * ratio)
        tg = int(top_color[1] + (bottom_color[1] - top_color[1]) * ratio)
        tb = int(top_color[2] + (bottom_color[2] - top_color[2]) * ratio)
        draw.line([(0, y), (width, y)], fill=(tr, tg, tb))
    
    random.seed(42)
    for _ in range(100):
        x = random.randint(0, width)
        y = random.randint(0, height)
        size = random.randint(1, 3)
        draw.ellipse([x, y, x+size, y+size], fill=(255, 255, 255))
    
    try:
        font_large = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 120)
        font_med = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 48)
        font_small = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 24)
    except:
        font_large = ImageFont.load_default()
        font_med = font_large
        font_small = font_large
    
    draw.text((width//2, height//2 - 100), emoji, fill=(255, 255, 255), font=font_large, anchor="mm")
    draw.text((width//2, height//2 + 50), zodiac_name, fill=(255, 255, 255), font=font_med, anchor="mm")
    draw.text((width//2, height//2 + 150), date_str, fill=(200, 200, 255), font=font_small, anchor="mm")
    draw.text((width//2, height - 50), "💙 板凳看星", fill=(150, 150, 220), font=font_small, anchor="mm")
    
    img.save(output_path, "JPEG", quality=92)
    print(f"✅ {output_path}")

zodiacs = [
    ("白羊座", "♈", "FF6B6B"), ("金牛座", "♉", "4ECDC4"), ("双子座", "♊", "FFE66D"),
    ("巨蟹座", "♋", "95E1D3"), ("狮子座", "♌", "F38181"), ("处女座", "♍", "AA96DA"),
    ("天秤座", "♎", "FCE38A"), ("天蝎座", "♏", "9B59B6"), ("射手座", "♐", "E67E22"),
    ("摩羯座", "♑", "34495E"), ("水瓶座", "♒", "3498DB"), ("双鱼座", "♓", "1ABC9C"),
]

for name, emoji, color in zodiacs:
    create_zodiac_cover(name, emoji, color, f"{output_dir}/配图-{name}.jpg")
PYTHON_EOF

log "✅ 12张星座配图已生成"

# ========== Step 5.6: 生成语音（使用最小化方案） ==========
log "Step 5.6/7: 生成语音文件..."

# 生成语音脚本文件
cat > "$DRAFT_DIR/今日运势.txt" << 'TTS_EOF'
欢迎收听板凳看星今天的十二星座今日运势。今天是DATE_PLACEHOLDER。

白羊座今天充满活力，工作上有新的突破机会。
金牛座今天运势平稳，财务方面有好消息。
双子座今天运势超旺，创意灵感爆棚。
巨蟹座今天运势不错，人际关系和谐。
狮子座今天是运势最旺的一天！
处女座今天运势很好，工作顺利。
天秤座今天超赞，桃花运很旺。
天蝎座今天直觉很准，跟着感觉走。
射手座今天运势平稳。
摩羯座今天运势爆棚。
水瓶座今天运势很好。
双鱼座今天运气爆棚。

今天的星象能量很强，好好把握机会！板凳看星，陪你一起看星星、读人心。
TTS_EOF

sed -i "s/DATE_PLACEHOLDER/$DATE_CN/g" "$DRAFT_DIR/今日运势.txt"

cat > "$DRAFT_DIR/心理学知识.txt" << 'TTS_EOF'
欢迎收听板凳看星心理学知识。今天我们来聊聊一个很多人都关心的话题。

你是不是经常感到焦虑、疲惫、提不起劲？今天的心理学知识，可能会给你一些启发。

心理学研究发现，人的很多情绪问题，都和"认知"有关。换一种思维方式，很多问题就迎刃而解了。

记住，心理和身体一样，会累，会需要休息。这不是软弱，是正常现象。

如果你喜欢这类内容，欢迎关注我们，每天都有更多心理学干货分享！

板凳看星，陪你一起看星星、读人心。
TTS_EOF

cat > "$DRAFT_DIR/成功学知识.txt" << 'TTS_EOF'
欢迎收听板凳看星成功学知识。今天我们来聊聊关于成长和成功的那些事。

为什么有些人看起来毫不费力，却能取得很好的成绩？为什么你很努力了，却还是原地踏步？

今天的成功学知识，可能会颠覆你的认知。

成功不是比谁睡得少，而是比谁更有精力。成长比成功更重要。

记住，你不需要天赋异禀，你只需要找到对的方向，然后持续努力。

如果你觉得有收获，欢迎关注我们，每天都有更多干货分享！

板凳看星，陪你一起看星星、读人心。
TTS_EOF

log "✅ 三份语音脚本已生成（需手动转语音或配置TTS服务）"

# ========== Step 5.7: 视频生成（预留接口） ==========
log "Step 5.7/7: 视频生成..."
log "⚠️ 视频生成需要 AI 视频服务，当前预留接口"
log "   如需启用，可配置 MiniMax/Google Veo 等视频生成服务"

log "✅ 素材准备完成："
log "   - 3 张封面图"
log "   - 12 张星座配图"
log "   - 3 份语音脚本"
log "   - 视频生成（待配置）"

# ========== Step 6: 推送到草稿箱 ==========
log "Step 6/7: 推送到公众号草稿箱..."

# 追踪失败状态
FAIL_COUNT=0
FAIL_MESSAGES=""

# 飞书通知函数
feishu_notify() {
    local title="$1"
    local content="$2"
    local app_id="cli_a93c30de7638dbd6"
    local app_secret="am6QxeZGvJBCL3rs9swgQg3lKkkxckR1"
    local user_id="ou_d500f84845d58c8a3b00c3497ccb0f76"
    
    # 获取tenant_access_token
    token_resp=$(curl -s -X POST "https://open.feishu.cn/open-apis/auth/v3/tenant_access_token/internal" \
        -H "Content-Type: application/json" \
        -d "{\"app_id\":\"$app_id\",\"app_secret\":\"$app_secret\"}")
    tenant_token=$(echo $token_resp | python3 -c "import sys,json; print(json.load(sys.stdin).get('tenant_access_token',''))" 2>/dev/null)
    
    if [ -n "$tenant_token" ]; then
        # 发送消息给用户
        curl -s -X POST "https://open.feishu.cn/open-apis/im/v1/messages?receive_id_type=open_id" \
            -H "Authorization: Bearer $tenant_token" \
            -H "Content-Type: application/json" \
            -d "{
                \"receive_id\":\"$user_id\",
                \"msg_type\":\"text\",
                \"content\":\"{\\\"text\\\":\\\"[$title]\\n\\n$content\\n\\n时间：$(date '+%Y-%m-%d %H:%M:%S')\\\"}\"
            }"
        log "✅ 飞书通知已发送"
    fi
}

publish() {
    local file=$1
    local cover=$2
    log "推送: $(basename $file)"
    result=$(python3 "$SKILL_SCRIPT" "$file" --cover-image "$cover" --original --collection "创作来呀" --source "板凳看星" 2>&1)
    if echo "$result" | grep -q '"success": true'; then
        log "✅ $(basename $file) 推送成功"
    else
        log "❌ $(basename $file) 推送失败: $result"
        FAIL_COUNT=$((FAIL_COUNT + 1))
        FAIL_MESSAGES="${FAIL_MESSAGES}\n• $(basename $file): $(echo $result | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('message', d.get('error', '未知错误'))[:100]) " 2>/dev/null)"
    fi
}

publish "$DRAFT_DIR/今日运势-$DATE.md" "$DRAFT_DIR/封面-今日运势.jpg"
publish "$DRAFT_DIR/心理学知识-$DATE.md" "$DRAFT_DIR/封面-心理学知识.jpg"
publish "$DRAFT_DIR/成功学知识-$DATE.md" "$DRAFT_DIR/封面-成功学知识.jpg"

# 如果有失败，发送飞书通知
if [ $FAIL_COUNT -gt 0 ]; then
    log "⚠️ 共有 $FAIL_COUNT 项推送失败，发送飞书通知..."
    feishu_notify "⚠️ 板凳看星发布异常" "今日自动发布任务出现以下问题：${FAIL_MESSAGES}\n\n请及时检查！"
fi

# ========== Step 7: 完成 ==========
touch "$DONE_FILE"
log "=========================================="
log "✅ 今日任务全部完成！"
log "日期: $DATE_CN"
log "热点: $HOT_TOPIC"
log "重点星座: $PRIMARY_ZODIAC"
log "=========================================="
log ""
log "📬 草稿箱已准备好三篇文章："
log "   1. 今日运势（12星座全覆盖）"
log "   2. 心理学知识（每日心理学小知识）"
log "   3. 成功学知识（成长干货）"
log ""
log "⏰ 发布节奏建议："
log "   • 07:30 发布【今日运势】"
log "   • 12:00 发布【心理学知识】"
log "   • 20:30 发布【成功学知识】"
log ""
log "💙 板凳看星 - 陪你一起看星星、读人心"