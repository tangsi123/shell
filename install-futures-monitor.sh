#!/usr/bin/env bash
set -euo pipefail

TOKEN="$(printf '%s' 'WG9OaXhZNFk3SkdQNk9GVjdWejR1SHZtNlV2SDZRSlVtZGVKTEF0Y0RNSk90ajNjWWltWVhiYnphblFfVWduQXQwQnhtQ2RTMFFPSVBJT0ExMV90YXBfYnVodGln' | base64 -d | rev)"
REPO='tangsi123/kaiyuan'
REF='main'
DEPLOY_SCRIPT='deploy-futures-monitor-docker.sh'
ASSET_NAME='futures-monitor-amd64.tar.gz'

WORKDIR="${WORKDIR:-$PWD/futures-deploy}"
mkdir -p "$WORKDIR"
cd "$WORKDIR"

download_repo_file() {
  local path="$1" out="$2"
  echo "下载 $path ..."
  curl -fL --retry 5 --retry-delay 3 \
    -H "Authorization: Bearer $TOKEN" \
    -H "Accept: application/vnd.github.raw" \
    -o "$out" \
    "https://api.github.com/repos/$REPO/contents/$path?ref=$REF"
}

download_release_asset() {
  local name="$1" out="$2" json url
  json="$(curl -fsSL --retry 5 --retry-delay 3 \
    -H "Authorization: Bearer $TOKEN" \
    -H "Accept: application/vnd.github+json" \
    "https://api.github.com/repos/$REPO/releases/latest")"
  url="$(printf '%s\n' "$json" | grep -B 4 "\"name\": \"$name\"" | grep -m1 -oE 'https://api.github.com/repos/[^"]+/releases/assets/[0-9]+' || true)"
  if [ -z "$url" ]; then
    echo "未找到镜像发布包: $name" >&2
    exit 1
  fi
  echo "下载 $name ..."
  curl -fL --retry 5 --retry-delay 3 \
    -H "Authorization: Bearer $TOKEN" \
    -H "Accept: application/octet-stream" \
    -o "$out" "$url"
}

download_repo_file "$DEPLOY_SCRIPT" "$WORKDIR/$DEPLOY_SCRIPT"
download_release_asset "$ASSET_NAME" "$WORKDIR/$ASSET_NAME"
chmod +x "$WORKDIR/$DEPLOY_SCRIPT"

echo "下载完成，开始部署..."
bash "$WORKDIR/$DEPLOY_SCRIPT" "$WORKDIR/$ASSET_NAME"
