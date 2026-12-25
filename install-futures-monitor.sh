#!/usr/bin/env bash
set -euo pipefail

REPO="${FUTURES_MONITOR_REPO:-tangsi123/kaiyuan}"
REF="${FUTURES_MONITOR_REF:-main}"
DEPLOY_DIR="${DEPLOY_DIR:-$PWD/futures-monitor}"

usage() {
  cat <<'USAGE'
用法：
  export GITHUB_TOKEN=具有 tangsi123/kaiyuan 读取权限的GitHub Token
  bash install-futures-monitor.sh

可选环境变量：
  DEPLOY_DIR             安装目录，默认当前目录下 futures-monitor
  FUTURES_MONITOR_REPO   默认 tangsi123/kaiyuan
  FUTURES_MONITOR_REF    默认 main
  PIP_INDEX_URL          pip 镜像，默认 https://repo.huaweicloud.com/repository/pypi/simple
USAGE
}

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  usage
  exit 0
fi

if [ -z "${GITHUB_TOKEN:-}" ]; then
  echo "错误：${REPO} 是私有仓库，请先设置具有读取权限的 GITHUB_TOKEN。" >&2
  usage >&2
  exit 1
fi

for cmd in curl tar python3; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "缺少必要命令：$cmd，请先安装后重试。" >&2
    exit 1
  fi
done

TMP_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

umask 077
CURL_CONFIG="$TMP_DIR/curl.conf"
cat > "$CURL_CONFIG" <<CURL_EOF
header = "Authorization: Bearer ${GITHUB_TOKEN}"
header = "Accept: application/vnd.github+json"
header = "X-GitHub-Api-Version: 2022-11-28"
CURL_EOF
chmod 600 "$CURL_CONFIG"

echo "[1/4] 下载项目源码..."
curl --fail --location --silent --show-error --config "$CURL_CONFIG" \
  "https://api.github.com/repos/${REPO}/tarball/${REF}" \
  -o "$TMP_DIR/project.tar.gz"
rm -f "$CURL_CONFIG"

if [ ! -s "$TMP_DIR/project.tar.gz" ]; then
  echo "下载失败：项目压缩包为空。" >&2
  exit 1
fi

echo "[2/4] 解压源码..."
mkdir -p "$TMP_DIR/src"
tar -xzf "$TMP_DIR/project.tar.gz" -C "$TMP_DIR/src"
SRC_DIR="$(find "$TMP_DIR/src" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
if [ -z "$SRC_DIR" ] || [ ! -f "$SRC_DIR/scripts/install.sh" ]; then
  echo "源码包结构不符合预期，缺少 scripts/install.sh。" >&2
  exit 1
fi

echo "[3/4] 同步源码到 ${DEPLOY_DIR}..."
mkdir -p "$DEPLOY_DIR"
if [ -x "$DEPLOY_DIR/scripts/stop.sh" ]; then
  "$DEPLOY_DIR/scripts/stop.sh" >/dev/null 2>&1 || true
fi
cp -a "$SRC_DIR"/. "$DEPLOY_DIR"/
chmod +x "$DEPLOY_DIR/scripts/"*.sh

echo "[4/4] 安装依赖并启动服务..."
bash "$DEPLOY_DIR/scripts/install.sh"
