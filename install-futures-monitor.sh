#!/usr/bin/env bash
set -euo pipefail

REPO="${FUTURES_MONITOR_REPO:-tangsi123/kaiyuan}"
REF="${FUTURES_MONITOR_REF:-main}"
DEPLOY_DIR="${DEPLOY_DIR:-$PWD/futures-monitor}"

CREDENTIALS_FILE="${FUTURES_MONITOR_CREDENTIALS:-$HOME/.config/futures-monitor/credentials.env}"

usage() {
  cat <<'USAGE'
用法：
  bash install-futures-monitor.sh

首次执行会提示输入 GitHub Token 和邮箱授权码（可留空跳过，输入不回显），并保存到本机：
  ~/.config/futures-monitor/credentials.env  (权限 600，不会进入仓库)
之后再次执行会自动读取，无需重复 export。

脚本会自动从旧 futures-monitor 容器挂载或常见目录查找旧 backend.env 和
persist/db.sqlite3，无需手动指定旧部署目录。

可选环境变量：
  DEPLOY_DIR             安装目录，默认当前目录下 futures-monitor
  FUTURES_MONITOR_REPO   默认 tangsi123/kaiyuan
  FUTURES_MONITOR_REF    默认 main
  PIP_INDEX_URL          pip 镜像，默认 https://repo.huaweicloud.com/repository/pypi/simple
  FUTURES_MONITOR_CREDENTIALS  本地凭据文件路径
USAGE
}

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  usage
  exit 0
fi

for cmd in curl tar python3; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "缺少必要命令：$cmd，请先安装后重试。" >&2
    exit 1
  fi
done

load_credentials() {
  if [ ! -f "$CREDENTIALS_FILE" ]; then
    return 0
  fi
  local mode
  mode="$(stat -c '%a' "$CREDENTIALS_FILE" 2>/dev/null || true)"
  case "$mode" in
    600|400) ;;
    *) echo "警告：$CREDENTIALS_FILE 权限为 ${mode:-未知}，建议执行 chmod 600。" >&2 ;;
  esac
  set -a
  # shellcheck disable=SC1090
  . "$CREDENTIALS_FILE"
  set +a
}

save_credentials() {
  local cred_dir
  cred_dir="$(dirname "$CREDENTIALS_FILE")"
  mkdir -p "$cred_dir"
  chmod 700 "$cred_dir"
  FUTURES_MONITOR_CREDENTIALS="$CREDENTIALS_FILE" python3 - <<'PYCRED'
import json
import os
import re
from pathlib import Path

path = Path(os.environ["FUTURES_MONITOR_CREDENTIALS"])
keys = ("GITHUB_TOKEN", "EMAIL_HOST_PASSWORD", "TQ_USER", "TQ_PASS")
values = {key: os.environ.get(key) for key in keys if os.environ.get(key)}

text = path.read_text(encoding="utf-8") if path.exists() else ""
for key, value in values.items():
    line = f"{key}={json.dumps(value)}"
    pattern = re.compile(rf"(?m)^{re.escape(key)}=.*$")
    if pattern.search(text):
        text = pattern.sub(line, text, count=1)
    else:
        if text and not text.endswith("\n"):
            text += "\n"
        text += line + "\n"
path.write_text(text, encoding="utf-8")
os.chmod(path, 0o600)
PYCRED
}

load_credentials

