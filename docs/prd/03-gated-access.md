# 03 — Gated access

> Status: Accepted · Confidence: medium · Gate: Dokploy `uat` environment
> Funnel stage 4. Grounded in `compose.gate.yaml`,
> `docker-compose.dokploy.yml`, `deploy/config.dokploy.toml`, `.env.example`,
> `tests/run.sh`.
> Parent: [`PRD.md`](../../PRD.md). Ids: `AC-DEPLOY-020`+.

## Context

The launcher's own sign-in is role-only: it knows `user` and `admin`, and it
has no client or tenant concept. Google's OpenID Connect ID token carries no
`groups` claim, so the launcher's `[auth] user_groups` rule cannot separate one
client's deployment from another's — a rule expressed in groups has nothing to
match.

So the boundary has to sit in front of the launcher, per deployment. The
sign-in gate is an oauth2-proxy that signs a visitor in with Google and
forwards the address to the launcher as `X-Forwarded-Email`; a per-deployment
allow-list of e-mail addresses decides who gets in at all. One deployment per
client group, N deployments for N groups, and one address may sit on several
lists: membership is many-to-many by listing the address on each list.

Two header families are in play and only one reaches the launcher: oauth2-proxy
forwards the identity to its upstream as `X-Forwarded-Email` and
`X-Forwarded-Groups`. Its `X-Auth-Request-*` headers go to the browser, for
nginx `auth_request`, which is why the launcher reads the `X-Forwarded-*`
names.

## What

- **`compose.gate.yaml`** — an optional overlay for `compose.yaml`. It adds
  `gate` (oauth2-proxy) and, under profile `quick-tunnel`, `tunnel`
  (cloudflared); `host` and `gate` join a private `gate` network whose subnet
  is `GATE_SUBNET`; `gate` publishes
  `${GATE_BIND_ADDRESS}:${GATE_PORT}:4180` with `GATE_BIND_ADDRESS` defaulting
  to `127.0.0.1`; `host` publishes no host port — the overlay resets its
  `ports` list (`!reset []`), dropping the base publish. `PORT` and
  `BIND_ADDRESS` still configure the base file but publish nothing here, and
  `gate` reaches the launcher at `host:8080` over the private network.
  Variables: `GATE_SUBNET`, `GATE_PORT`, `GATE_BIND_ADDRESS`, `ALLOW_LIST_FILE`,
  `OAUTH2_PROXY_COOKIE_NAME`, `OAUTH2_PROXY_CLIENT_ID`,
  `OAUTH2_PROXY_CLIENT_SECRET`, `OAUTH2_PROXY_REDIRECT_URL`,
  `OAUTH2_PROXY_COOKIE_SECRET`.
- **`docker-compose.dokploy.yml`** — the Dokploy stack is gated. A one-shot
  `allowlist` writes `ALLOWED_EMAILS` (comma-separated) to a volume; `gate`
  reads it and carries the Traefik labels (`ARTCRAFT_HOST`,
  `ARTCRAFT_ROUTER`); `host` joins only the `gate` network, has no labels and
  publishes no port. All four services share `gate`, created by the file with
  the subnet from `ARTCRAFT_SUBNET` (one per stack); the file declares no
  `default` network, so Compose never redefines a pre-existing one under
  attached containers, which makes a deploy fail.
- **`deploy/config.dokploy.toml`** — `methods = ["proxy"]`,
  `apps = "signed-in"`, `[auth.proxy]` reads `X-Forwarded-Email` and
  `X-Forwarded-Groups`, and `trusted_proxies` is the two stack subnets
  `10.254.240.0/24` and `10.254.241.0/24`.
- **`tests/run.sh`** — Tier 2 check *gate env parity*: every variable
  `compose.gate.yaml` interpolates is named in `.env.example`. Local only.
- **`.env.example`** — a commented `# Sign-in gate` block, names only.

## Success Criteria

- **AC-DEPLOY-020** — `compose.gate.yaml` exists and is an overlay: it adds
  `gate` on the private `gate` network and `host` publishes no host port at
  all, so the launcher is reachable only through the gate, which forwards to
  `host:8080` over that network.
  _Verify:_ the config command below prints `host` with no ports and
  `gate` with `127.0.0.1:4180`.

