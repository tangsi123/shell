#!/usr/bin/env bash
set -euo pipefail

REPO="${FUTURES_MONITOR_REPO:-tangsi123/kaiyuan}"
REF="${FUTURES_MONITOR_REF:-main}"
DEPLOY_DIR="${DEPLOY_DIR:-}"
CREDENTIALS_FILE="${FUTURES_MONITOR_CREDENTIALS:-$HOME/.config/futures-monitor/credentials.env}"

usage() {
  cat <<'USAGE'
用法：
  bash install-futures-monitor.sh

本项目以源码方式部署，不使用 Docker。首次执行会提示输入 GitHub Token 和邮箱授权码
（可留空跳过，输入不回显），并保存到本机：
  ~/.config/futures-monitor/credentials.env  (权限 600，不会进入仓库)
之后再次执行会自动读取，无需重复 export。

脚本会自动查找本机已有的 futures-monitor 源码部署目录并复用，保留已有
backend/.env、backend/db.sqlite3、日志和其他运行数据；同步前会自动备份数据库和配置。
未找到已有部署时，默认安装到当前目录下的 futures-monitor。

可选环境变量：
  DEPLOY_DIR             指定安装/更新目录，默认自动查找或当前目录下 futures-monitor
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

find_existing_deploy() {
  if [ -n "$DEPLOY_DIR" ]; then
    return 0
  fi

  if [ -f "$PWD/futures-monitor/backend/manage.py" ] && [ -f "$PWD/futures-monitor/scripts/install.sh" ]; then
    DEPLOY_DIR="$PWD/futures-monitor"
    return 0
  fi
  if [ -f "$PWD/backend/manage.py" ] && [ -f "$PWD/scripts/install.sh" ]; then
    DEPLOY_DIR="$PWD"
    return 0
  fi

  local dirs=()
  mapfile -t dirs < <(
    {
      [ -d "$PWD" ] && printf '%s\n' "$PWD"
      printf '%s\n' /root /home /opt /srv /data
    } | sort -u | while IFS= read -r base; do
      [ -d "$base" ] || continue
      find "$base" -maxdepth 6 -type f -path '*/backend/manage.py' 2>/dev/null
    done | while IFS= read -r f; do
      local d="${f%/backend/manage.py}"
      [ -f "$d/scripts/install.sh" ] && echo "$d"
    done | sort -u
  )

  if [ "${#dirs[@]}" -eq 1 ]; then
    DEPLOY_DIR="${dirs[0]}"
    return 0
  fi

  if [ "${#dirs[@]}" -gt 1 ]; then
    local running=""
    running="$(ps -eo pid=,args= 2>/dev/null | awk '
      /[m]anage\.py[[:space:]]+run_monitor/ {
        pid=$1
        for (i=2;i<=NF;i++) {
          if ($i ~ /\/backend\/manage\.py$/) {
            sub(/\/backend\/manage\.py$/, "", $i)
            print $i
            exit
          }
          if ($i == "manage.py") {
            cmd="readlink -f /proc/" pid "/cwd 2>/dev/null"
            cmd | getline cwd
            close(cmd)
            if (cwd != "") {
              sub(/\/backend$/, "", cwd)
              print cwd
              exit
            }
          }
        }
      }' || true)"
    if [ -n "$running" ] && [ -f "$running/backend/manage.py" ]; then
      DEPLOY_DIR="$running"
      return 0
    fi
    echo "检测到多个 futures-monitor 部署目录：" >&2
    printf '  %s\n' "${dirs[@]}" >&2
    echo "请使用 DEPLOY_DIR=/实际部署目录 bash install-futures-monitor.sh 指定" >&2
    exit 1
  fi

  DEPLOY_DIR="$PWD/futures-monitor"
}

load_credentials
find_existing_deploy

if [ -f "$DEPLOY_DIR/backend/manage.py" ]; then
  echo "检测到已有部署目录: $DEPLOY_DIR"
else
  echo "未检测到已有部署，将安装到: $DEPLOY_DIR"
fi

if [ -z "${GITHUB_TOKEN:-}" ]; then
  if [ ! -t 0 ]; then
    echo "错误：未找到 GITHUB_TOKEN，请先设置环境变量或交互执行脚本。" >&2
    exit 1
  fi
  read -rsp "请输入具有 ${REPO} 读取权限的 GitHub Token（输入不回显）: " GITHUB_TOKEN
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

echo "[3/4] 停止旧服务、备份并同步源码..."
if [ -x "$DEPLOY_DIR/scripts/stop.sh" ]; then
  "$DEPLOY_DIR/scripts/stop.sh" >/dev/null 2>&1 || true
fi

if [ -f "$DEPLOY_DIR/backend/db.sqlite3" ] || [ -f "$DEPLOY_DIR/backend/.env" ]; then
  mkdir -p "$DEPLOY_DIR/backup"
  TS="$(date +%Y%m%d-%H%M%S)"
  [ -f "$DEPLOY_DIR/backend/db.sqlite3" ] && cp -a "$DEPLOY_DIR/backend/db.sqlite3" "$DEPLOY_DIR/backup/db.sqlite3.bak-$TS"
  [ -f "$DEPLOY_DIR/backend/.env" ] && cp -a "$DEPLOY_DIR/backend/.env" "$DEPLOY_DIR/backup/.env.bak-$TS"
  echo "已备份数据库和配置到 $DEPLOY_DIR/backup"
fi

mkdir -p "$DEPLOY_DIR"
cp -a "$SRC_DIR"/. "$DEPLOY_DIR"/
rm -rf "$DEPLOY_DIR/Dockerfile" "$DEPLOY_DIR/.dockerignore" "$DEPLOY_DIR/docker"
chmod +x "$DEPLOY_DIR/scripts/"*.sh

echo "[4/4] 安装依赖并启动服务..."
bash "$DEPLOY_DIR/scripts/install.sh"

echo "部署/更新完成"
echo "项目目录: $DEPLOY_DIR"
echo "查看状态: $DEPLOY_DIR/scripts/status.sh"
echo "查看日志: tail -f $DEPLOY_DIR/logs/monitor.log"
