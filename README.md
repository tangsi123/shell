# futures-monitor 容器化一键部署

目标机器要求：Linux `x86_64`，可访问 GitHub API 和 Docker 镜像源；脚本会自动检测并在缺失时尝试安装 Docker。

## 一键执行

```bash
curl -fL -o install-futures-monitor.sh https://raw.githubusercontent.com/tangsi123/shell/main/install-futures-monitor.sh
bash install-futures-monitor.sh
```

或者：

```bash
git clone https://github.com/tangsi123/shell.git
cd shell
bash install-futures-monitor.sh
```

## 脚本会做什么

1. 从 `tangsi123/kaiyuan` 下载 Docker 部署脚本和 `linux/amd64` 镜像包。
2. 执行 `docker load` 加载镜像。
3. 首次部署时生成 `futures-monitor-docker/backend.env`，已有配置会保留。
4. 创建 `data`、`logs`、`persist` 目录并启动容器。
5. 等待 `http://127.0.0.1:8000/api/status/` 就绪。

## 常用操作

```bash
docker ps
docker logs -f futures-monitor
docker restart futures-monitor
```

默认访问地址：`http://<服务器IP>:8000/`

修改端口或部署目录：

```bash
WEB_PORT=8001 DEPLOY_DIR=/opt/futures-monitor bash install-futures-monitor.sh
```

配置文件位置：`<部署目录>/backend.env`
