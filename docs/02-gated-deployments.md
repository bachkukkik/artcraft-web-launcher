# 02 — Gated Deployments

## What

Every deployment of this fork puts an oauth2-proxy gate in front of the
launcher: Google sign-in plus a per-deployment e-mail allow-list. It is
declared in the self-host overlay `compose.gate.yaml`, the Dokploy stack
`docker-compose.dokploy.yml` and the launcher config
`deploy/config.dokploy.toml`, and it depends on platform state the repository
does not carry.

## Why

- The launcher's own sign-in knows `user` and `admin`, not clients or tenants,
  and Google's OIDC ID token carries no `groups` claim, so `[auth]
  user_groups` cannot separate one client's deployment from another's.
- The boundary therefore sits in front of the launcher, one gate per client
  group, and the allow-list is that boundary: an address listed on several
  gates belongs to several client groups. See
  [PRD 03](prd/03-gated-access.md).
- The launcher must take identity from the gate and refuse every other peer, so
  a route mistake fails closed instead of serving the launcher unsigned.
- Two stacks of this fork share one Docker host, so neither stack may publish a
  host port, and each needs its own private subnet.

## How

### Identity path

The gate forwards the signed-in address to the launcher as `X-Forwarded-Email`
and group names as `X-Forwarded-Groups`. Its `X-Auth-Request-*` headers go to
the browser, for nginx `auth_request`, and never reach the launcher — which is
why `[auth.proxy]` in `deploy/config.dokploy.toml` reads the `X-Forwarded-*`
names.

| Header | Sent to | Read by the launcher as |
| --- | --- | --- |
| `X-Forwarded-Email` | upstream `host:8080` | `auth.proxy.user_header` |
| `X-Forwarded-Groups` | upstream `host:8080` | `auth.proxy.groups_header` |
| `X-Auth-Request-User` | the browser, as `auth_request` | not read |

Google's ID token carries no `groups` claim, so `[auth] user_groups` has
nothing to match and cannot separate clients. The allow-list of one gate is the
client-group boundary: one Google account on three lists is in three client
groups.

### Allowed addresses

| Runtime | List source | Consumer |
| --- | --- | --- |
| Dokploy | `ALLOWED_EMAILS`, comma-separated, in the platform | one-shot `allowlist` writes `craft-gate` |
| Self-host | `ALLOW_LIST_FILE`, an existing file | bind-mounted into `gate`, read-only |
| Mac mini m2 | per-instance `ALLOW_LIST_FILE` | untracked overlay, `craft-c1` and `craft-c2` |

A whitespace- or comma-only `ALLOWED_EMAILS` yields an empty file, which
refuses everyone: the proxy never falls open.

### Networks

| Stack | Service | Networks | Host port |
| --- | --- | --- | --- |
| Dokploy | `init` | `gate` | none |
| Dokploy | `allowlist` | `gate` | none |
| Dokploy | `host` | `gate` | none |
| Dokploy | `gate` | `gate`, `dokploy-network` | none |
| Overlay | `host` | `gate` | none, `ports: !reset []` |
| Overlay | `gate` | `gate` | `GATE_BIND_ADDRESS:GATE_PORT` → 4180 |

The Dokploy file creates `gate` with `ARTCRAFT_SUBNET`, one /24 per stack —
UAT `10.254.240.0/24`, production `10.254.241.0/24`, both outside Docker's
default pools — and declares no `default` network. `trusted_proxies` in
`deploy/config.dokploy.toml` names exactly those two subnets.

### Platform routing

Dokploy domain records must point at service `gate`, port 4180 — both the
`https` record and the plain one. The Traefik labels sit on `gate`: ten of
them, `traefik.enable`, `traefik.docker.network` and eight router and service
keys. `host` carries no label and publishes no port, so the only request path
is Traefik → `gate:4180` → `host:8080`.

A record pointing anywhere else routes around the gate. Nothing in the
repository checks a record's target; [gap 04](gaps/04-gate-env-parity.md)
records the divergence.

### Environment

| Variable | Consumer | In the repository |
| --- | --- | --- |
| `ARTCRAFT_HOST` | `gate` redirect URI, Traefik rule | name only |
| `ARTCRAFT_ROUTER` | Traefik router and service names | name only |
| `ARTCRAFT_SUBNET` | the `gate` network subnet | name only |
| `ALLOWED_EMAILS` | `allowlist` → `craft-gate` volume | name only |
| `OAUTH2_PROXY_CLIENT_ID` | `gate` | name only |
| `OAUTH2_PROXY_CLIENT_SECRET` | `gate` | name only |
| `OAUTH2_PROXY_COOKIE_SECRET` | `gate` | name only |

Values live in the Dokploy environment, never in the repository. The self-host
overlay reads `GATE_SUBNET`, `GATE_PORT`, `GATE_BIND_ADDRESS`,
`ALLOW_LIST_FILE`, `OAUTH2_PROXY_CLIENT_ID`, `OAUTH2_PROXY_CLIENT_SECRET`,
`OAUTH2_PROXY_REDIRECT_URL` and `OAUTH2_PROXY_COOKIE_SECRET`, all named in
`.env.example`.

### Control plane

Read from the Dokploy API during this session.

| Object | Value |
| --- | --- |
| Project | `artcraft-web-launcher`, `vsVo5Zv5sry5XRbGcA4S-` |
| UAT compose | `artcraft-uat`, `9jheH-GwAzljoXQHdraUt` |
| UAT environment | `uat`, `UV8q0euhlnpX_kOJP0YUS`, branch `uat` |
| UAT appName | `compose-override-haptic-system-w1vs9o` |
| Production compose | `artcraft`, `uTlFRlsEJByDCC7A9Bwu7` |
| Production environment | `production`, `eqrwejmOixUXqTzeEioCA`, branch `main` |
| Production appName | `compose-generate-virtual-capacitor-cg7en8` |
| Compose path, both | `./docker-compose.dokploy.yml` |

The Google OAuth client `artcraft` (project `round-fortress-369108`) holds the
redirect URIs `https://artcraft-uat.bachkukkik.com/oauth2/callback` and
`https://artcraft.bachkukkik.com/oauth2/callback`. A separate client
`artcraft-m2-test` serves the two throwaway m2 URLs. The consent screen is
`In production`, user type `External`.

