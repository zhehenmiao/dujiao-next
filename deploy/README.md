# Server Agent 部署指南（GHCR 镜像 + Cloudflare）

本仓库由 GitHub Actions（`.github/workflows/build-ghcr.yml`）在每次推送 `main` 时自动构建多架构全栈镜像并推送到 GHCR：

- 镜像地址：`ghcr.io/zhehenmiao/dujiao-next:latest`（同时附带 `sha-<7位提交哈希>` 便于回滚）
- 支持架构：`linux/amd64`、`linux/arm64`

## 1. 首次部署步骤（在服务器执行）

### 1.1 登录 GHCR（私有仓库镜像必需）
在 GitHub 创建一个具备 `read:packages` 权限的 Personal Access Token（Classic 或 Fine-grained），在服务器执行：

```bash
echo "<YOUR_GHCR_READ_TOKEN>" | docker login ghcr.io -u zhehenmiao --password-stdin
```

### 1.2 准备部署目录与配置

```bash
mkdir -p /opt/dujiao-next/{db,uploads,logs,redis-data}
cd /opt/dujiao-next
```

将本仓库的 `deploy/docker-compose.yml` 和根目录的 `config.yml.example` 复制到 `/opt/dujiao-next/`，并将 `config.yml.example` 重命名为 `config.yml` 后完成以下必改项：

1. **三个强随机密钥**（执行三次 `openssl rand -hex 32` 分别填入，不可相同）：
   - `app.secret_key`
   - `jwt.secret`
   - `user_jwt.secret`
2. **生产运行模式**：
   - `server.mode: release`
3. **Redis 主机名**（指向 compose 内置服务）：
   - `redis.host: redis`
   - `queue.host: redis`
4. **自定义后台路径**（强烈建议修改，降低扫描风险）：
   - `web.admin_path: "/你的私密后台路径"`
5. **可信反代网段**（配合宿主机 Nginx/Caddy + Cloudflare，禁止填 `0.0.0.0/0`）：
   - 若反代在宿主机，Docker 网桥回源通常为 `172.16.0.0/12`（按实际 `docker network inspect` 结果收紧）及 `127.0.0.1/32`

### 1.3 启动并查看初始管理员账号

```bash
cd /opt/dujiao-next
docker compose pull
docker compose up -d
docker compose logs -f dujiao-next
```

> 首次启动时若 `bootstrap.default_admin_password` 留空，日志会打印一次随机生成的管理员初始密码，请及时保存并开启后台 2FA。

## 2. 日常更新部署（服务器 Agent 标准动作）

本地魔改代码推送到 `main` 且 GitHub Actions 构建完成后，服务器 Agent 只需执行：

```bash
cd /opt/dujiao-next
docker compose pull
docker compose up -d
docker compose ps
```

如需回滚到某个历史版本，将 `docker-compose.yml` 中的 `:latest` 改为对应 `:sha-<短哈希>` 后再次 `docker compose up -d`。

## 3. Cloudflare + 反向代理关键检查项

1. **Cloudflare SSL/TLS**：设为 `Full (strict)`，源站配置 Cloudflare Origin Certificate 或 Let's Encrypt 证书。
2. **支付回调放行**：在 Cloudflare WAF 为支付异步回调路径（`/api/v1/payments/callback`、`/api/v1/payments/webhook/`、`/api/v1/upstream/callback`，以及后台自定义的回调路径）添加 Skip 规则，避免 5 秒盾 / Bot 拦截导致掉单。
3. **Nginx 反向代理示例**：

```nginx
server {
    listen 443 ssl http2;
    server_name shop.example.com;

    ssl_certificate     /etc/nginx/ssl/origin.pem;
    ssl_certificate_key /etc/nginx/ssl/origin.key;

    client_max_body_size 20m;

    location / {
        proxy_pass http://127.0.0.1:8080;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
    }
}
```
