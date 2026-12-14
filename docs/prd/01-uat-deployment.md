# 01 — UAT deployment

> Status: Accepted · Confidence: medium · Gate: Dokploy `uat` environment
> Funnel stage 4. Grounded in `compose.yaml`, `.env.example`,
> `config.example.toml`, `docs/install.md`, `docs/operations.md`.
> Parent: [`PRD.md`](../PRD.md). Ids: `AC-DEPLOY-0NN`.

## Context

An environment named `uat` exists in the Dokploy project
`artcraft-web-launcher`, next to one named `production`. The branch mapping is
recorded once, in `kb/concepts/deployment-model.md` under "Deployment
environments", and otherwise lives only in Dokploy's own database.

So the contract is incomplete in four ways: which branch feeds the environment
(one KB paragraph, no intent record), which variables it needs, what host name
it answers on, and what signal shows it is serving. This document writes those
four down. It does not deploy anything; the first UAT deployment is a later
phase with its own run.

## What UAT means for this project

- **Branch** — `uat` feeds UAT, `main` feeds production. Each environment
  follows exactly one branch. The binding itself lives in Dokploy's own
  database; this document is the repo-side record of it.
- **Image** — UAT runs the image Dokploy builds from this repository at that
  branch. The upstream `ghcr.io` reference in `compose.yaml` is the default for
  a stack that builds nothing, not the intended UAT source.
- **Data** — UAT has its own five host directories. Its `STATE_DIR` is not
  production's, so accounts, per-app state and history are separate.
- **What a green UAT proves** — a merged change reaches a browser: the
  launcher serves, `/healthz` answers, and the apps install in the background.
- **What it does not prove** — that every editing function of every app works.
  `docs/verification.md` makes the same reservation for its own record:
  packaging and serving checks do not cover each upstream feature.

## Branch contract

UAT deploys `uat`; production deploys `main`. The branch does not exist yet:
`git branch -a` lists `main` and `feat/agentic-scaffold`, and
`git ls-remote --heads origin uat` returns nothing. Creating it is the first
step of the delivery phase, so the contract is stated as the target and its
absence is recorded here rather than assumed away.

A push to `uat` does not run `ci.yml`: its triggers are pull requests into
`main` and pushes to `main`. Until that changes, the UAT stack's own health
check is the only thing that shows a `uat` deployment passed — which is why
the health signal below is part of the contract and not a convenience.
Whether to widen the trigger is a delivery-phase decision; the workflow files
are owned by another change.

## Environment variables

Names only. No value of any variable appears in this repository; values live
in the Dokploy environment for the stack, and `.env.example` carries examples
only.

| Name | Declared as | Purpose |
| --- | --- | --- |
| `IMAGE` | defaulted | image reference the stack runs |
| `RUN_UID` | required | numeric user id of the process |
| `RUN_GID` | required | primary group id |
| `SUPPLEMENTAL_GID` | defaulted | extra group for shared data directories |
| `FILE_UMASK` | defaulted | permission bits removed from created files |
| `CONFIG_DIR` | required | `config.toml`, mounted read-only |
| `DATA_DIR` | required | installed app releases |
| `STATE_DIR` | required | per-app state, history, accounts |
| `CACHE_DIR` | required | downloaded archives |
| `WORK_DIR` | required | staging and extraction space |
| `WORKING_DIR` | defaulted | process working directory in the container |
| `BIND_ADDRESS` | defaulted | published listener address |
| `PORT` | defaulted | published host port |
| `LOG_LEVEL` | defaulted | log verbosity |
| `LOG_DIR` | optional | log directory, used with `COMPOSE_FILE` |
| `COMPOSE_FILE` | optional | `compose.yaml:compose.logs.yaml` |

"required" means `compose.yaml` interpolates it as `${NAME:?...}` and refuses
to start without it: `RUN_UID`, `RUN_GID`, `CONFIG_DIR`, `DATA_DIR`,
`STATE_DIR`, `CACHE_DIR`, `WORK_DIR`. "defaulted" means `${NAME:-...}` with a
value in `compose.yaml`. Secrets — a GitHub token, an OIDC client secret —
belong in `CONFIG_DIR/config.toml` on the host, which `docs/install.md` says
is never logged, printed or served.

