# ArtCraft Web Launcher — Product Requirements Document

> Version: 0.1.0
> Date: 2026-12-14
> Status: Accepted — intent layer for the `feat/agentic-scaffold` change
> Topic PRDs: [`docs/prd/`](docs/prd/)

## Repo Identity

This repository builds and ships ArtCraft Web Launcher: a Rust crate,
`craft-host` 0.6.1 (edition 2024), compiled with axum into one static binary
that serves the Craft desktop apps in a browser under a per-app path prefix,
updates them in the background from their official GitHub releases, and
carries an administration panel at the admin path, disabled by default.

It deploys as one container: Compose project `craft-apps`, one service named
`host`, read-only root filesystem, all capabilities dropped,
`no-new-privileges`, a non-root numeric user, and a tmpfs temporary
directory. No Docker socket, no GPU, no database server: accounts are one
SQLite file under `STATE_DIR`.

## Problem

The product works. What it lacks is a record of what it is for an agent, and
a record of how it reaches a server.

**Gap 1 — no agent-operable documentation structure.** The repo explains
itself in `README.md` and the topic files under `docs/`, all written for a
human reader. No single instruction document spoke to an agent: there was no
`AGENTS.md` and no harness entry name resolving to one. Until this change
there was no knowledge stage, no recorded intent, and no machine check that
any of the structure survives the next change. `tests/run.sh`, the
`secret-scan` job and the `doctrine` job are being added on this branch;
without a documented contract they are conventions with a short life, not
gates.

**Gap 2 — no documented deployment contract.** The repository describes one
local stack — `compose.yaml` and `.env.example` — and stops there. The
platform's half is recorded once, in `kb/concepts/deployment-model.md`: `uat`
deploys the `uat` branch, `production` deploys `main`. Nothing states which
variables the environment needs by name, what host name it answers on, or what
signal proves it is serving. And the `uat` environment exists on the platform
while the `uat` branch does not exist on `origin`.

## Scope

In scope, in one change:

- This PRD: problem, scope, success criteria with `_Verify:` annotations, a
  Test Mapping, a Verification Policy, and the CI/CD gate table.
- [`docs/prd/01-uat-deployment.md`](docs/prd/01-uat-deployment.md): the UAT
  deployment intent — branch, variables, domain, health signal.
- [`docs/prd/02-agentic-scaffold.md`](docs/prd/02-agentic-scaffold.md): the
  scaffold intent — entry points, document stages, gate wiring.
- [`docs/prd/03-gated-access.md`](docs/prd/03-gated-access.md): the sign-in
  gate intent — per-deployment oauth2-proxy gate, allow-list, Dokploy routing.

## Non-goals

- No change to Rust sources, tests, `compose.yaml`, `.env.example`,
  `README.md`, `docs/` beyond the two topic PRDs, or any workflow file.
- No `AGENTS.md` content: another change owns that file. Where a criterion
  needs it, the criterion names it as the scaffold phase's deliverable.
- No `docs/gaps/` file from this change: the directory and its first file are
  owned elsewhere.
- No new product behaviour. The launcher's features are re-stated as
  criteria, proven by the suites that already exist.
- No execution of the deployment itself. This change records the contract;
  standing the stack up is a later phase with its own gate.

## Funnel Position

Stage 4 of the Document Funnel: intent. Grounded in `kb/` where a page
exists — `kb/concepts/deployment-model.md` carries the deployment model —
and in the codebase where it does not, which is most of this document. So every
claim cites the file or command that settles it. Where neither a `kb/` page
nor a command exists, the claim is marked `[ASSUMPTION]` instead of dropped
or invented.

`PRD.md` and the two topic PRDs are themselves deliverables of this change.

## Source-of-Truth Doctrine

1. **Repo artifacts win on literal values** — ports, paths, image name,
   version strings. `compose.yaml`, `.env.example` and `host/Cargo.toml`
   settle them.
2. **This file wins over a topic PRD** when the two disagree.
3. **Verified runtime behaviour is not recorded here.** It goes to
   `docs/NN-slug.md` once a run produces it.

## Success Criteria

Product behaviour — proven by suites that already exist:

- **AC-RUST-001** — `GET /` serves the launcher and `GET /healthz` answers
  200 without sign-in.
  _Verify:_ `host/tests/server.rs`.

