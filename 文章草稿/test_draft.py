#!/usr/bin/env python3
import sys
sys.path.insert(0, '/home/peipei/.openclaw/workspace/skills/wechat-article-publisher/scripts')
from publish_wechat import main
sys.argv = ['publish_wechat.py', '星座项目/文章草稿/星座性格-20260426.md', '--cover-image', '星座项目/文章草稿/封面-星座性格.jpg', '--dry-run']
main()