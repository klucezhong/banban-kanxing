#!/usr/bin/env python3
"""
板凳看星 - 星座文章自动生成脚本
使用 minimax 生成文章内容
"""

import json
import subprocess
from datetime import datetime
from pathlib import Path

# 项目路径
PROJECT_DIR = Path(__file__).resolve().parent.parent.parent / "星座项目"
DRAFT_DIR = PROJECT_DIR / "文章草稿"
DRAFT_DIR.mkdir(parents=True, exist_ok=True)

# 文章模板
TEMPLATES = {
    "daily_horoscope": {
        "template": """请为「板凳看星」公众号撰写今日运势文章。

账号信息：
- 定位：星座解读
- 风格：轻松有趣，像朋友聊天
- 受众：18-30岁年轻人

要求：
- 覆盖12星座
- 每个星座包含：综合运势、爱情运势、事业运势、幸运颜色/数字
- 用星星emoji表示等级
- 字数800-1200字
- 不要过度负面，保持积极

日期：{date}
格式：Markdown输出""",

        "filename": "今日运势-{date}.md",
        "category": "今日运势"
    },
    "character_analysis": {
        "template": """请为「板凳看星」公众号撰写星座性格解读文章。

账号信息：
- 定位：星座解读
- 风格：深度有洞察，像专业心理咨询
- 受众：18-30岁年轻人

要求：
- 深度分析星座性格
- 必须包含：核心特质、情感模式、事业倾向、人际相处、一句话总结
- 字数1000-1500字
- 不要标签化，承认个体差异

选题星座：{zodiac}
格式：Markdown输出""",

        "filename": "星座性格-{date}.md",
        "category": "星座性格"
    },
    "compatibility": {
        "template": """请为「板凳看星」公众号撰写星座配对分析文章。

账号信息：
- 定位：星座解读
- 风格：浪漫但理性
- 受众：18-30岁年轻人

要求：
- 配对指数（综合/爱情/友情/事业）用星星表示
- 包含：爱情化学反应、相处模式、磨合期问题、相处建议
- 字数800-1200字
- 不要制造焦虑，保持客观

配对：{zodiac1} × {zodiac2}
格式：Markdown输出""",

        "filename": "情感配对-{date}.md",
        "category": "情感配对"
    }
}

def generate_with_minimax(prompt: str) -> str:
    """调用 minimax 生成文章内容"""
    # 这里需要通过 OpenClaw 的 MCP 或直接调用 minimax API
    # 由于是在 OpenClaw 环境内运行，可以通过系统命令调用
    
    cmd = [
        "curl", "-s", 
        "-X", "POST",
        "-H", "Content-Type: application/json",
        "-d", json.dumps({
            "model": "minimax",
            "prompt": prompt
        }),
        "http://localhost:18789/api/generate"  # OpenClaw 内部 API
    ]
    
    try:
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=60)
        if result.returncode == 0:
            return result.stdout
    except Exception as e:
        pass
    
    return None

def save_draft(category: str, title: str, content: str, date_str: str):
    """保存文章草稿"""
    filename = f"{category}-{date_str}.md"
    filepath = DRAFT_DIR / filename
    
    with open(filepath, "w", encoding="utf-8") as f:
        f.write(f"---\ntitle: {title}\ncategory: {category}\ndate: {date_str}\n---\n\n")
        f.write(content)
    
    return filepath

def main():
    date_str = datetime.now().strftime("%Y%m%d")
    
    # 生成今日运势
    prompt = TEMPLATES["daily_horoscope"]["template"].format(
        date=datetime.now().strftime("%Y年%m月%d日")
    )
    content = generate_with_minimax(prompt)
    if content:
        save_draft("今日运势", "今日运势", content, date_str)
        print(json.dumps({"success": True, "file": f"今日运势-{date_str}.md"}))
    else:
        print(json.dumps({"success": False, "error": "生成失败"}))

if __name__ == "__main__":
    main()