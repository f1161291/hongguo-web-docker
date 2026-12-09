# syntax=docker/dockerfile:1
# 红果短剧网页版 · 容器镜像
# 上游源码：https://github.com/sunnysky123/hongguo-web （MIT，见 LICENSE）
# 本项目仅增加容器化封装，不改动上游业务逻辑。

# ---------- 阶段 1：用上游自检套件验证源码与运行时兼容 ----------
FROM node:22-alpine AS verify
WORKDIR /app
COPY package.json ./
COPY server/ ./server/
COPY web/ ./web/
# 244 项自检覆盖签名、CENC 解密、缓存与配置；任一失败即中断构建。
RUN node server/src/main.js --selftest

# ---------- 阶段 2：最终运行镜像 ----------
FROM node:22-alpine

# 版本由构建流程从 package.json 注入；未注入时标记为 dev，避免写死过期版本。
ARG VERSION=dev
LABEL org.opencontainers.image.title="hongguo-web-docker" \
      org.opencontainers.image.description="红果短剧网页版（自托管 Node.js 播放器）容器镜像" \
      org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.app-version="${VERSION}" \
      org.opencontainers.image.source="https://github.com/f1161291/hongguo-web-docker" \
      org.opencontainers.image.url="https://github.com/sunnysky123/hongguo-web" \
      org.opencontainers.image.licenses="MIT"

ENV NODE_ENV=production \
    BIND_HOST=0.0.0.0 \
    PORT=8000 \
    HG_OPEN_BROWSER=false \
    HONGGUO_DATA_DIR=/app/data \
    HONGGUO_DOWNLOAD_DIR=/app/data/download

WORKDIR /app

# 从已通过自检的阶段复制成品，避免二次构建差异。
COPY --from=verify /app/package.json ./package.json
COPY --from=verify /app/server/ ./server/
COPY --from=verify /app/web/ ./web/

# apikeys.json 存放设备身份、链路密钥与管理口令，必须按实例持久化。
# 自检阶段会生成一份临时身份，这里重置为空对象，让每个容器首次启动自行签发。
RUN mkdir -p /app/data/download /app/server/config \
    && printf '{}\n' > /app/server/config/apikeys.json \
    && chown -R node:node /app/data /app/server/config /app/web

# 非 root 运行。若改用宿主机 bind mount，请将宿主目录属主设为 1000:1000。
USER node

EXPOSE 8000

# config 卷同时保存 apikeys.json 与 config.json；data 卷保存解密缓存与下载剧集。
VOLUME ["/app/server/config", "/app/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
    CMD wget -q -O /dev/null http://127.0.0.1:8000/health || exit 1

CMD ["node", "server/src/main.js"]