- **AC-DEPLOY-021** — Every variable `compose.gate.yaml` interpolates is named
  in `.env.example`, so a fresh `.env` copied from the example can enable the
  overlay.
  _Verify:_ the parity command below prints nothing.

- **AC-DEPLOY-022** — The Dokploy stack routes the public host to the gate, not
  to `host`: the Traefik labels sit on `gate` only, and `host` has no labels
  and its network list is `["gate"]`, a network this file creates with the
  subnet from `ARTCRAFT_SUBNET`.
  _Verify:_ the config-model command below prints `gate` with 10 labels and
  `host` with 0, on `['gate']`.

- **AC-DEPLOY-023** — The launcher configuration for the Dokploy stack trusts
  only the two stack subnets and takes identity from the gate:
  `methods = ["proxy"]`, `apps = "signed-in"`,
  `user_header = "X-Forwarded-Email"`,
  `trusted_proxies = ["10.254.240.0/24", "10.254.241.0/24"]`.
  _Verify:_ the `tomllib` command below.

- **AC-DEPLOY-024** — A signed-in address on the allow-list reaches the
  launcher: `GET /` answers 200 and the launcher shows the signed-in e-mail.
  _Verify:_ a browser session signed in through the gate at
  `https://artcraft-uat.bachkukkik.com/`; the launcher reads 200 and shows the
  address.

- **AC-DEPLOY-025** — An address not on the allow-list is refused by the gate:
  after Google sign-in the gate answers 403 Forbidden, and the launcher never
  sees the request.
  _Verify:_ sign in at `https://artcraft-uat.bachkukkik.com/` with an unlisted
  Google address and read the response status.

- **AC-DEPLOY-026** — An unsigned request is refused: `GET /` and `GET
  /healthz` answer 403 from the gate without a session.
  _Verify:_ `curl -sS -o /dev/null -w '%{http_code}\n'` for `/` and `/healthz`
  on `https://artcraft-uat.bachkukkik.com`.

- **AC-DEPLOY-027** — `gate` and `allowlist` run read-only with all
  capabilities dropped: `read_only: true` and `cap_drop: [ALL]` in the config
  model.
  _Verify:_ the config-model command below prints `True ['ALL']` for both.

The config command behind AC-DEPLOY-020, run from the repository root with the
gate variables set (as a `.env` filled from `.env.example` provides). With the
overlay active `host` prints `['gate'] None` — no published port — and `gate`
prints `['gate']` with `127.0.0.1:4180`:

```sh
docker compose -f compose.yaml -f compose.gate.yaml config --format json \
  > /tmp/gate.json
python3 - <<'PY'
import json
d = json.load(open("/tmp/gate.json"))
for n in ("host", "gate"):
    s = d["services"][n]
    print(n, list(s.get("networks") or {}), s.get("ports"))
PY
```

The parity command behind AC-DEPLOY-021 — empty output is the pass condition:

```sh
gate_vars() {
  grep -oE '\$\{[A-Z0-9_]+' compose.gate.yaml | tr -d '${' | sort -u
}
example_vars() {
  grep -oE '^#?[A-Z0-9_]+=' .env.example | cut -d= -f1 | sed 's/^#//' | sort -u
}
comm -23 <(gate_vars) <(example_vars)
```

The config-model command behind AC-DEPLOY-022 and AC-DEPLOY-027, with the
Dokploy variables set:

```sh
docker compose -f docker-compose.dokploy.yml config --format json > /tmp/cfg.json
python3 - <<'PY'
import json
d = json.load(open("/tmp/cfg.json"))
for n, s in d["services"].items():
    print(n, list(s.get("networks") or {}), len(s.get("labels") or {}),
          s.get("read_only"), s.get("cap_drop"))
PY
```

The `tomllib` command behind AC-DEPLOY-023:

```sh
python3 -c 'import tomllib; c=tomllib.load(open("deploy/config.dokploy.toml","rb")); print(c["server"]["trusted_proxies"], c["auth"]["methods"], c["auth"]["apps"], c["auth"]["proxy"])'
```

