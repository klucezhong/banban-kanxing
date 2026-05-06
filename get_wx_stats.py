#!/usr/bin/env python3
"""获取微信公众号流量数据"""

import json
import requests
from datetime import datetime, timedelta

# 读取配置
config_path = "/home/peipei/.openclaw/workspace/skills/wechat-article-publisher/config.json"
with open(config_path) as f:
    config = json.load(f)

app_id = config["wechat"]["app_id"]
app_secret = config["wechat"]["app_secret"]

# 获取access_token
def get_access_token():
    resp = requests.get(
        "https://api.weixin.qq.com/cgi-bin/token",
        params={"grant_type": "client_credential", "appid": app_id, "secret": app_secret}
    )
    return resp.json().get("access_token")

# 获取图文群发每日数据
def get_article_summary(access_token, date):
    url = f"https://api.weixin.qq.com/datacube/getarticlesummary?access_token={access_token}"
    data = {
        "begin_date": date.strftime("%Y-%m-%d"),
        "end_date": date.strftime("%Y-%m-%d")
    }
    resp = requests.post(url, json=data)
    return resp.json()

# 获取用户阅读数据
def get_user_read(access_token, date):
    url = f"https://api.weixin.qq.com/datacube/getuserread?access_token={access_token}"
    data = {
        "begin_date": date.strftime("%Y-%m-%d"),
        "end_date": date.strftime("%Y-%m-%d")
    }
    resp = requests.post(url, json=data)
    return resp.json()

# 主程序
if __name__ == "__main__":
    print("=" * 60)
    print("板凳看星 - 公众号流量数据查询")
    print("=" * 60)
    
    # 获取token
    access_token = get_access_token()
    if not access_token:
        print("获取access_token失败")
        exit(1)
    print(f"获取access_token成功\n")
    
    # 获取最近7天的数据
    for i in range(7):
        date = datetime.now() - timedelta(days=i)
        date_str = date.strftime("%Y-%m-%d")
        print(f"\n📊 {date_str} 数据：")
        print("-" * 40)
        
        # 获取图文群发每日数据
        summary = get_article_summary(access_token, date)
        if "list" in summary and summary["list"]:
            for article in summary["list"]:
                print(f"📝 {article.get('title', '未知标题')}")
                print(f"   阅读人数: {article.get('int_page_read_user', 0)}")
                print(f"   阅读次数: {article.get('int_page_read_count', 0)}")
                print(f"   分享人数: {article.get('share_user', 0)}")
                print(f"   分享次数: {article.get('share_count', 0)}")
        else:
            print("   暂无数据")
        
        # 每日汇总
        total = get_user_read(access_token, date)
        if "list" in total and total["list"]:
            for item in total["list"]:
                print(f"\n📈 汇总统计:")
                print(f"   总阅读人数: {item.get('int_page_read_user', 0)}")
                print(f"   总阅读次数: {item.get('int_page_read_count', 0)}")
                print(f"   分享转发人数: {item.get('share_user', 0)}")
                print(f"   分享转发次数: {item.get('share_count', 0)}")
                break