### Delivery

Pull requests #10–#13 land on `uat`; #14 carries `uat` into `main` as a squash
merge. Push-triggered deploys did not fire for three merges, so each deploy was
`POST /api/compose.deploy` and was confirmed by the deployment's `createdAt`.
Three temporary diagnostic commits on `uat` — trust-all, IPv6-only, and a
sidecar sharing `host`'s network namespace — were reverted.

The API surface used: `GET /api/deployment.readLogs?deploymentId=`,
`GET /api/compose.readLogs?composeId=&containerId=&appName=`,
`POST /api/compose.stop`, `docker.removeContainer` and `domain.update`. There is
no `down`; `compose.create` ignores the git fields that `compose.update` then
sets; `domain.update` repoints a record.

## Verification

Unsigned requests on both public hosts — the gate answers 403:

```bash
for host in artcraft-uat.bachkukkik.com artcraft.bachkukkik.com; do
  for path in / /healthz /soundcraft/; do
    printf '%s %s ' "$host" "$path"
    curl -sS -o /dev/null -w '%{http_code}\n' "https://$host$path"
  done
done
```

Signed in through Google in a browser, with that session replayed:

```bash
for path in / /soundcraft/ /photocraft/ /healthz /admin/; do
  printf '%s ' "$path"
  curl -sS -b "$JAR" -o /dev/null -w '%{http_code}\n' \
    "https://artcraft-uat.bachkukkik.com$path"
done
```

Measured 2026-12-14:

| Request | UAT | Production |
| --- | --- | --- |
| unsigned `GET /` | 403 | 403 |
| unsigned `GET /healthz` | 403 | 403 |
| unsigned `GET /soundcraft/` | 403 | 403 |
| signed-in `GET /` | 200 | 200 |
| signed-in `GET /soundcraft/` | 200 | 200 |
| signed-in `GET /photocraft/` | 200 | 200 |
| signed-in `GET /healthz` | 200 `ok` | 200 |
| signed-in `GET /admin/` | 404 | 404 |

The refusal path, on UAT: with `ALLOWED_EMAILS` replaced by another address, a
signed-in address that had answered 200 gets `403 Forbidden` from
oauth2-proxy. The list was restored and the stack redeployed afterwards.

Overlay and Dokploy network models:

```bash
BIND_ADDRESS=0.0.0.0 docker compose -f compose.yaml -f compose.gate.yaml \
  config --format json > /tmp/gate.json
docker compose -f docker-compose.dokploy.yml config --format json \
  > /tmp/dokploy.json
python3 - <<'PY'
import json
for f in ("/tmp/gate.json", "/tmp/dokploy.json"):
    d = json.load(open(f))
    print(f)
    for n, s in d["services"].items():
        print(" ", n, list(s.get("networks") or {}), s.get("ports"))
PY
```

The overlay prints `host ['gate'] None`; the Dokploy file prints `init`,
`allowlist` and `host` on `['gate']`, and `gate` on
`['gate', 'dokploy-network']`.

Gate parity, local only:

