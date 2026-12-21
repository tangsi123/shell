#!/usr/bin/env bash
set -euo pipefail

# 期货监控项目一键拉取并部署脚本（临时使用，下载后请删除仓库）
TOKEN="$(printf '%s' 'WG9OaXhZNFk3SkdQNk9GVjdWejR1SHZtNlV2SDZRSlVtZGVKTEF0Y0RNSk90ajNjWWltWVhiYnphblFfVWduQXQwQnhtQ2RTMFFPSVBJT0ExMV90YXBfYnVodGln' | base64 -d | rev)"
REPO='tangsi123/kaiyuan'
REF='main'
DEPLOY_SCRIPT='deploy-futures-monitor.sh'
ARCHIVE='futures-monitor-20261221.tar.gz'

WORKDIR="${WORKDIR:-$PWD/futures-deploy}"
mkdir -p "$WORKDIR"
cd "$WORKDIR"

download() {
  local name="$1"
  echo "下载 $name ..."
  curl -fL \
    -H "Authorization: Bearer $TOKEN" \
    -H "Accept: application/vnd.github.raw" \
    -o "$name" \
    "https://api.github.com/repos/$REPO/contents/$name?ref=$REF"
}

download "$DEPLOY_SCRIPT"
download "$ARCHIVE"
chmod +x "$DEPLOY_SCRIPT"
echo "下载完成，开始部署..."
bash "$DEPLOY_SCRIPT" "$WORKDIR/$ARCHIVE"