- **AC-RUST-002** — `GET /<app>/` serves the active release of that app and
  `GET /<app>/<version>/` a retained one; hidden, encoded-traversal, unknown
  and missing paths answer 404.
  _Verify:_ `host/tests/server.rs`.

- **AC-RUST-003** — An update is downloaded, checksum-verified and published
  by atomic swap; a release can be pinned and rolled back; retention keeps
  the active release by default.
  _Verify:_ `host/tests/lifecycle.rs`.

- **AC-RUST-004** — The admin path is off by default, and accounts live in
  one SQLite file, `users.sqlite3`, under `STATE_DIR`.
  _Verify:_ `config.example.toml` (`[admin]` → `enabled = false`) and
  `host/tests/server.rs`.

- **AC-RUST-101** — The built image comes up as a healthy stack, answers
  `/healthz`, serves the launcher at `/`, and passes
  `craft-host doctor --offline` inside the container.
  _Verify:_ `bash tests/run.sh --with-e2e`.

- **AC-RUST-102** — The local tier runner prints one verdict line per tier
  and a final `RESULT:` line, and skips only the tier that needs a
  container: a missing Docker runtime is `SKIP`, a missing `cargo` is
  `FAIL`.
  _Verify:_ `bash tests/run.sh 2>&1 | grep -E '^(rust|audit|e2e) '`.

- **AC-RUST-201** — One Compose integration scenario covers first install,
  serving, adding the first administrator inside the running container, an
  update from the admin path without a restart, disk exhaustion and a
  foreign UID.
  _Verify:_ `cd host && cargo test --test compose -- --ignored`, driven by
  `tests/integration/compose.test.yaml`.

Doctrine — the documentation structure this change adds:

- **AC-DOCS-001** — One instruction document serves every harness:
  `CLAUDE.md` and `.github/copilot-instructions.md` are symlinks resolving
  to `AGENTS.md`, and `.claude/skills` resolves into `.agents/skills`. The
  instruction document itself is authored in this change.
  _Verify:_ `.github/workflows/ci.yml`, `doctrine` job, checks 1–3.

- **AC-DOCS-002** — `.gitignore` hides none of the roots the funnel depends
  on: `AGENTS.md`, `docs/`, `kb/`, `.github/`, `tests/`, `.agents/`,
  `PRD.md`.
  _Verify:_ `.github/workflows/ci.yml`, `doctrine` job, check 4.

- **AC-DOCS-003** — Every success criterion in `PRD.md` and `docs/prd/*.md`
  carries exactly one `_Verify:` annotation, and the Test Mapping tables
  name its AC id and tier.
  _Verify:_ `grep -c '^- \*\*AC-' PRD.md docs/prd/*.md` equals
  `grep -c '^  _Verify:_' PRD.md docs/prd/*.md`.

- **AC-DOCS-004** — The three audit gates exist, and one line states their
  wiring, the same line the local runner prints: `chars=advisory`,
  `size=off`, `pyramid=off`.
  _Verify:_ `bash tests/run.sh 2>&1 | grep '^==> wiring:'`.

Deployment — the contract this change records:

- **AC-DEPLOY-001** — The stack is one Compose service named `host` in
  project `craft-apps`; its image is `${IMAGE}` with the upstream `ghcr.io`
  reference as the default only; and every variable the stack interpolates
  is named in `.env.example`.
  _Verify:_ `compose.yaml`, plus the variable-parity command in
  `docs/prd/01-uat-deployment.md` (AC-DEPLOY-014).

## Test Mapping

| AC id | Proof | Tier |
| --- | --- | --- |
| AC-RUST-001 | `host/tests/server.rs` | cargo |
| AC-RUST-002 | `host/tests/server.rs` | cargo |
| AC-RUST-003 | `host/tests/lifecycle.rs` | cargo |
| AC-RUST-004 | `config.example.toml`, `host/tests/server.rs` | cargo |
| AC-RUST-101 | `bash tests/run.sh --with-e2e` | smoke |
| AC-RUST-102 | `bash tests/run.sh` | smoke |
| AC-RUST-201 | `host/tests/compose.rs` | compose |
| AC-DOCS-001 | `ci.yml`, `doctrine` job | doctrine |
| AC-DOCS-002 | `ci.yml`, `doctrine` job | doctrine |
| AC-DOCS-003 | `grep -c` over this file set | doctrine |
| AC-DOCS-004 | `bash tests/run.sh` wiring line | doctrine |
| AC-DEPLOY-001 | `compose.yaml`, `.env.example` | deploy |

