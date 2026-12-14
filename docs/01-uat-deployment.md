# 01 — UAT Deployment

## What

The UAT stack is the `artcraft-uat` compose application in the org's Dokploy
instance, deploying the `uat` branch of this repository to
`https://artcraft-uat.bachkukkik.com/` from an image this fork builds itself.

## Why

- Promotion runs UAT → `main`, so a change must be exercised on the same host
  that serves production before it is merged forward.
- This fork builds its own image for UAT, so what is verified is the branch's
  source, not the upstream release published to GHCR.
- The stack must coexist with the sibling production stack on one Docker host,
  which is why it publishes no host port and keeps project-scoped volumes.
- Dokploy's generated domain routing did not match this app, so the route is
  declared in the compose file instead of in a control-plane record.

## How

### Control-plane objects

Read from the Dokploy control plane during this session.

| Object | Value |
| --- | --- |
| Project | `artcraft-web-launcher`, id `vsVo5Zv5sry5XRbGcA4S-` |
| Environment `production` | `eqrwejmOixUXqTzeEioCA` |
| Environment `uat` | `UV8q0euhlnpX_kOJP0YUS` |
| Compose app | `artcraft-uat`, compose id `9jheH-GwAzljoXQHdraUt` |
| Platform appName | `compose-override-haptic-system-w1vs9o` |
| Source | `github`, repo `artcraft-web-launcher`, owner `bachkukkik` |
| Branch | `uat` |
| Compose path | `./docker-compose.dokploy.yml` |
| composeType | `docker-compose`, `autoDeploy: true` |

The container name Dokploy derives from the appName is
`compose-override-haptic-system-w1vs9o-host-1`.

### Delivery chain

`uat` branch → Dokploy compose app → `docker-compose.dokploy.yml` → image built
from `./host` on the Dokploy host → `host` service on container port 8080
reached by Traefik over `dokploy-network`.

The compose file is a complete standalone file, not an override: Dokploy runs
one compose path with
`-f docker-compose.dokploy.yml up -d --build --remove-orphans`.
No host port is published, so the UAT and production stacks cannot collide on
8080.

### Writable state

The four writable directories are project-scoped named volumes —
`craft-data`, `craft-state`, `craft-cache`, `craft-work` — mounted at
`/srv/data`, `/srv/state`, `/srv/cache`, `/srv/work`.

A one-shot `init` service runs as root before `host` starts
(`depends_on: init: condition: service_completed_successfully`), creating each
mountpoint, `chown`-ing it to `RUN_UID:RUN_GID`, and setting mode 2770. `host`
runs read-only and cannot chown its own volumes, and a fresh named volume is
`root:root`; without this service the server cannot write its own directories.

### Configuration

`/config/config.toml` is a read-only bind of `deploy/config.dokploy.toml`,
which is `config.example.toml` with `trusted_proxies` set for the proxy
network. The admin interface stays disabled. The bind uses
`create_host_path: false`, and a missing file would fall back to built-in
defaults.

### Resource bounds

`deploy.resources.limits` — `host`: memory `1G`, cpus `2.0`; `init`: memory
`32M`, cpus `0.1`. Both stacks share one host, so an unbounded updater
extracting into the data and cache directories could starve the sibling stack
and the Traefik in front of both.

### Routing

The route is ten container labels on the `host` service in
`docker-compose.dokploy.yml`, read by Traefik's docker provider off the
container itself:

- `traefik.enable: "true"` and
  `traefik.docker.network: "dokploy-network"`.
- Router `artcraft-uat-http` — rule `Host(...)`, entrypoint `web`,
  service `artcraft-uat`.
- Router `artcraft-uat-https` — same rule, entrypoint `websecure`, `tls:
  "true"`, same service.
- Service `artcraft-uat` — `loadbalancer.server.port: "8080"`.

Two routers share one Host deliberately: Cloudflare terminates TLS in front of
the origin, so `web` is the router that must answer, while `websecure` covers a
direct origin TLS request against Traefik's default certificate. Neither router
sets `tls.certresolver` — an empty resolver makes a compose label router
TLS-only on `web`, where it then never matches.

## Verification

Public HTTP surface, run after the deployment at 02:54:45:

```bash
curl -sS -o /dev/null -w '%{http_code}\n' https://artcraft-uat.bachkukkik.com/
curl -sS https://artcraft-uat.bachkukkik.com/healthz
curl -sS -o /dev/null -w '%{http_code}\n' \
  https://artcraft-uat.bachkukkik.com/photocraft/
curl -sS -o /dev/null -w '%{http_code}\n' http://artcraft-uat.bachkukkik.com/
curl -sSI https://artcraft-uat.bachkukkik.com/ | sed -n '1,12p'
```

Container and delivery facts, read from the Dokploy control plane (not shell
commands):