## Domain expectation

- One HTTPS origin fronts the stack. The launcher answers at `/`, each app at
  `/<app>/`, a retained release at `/<app>/<version>/`, and the admin panel at
  `/admin/` — off until `[admin] enabled = true` in `config.toml`.
- A separate admin host name is a configuration feature, not a second
  deployment, so UAT needs one name.
- HTTPS is not cosmetic here: `README.md` records that over plain HTTP
  browsers turn off WebGPU, file storage and the clipboard for the apps, so a
  plain-HTTP UAT would not represent production.
- [ASSUMPTION] The host name itself is assigned in Dokploy and appears
  nowhere in this repository. What is recorded here is the shape: TLS at the
  edge, plain HTTP on the published listener behind it, one origin for
  launcher, apps and admin.

## Health signal

Three signals, in ascending strength:

1. `GET /healthz` answers 200 with `ok` — the HTTP server is serving.
   `compose.yaml` wires the container health check to `craft-host
   healthcheck`, which probes this path: 30 s interval, 10 s timeout, 3
   retries, 20 s start period.
2. `GET /readyz/<app>` answers 200 once a release is active for that app, 503
   before, and 404 for an entry that is not enabled (`host/src/server.rs`).
   A fresh stack installs the apps in the background, so `/healthz` green
   with `/readyz` red is the expected first minutes, not a fault.
3. `craft-host doctor --offline` inside the container — configuration,
   permissions and disk space, with no network access.

The one-line operator check, against the deployment's own host:

```sh
curl -fsS "https://${UAT_HOST}/healthz"
```

`UAT_HOST` is the host name from the environment; it is not a repository
value. Locally the same three checks run without the platform:
`bash tests/run.sh --with-e2e`.

## Success Criteria

