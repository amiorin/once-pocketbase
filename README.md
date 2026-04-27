# once-pocketbase

A single-container [PocketBase](https://github.com/pocketbase/pocketbase) deployment for [Basecamp Once](https://github.com/basecamp/once), with continuous SQLite streaming replication to S3 via [Litestream](https://github.com/benbjohnson/litestream).

Multi-arch image (`linux/amd64`, `linux/arm64`), based on Alpine.

## What's inside

- **[PocketBase](https://github.com/pocketbase/pocketbase)** — the application, listening internally on `:8090`.
- **[Caddy](https://caddyserver.com/)** — terminates HTTP on `:80`, serves `/up` for Once's health check, reverse-proxies everything else to PocketBase.
- **[Litestream](https://github.com/benbjohnson/litestream)** — supervises PocketBase, restores the SQLite database from S3 on cold boot, and streams the WAL to S3.
- **[Hivemind](https://github.com/DarthSim/hivemind)** — Procfile-based supervisor for Caddy and Litestream.

## Usage

```sh
docker run -d \
  -p 80:80 \
  -v once-pocketbase:/storage \
  -e LITESTREAM_BUCKET=my-bucket \
  -e LITESTREAM_PATH=once-pocketbase/data.db \
  -e LITESTREAM_REGION=us-east-1 \
  -e LITESTREAM_ACCESS_KEY_ID=... \
  -e LITESTREAM_SECRET_ACCESS_KEY=... \
  ghcr.io/amiorin/once-pocketbase:latest
```

PocketBase admin UI is at `/_/`, the API is at `/api/*`. Health check: `curl http://localhost/up`.

### Environment variables

| Variable | Required | Description |
| --- | --- | --- |
| `LITESTREAM_BUCKET` | yes | S3 bucket name |
| `LITESTREAM_PATH` | yes | Object key/prefix for the replica |
| `LITESTREAM_REGION` | yes | S3 region |
| `LITESTREAM_ACCESS_KEY_ID` | yes | S3 access key |
| `LITESTREAM_SECRET_ACCESS_KEY` | yes | S3 secret key |
| `LITESTREAM_ENDPOINT` | no | Custom S3 endpoint for R2, MinIO, etc. Leave empty for AWS S3. |
| `SUPERUSER_EMAIL` | no | If set together with `SUPERUSER_PASSWORD`, a PocketBase superuser is upserted on every container start. |
| `SUPERUSER_PASSWORD` | no | Password for the superuser above. Must be at least 8 characters. |

### Storage

All persistent state lives under `/storage` — mount a volume there:

- `/storage/pb_data/data.db` — PocketBase SQLite database (this is what Litestream replicates).
- `/storage/pb_public/` — static files served by PocketBase.

If the container starts with `/storage/pb_data/data.db` missing but a Litestream replica exists in S3, the database is automatically restored from S3 before PocketBase boots.

## Once integration

The image meets Once's container contract:

- Listens on port `80`.
- `GET /up` returns `200 OK` with plaintext body `OK`.
- Speaks HTTP/1.1 only, matching Once's edge proxy.

## Building locally

Single arch, loaded into the local Docker engine:

```sh
docker buildx build --platform linux/arm64 -t once-pocketbase:dev --load .
```

Multi-arch (matches CI; can't be `--load`ed — push or omit):

```sh
docker buildx build --platform linux/amd64,linux/arm64 -t once-pocketbase:dev .
```

Caddy, PocketBase, Litestream, and Hivemind are pinned to their latest GitHub releases at build time. Frequent rebuilds may hit GitHub's anonymous API rate limits — pass `GH_TOKEN` through if needed.

## Releases

`.github/workflows/docker.yml` builds the multi-arch image and publishes to `ghcr.io/amiorin/once-pocketbase` on push to `main` and on `v*` tags.
