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

cleanup_old_docker() {
  if ! command -v docker >/dev/null 2>&1; then
    return 0
  fi
  if ! docker info >/dev/null 2>&1; then
    echo "检测到 docker 命令但 daemon 不可用，跳过旧容器/镜像清理。"
    return 0
  fi

  local ids
  ids="$( { docker ps -aq --filter 'name=^/futures-monitor$' 2>/dev/null || true; docker ps -aq --filter 'ancestor=futures-monitor:latest' 2>/dev/null || true; } | sort -u )"
  if [ -n "$ids" ]; then
    echo "检测到旧 Docker 容器，正在停止并删除..."
    while IFS= read -r cid; do
      [ -z "$cid" ] && continue
      docker stop -t 20 "$cid" >/dev/null 2>&1 || true
      docker rm -f "$cid" >/dev/null 2>&1 || true
    done <<< "$ids"
  fi

  local remaining
  remaining="$(docker ps -aq --filter 'name=^/futures-monitor$' 2>/dev/null || true)"
  if [ -n "$remaining" ]; then
    echo "警告：旧容器 futures-monitor 删除失败，请手动检查 docker ps -a。" >&2
  elif [ -n "$ids" ]; then
    echo "旧容器已停止并删除（持久化数据目录未删除）。"
  else
    echo "未检测到旧 futures-monitor 容器。"
  fi

  local images img
  images="$(docker images --format '{{.Repository}}:{{.Tag}}' futures-monitor 2>/dev/null | grep -v ':<none>$' || true)"
  if [ -n "$images" ]; then
    while IFS= read -r img; do
      [ -z "$img" ] && continue
      if docker image rm "$img" >/dev/null 2>&1 || docker image rm -f "$img" >/dev/null 2>&1; then
        echo "旧镜像 ${img} 已删除。"
      else
        echo "警告：旧镜像 ${img} 删除失败，可能仍被其他容器使用，请检查 docker images。" >&2
      fi
    done <<< "$images"
  else
    echo "未检测到旧 futures-monitor 镜像。"
  fi
}

echo "[1/5] 清理旧 Docker 部署..."
cleanup_old_docker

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

echo "[2/5] 下载项目源码..."
curl --fail --location --silent --show-error --config "$CURL_CONFIG" \
  "https://api.github.com/repos/${REPO}/tarball/${REF}" \
  -o "$TMP_DIR/project.tar.gz"
rm -f "$CURL_CONFIG"

if [ ! -s "$TMP_DIR/project.tar.gz" ]; then
  echo "下载失败：项目压缩包为空。" >&2
  exit 1
fi

echo "[3/5] 解压源码..."
mkdir -p "$TMP_DIR/src"
tar -xzf "$TMP_DIR/project.tar.gz" -C "$TMP_DIR/src"
SRC_DIR="$(find "$TMP_DIR/src" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
if [ -z "$SRC_DIR" ] || [ ! -f "$SRC_DIR/scripts/install.sh" ]; then
  echo "源码包结构不符合预期，缺少 scripts/install.sh。" >&2
  exit 1
fi

echo "[4/5] 同步源码到 ${DEPLOY_DIR}..."
mkdir -p "$DEPLOY_DIR"
if [ -x "$DEPLOY_DIR/scripts/stop.sh" ]; then
  "$DEPLOY_DIR/scripts/stop.sh" >/dev/null 2>&1 || true
fi
cp -a "$SRC_DIR"/. "$DEPLOY_DIR"/
chmod +x "$DEPLOY_DIR/scripts/"*.sh

echo "[5/5] 安装依赖并启动服务..."
bash "$DEPLOY_DIR/scripts/install.sh"
