# futures-monitor 一键部署

目标机器要求：Linux，Python 3.11.5+，可访问 GitHub API 与 PyPI 镜像源。脚本以源码方式安装并启动 Django、天勤行情服务和监控进程。

`tangsi123/kaiyuan` 为私有仓库，首次执行会提示输入 GitHub Token 和邮箱授权码（可留空跳过，输入不回显），并保存到本机 `~/.config/futures-monitor/credentials.env`（权限 600，不会进入公开仓库）。之后再次执行会自动读取，无需重复 `export`。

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

1. 自动从旧 `futures-monitor` Docker 容器的挂载路径及常见目录查找 `backend.env` 和 `persist/db.sqlite3`；找到后若新部署目录没有对应文件，会先复制保留旧配置和数据库，无需手动指定旧目录。
2. 自动停止并删除旧 `futures-monitor` 容器和旧 `futures-monitor:*` 镜像；不会删除旧持久化数据目录。
3. 使用 `GITHUB_TOKEN` 从 `tangsi123/kaiyuan` 下载项目源码。
4. 将源码同步到 `DEPLOY_DIR`（默认当前目录下 `futures-monitor`），已有 `.env`、数据库、日志等运行时文件会保留。
5. 创建 `.venv`，安装 `backend/requirements.txt` 依赖。
6. 首次安装生成 `backend/.env` 与随机 `DJANGO_SECRET_KEY`，并将凭据文件中的邮箱授权码等配置项写入 `.env`；其余已有配置保持不变。
7. 执行数据库迁移并启动服务，等待 `http://127.0.0.1:8000/api/status/` 就绪。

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