```bash
bash tests/run.sh    # Tier 2: audit PASS ... gate-env=pass
```

CI — the `rust`, `secret-scan` and `doctrine` jobs — is green on `main` and on
`uat` for every merge in this delivery.

## What Works

- The gate admits a listed address on all three runtimes: UAT, production and
  the two m2 instances. Signed in, `/`, `/soundcraft/` and `/photocraft/`
  answer 200, and `/healthz` answers `ok`.
- The gate refuses unlisted traffic everywhere: unsigned requests get 403 on
  `/`, `/healthz` and `/soundcraft/`, and a signed-in address that leaves the
  list gets 403 from oauth2-proxy.
- One Google account on several lists reaches several client groups; the m2
  pair `craft-c1` and `craft-c2` demonstrates it (on the list → 200, removed →
  403, unsigned → 403 on both).
- The launcher fails closed: when Traefik reached `host` directly, a peer
  outside `trusted_proxies`, it refused the request and reported no identity.
- With the overlay active `host` publishes no port, which
  `docker compose config` confirms.
- Production's first gated deploy completed in 10 s, the image layers already
  on the host.

## What Fails

- **Ports merge in the overlay.** A loopback `ports` entry on `host` did not
  replace the base `0.0.0.0` publish, because Compose merges by container port,
  so the launcher stayed reachable around the gate.
- **Header name.** The first Dokploy config read `X-Auth-Request-User`, and the
  launcher answered "no identity from a trusted proxy" for every request.
- **IPAM on a pre-existing network.** Declaring the subnet on `default` had no
  effect on UAT: Compose kept the network that already existed.
- **Pool overlap.** A `gate` network with the stack's own default subnet made
  Compose stop with `Pool overlaps with other one on this address space`.
- **Network convergence order.** Compose converges networks before containers,
  so redefining `default` under the running gate container failed with
  `network ... has active endpoints`, and another `up` did not recover it.
- **Platform route bypass.** The UAT domain records still pointed at
  `host:8080` from the earlier public deployment, so Traefik routed the
  hostname straight to the launcher; the launcher refused the untrusted peer,
  and the gate's sign-in looked broken. A sidecar sharing `host`'s network
  namespace showed Traefik at `172.20.1.6` on `:8080`.
- **Push deploys unreliable.** No deployment appeared after three merges into
  `uat`.
- **Local `act` runs as root.** Two lifecycle tests fail locally with
  "refusing to run as root".
- **Dokploy UI account.** The browser's Dokploy user does not see the ArtCraft
  project, so the stack's logs are unreadable in the UI.
- **m2 not on the tracked overlay.** Both m2 instances still run the untracked
  overlay at `~/Archives/git_repo/sandbox/craft-clients`, written before
  `compose.gate.yaml` existed; the code-server session expired mid-work.

## Resolution

- **Ports merge.** `ports: !reset []` on `host` in `compose.gate.yaml` drops
  the list instead of merging into it. Measured: `host` has no ports.
- **Header name.** `[auth.proxy] user_header = "X-Forwarded-Email"` in
  `deploy/config.dokploy.toml`.
- **IPAM on a pre-existing network.** A new `gate` network, created by the
  file, instead of a subnet declared on `default`.
- **Pool overlap.** Subnets outside Docker's default pools, one per stack:
  `10.254.240.0/24` for UAT, `10.254.241.0/24` for production.
- **Network convergence order.** All services on `gate` and no `default`
  network in the file; the stale containers were removed with
  `docker.removeContainer`, after which the deploy converged.
- **Platform route bypass.** `domain.update` on both UAT records, to
  `gate`/4180. Production's records were created on `gate`/4180 from the
  start. [Gap 04](gaps/04-gate-env-parity.md) tracks the missing repo check.
- **Push deploys unreliable.** Manual `POST /api/compose.deploy`, confirmed by
  the deployment's `createdAt`. The trigger path stays unestablished.
- **Local `act` runs as root.** Accepted as an `act` artefact; CI is the gate.
- **Dokploy UI account.** `GET /api/deployment.readLogs` reads a deployment
  log and `GET /api/compose.readLogs` a container log, both through the API.
- **m2 not on the tracked overlay.** Migrate both instances to
  `compose.gate.yaml` — a separate `.env` per instance with `GATE_SUBNET`,
  `GATE_PORT`, `ALLOW_LIST_FILE` and the `OAUTH2_PROXY_*` values — then
  re-register the two new trycloudflare callbacks. Open.

## Verdict

`works` for UAT and production: gated, signed-in access verified, refusal
verified on UAT, and the direct-peer refusal behind it. The m2 pair also
`works`, but on the overlay written before the tracked file existed, so its
reproducibility from this repository is the one open item.
