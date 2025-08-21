#!/bin/bash

set -e  # 脚本有报错就终止

# 开启 UFW（如果没启用）
ufw enable

sudo ufw allow 22
sudo ufw allow 8000:8020/tcp
sudo ufw allow 8000:8020/udp
# 不再对外开放本地 RPC/WS 端口，RPC 将仅绑定到 127.0.0.1
# 如需远程私有访问，请使用 SSH 隧道或反向代理的严格白名单