detect_old_docker_data() {
  OLD_ENV_SRC=""
  OLD_DB_SRC=""

  if [ -n "${OLD_DEPLOY_DIR:-}" ]; then
    [ -f "$OLD_DEPLOY_DIR/backend.env" ] && OLD_ENV_SRC="$OLD_DEPLOY_DIR/backend.env"
    [ -f "$OLD_DEPLOY_DIR/persist/db.sqlite3" ] && OLD_DB_SRC="$OLD_DEPLOY_DIR/persist/db.sqlite3"
    return 0
  fi

  if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    local ids cid mounts src dest
    ids="$( { docker ps -aq --filter 'name=^/futures-monitor$' 2>/dev/null || true; docker ps -aq --filter 'ancestor=futures-monitor:latest' 2>/dev/null || true; } | sort -u )"
    while IFS= read -r cid; do
      [ -z "$cid" ] && continue
      mounts="$(docker inspect --format '{{range .Mounts}}{{.Source}}{{"\t"}}{{.Destination}}{{"\n"}}{{end}}' "$cid" 2>/dev/null || true)"
      while IFS=$'\t' read -r src dest; do
        [ -z "$src" ] && continue
        case "$dest" in
          /app/backend/.env)
            [ -f "$src" ] && [ -z "$OLD_ENV_SRC" ] && OLD_ENV_SRC="$src"
            ;;
          /app/backend/db.sqlite3)
            [ -f "$src" ] && [ -z "$OLD_DB_SRC" ] && OLD_DB_SRC="$src"
            ;;
          /app/backend|/app/backend/)
            [ -f "$src/.env" ] && [ -z "$OLD_ENV_SRC" ] && OLD_ENV_SRC="$src/.env"
            [ -f "$src/db.sqlite3" ] && [ -z "$OLD_DB_SRC" ] && OLD_DB_SRC="$src/db.sqlite3"
            ;;
          /app/persist|/app/persist/)
            [ -f "$src/db.sqlite3" ] && [ -z "$OLD_DB_SRC" ] && OLD_DB_SRC="$src/db.sqlite3"
            ;;
          */persist|*/persist/)
            [ -f "$src/db.sqlite3" ] && [ -z "$OLD_DB_SRC" ] && OLD_DB_SRC="$src/db.sqlite3"
            ;;
        esac
      done <<< "$mounts"
    done <<< "$ids"
  fi

  local dir
  for dir in \
    "$PWD" \
    "$PWD/futures-monitor-docker" \
    "$HOME" \
    "$HOME/futures-monitor-docker" \
    /root \
    /root/futures-monitor-docker \
    /opt \
    /opt/futures-monitor-docker \
    /srv \
    /srv/futures-monitor-docker \
    /data \
    /data/futures-monitor-docker; do
    if [ -z "$OLD_ENV_SRC" ] && [ -f "$dir/backend.env" ]; then
      OLD_ENV_SRC="$dir/backend.env"
    fi
    if [ -z "$OLD_DB_SRC" ] && [ -f "$dir/persist/db.sqlite3" ]; then
      OLD_DB_SRC="$dir/persist/db.sqlite3"
    fi
  done

  if [ -z "$OLD_ENV_SRC" ] || [ -z "$OLD_DB_SRC" ]; then
    local found
    found="$(find "$PWD" "$HOME" /opt /srv /data /home -maxdepth 5 -type f \
      \( -name backend.env -o -path '*/persist/db.sqlite3' \) 2>/dev/null || true)"
    while IFS= read -r found; do
      [ -z "$found" ] && continue
      case "$found" in
        */persist/db.sqlite3)
          [ -z "$OLD_DB_SRC" ] && OLD_DB_SRC="$found"
          ;;
        */backend.env)
          if [ -z "$OLD_ENV_SRC" ] && grep -q '^EMAIL_HOST_PASSWORD[[:space:]]*=' "$found" 2>/dev/null; then
            OLD_ENV_SRC="$found"
          fi
          ;;
      esac
    done <<< "$found"
  fi
}

restore_old_docker_data() {
  detect_old_docker_data
  if [ -n "$OLD_ENV_SRC" ] && [ -f "$OLD_ENV_SRC" ] && [ ! -f "$DEPLOY_DIR/backend/.env" ]; then
    mkdir -p "$DEPLOY_DIR/backend"
    cp "$OLD_ENV_SRC" "$DEPLOY_DIR/backend/.env"
    chmod 600 "$DEPLOY_DIR/backend/.env"
    echo "已保留旧 Docker 配置文件: $DEPLOY_DIR/backend/.env"
  fi
  if [ -n "$OLD_DB_SRC" ] && [ -f "$OLD_DB_SRC" ] && [ ! -f "$DEPLOY_DIR/backend/db.sqlite3" ]; then
    mkdir -p "$DEPLOY_DIR/backend"
    cp "$OLD_DB_SRC" "$DEPLOY_DIR/backend/db.sqlite3"
    echo "已保留旧 Docker 数据库: $DEPLOY_DIR/backend/db.sqlite3"
  fi
}

restore_old_docker_data

if [ -z "${GITHUB_TOKEN:-}" ]; then
  if [ ! -t 0 ]; then
    echo "错误：未找到 GITHUB_TOKEN，请交互执行脚本或先设置环境变量。" >&2
    exit 1
  fi
  read -rsp "请输入具有 tangsi123/kaiyuan 读取权限的 GitHub Token（输入不回显）: " GITHUB_TOKEN
  echo
  export GITHUB_TOKEN
fi

if [ -z "${GITHUB_TOKEN:-}" ]; then
  echo "错误：GitHub Token 不能为空。" >&2
  exit 1
fi

if [ -z "${EMAIL_HOST_PASSWORD:-}" ] \
  && ! grep -Eq '^EMAIL_HOST_PASSWORD[[:space:]]*=[[:space:]]*[^[:space:]]' "$DEPLOY_DIR/backend/.env" 2>/dev/null \
  && [ -t 0 ]; then
  read -rsp "请输入邮箱授权码（可留空跳过，输入不回显）: " EMAIL_HOST_PASSWORD
  echo
  if [ -n "${EMAIL_HOST_PASSWORD:-}" ]; then
    export EMAIL_HOST_PASSWORD
  fi
fi

if [ -n "${GITHUB_TOKEN:-}" ] || [ -n "${EMAIL_HOST_PASSWORD:-}" ]; then
  save_credentials
fi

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
