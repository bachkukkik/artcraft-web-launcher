---
source_paths:
  - docs/install.md
  - docs/operations.md
  - compose.yaml
  - .env.example
ingested: 2026-12-14
sha256: 3e6765cf2e4ac9287ebfd76ffa5fe65b6bcec323b2f363eb7d4357813179557d
---

# Capture: install and operations model

Immutable capture of `docs/install.md`, `docs/operations.md`, `compose.yaml`
and `.env.example` at commit `571b17b` (branch `feat/agentic-scaffold`),
ingest 2026-12-14. Quotes are exact in text and hard-wrapped at 76 columns
inside blockquotes; the directory, health and backup tables are normalized to
lists (markdown table cells cannot be wrapped) and are labelled as such.

## Identity and directories

> Edit `.env` (copy `.env.example`). Host paths are bind-mount sources;
container paths are fixed:
>
> — `docs/install.md`, "1. Choose identity and directories"

Normalized from the directory table in the same section:

- `CONFIG_DIR` -> `/config`, read-only: `config.toml`, the GitHub token file
  and the OIDC client secret.
- `DATA_DIR` -> `/srv/data`, read-write: releases
  (`releases/<app>/<version>`, `current` pointers) and `.staging/`.
- `STATE_DIR` -> `/srv/state`, read-write: per-app state, history, lock,
  heartbeat, accounts (`users.sqlite3`) and discovered apps.
- `CACHE_DIR` -> `/srv/cache`, read-write: verified release archives, the API
  response cache and screenshots.
- `WORK_DIR` -> `/srv/work`, read-write: in-progress downloads.
- `LOG_DIR` (optional) -> `/srv/logs`, read-write: rotated `updater.log`.

The rules that follow the table:

> - Relative host paths resolve from the project directory; production setups
>   should use absolute paths. Paths may contain spaces.
> - The directories must be separate and not nested in each other; `doctor`
>   checks this.
> - `WORK_DIR` and `CACHE_DIR` may be on other filesystems. Staging always
>   happens inside `DATA_DIR/.staging` so that publishing is one atomic rename
>   on one filesystem.
> - No document workspace is mounted: the browser apps cannot use server
>   folders.
>
> — `docs/install.md`, "1. Choose identity and directories"

## Compose contract

> Compose uses `create_host_path: false`, so missing directories make `docker
compose up` fail instead of Docker creating root-owned ones.
>
> — `docs/install.md`, "2. Prepare the directories"

The opening of `compose.yaml`, quoted exactly:

```yaml
name: craft-apps

services:
  host:
    build: ./host
    image: ${IMAGE:-ghcr.io/aureliob/artcraft-web-launcher:latest}
    init: true
    read_only: true
    cap_drop: [ALL]
    security_opt: ["no-new-privileges:true"]
```

The rest of the file adds the bind mounts (each with `create_host_path: false`),
`tmpfs` for `/tmp`, the published port from `BIND_ADDRESS`/`PORT`, the
`craft-host healthcheck` probe, and the `CRAFT_HOST_*` variables that only
`doctor` reads. `name: craft-apps` is the Compose project name.

## GitHub token and secrets

> Optional, but recommended: it raises the API limit from 60 to 5000 requests
per hour, and unchanged release lists then cost no quota. Without one, each
check uses one request per app (15 with the built-in apps), and the 60 are
shared by everything behind the same public IP address: scheduled checks
then use at most 30 per hour (the interval stretches with many apps) and
pause while GitHub reports 10 or fewer left. A fine-grained token with
read-only access to public repositories is enough:
>
> — `docs/install.md`, "GitHub token"

The token is written to a file inside `CONFIG_DIR` and named by
`[updater] github_token_file`; its contents are never reproduced here. The
document states the rule:

> Secrets in `CONFIG_DIR` are never logged, printed or served.
>
> — `docs/install.md`, "GitHub token"

## Check and start

Exact commands from the install sequence:

```sh
docker compose pull
docker compose run --rm host doctor --offline
docker compose up -d
docker compose exec host craft-host doctor
```

The last command also checks GitHub and OIDC connectivity. `doctor` exits
non-zero on any `FAIL` and prints a preparation command per problem; the image
has no shell, so commands run through `docker exec` or `docker compose exec`.

## Status and health

Normalized from the "Status and health" table in `docs/operations.md`:

- Liveness: `GET /healthz` and the Compose health check, meaning the HTTP
  server answers.
- App readiness: `GET /readyz/<app>`, 200 once a release is active, 503 before.
- Updater heartbeat: `/admin`, `status`, a launcher notice, meaning the
  background updater is alive.
