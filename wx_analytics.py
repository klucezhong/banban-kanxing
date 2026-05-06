#!/usr/bin/env python3
"""
微信公众号数据分析脚本
每天检查流量数据并发送优化建议到飞书
"""

import json
import requests
from datetime import datetime, timedelta

# 读取配置
config_path = "/home/peipei/.openclaw/workspace/skills/wechat-article-publisher/config.json"
with open(config_path) as f:
    config = json.load(f)

app_id = config["wechat"]["app_id"]
app_secret = config["wechat"]["app_secret"]

def get_access_token():
    resp = requests.get(
        "https://api.weixin.qq.com/cgi-bin/token",
        params={"grant_type": "client_credential", "appid": app_id, "secret": app_secret}
    )
    return resp.json().get("access_token")

def get_article_summary(access_token, date):
    url = f"https://api.weixin.qq.com/datacube/getarticlesummary?access_token={access_token}"
    data = {
        "begin_date": date.strftime("%Y-%m-%d"),
        "end_date": date.strftime("%Y-%m-%d")
    }
    resp = requests.post(url, json=data)
    return resp.json()

def get_user_read(access_token, date):
    url = f"https://api.weixin.qq.com/datacube/getuserread?access_token={access_token}"
    data = {
        "begin_date": date.strftime("%Y-%m-%d"),
        "end_date": date.strftime("%Y-%m-%d")
    }
    resp = requests.post(url, json=data)
    return resp.json()

def send_feishu_notification(title, content):
    """发送飞书通知"""
    # 获取token
    resp = requests.post(
        "https://open.feishu.cn/open-apis/auth/v3/tenant_access_token/internal",
        json={"app_id": "cli_a93c30de7638dbd6", "app_secret": "am6QxeZGvJBCL3rs9swgQg3lKkkxckR1"}
    )
    token = resp.json().get('tenant_access_token', '')
    
    if not token:
        print("获取飞书token失败")
        return
    
    # 发送消息
    data = {
        "receive_id": "ou_d500f84845d58c8a3b00c3497ccb0f76",
        "msg_type": "text",
        "content": json.dumps({"text": f"{title}\n\n{content}"})
    }
    
    resp = requests.post(
        "https://open.feishu.cn/open-apis/im/v1/messages?receive_id_type=open_id",
        headers={"Authorization": f"Bearer {token}"},
        json=data
    )
    return resp.json().get('code') == 0

def analyze_and_suggest():
    """分析数据并给出优化建议"""
    access_token = get_access_token()
    if not access_token:
        return None, "获取access_token失败"
    
    today = datetime.now()
    yesterday = today - timedelta(days=1)
    
    # 获取昨天的数据
    summary = get_article_summary(access_token, yesterday)
    user_read = get_user_read(access_token, yesterday)
    
    date_str = yesterday.strftime("%Y年%m月%d日")
    
    # 统计数据
    total_read_user = 0
    total_read_count = 0
    total_share_user = 0
    total_share_count = 0
    articles = []
    
    if "list" in summary and summary["list"]:
        for article in summary["list"]:
            articles.append({
                "title": article.get("title", "未知"),
                "read_user": article.get("int_page_read_user", 0),
                "read_count": article.get("int_page_read_count", 0),
                "share_user": article.get("share_user", 0),
                "share_count": article.get("share_count", 0)
            })
            total_read_user += article.get("int_page_read_user", 0)
            total_read_count += article.get("int_page_read_count", 0)
            total_share_user += article.get("share_user", 0)
            total_share_count += article.get("share_count", 0)
    
    if "list" in user_read and user_read["list"]:
        for item in user_read["list"]:
            total_read_user = max(total_read_user, item.get('int_page_read_user', 0))
            total_read_count = max(total_read_count, item.get('int_page_read_count', 0))
    
    # 生成报告
    report = f"""📊 板凳看星 数据日报
━━━━━━━━━━━━━━━━━━
📅 {date_str} 数据概览

"""
    
    if not articles:
        report += f"""暂无发布数据

💡 优化建议：
今天还没有发布文章吗？
记得推送草稿并发布哦！
"""
        return {"date": date_str, "articles": [], "total_read_user": 0}, report
    
    # 文章明细
    report += f"""📰 发布文章数：{len(articles)} 篇
👁️ 总阅读人数：{total_read_user}
📖 总阅读次数：{total_read_count}
🔗 分享人数：{total_share_user}
🔄 分享次数：{total_share_count}
"""
    
    if articles:
        report += f"""
📝 文章明细：
"""
        for i, art in enumerate(articles, 1):
            report += f"""
{i}. {art['title']}
   阅读：{art['read_user']}人/{art['read_count']}次
   分享：{art['share_user']}人/{art['share_count']}次
"""
    
    # 分析并给出建议
    avg_read = total_read_user / len(articles) if articles else 0
    
    suggestions = []
    
    if avg_read < 100:
        suggestions.append("阅读量偏低，建议优化标题和封面图")
        suggestions.append("检查发布时间是否在目标人群活跃时段")
    elif avg_read < 500:
        suggestions.append("阅读量中等，可以尝试在文末增加互动引导")
    else:
        suggestions.append("阅读量表现不错！")
    
    if total_share_count > 0:
        share_rate = total_share_count / total_read_count * 100 if total_read_count > 0 else 0
        if share_rate < 5:
            suggestions.append("分享率偏低，建议增加「转发给你关心的人」等引导语")
    
    report += f"""
💡 优化建议：
"""
    for i, s in enumerate(suggestions, 1):
        report += f"{i}. {s}\n"
    
    report += f"""
━━━━━━━━━━━━━━━━━━
分析时间：{datetime.now().strftime('%H:%M:%S')}
"""
    
    data = {
        "date": date_str,
        "articles": articles,
        "total_read_user": total_read_user,
        "total_read_count": total_read_count,
        "total_share_user": total_share_user,
        "total_share_count": total_share_count,
        "suggestions": suggestions
    }
    
    return data, report

if __name__ == "__main__":
    data, report = analyze_and_suggest()
    print(report)
    
    # 发送到飞书
    if data and data.get("articles"):
        send_feishu_notification(
            f"板凳看星 数据日报 | {data['date']}",
            report
        )
        print("\n✅ 已发送飞书通知")
    else:
        print("\n⚠️ 无数据或发送失败")