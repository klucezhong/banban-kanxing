# 板凳看星 - AI生成文章并发布到公众号

"""
这个脚本会：
1. 使用minimax生成今日运势文章
2. 推送到公众号草稿箱
3. 发送飞书通知

需要先安装依赖：pip install requests markdown pyyaml
"""

import subprocess
import sys
import json
from datetime import datetime

# 配置
PROJECT_DIR = "/home/peipei/.openclaw/workspace/星座项目"
DRAFT_DIR = f"{PROJECT_DIR}/文章草稿"
SKILL_SCRIPT = "/home/peipei/.openclaw/workspace/skills/wechat-article-publisher/scripts/publish_wechat.py"

DATE = datetime.now().strftime("%Y%m%d")

def log(msg):
    print(f"[{datetime.now().strftime('%H:%M:%S')}] {msg}")

def run_cmd(cmd):
    result = subprocess.run(cmd, shell=True, capture_output=True, text=True)
    return result.stdout, result.stderr

def generate_article(topic, zodiac=""):
    """使用minimax生成文章"""
    prompt = f"""请为「板凳看星」公众号撰写一篇关于{topic}的文章。

要求：
- 风格：轻松有趣，像朋友聊天，温暖治愈
- 目标人群：18-30岁年轻人
- 字数：800-1200字
- 避免过度负面词汇，保持积极
- 格式：Markdown输出

{f"选题：{zodiac}" if zodiac else ""}"""
    
    # 通过OpenClaw API生成内容
    # 这里需要根据实际情况调用
    log(f"生成文章：{topic}")
    
    return None  # 需要接入实际的生成逻辑

def publish_to_wechat(file_path):
    """推送到公众号草稿箱"""
    log(f"推送草稿：{file_path}")
    stdout, stderr = run_cmd(f"python3 {SKILL_SCRIPT} {file_path}")
    
    try:
        result = json.loads(stdout)
        if result.get("success"):
            log(f"✅ 推送成功: {result.get('title', file_path)}")
            return True
        else:
            log(f"❌ 推送失败: {result.get('error', '未知错误')}")
            return False
    except:
        log(f"❌ 推送异常: {stderr or stdout}")
        return False

def main():
    log("========== 板凳看星 自动发布 ==========")
    
    # 1. 生成今日运势
    daily_file = f"{DRAFT_DIR}/今日运势-{DATE}.md"
    # 实际应该调用AI生成，这里是占位
    log("Step 1: 今日运势文章...")
    # publish_to_wechat(daily_file)
    
    # 2. 生成星座性格
    char_file = f"{DRAFT_DIR}/星座性格-{DATE}.md"
    log("Step 2: 星座性格文章...")
    # publish_to_wechat(char_file)
    
    # 3. 推送所有草稿
    log("Step 3: 推送草稿到公众号...")
    import glob
    for md_file in glob.glob(f"{DRAFT_DIR}/今日运势-{DATE}.md"):
        publish_to_wechat(md_file)
    
    log("========== 完成 ==========")
    log("请去公众号后台审核发布")

if __name__ == "__main__":
    main()