The hundreds digit encodes the tier: `0NN` cargo, `1NN` smoke, `2NN` Compose
integration. Doctrine and deployment ids use their own prefixes because they
are not Rust tests.

## Verification Policy

| Tier | Runs | Gate |
| --- | --- | --- |
| cargo | local, CI `rust` | strict |
| doctrine | local, CI `doctrine` | chars advisory, size and pyramid off |
| smoke | local, opt-in | not in CI |
| compose | local, opt-in | not in CI |
| secret | CI `secret-scan` only | strict |
| deploy | UAT and production | promotion |

Commands and prerequisites, in the order a change meets them:

- `cd host && cargo fmt --check`, `cargo clippy --all-targets -- -D warnings`
  and `cargo test` — a Rust toolchain; nothing else.
- `python3 scripts/audit-chars.py`, `python3 scripts/audit-size.py` and
  `python3 scripts/audit_pyramid.py` — `python3` only; each reads the working
  tree and exits 1 on a finding.
- `bash tests/run.sh --with-e2e` — a Docker daemon and Compose v2.
- `cd host && cargo test --test compose -- --ignored` — a Docker daemon; the
  scenario is driven by `tests/integration/compose.test.yaml`.
- `curl -fsS http://127.0.0.1:8080/healthz` — a stack already running. For
  UAT the host is the deployment's own.

Rules that follow from the table:

- **Local, no container:** the cargo tier and the doctrine audits. A red run
  here blocks opening a pull request.
- **Local, needs a container:** the smoke tier and the Compose integration
  scenario. Both are opt-in — the smoke tier reports `SKIP` when no Docker
  daemon answers, because a missing runtime says nothing about the code. A
  missing `cargo` is never treated that way: the default tier claims to
  verify Rust, so it reports `FAIL`.
- **CI only:** the `secret-scan` job. It scans the lines a change adds,
  against the base commit the runner derives from the pull request; a local
  run would have to guess that base, so the job stays on the runner. The
  `doctrine` job is CI-only by convention; its checks are plain `git` and
  shell, so the same commands run locally.
- **Deployment:** after a merge, against the UAT stack; production is
  human-attended and is not triggered from a pull request.

## CI/CD Gate

| Gate | Runs on | Blocks |
| --- | --- | --- |
| `rust` (`ci.yml`) | every pull request, push to `main` | merge |
| `secret-scan` (`ci.yml`) | every pull request, push to `main` | merge |
| `doctrine` (`ci.yml`) | every pull request, push to `main` | merge |
| UAT stack (Dokploy `uat`) | the `uat` branch | promotion |
| production stack (Dokploy `production`) | `main` | — |

Both Dokploy stacks live in the project `artcraft-web-launcher`. No pull
request opens on a known-red local run, and none merges on a red gate. The
UAT environment is the first stack that serves a merged change; promotion to
production is a separate, attended decision.

## Assumptions

- [ASSUMPTION] The UAT host name is assigned in Dokploy and appears in no
  tracked file — `kb/concepts/deployment-model.md` records the branch mapping
  and the environment names, not the host. This PRD records the shape of the
  contract (one HTTPS origin, health at `/healthz`) and not the value.
- [ASSUMPTION] TLS terminates at a proxy in front of the published listener.
  The repo documents a reverse proxy for local use but says nothing about the
  platform's.
- [ASSUMPTION] One maintainer merges after a green run. No second reviewer
  exists, so no required-approval rule is proposed here.
- [ASSUMPTION] The integration branch will be named `uat` on `origin` to
  match the Dokploy environment of that name. It does not exist yet;
  `git ls-remote --heads origin uat` currently returns nothing, and the
  delivery phase creates it.

## Confidence

**High** for the doctrine and deployment criteria: each was settled by
reading or running a command against this working tree, and each `_Verify:`
names it.

**Medium** for the product criteria: the Rust suites were not executed while
writing this document — the authoring host has no `cargo` — so the criteria
state what `host/tests/server.rs`, `host/tests/lifecycle.rs` and
`host/tests/compose.rs` assert, as summarised in `docs/verification.md`. The
`rust` job is the authority.

## Version History

| Version | Date | Changes |
| --- | --- | --- |
| 0.1.0 | 2026-12-14 | Created. |