- `docker.getContainersByAppNameMatch` for
  `compose-override-haptic-system-w1vs9o` → container
  `compose-override-haptic-system-w1vs9o-host-1`, state `running`,
  health `healthy`.
- The app's deployment list → six deployments, all status `done`, completing
  at 02:34:30, 02:37:51, 02:39:29, 02:40:01, 02:46:01, 02:54:45 (times as the
  control plane reports them).
- The app's domain records → two rows, one `https`, one plain.
- The compose app's own read-back → `branch uat`,
  `composePath ./docker-compose.dokploy.yml`, `sourceType github`,
  `autoDeploy true`.

## What Works

- The image builds from this repository's source on the Dokploy host and the
  stack comes up: `host` is `running`, `healthy`.
- `https://artcraft-uat.bachkukkik.com/` answers 200 and serves the page titled
  `ArtCraft Web Launcher`.
- `/healthz` answers 200 with the body `ok`.
- An application route, `/photocraft/`, answers 200, so the per-app path
  prefix resolves on this host.
- A plain-HTTP request answers 301 to `https`.
- Response headers carry `content-type: text/html`, `cache-control: no-cache`
  and `x-content-type-options: nosniff`.
- Six deployments in the app's list are all status `done`, and the last one,
  at 02:54:45, produced the 200 responses above.

## What Fails

- **Routing without explicit labels.** For roughly twenty minutes the public
  host answered the reverse proxy's own 404: body `404 page not found`,
  `content-type: text/plain`, `x-content-type-options: nosniff`. The container
  was healthy throughout, so the 404 was Traefik's, meaning no router matched
  the Host — not the launcher being down.
- **Push-triggered deploys are not reliably triggered.** Deployments at
  02:40:01 and 02:46:01 carry a commit title and fired from pushes to `uat`,
  but the squash merge of pull request 3 at about 02:53 produced no deployment
  within a two-minute window, and a manual deploy was issued instead. The cause
  is not established; this is an observation, not a diagnosis.
- **Compose create ignores the git fields.** The create call returned
  `repository`, `owner` and `branch` as null and defaulted `composePath` to
  `./docker-compose.yml`, so the four git fields were applied by a follow-up
  compose update call. This is the shape of the API, not a repository defect.

## Resolution

- **Routing.** The route is declared as the ten labels above in
  `docker-compose.dokploy.yml`, which is on `uat`. Verified: the deployment at
  02:54:45 returned the host to 200. Four hypotheses were closed by evidence
  before the labels were written — a missing domain record (two existed), a
  deploy predating the record (02:39:29 ran after both existed), a bad command
  override (the compose command was cleared and the failure persisted), and
  labels being the org convention (the sibling app that routes successfully
  declares no labels and no `networks` block). The divergence itself is
  recorded as [gap 03](gaps/03-uat-routing.md).
- **Missed push deploy.** Manual deploy, which is supported and which completed
  at 02:54:45. No automatic-trigger fix is claimed here; the trigger path
  remains unestablished.
- **Git fields on create.** A compose update call after create, which is the
  supported sequence.

## Verdict

`partial` — the primary path is verified end to end (source-built image,
healthy container, 200 on the root, `/healthz` and an app route, 301 on plain
HTTP), but push-triggered deployment failed to fire for one merge and its cause
is unresolved, so the stated auto-deploy rule holds for some pushes and not
all.

## Second runtime — Mac mini M2

### What

The same `compose.yaml` stack, unchanged, on a Mac mini M2 — `uname` reports
Darwin arm64 — reached through the terminal of a code-server web IDE on that
host.

### Why

- The first runtime is a Linux amd64 Dokploy host; a multi-arch image is only
  proven on arm64 when something on arm64 pulls it and answers requests.
- The launcher needs no database server, no Docker socket and no GPU, so a
  2 vCPU host should carry it — this record tests that instead of repeating it.

### How

Host: Docker client 28.4.0 against engine `linux/aarch64`, 2 vCPU, 2054828032
bytes of memory.

**Compose plugin.** The CLI ships no compose plugin — `docker compose`
reported an unknown command, `docker-compose` was not found. The standalone
binary is installed into the plugin directory:

```bash
mkdir -p ~/.docker/cli-plugins
curl -SL -o ~/.docker/cli-plugins/docker-compose \
  <docker/compose latest release asset for darwin-aarch64>
chmod +x ~/.docker/cli-plugins/docker-compose
docker compose version
```

The asset is the official `docker/compose` latest release for `darwin-aarch64`,
31680242 bytes; `docker compose version` reports Docker Compose v5.8.1.

**Directories.** The repository is cloned from GitHub to
`/Users/bachkukkik/Archives/git_repo/sandbox/artcraft-web-launcher`; the five
host directories are created before the first start:

```bash
cd /Users/bachkukkik/Archives/git_repo/sandbox/artcraft-web-launcher
mkdir -p local/{config,data,state,cache,work}
chmod 2770 local/{config,data,state,cache,work}
```

