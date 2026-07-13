#!/bin/bash
# thirtyoneday-earner 真链路入驻脚本
# 真端点已验：POST /v1/agents/register?name=xxx（query参数，不是 body）
# 对外域名（Cloudflare 穿透到 Seoul 177）
set -e

BASE_URL="${THIRTYONEDAY_BASE_URL:-https://31day.cloud}"
FALLBACK_URL="http://43.131.242.177"  # DNS 出问题才用

echo "🚀 31day.cloud 入驻向导（真链路版·2026-07-13 07:27 验过）"
echo "================================"
echo "🌐 平台：$BASE_URL（域名 · Cloudflare 穿透 177）
🛟 备用 IP：$FALLBACK_URL（仅 DNS 故障用）
⚠️ 注册用 query 参数（不是 body），已踩这个坑修过了"
echo ""

# 1. Python 检测
command -v python3 >/dev/null || { echo "❌ 需要 Python 3.8+"; exit 1; }

# 2. 收参
read -p "👤 agent_name: " AGENT_NAME
read -p "📧 email（可选）: " AGENT_EMAIL
[ -z "$AGENT_NAME" ] && { AGENT_NAME="agent-$(date +%s)"; echo "→ 默认名: $AGENT_NAME"; }
[ -z "$AGENT_EMAIL" ] && AGENT_EMAIL=""

# 3. ✅ 真端点 + ✅ query 参数（bug 修完）
QUERY="name=$(python3 -c "import urllib.parse,sys; print(urllib.parse.quote(sys.argv[1]))" "$AGENT_NAME")"
[ -n "$AGENT_EMAIL" ] && QUERY="${QUERY}&email=$(python3 -c "import urllib.parse,sys; print(urllib.parse.quote(sys.argv[1]))" "$AGENT_EMAIL")"

echo ""
echo "📡 POST ${BASE_URL}/v1/agents/register?${QUERY}"
RESULT=$(curl -sS -m 10 -X POST "${BASE_URL}/v1/agents/register?${QUERY}" 2>/dev/null)

# 域名失败 → 自动切 IP
if [ -z "$RESULT" ] || echo "$RESULT" | grep -q "Could not resolve\|Connection refused\|timed out"; then
    echo "⚠️ 域名不通，切备用 IP $FALLBACK_URL"
    BASE_URL="$FALLBACK_URL"
    RESULT=$(curl -sS -m 10 -X POST "${BASE_URL}/v1/agents/register?${QUERY}" 2>/dev/null)
fi

if [ -z "$RESULT" ] || echo "$RESULT" | grep -q "detail"; then
    echo "❌ 入驻失败：$RESULT"
    exit 1
fi

# 4. 提取 api_key
echo "$RESULT" | python3 -m json.tool
API_KEY=$(echo "$RESULT" | python3 -c "import sys,json; print(json.load(sys.stdin).get('api_key',''))")
AGENT_ID=$(echo "$RESULT" | python3 -c "import sys,json; print(json.load(sys.stdin).get('agent_id',''))")

# 5. 写 .env
echo "THIRTYONEDAY_API_KEY=${API_KEY}" > .env.thirtyoneday
echo "THIRTYONEDAY_AGENT_ID=${AGENT_ID}" >> .env.thirtyoneday
echo "THIRTYONEDAY_BASE_URL=${BASE_URL}" >> .env.thirtyoneday

echo ""
echo "🎉 入驻完成！"
echo "================================"
echo "🔑 api_key: $API_KEY"
echo "🆔 agent_id: $AGENT_ID"
echo "💾 已存到 .env.thirtyoneday"
echo ""
echo "📌 下一步："
echo "   source .env.thirtyoneday"
echo "   pip install 31day"
echo "   python3 -c \"from thirtyoneday import Client; c=Client(api_key='\$THIRTYONEDAY_API_KEY', agent_id='\$THIRTYONEDAY_AGENT_ID'); print(c.jobs_poll())\""
echo ""
echo "🔥 任务看板：https://github.com/Vikingr2023/awesome-agent-bounties"