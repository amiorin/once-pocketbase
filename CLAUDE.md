# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

A Dockerfile that builds `once-pocketbase`, a single-container PocketBase deployment for [Basecamp Once](https://github.com/basecamp/once). The image bundles Caddy, PocketBase, Litestream, and Hivemind — there is no application code, no tests, no build step beyond `docker build`. All four binaries are downloaded from upstream GitHub releases during the image build.

## Runtime architecture

Tini (PID 1) → Hivemind reads `/app/Procfile` and runs two processes:

1. **caddy** — listens on `:80`. Serves `/up` directly (Once's health check) and reverse-proxies everything else to `localhost:8090`. The global `protocols h1` block forces HTTP/1.1 because Once's edge proxy is h1-only.
2. **litestream** — runs `entrypoint.sh`: first `litestream restore -if-db-not-exists -if-replica-exists` (pulls the SQLite snapshot from S3 only if the local DB is missing AND a replica exists; first boot with empty S3 is a no-op), then `exec litestream replicate -exec "pocketbase serve …"` so Litestream becomes PocketBase's parent.

**PocketBase is intentionally not a third Procfile entry.** The `-exec` supervision is what guarantees Litestream is replicating before PocketBase accepts writes, and that any of {PocketBase exits, Litestream exits, Caddy exits} cascades to a clean container restart. Splitting PocketBase out would race with replication on cold boot.

## Persistent state

`/storage` is declared as a `VOLUME` and must be mounted for any persistence:

- `/storage/pb_data/data.db` — PocketBase SQLite DB. Litestream's shadow WAL and generation files live alongside it (Litestream's default).
- `/storage/pb_public/` — PocketBase `--publicDir`.

## Runtime config

`litestream.yml` uses `${VAR}` expansion (Litestream's built-in os.Expand). Required env vars: `LITESTREAM_BUCKET`, `LITESTREAM_PATH`, `LITESTREAM_REGION`, `LITESTREAM_ACCESS_KEY_ID`, `LITESTREAM_SECRET_ACCESS_KEY`. `LITESTREAM_ENDPOINT` is optional — leave empty for AWS, set for R2 / MinIO / other S3-compatible backends.

## Versioning

Caddy, PocketBase, Litestream, and Hivemind are resolved to their **latest** GitHub release at `docker build` time via unauthenticated `api.github.com` calls. Consequences:

- Builds are not byte-reproducible. Pin versions inline in the Dockerfile if reproducibility matters.
- Frequent local rebuilds can hit anonymous rate limits — pass `GH_TOKEN` through as a build arg if iterating.

Litestream's release filenames use `x86_64` / `arm64`; the others use `amd64` / `arm64`. The `case "$TARGETARCH"` block in the Dockerfile handles the mapping — keep it in sync when adding architectures.

## Commands

Local single-arch build (loadable into the local Docker engine):

```
docker buildx build --platform linux/arm64 -t once-pocketbase:dev --load .
```

Multi-arch build matching CI (cannot be `--load`ed; use `--push` or omit for cache-only):

```
docker buildx build --platform linux/amd64,linux/arm64 -t once-pocketbase:dev .
```

CI (`.github/workflows/docker.yml`) builds multi-arch and pushes to `ghcr.io/<owner>/<repo>` on push to `main` and on `v*` tags; pull requests build but don't push.
