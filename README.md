# futures-monitor 一键部署

目标机器要求：Linux，Python 3.11.5+，可访问 GitHub API 与 PyPI 镜像源。脚本以源码方式安装并启动 Django、天勤行情服务和监控进程。

`tangsi123/kaiyuan` 为私有仓库，执行前需要设置具有该仓库读取权限的 GitHub Token（只读 Contents 权限即可）：

```bash
export GITHUB_TOKEN=你的GitHubToken
curl -fL -o install-futures-monitor.sh https://raw.githubusercontent.com/tangsi123/shell/main/install-futures-monitor.sh
bash install-futures-monitor.sh
```

或者：

```bash
git clone https://github.com/tangsi123/shell.git
cd shell
export GITHUB_TOKEN=你的GitHubToken
bash install-futures-monitor.sh
```

## 脚本会做什么

1. 如果本机存在旧 Docker 部署，自动停止并删除 `futures-monitor` 容器，并删除旧 `futures-monitor:*` 镜像；不会删除旧的持久化数据目录（如 `futures-monitor-docker/persist`）。
2. 使用 `GITHUB_TOKEN` 从 `tangsi123/kaiyuan` 下载项目源码。
3. 将源码同步到 `DEPLOY_DIR`（默认当前目录下 `futures-monitor`），已有 `.env`、数据库、日志等运行时文件会保留。
4. 创建 `.venv`，安装 `backend/requirements.txt` 依赖。
5. 首次安装生成 `backend/.env` 与随机 `DJANGO_SECRET_KEY`，不会覆盖已有配置。
6. 执行数据库迁移并启动服务，等待 `http://127.0.0.1:8000/api/status/` 就绪。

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