- **AC-DEPLOY-010** — UAT is the Dokploy environment `uat` of project
  `artcraft-web-launcher`, fed by the `uat` branch; production is the
  `production` environment fed by `main`, and neither branch feeds both.
  _Verify:_ `git ls-remote --heads origin uat` (the branch is the delivery
  phase's deliverable) and the *Branch contract* section above.

- **AC-DEPLOY-011** — The UAT stack is one Compose service, `host`, in project
  `craft-apps`, and publishes one port,
  `${BIND_ADDRESS}:${PORT}:8080`.
  _Verify:_ `compose.yaml` — `name: craft-apps`, a single `services:` entry, a
  single `ports:` entry.

- **AC-DEPLOY-012** — UAT runs the image built from this repository; the
  upstream `ghcr.io` reference remains a default, never the UAT source.
  _Verify:_ `grep -n 'build:\|image:' compose.yaml` (`build: ./host` and
  `${IMAGE:-ghcr.io/...}`) and the stack's `IMAGE` value in Dokploy.

- **AC-DEPLOY-013** — The five host directories exist before the first start,
  owned by `RUN_UID` and `RUN_GID`; the stack never creates or chowns them.
  _Verify:_ `grep -c 'create_host_path: false' compose.yaml` answers 5, and
  `docs/install.md` gives the `install -d` form.

- **AC-DEPLOY-014** — Every variable `compose.yaml` interpolates is named in
  `.env.example`, so a fresh UAT environment can be filled from one file.
  _Verify:_ the parity command below prints nothing.

- **AC-DEPLOY-015** — A UAT stack is serving when `GET /healthz` answers 200
  and its container health check is green; `/readyz/<app>` separates "serving"
  from "app installed".
  _Verify:_ `curl -fsS "https://${UAT_HOST}/healthz"`, and
  `bash tests/run.sh --with-e2e` for the same checks on a stack built from
  this tree.

- **AC-DEPLOY-016** — UAT is reached over HTTPS on one origin: launcher at
  `/`, apps at `/<app>/`, admin at `/admin/` and off by default.
  _Verify:_ `config.example.toml` (`[admin]` → `enabled = false`) and
  `docs/admin.md`.

- **AC-DEPLOY-017** — Accounts and per-app state survive a redeploy, because
  `STATE_DIR` is a host bind mount and holds `users.sqlite3`.
  _Verify:_ `grep -n 'users.sqlite3' config.example.toml docs/install.md`.

The parity command behind AC-DEPLOY-014 — it prints the variables
`compose.yaml` uses that `.env.example` does not name, so empty output is
the pass condition:

```sh
compose_vars() {
  grep -oE '\$\{[A-Z_]+' compose.yaml | tr -d '${' | sort -u
}
example_vars() {
  grep -oE '^#?[A-Z_]+=' .env.example | cut -d= -f1 | sed 's/^#//' | sort -u
}
comm -23 <(compose_vars) <(example_vars)
```

`.env.example` may name a variable `compose.yaml` does not use — `LOG_DIR` and
`COMPOSE_FILE` are examples — because the comparison runs one way.

## Test Mapping

| AC id | Proof | Tier |
| --- | --- | --- |
| AC-DEPLOY-010 | `git ls-remote --heads origin uat` | deploy |
| AC-DEPLOY-011 | `compose.yaml` | deploy |
| AC-DEPLOY-012 | `compose.yaml`, Dokploy `IMAGE` | deploy |
| AC-DEPLOY-013 | `grep -c` on `compose.yaml` | deploy |
| AC-DEPLOY-014 | the parity command above | deploy |
| AC-DEPLOY-015 | `curl` on `/healthz`; `tests/run.sh` | smoke |
| AC-DEPLOY-016 | `config.example.toml`, `docs/admin.md` | deploy |
| AC-DEPLOY-017 | `config.example.toml`, `docs/install.md` | deploy |

Deployment ids do not encode a test tier: they are read from a file or run
against a live stack, not executed by `cargo`.

## Deployment run order

1. `git ls-remote --heads origin uat` — the branch exists on `origin`.
2. Fill the environment from `.env.example`: the seven required names, the
   rest defaulted, `IMAGE` pointing at the build from this repository.
3. Ensure the five host directories exist, owned by `RUN_UID`/`RUN_GID`, with
   the modes `docs/install.md` gives.
4. Deploy the environment and wait for its container health check.
5. `curl -fsS "https://${UAT_HOST}/healthz"` — 200.
6. `curl -fsS "https://${UAT_HOST}/"` — the launcher; `/<app>/` once
   `/readyz/<app>` answers 200.
7. `craft-host doctor --offline` inside the running container.

## CI/CD gate

| Step | Gate | Evidence |
| --- | --- | --- |
| Pull request | `rust`, `secret-scan`, `doctrine` | `ci.yml` |
| Merge to `main` | the same three, on the push | `ci.yml` |
| Merge to `uat` | container health check, `/healthz` | `compose.yaml` |
| `uat` → `main` | the UAT stack serving | attended decision |

No pull request opens on a known-red local run. The three CI gates are named
in the parent PRD; this document adds only the stack-level gate, which is the
one that covers a branch CI does not watch.

## Assumptions

- [ASSUMPTION] The UAT host name and its certificate are managed by Dokploy;
  neither appears in any tracked file.
- [ASSUMPTION] The five host directories for UAT are persistent storage on
  the deployment host, not the container's writable layer. `compose.yaml`
  requires the paths to exist, so a redeploy that lost them would fail the
  bind mounts rather than start empty.
- [ASSUMPTION] `BIND_ADDRESS` for UAT is reachable only by the platform
  proxy, not by the public interface. The default is `0.0.0.0`, so this is a
  value the environment must set, not something compose enforces.

## Confidence

**Medium.** Every literal in the criteria — service name, project name,
variables, paths, health codes — was read from `compose.yaml`,
`.env.example`, `config.example.toml` or the sources cited beside it. The
platform-side half (host name, certificate, persistence, proxy topology) is
Dokploy state that the repository does not carry, so it is marked as
assumption instead of being presented as fact.
