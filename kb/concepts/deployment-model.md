---
title: Deployment model — container, directories, environment contract
created: 2026-12-14
updated: 2026-12-14
type: concept
tags: [deployment, configuration, operations]
sources: [raw/articles/docs-install-operations-capture.md]
confidence: high
---

# Deployment model

The unit of deployment is one Compose service. `compose.yaml` names the project
`craft-apps` and defines a single service, `host`, built from `./host` or
pulled as `ghcr.io/aureliob/artcraft-web-launcher`, with `latest`, a minor pin
such as `0.4`, or an exact release tag. There is no database server, no Docker
socket and no GPU: the binary is a static ELF in a distroless image.
^[raw/articles/docs-install-operations-capture.md]

## Host contract

Five bind-mounted directories plus one optional. Their container paths are
fixed; only the host side is configurable.

- `CONFIG_DIR`, read-only at `/config` — `config.toml`, the GitHub token file,
  the OIDC client secret.
- `DATA_DIR` at `/srv/data` — releases, `current` pointers, `.staging/`.
- `STATE_DIR` at `/srv/state` — per-app state, history, lock, heartbeat,
  accounts (`users.sqlite3`), discovered apps.
- `CACHE_DIR` at `/srv/cache` — verified archives, API cache, screenshots.
- `WORK_DIR` at `/srv/work` — in-progress downloads.
- `LOG_DIR` (optional) at `/srv/logs` — rotated `updater.log`, enabled with
  `compose.logs.yaml` and `COMPOSE_FILE`.

Rules that bite during a first install:

- Compose sets `create_host_path: false`, so missing directories make
  `docker compose up` fail instead of Docker creating root-owned ones. Nothing
  in the stack ever changes ownership.
- The directories must be separate and not nested; `doctor` checks it. Only
  logs may live inside state.
- Staging happens inside `DATA_DIR/.staging`, so `DATA_DIR` must share one
  filesystem with the release tree for publication to be a single rename.
  `WORK_DIR` and `CACHE_DIR` may sit elsewhere.
- Relative host paths resolve from the project directory; production setups
  should use absolute paths. Paths may contain spaces.

## Three configuration layers

1. **`.env`** — Compose settings and host-side mount sources: `RUN_UID`,
   `RUN_GID`, optional `SUPPLEMENTAL_GID`, `FILE_UMASK`, the five directory
   paths, `BIND_ADDRESS`/`PORT`, `IMAGE`, `LOG_LEVEL`.
2. **`config.toml` in `CONFIG_DIR`** — behaviour: `[server]`, `[updater]`,
   `[limits]`, `[retention]`, `[auth]`, `[admin]`, `[launcher]`,
   `[discovery]`, `[apps.<id>]`. Read at process start; a change needs
   `docker compose restart host`. Unknown keys are rejected, and built-in apps
   reject changes to their definitions.
3. **Process environment** — `CRAFT_CONFIG`, `CRAFT_DATA_DIR`,
   `CRAFT_STATE_DIR`, `CRAFT_CACHE_DIR`, `CRAFT_WORK_DIR`, `CRAFT_LOG_DIR`,
   `CRAFT_LOG_LEVEL`, `FILE_UMASK`, `CRAFT_ALLOW_ROOT`. `CRAFT_HOST_*` and
   `RUN_UID`/`RUN_GID` are doctor-only: they describe the host side and never
   move a container path.

Mutating commands refuse to run as root unless `CRAFT_ALLOW_ROOT=1`, and
`doctor` still reports root as a failure — the deployment identity is meant to
be non-root, set once on the host.

## Exposure and health

- The container publishes plain HTTP on `BIND_ADDRESS:PORT`, default
  `0.0.0.0:8080`. Docker-published ports bypass host firewalls such as ufw, so
  narrowing `BIND_ADDRESS` to one address is the only reliable restriction.
- Plain HTTP from another machine is not a secure context: WebGPU, the Origin
  Private File System and the clipboard API are unavailable, and two of the
  apps fall back from OPFS to IndexedDB. An HTTPS reverse proxy is the normal
  production shape; list it in `[server] trusted_proxies` so forwarded
  proto/host and proxy identities are honoured.
- Compose probes `craft-host healthcheck` every 30 s (3 retries, 20 s start
  period), which is liveness only: an updater fault cannot restart a working
  server. For routing, `GET /healthz` is liveness and `GET /readyz/<app>` is
  readiness (503 until a release is active).
- `/status.json` is public and non-sensitive: versions, pin/block/pending
  state, timestamps and short error summaries with container paths reduced to
  directory names.

## First start, upgrade and sizing

- Run `docker compose run --rm host doctor --offline` before `up -d`, then
  `docker compose exec host craft-host doctor` once the stack is up; `doctor`
  exits non-zero on any `FAIL` and prints a preparation command per problem.
- On the very first start the apps install in the background; the launcher
  shows "being installed" and the entry paths serve a self-refreshing 503 page.
- Upgrading the launcher is `docker compose pull && docker compose up -d`.
  Installed releases, state, cache and accounts survive.
- Sizing measured in October 2026: one release of each of twelve apps is about
  730 MB in `DATA_DIR` (about 300 MB of that is `.br`/`.gz` copies) and about
  250 MB of downloaded archives in `CACHE_DIR`; LightCraft alone contributes a
  100 MB archive.

## Backup and recovery

- `CONFIG_DIR` and `STATE_DIR` are the irreplaceable pair; `STATE_DIR` is small
  but holds pins, blocks, pending state and the account database. Copy
  `users.sqlite3` while the server is stopped, or with SQLite's `.backup`.
- `DATA_DIR` is optional: releases can be re-downloaded, but old versions may
  vanish upstream, so a backup is what preserves rollback. `CACHE_DIR` and
  `WORK_DIR` are reproducible.
- On start the server removes `.staging` and partial downloads and reconciles
  state with the `current` symlinks, which only ever name complete releases.

## Deployment environments (operator)

The stack ships to Dokploy, with two environments: `uat` deploys the `uat`
branch and `production` deploys `main`. This is a deployment-target fact from
the operator, not something `docs/` states — the repository documents a single
Compose stack and leaves hosting to whoever runs it. Treat that mapping as
configuration of the platform, not of the service.

## Related

- [[service-architecture]] — what runs inside the container
- [[security-boundary]] — the hardening the Compose file enforces
- [[update-and-discovery-lifecycle]] — what needs backing up and why
