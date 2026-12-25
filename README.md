# futures-monitor 一键部署

本项目以源码方式部署，不使用 Docker。目标机器要求：Linux，Python 3.11.5+，可访问 GitHub API 与 PyPI 镜像源。脚本会安装并启动 Django、天勤行情服务和监控进程。

`tangsi123/kaiyuan` 为私有仓库，首次执行会提示输入 GitHub Token 和邮箱授权码（可留空跳过，输入不回显），并保存到本机 `~/.config/futures-monitor/credentials.env`（权限 600，不会进入仓库）。之后再次执行会自动读取，无需重复 `export`。

```bash
curl -fL -o install-futures-monitor.sh https://raw.githubusercontent.com/tangsi123/shell/main/install-futures-monitor.sh
bash install-futures-monitor.sh
```

也可以先手动创建本地凭据文件（只需一次）：

```bash
mkdir -p ~/.config/futures-monitor && chmod 700 ~/.config/futures-monitor
cat > ~/.config/futures-monitor/credentials.env <<'EOF'
GITHUB_TOKEN=你的只读Token
EMAIL_HOST_PASSWORD=你的邮箱授权码
EOF
chmod 600 ~/.config/futures-monitor/credentials.env
```

## 脚本会做什么

1. 自动查找本机已有的 `futures-monitor` 源码部署目录并复用，优先当前目录下 `futures-monitor`、当前目录、常见安装目录，以及正在运行进程对应的目录；未找到时默认安装到当前目录下 `futures-monitor`。
2. 停止旧服务，并将已有 `backend/db.sqlite3` 和 `backend/.env` 备份到部署目录的 `backup/`。
3. 使用 `GITHUB_TOKEN` 从 `tangsi123/kaiyuan` 下载最新源码。
4. 同步源码到部署目录，保留已有 `.env`、数据库、`.venv`、日志和其他运行数据。
5. 创建/检查 `.venv`，安装 `backend/requirements.txt` 依赖。
6. 首次安装生成 `backend/.env` 与随机 `DJANGO_SECRET_KEY`，并将凭据文件中的邮箱授权码等配置项写入 `.env`；已有配置保持不变。
7. 执行数据库迁移并启动服务，等待 `http://127.0.0.1:8000/api/status/` 就绪。

## 更新项目

重新执行同一组命令即可，脚本会自动定位已有部署目录、备份数据库和配置、同步最新源码、执行迁移并重启服务：

```bash
curl -fL -o install-futures-monitor.sh https://raw.githubusercontent.com/tangsi123/shell/main/install-futures-monitor.sh
bash install-futures-monitor.sh
```

## 常用操作

```bash
cd futures-monitor
./scripts/status.sh
./scripts/stop.sh
./scripts/start.sh
tail -f logs/monitor.log
```

默认访问地址：`http://<服务器IP>:8000/`

指定安装目录或源码分支：

```bash
DEPLOY_DIR=/opt/futures-monitor bash install-futures-monitor.sh
FUTURES_MONITOR_REF=main bash install-futures-monitor.sh
```

配置文件位置：`futures-monitor/backend/.env`

## 配置说明

- SMTP 留空时进入模拟发送模式，仅入库不真实发信；填写时请使用邮箱授权码。
- 天勤账号 `TQ_USER` / `TQ_PASS` 留空时行情回退新浪，部分品种历史数据较短。
- 修改配置后执行 `./scripts/stop.sh && ./scripts/start.sh`。
- 不要将真实 `.env`、数据库或 Token 提交到仓库。