- Freshness and failures: `/admin`, `status`, `/status.json`, carrying last
  check, last update, latest, pending and errors.

> `/status.json` is public and non-sensitive: versions, pin/block/pending
state, timestamps and short error summaries with container paths replaced by
directory names. Disabled apps are omitted. A stalled updater never fails
the health check, so it cannot cause a working server to restart.
>
> — `docs/operations.md`, "Status and health"

> On the very first start the launcher lists apps as "being installed" and
their entry paths serve a self-refreshing page with HTTP 503 until the first
release is published.
>
> — `docs/operations.md`, "Status and health"

## Backup and recovery

Normalized from the backup table in `docs/operations.md`:

- `CONFIG_DIR`: back up. Configuration, token and OIDC secret; protect the
  backup.
- `STATE_DIR`: back up. Pins, blocks, pending, history and accounts
  (`users.sqlite3`); small; protect the backup.
- `DATA_DIR`: optional. Releases can be re-downloaded, but old versions may
  disappear upstream, so a backup preserves the ability to roll back.
- `CACHE_DIR`, `WORK_DIR`: no. Reproducible.

> Back up while no update is running (`status` shows the heartbeat phase
`idle`), or stop the container first.
>
> — `docs/operations.md`, "Backup"

> - **Crash or power loss during an update.** On start the server removes
>   `.staging` and partial downloads and reconciles state with the `current`
>   symlinks, which only ever name complete releases. `update` performs the
>   same reconciliation.
> - **Lost or corrupt state.** Release directories carry `.craft-release.json`
>   markers; delete the app's file in `STATE_DIR/apps/` and run `update` to
>   rebuild the record from disk. Pins, blocks and pending activations have to
>   be set again. A corrupt record shows as `state` failure in status instead
>   of being treated as empty.
> - **Release directory without a marker** (not created by the updater). Left
>   untouched and not served; remove it by hand.
> - **Restore from backup.** Restore `CONFIG_DIR`, `STATE_DIR` and
>   (optionally) `DATA_DIR`, then start the stack; reconciliation drops
>   records of releases that are not on disk.
>
> — `docs/operations.md`, "Recovery"

## HTTPS and the reverse proxy

> The container publishes plain HTTP on `BIND_ADDRESS:PORT` (default
`0.0.0.0:8080`, every host interface). Docker-published ports bypass host
firewalls such as ufw; set `BIND_ADDRESS` to one address (for example the
LAN address, or `127.0.0.1` behind a local proxy) to narrow it.
> Plain HTTP from another machine is not a secure context. Observed in
Chromium over `http://<LAN address>`: the classic apps load and show their
start screens, but `navigator.gpu` (WebGPU) and the Origin Private File
System are unavailable, as is the clipboard API. According to the apps' own
hosting notes, rendering then falls back to WebGL2, and EffectCraft and
LightCraft fall back from OPFS to IndexedDB (EffectCraft: or memory only,
which keeps nothing after the tab closes). Saving and reopening projects
over plain HTTP has not been tested. For full functionality on the LAN,
serve it through an HTTPS reverse proxy with a certificate the clients
trust:
> - Redirects are relative, so the site works under any host name and behind a
>   path prefix.
> - List the proxy in `[server] trusted_proxies` so `X-Forwarded-Proto/-Host`
>   are honoured (secure cookies, admin host matching) and, with `[auth]
>   methods = ["proxy"]`, its identity headers.
> - `/admin` is on the apps' port; optionally give it a host name of its own
>   (`[admin] host`), see [admin.md](admin.md#same-origin-as-the-apps).
> - Browser storage is per origin: a LAN name and a public name for the same
>   server have separate app libraries. Pick one canonical host name per app.
> - `/healthz` (process alive) and `/readyz/<app>` (app installed) suit proxy
>   health checks.
>
> — `docs/install.md`, "HTTPS and the reverse proxy"

## Upgrading the launcher itself

> App updates are automatic. To update the launcher itself:
>
> — `docs/install.md`, "Upgrading"

```sh
docker compose pull
docker compose up -d
```

Installed releases, state and cache are kept; with a standalone binary the
binary is replaced and the service restarted.

## What this capture supports

The deployment unit is one hardened Compose service (`craft-apps`) whose whole
contract is five bind-mounted directories plus `.env`; health is liveness plus
per-app readiness, and an updater fault is deliberately not a liveness signal.
See [[deployment-model]] and [[security-boundary]].
