# hongguo-web-docker

红果短剧网页版的 Docker 封装：把 [sunnysky123/hongguo-web](https://github.com/sunnysky123/hongguo-web) 的源码（MIT）打制成可直接运行的容器镜像，并推送到 GHCR。上游业务逻辑一行未改，仅增加 `Dockerfile`、`docker-compose.yml` 与自动构建工作流。

- 上游同步版本：`1.4.0`，commit `4664a3912839f93e206845a1167361fbd60d3e69`
- 镜像地址：`ghcr.io/f1161291/hongguo-web-docker:latest`
- 基础镜像：`node:22-alpine`（零第三方 npm 依赖）
- 容器内监听：`0.0.0.0:8000`

## 快速启动

```bash
git clone https://github.com/f1161291/hongguo-web-docker.git
cd hongguo-web-docker
cp .env.example .env
# 必须修改 .env 里的 ADMIN_TOKEN，例如：openssl rand -hex 24
docker compose up -d
```

`.env` 不是必需的，它只是给 Compose 提供变量值的其中一种方式。也可以直接导出 shell 环境变量（优先级高于 `.env`）：

```bash
export ADMIN_TOKEN=$(openssl rand -hex 24)
export HOST_PORT=8000
docker compose up -d
```

还可以用 `docker compose --env-file /绝对路径/我的.env up -d` 指定任意路径的变量文件。不建议把口令明文写进 `docker-compose.yml`，那会随仓库一起提交。

打开 `http://<宿主机IP>:${HOST_PORT}`（默认 8000）。查看状态：

```bash
docker compose ps          # STATUS 应显示 healthy
docker compose logs -f
docker compose down        # 停止，数据卷保留
```

## 配置

全部通过 `.env` 与 compose 环境变量注入，无需进容器改文件：

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `HOST_PORT` | `8000` | 宿主机映射端口 |
| `ADMIN_TOKEN` | 必填 | 管理接口口令；未设置时 compose 拒绝启动 |
| `HONGGUO_CACHE_MAX_FILES` | `30` | 解密缓存文件数上限，`0` 表示不限 |
| `HONGGUO_DOWNLOAD_CONCURRENCY` | `2` | 同时下载集数，范围 1–8 |
| `HG_DEVICE_ID` | 自动生成 | 多实例部署时给每个实例填不同值 |

需要修改上游其它配置（如 `upstream.api_host`、限流参数）时，可编辑命名卷内的 `server/config/config.json` 后重启容器：

```bash
docker compose exec hongguo-web sh -c 'vi /app/server/config/config.json'
docker compose restart
```

## 数据持久化

| 卷 | 挂载点 | 内容 |
| --- | --- | --- |
| `hongguo-config` | `/app/server/config` | `config.json`、`apikeys.json`（设备身份 / 链路密钥 / 管理口令） |
| `hongguo-data` | `/app/data` | `stream-cache/` 解密缓存、`download/` 剧集下载 |

首次启动 Docker 会把镜像内预置的文件复制进命名卷，因此升级镜像不会丢失身份与下载内容。若改成宿主机 bind mount，需先把宿主目录属主设为 `1000:1000`（容器内以 `node` 用户运行）。

## 自动同步上游

`.github/workflows/sync-upstream.yml` 每小时检查一次上游 `sunnysky123/hongguo-web` 的 `main` 分支（也可在 Actions 页面手动运行）。发现新提交后自动同步 `server/`、`web/`、`package.json`、`LICENSE`，把新提交 SHA 写入 `.upstream-sha` 并推送到本仓库；这次推送会再次触发镜像构建，因此镜像会跟着上游更新。运行态文件 `apikeys.json`、`stream-cache/` 与容器化文件不会被覆盖。

## 网络加速（可选）

网络访问 GitHub / GHCR 不畅时，可使用第三方加速入口 `https://js.xiray.de5.net/`（只读拉取，不要向它提交任何凭据）：

```bash
# 加速克隆本仓库
git clone https://js.xiray.de5.net/https://github.com/f1161291/hongguo-web-docker.git

# 加速拉取已发布的 GHCR 镜像（前缀式，registry-mirrors 只对 docker.io 生效）
docker pull js.xiray.de5.net/ghcr.io/f1161291/hongguo-web-docker:latest
```

若要用加速地址启动 compose，把 `docker-compose.yml` 中的 `image` 改为：

```yaml
image: js.xiray.de5.net/ghcr.io/f1161291/hongguo-web-docker:latest
```

## 自行构建镜像

```bash
docker compose build                 # 本地构建，构建阶段会跑上游 244 项自检
docker compose up -d
# 或只构建并打自定义标签
docker build --build-arg VERSION=1.4.0 -t hongguo-web:local .
```

`.github/workflows/docker.yml` 在推送到 `main`、打 `v*` 标签或手动触发时，用 GitHub Actions 构建并推送镜像到 GHCR，同时写入 `latest`、版本标签与短 SHA 标签。GHCR 包可见性如为私有，请在仓库右侧 Packages 页面手动改为 Public。

## 安全提示

- 容器监听 `0.0.0.0`，`ADMIN_TOKEN` 必须设置为足够长的随机值。
- 不建议直接暴露到公网；放在反代之后并限制来源更稳妥。
- 本项目仅供技术研究与学习，请勿用于批量抓取或传播受版权保护的内容。

## 许可

上游源码遵循 MIT License，见 [LICENSE](LICENSE)。本仓库的容器化封装同样按 MIT 提供。
