# hongguo-web-docker

红果短剧网页版的 Docker 封装：把 [sunnysky123/hongguo-web](https://github.com/sunnysky123/hongguo-web) 的源码（MIT）打制成可直接运行的容器镜像，并推送到 GHCR。上游业务逻辑一行未改，仅增加 `Dockerfile`、`docker-compose.yml` 与自动构建工作流。

- 初始同步版本：`1.4.0`（commit `4664a3912839f93e206845a1167361fbd60d3e69`）；当前同步版本以仓库内 `.upstream-sha` 为准
- 镜像地址：`ghcr.io/f1161291/hongguo-web-docker:latest`
- 基础镜像：`node:22-alpine`（零第三方 npm 依赖）
- 容器内监听：`0.0.0.0:8000`

## 快速启动

```bash
git clone https://github.com/f1161291/hongguo-web-docker.git
cd hongguo-web-docker
docker compose up -d
```

所有运行参数已直接写在 `docker-compose.yml` 的 `ports` / `environment` 段，无需 `.env`，也无需导出任何 shell 变量。要改端口，直接编辑 `ports` 后执行 `docker compose up -d` 重建容器即可。

`ADMIN_TOKEN` 默认为空。留空时服务首次启动会自动生成管理口令，写入卷内 `server/config/apikeys.json`，并在日志中打印一次；重启后沿用同一口令。需要固定口令时，在 compose 的 `ADMIN_TOKEN` 处填写即可。

打开 `http://<宿主机IP>:8000`。查看状态：

```bash
docker compose ps          # STATUS 应显示 healthy
docker compose logs -f
docker compose down        # 停止，数据卷保留
```

## 配置

全部写死在 `docker-compose.yml`，无需进容器改文件：

| 变量 | 当前值 | 说明 |
| --- | --- | --- |
| 宿主机端口 | `8000` | `ports` 段第一项，冒号前为宿主机端口 |
| `ADMIN_TOKEN` | 空 | 留空则首次启动自动生成并持久化；需要固定时填写 |
| `HONGGUO_CACHE_MAX_FILES` | `30` | 解密缓存文件数上限，`0` 表示不限 |
| `HONGGUO_DOWNLOAD_CONCURRENCY` | `2` | 同时下载集数，范围 1–8 |
| `HG_DEVICE_ID` | 留空 | 留空则自动生成；多实例部署时给每个实例填不同值 |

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

## 更新与自行构建

compose 已移除 `build` 段，只使用 GHCR 上的现成镜像。更新镜像：

```bash
docker compose pull
docker compose up -d
```

确实要在本地构建时，手动执行（构建阶段会跑上游 244 项自检）：

```bash
docker build -t hongguo-web:local .
```

本地构建未注入版本时镜像 label 显示 `dev`；GitHub Actions 构建会自动从 `package.json` 读取版本并写入 `app-version` label。`org.opencontainers.image.version` 由 Actions 元数据组件管理，记录的是镜像标签（如 `latest`）。

`.github/workflows/docker.yml` 在推送到 `main`、打 `v*` 标签或手动触发时，用 GitHub Actions 构建并推送镜像到 GHCR，同时写入 `latest`、版本标签与短 SHA 标签。GHCR 包当前为公开，可直接匿名拉取。

## 安全提示

- 容器监听 `0.0.0.0`；`ADMIN_TOKEN` 留空时首次启动自动生成，公网部署建议显式设置固定值。
- 不建议直接暴露到公网；放在反代之后并限制来源更稳妥。
- 本项目仅供技术研究与学习，请勿用于批量抓取或传播受版权保护的内容。

## 许可

上游源码遵循 MIT License，见 [LICENSE](LICENSE)。本仓库的容器化封装同样按 MIT 提供。