**Invocation.** One command; `$PWD` is the absolute path, the continuations
are for width, and no `.env` is written:

```bash
RUN_UID=501 RUN_GID=20 SUPPLEMENTAL_GID=20 FILE_UMASK=0002 \
BIND_ADDRESS=0.0.0.0 PORT=8080 \
CONFIG_DIR="$PWD/local/config" DATA_DIR="$PWD/local/data" \
STATE_DIR="$PWD/local/state" CACHE_DIR="$PWD/local/cache" \
WORK_DIR="$PWD/local/work" \
IMAGE=ghcr.io/bachkukkik/artcraft-web-launcher:edge \
docker compose up -d --no-build
```

`--no-build` is deliberate: a Rust build is heavy on 2 vCPU, and `IMAGE` names
a published tag, so this host verifies the release artifact where the Dokploy
runtime verifies the branch.

**Lowercase bind paths — the trap.** The first `up` failed with the five
directories passed as lowercase `/users/bachkukkik/...` paths:

```
invalid mount config for type bind: bind source path does not exist
```

The directories existed. Docker Desktop on macOS shares `/Users`, and the
daemon cannot resolve the lowercase variant, so the bind source is reported
missing. The identical command with canonical `/Users/...` paths succeeded on
the first attempt.

### Verification

```bash
docker ps
docker exec craft-apps-host-1 craft-host doctor --offline 2>&1 | tail -12
CS=https://vscode-m2.bachkukkik.com
curl -sS "$CS/proxy/8080/healthz"
for r in /proxy/8080/ /proxy/8080/photocraft/ /proxy/8080/nope-not-an-app/; do
  curl -sS -o /dev/null -w "%{http_code} $r\n" "$CS$r"
done
```

All requests run inside the authenticated code-server session.

| Route | Status | Observed |
| --- | --- | --- |
| `/proxy/8080/healthz` | 200 | body `ok` |
| `/proxy/8080/` | 200 | title `ArtCraft Web Launcher` |
| `/proxy/8080/photocraft/` | 200 | per-app prefix resolves |
| `/proxy/8080/nope-not-an-app/` | 404 | unknown app refused |

- `docker ps` → `craft-apps-host-1`, `Up About a minute (healthy)`,
  `0.0.0.0:8080->8080/tcp`.
- `doctor --offline` reports, for each of `DATA_DIR`, `STATE_DIR`, `CACHE_DIR`
  and `WORK_DIR`, a directory writable by `501:20`, owner `501:20`, mode 2770,
  setgid; `DATA_DIR`, `WORK_DIR` and `CACHE_DIR` 206968 MiB free each; the
  release directories share `DATA_DIR`'s filesystem; admin disabled.
- The pulled image is `ghcr.io/bachkukkik/artcraft-web-launcher:edge`, digest
  `sha256:209c898648e6bd4cb3ba821722f602d92ac241c95356fc62f4226668abd74d69`
  — the multi-arch image this repository publishes.

### What Works

- The same `compose.yaml` comes up on arm64 after an environment prefix
  alone: no override file, no edit.
- The container is `healthy` and publishes 8080 on the host.
- `/healthz` answers 200 with `ok`; `/` answers 200 and serves the launcher.
- The per-app prefix resolves — `/photocraft/` 200 — and an unknown app is
  refused with 404 rather than served.
- The four writable directories come up writable by `501:20`, mode 2770 with
  setgid, so the non-root user writes its own state on first boot.

### What Fails

- **Port proxy only.** The stack has no hostname and no public exposure; every
  request above goes through the code-server authenticated port proxy.
- **Session expiry.** The web session expired twice here; the terminal was
  unavailable until the operator signed in again, so a long operation is not
  assumed to survive an expiry.
- **Not the Dokploy file.** This host runs `compose.yaml`, not
  `docker-compose.dokploy.yml`: that file joins an external `dokploy-network`
  and declares Traefik labels that only mean something on the Dokploy host.
- **Directories are not created for you.** Compose never creates or `chown`s
  the five directories; the operator does it before the first start.

### Resolution

- **Port proxy.** Accepted: a one-operator self-host stack reached through the
  IDE. A public route would be a separate deployment with its own proxy.
- **Session expiry.** Sign in again and re-run the step. Nothing in the stated
  deployment path depends on the session staying alive. Measured afterwards:
  across a sign-out and sign-in cycle the container reported `Up 10 minutes
  (healthy)` and the proxy routes answered 200 again, so the process outlives
  the session; only the terminal access does not.
- **Dokploy file.** Not used here — its labels and network are Dokploy facts.
- **Directories.** Create them, mode 2770, before the first `up`.

### Verdict

`works` — `compose.yaml` and the published arm64 image produced a healthy
stack whose health, root and per-app routes were read back with status codes;
the limits are in how it is reached, not in whether it runs.
