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
