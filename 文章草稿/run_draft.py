#!/usr/bin/env python3
import sys
import os

sys.path.insert(0, '/home/peipei/.openclaw/workspace/skills/wechat-article-publisher/scripts')
os.chdir('/home/peipei/.openclaw/workspace/星座项目/文章草稿')

sys.argv = ['publish_wechat.py',
    '星座性格-20260426.md',
    '--cover-image', '封面-星座性格.jpg']

from publish_wechat import main
main()