## Test Mapping

| AC id | Proof | Tier |
| --- | --- | --- |
| AC-DEPLOY-020 | `docker compose … config` on the overlay | deploy |
| AC-DEPLOY-021 | the parity command above | local |
| AC-DEPLOY-022 | config-model command on the Dokploy file | deploy |
| AC-DEPLOY-023 | `tomllib` read of `deploy/config.dokploy.toml` | deploy |
| AC-DEPLOY-024 | signed-in `curl` on `/` | deploy |
| AC-DEPLOY-025 | sign-in as an unlisted address | deploy |
| AC-DEPLOY-026 | unsigned `curl` on `/` and `/healthz` | deploy |
| AC-DEPLOY-027 | config-model check of `gate`, `allowlist` | deploy |

Deployment ids do not encode a test tier: they are read from a file or run
against a live stack, not executed by `cargo`. AC-DEPLOY-021 is the one tier
marked `local`: `bash tests/run.sh` runs it in Tier 2 and
`.github/workflows/ci.yml` does not; the divergence is
[gap 04](../gaps/04-gate-env-parity.md).

## CI/CD gate

| Step | Gate | Evidence |
| --- | --- | --- |
| Pull request | `rust`, `secret-scan`, `doctrine` | `ci.yml` |
| Local before a PR | `bash tests/run.sh` Tier 2 parity check | `tests/run.sh` |
| Merge to `main` | the same three, on the push | `ci.yml` |
| Merge to `uat` | container health check, gate sign-in | `docker-compose.dokploy.yml` |
| `uat` → `main` | the UAT stack serving behind the gate | attended decision |

A pull request's parity gate is local, not on the runner: a missing variable
name is caught by `bash tests/run.sh` before the PR opens and by the reviewer
reading the diff, not by CI.

## Deployment run order

1. Fill the Dokploy environment: the seven names of the Assumptions.
2. Deploy the stack and wait for `host` to report healthy.
3. Point every Dokploy domain record of the stack at `gate`, port 4180
   (`GET /api/compose.one?composeId=` shows `domains[]`). A record left on
   `host:8080` routes the host name around the gate, and the launcher then
   refuses the proxy as untrusted. Evidence: `docs/02-gated-deployments.md`.
4. Run the three live checks below against the stack's host.

## Assumptions

- [ASSUMPTION] The host name, its certificate and the redirect URI live in
  Dokploy and in the Google OAuth client, not in the repository. The host
  `artcraft-uat.bachkukkik.com` is the observed UAT host recorded in
  `docs/01-uat-deployment.md`.
- [ASSUMPTION] `ARTCRAFT_SUBNET` is `10.254.240.0/24` for `uat` and
  `10.254.241.0/24` for production; the mapping is an operational choice and
  `deploy/config.dokploy.toml` names both ranges.
- [ASSUMPTION] The Google OAuth client, its redirect URIs and
  `ALLOWED_EMAILS` are Dokploy environment values. The repository names the
  variables in `.env.example` only.
- [ASSUMPTION] One Google OAuth client can hold several redirect URIs, so
  several gated stacks can share it; the per-gate allow-list, not the client,
  is the client-group boundary.

## Confidence

**Medium.** Every literal in the criteria — service names, variables, subnets,
headers, ports — was read from `compose.gate.yaml`,
`docker-compose.dokploy.yml`, `deploy/config.dokploy.toml` or `.env.example`,
and the parity, config and `tomllib` commands were run while writing this.
The config command, re-run against the fixed overlay, prints no port for
`host`.
The gated behaviour (024–026) was measured on two per-client instances on a Mac
mini: Google sign-in through the gate, the launcher showing the signed-in
e-mail, 403 from the gate for an address not on the list, and one Google
account on two instances' lists at once. At the time of writing the live UAT
host still answers 200 to an unsigned `GET /`, `/healthz` and `/photocraft/` —
the gate is on the branch, not yet on that stack — so 024–026 are stated as
the acceptance target for the deployed stack.
