# Agent Instructions — ArtCraft Web Launcher

> **This file is the single source of agent instructions for every harness.**
> `CLAUDE.md` and `.github/copilot-instructions.md` are **symlinks** to this
> file — edit `AGENTS.md` only. Repo-scoped skills and plugins, when this repo
> pins any, live in `.agents/`, with each harness's own directory symlinked to
> it. See *Harness Adapter* below.

## What This Is

ArtCraft Web Launcher: one static Rust binary — crate `craft-host`, v0.6.1,
edition 2024, web framework axum, sources in `host/` — that serves the Craft
desktop apps in the browser under a path prefix per app (`/<app>/`), keeps them
updated in the background from their official GitHub releases, and serves an
admin panel at `/admin/`. Deployment is Docker Compose: project name
`craft-apps`, a single service named `host`, hardened image (read-only root,
`cap_drop: ALL`, `no-new-privileges`, numeric non-root user from `RUN_UID` and
`RUN_GID`, tmpfs on `/tmp`). It needs no Docker socket, no privileged mode, no
GPU and no database server — accounts are one SQLite file under `STATE_DIR`.

This repository is a full launcher owned by **bachkukkik**: it builds its own
image for UAT, and the upstream `ghcr.io/aureliob/artcraft-web-launcher` image
remains only the default fallback in `compose.yaml`.

## Read First

1. *Document Funnel* below — where any writing may live; read before writing.
2. `README.md` — quick start, command line, configuration sections, tests.
3. `docs/install.md` — directories, `.env`, Compose, `docker run`, reverse
   proxy.
4. `docs/architecture.md` — component table, modules, publication model.
5. `docs/verification.md` — what was actually run, with its commands.
6. `PRD.md` — intent (stage 4) → `docs/prd/` (source-of-truth doctrine).
7. `docs/README.md` — stage-6 verdict catalog → `docs/NN-slug.md`.
8. `kb/index.md` — stage-3 knowledge catalog.

> **Three indexes, three layers, no overlap:** `kb/index.md`, `PRD.md`,
> `docs/README.md` (knowledge / intent / verified reality). **Planned vs
> working:** `docs/prd/` = intent, `docs/NN-slug.md` = reality, edited only via
> `coding-agents-docs-guideline`.

> **The eight human guides predate this doctrine.** `docs/admin.md`,
> `apps.md`, `architecture.md`, `configuration.md`, `install.md`,
> `operations.md`, `permissions.md` and `verification.md` are stage-6 records
> that keep their names: never move, rename or delete them. New stage-6
> records are added as `docs/NN-slug.md`.

---

## Document Funnel (MANDATORY — every harness, every agent)

Writing flows in **one direction only** — each stage narrows and hardens what
the stage above it produced. Know which stage your output belongs to *before*
writing, and never skip a stage.

```
user prompt (desire + imagination, any harness)
   │
   ▼
scratchpads/            playground, quick notes, memos, dumps   [gitignored]
   │  what survives scrutiny and is a source document
   ▼
kb/raw/                 immutable source material               [add-only]
   │  /llm-wiki ./kb/   (synthesis step — never hand-write kb/ layer-2 pages)
   ▼
kb/                     confirmed knowledge, fitted to repo purpose
   │  grounds
   ▼
PRD.md + docs/prd/      intent — what we plan to build
   │  compared against kb/ and against the codebase
   ▼
docs/gaps/              gap observations (kb ↔ prd, prd ↔ code)
   │  drives change; change gets verified
   ▼
docs/<NN-topic>.md      empirical observation — what actually works / fails
   │
   ▼
anything else           GitHub issue, or a comment on an existing issue
```

| # | Stage | Path | Contains | Mutability | Written with |
|---|-------|------|----------|------------|--------------|
| 0 | Prompt | — | The request itself, any harness | ephemeral | — |
| 1 | Scratch | `scratchpads/` | Notes, memos, throwaway analysis | gitignored, deletable | any tool |
| 2 | Raw knowledge | `kb/raw/` | Immutable sources, any format | add-only, never edit in place | capture / ingest |
| 3 | Knowledge | `kb/` (`concepts/`, `entities/`, `comparisons/`, `queries/`, `index.md`, `log.md`) | Confirmed knowledge, fitted to repo purpose | regenerated from `kb/raw/` | `llm-wiki` on `./kb/` only |
| 4 | Intent | `PRD.md`, `docs/prd/NN-*.md` | Requirements, success criteria, test mapping, CI gate | free edit, grounded in `kb/` | PRD skills |
| 5 | Gaps | `docs/gaps/NN-*.md` | Divergence: kb ↔ prd, prd ↔ codebase | short-lived, closed when resolved | `karpathy-guidelines` |
| 6 | Reality | `docs/NN-slug.md` + `docs/README.md` | What ran, what worked, what failed, verdict | append per verified run | `coding-agents-docs-guideline` only |
| 7 | Everything else | GitHub issues | Anything that fits no stage above | issue thread | `gh` CLI |

### Funnel rules

1. **No stray documents.** A new `.md` outside stages 1–6 is a defect — no
`NOTES.md`, no `TODO.md`, no `ANALYSIS.md` at repo root. If it fits no stage, it
is an **issue**: file one, or comment on the existing one.
2. **Grounding direction is downward.** A stage may assert only what an upstream
stage supports: a PRD claim with no `kb/` backing is `[ASSUMPTION]`-marked or
dropped, and a `docs/NN-slug.md` claim with no verification command is not a
claim.
3. **`kb/raw/` is append-or-archive.** Never rewrite a raw source; superseded
files move to `kb/_archive/` preserving their path. Enforced by
`.github/workflows/sources-readonly.yml`.
4. **`kb/` layer-2 pages are never hand-written.** Update `kb/raw/`, then run
the `llm-wiki` skill against `./kb/`, following its spec strictly; vendor the
revision you pin at `.agents/skills/llm-wiki/SKILL.md`.
5. **Unused knowledge is archived, not deleted.** `kb/_archive/` is the
terminus for stage 2–3 material — remove it from `index.md`, replace inbound
wikilinks with plain text + "(archived)", log it in `kb/log.md`.
6. **`scratchpads/` is never cited.** No tracked document may reference a
scratchpad path as evidence — promote the content to `kb/raw/` first.
7. **Gaps are transient.** A `docs/gaps/` file closes by producing one of: a
`kb/raw/` ingest, a PRD edit, a code change with tests, or an issue — state
which in its *Resolution*, then it may be archived out of the repo.
8. **Skill gates are absolute.** Stage 3 requires `llm-wiki`; stage 6 requires
`coding-agents-docs-guideline`. No harness mechanism for a skill = paste its
`SKILL.md` into the prompt and follow it manually. A missing tool never waives
the gate.
9. **Never write a secret into `kb/` or `docs/`.** Both are tracked and
`kb/raw/` is the ingest target for exactly the material carrying live values, so
a verbatim paste is the usual way a credential enters. Record *that a secret
exists and where it is configured* (`config.toml` key, `.env` variable name),
never its value; redact before ingest, never after — `kb/raw/` is add-only, so a
leak there costs a rotation plus an archive. Enforced by the `secret-scan` job.
10. **The doctrine itself is tracked.** `AGENTS.md`, `PRD.md`, `docs/`, `kb/`,
`tests/`, `.agents/`, `.github/` and the harness symlinks are versioned
artifacts, not local scaffolding — a `.gitignore` entry hiding any of them
empties the funnel for every agent on a fresh clone. Enforced by the `doctrine`
job in `ci.yml`.

> Enforcement lives in the workflows, owned outside this document: the
> `sources-readonly.yml` workflow guards rule 3, the `secret-scan` job guards
> rule 9, the `doctrine` job guards rule 10 (harness symlinks, hidden
> documents, the machine gates). Do not edit a workflow to make a rule pass.

### Where does this text go?

| If the writing is… | It goes to |
|---|---|
| A hunch, a scratch calculation, a paste buffer | `scratchpads/` |
| An external doc / spec / transcript about the project | `kb/raw/` |
| A stable fact about how this project works | `kb/raw/` → `llm-wiki ./kb/` |
| A thing we want to build | `docs/prd/` |
| "The PRD says X but the code does Y" | `docs/gaps/` |
| "I ran it; here is what worked and what failed" | `docs/NN-slug.md` |
| A bug, a question, a decision to revisit | GitHub issue / comment |

---

## Harness Adapter

This repo is harness-neutral. It is written against **capabilities**, not
against any one agent product. Every rule below names a capability; each harness
supplies its own mechanism. If your harness lacks a mechanism, perform the
capability manually — a missing tool never waives the rule.

| Capability | Hermes | Claude Code | Copilot / other | Generic fallback |
|---|---|---|---|---|
| Entry instruction file | `AGENTS.md` (native) | `CLAUDE.md` (symlink) | `.github/copilot-instructions.md` (symlink) | read `AGENTS.md` manually |
| Repo-scoped skills / plugins | `.agents/skills`, `.agents/plugins` | same, via `.claude/skills`, `.claude/plugins` symlinks | symlink the vendor dir to `.agents/` | inline the skill's `SKILL.md` |
| Host-level skills | `~/.hermes/skills/` | `~/.claude/skills/` | vendor-specific | — |
| Sub-agent delegation | `delegate_task` / `kanban` | `Task` sub-agents (`.claude/agents/`) | vendor-specific | do it inline, in phase order |
| Plan scratch space | `~/.hermes/plans/*.md` | `scratchpads/` (gitignored) | `scratchpads/` | `scratchpads/` |
| Code graph (structural search) | `codegraph install` → `$HERMES_HOME/config.yaml` `mcp_servers` | `codegraph install` → `./.mcp.json` / `~/.claude.json` | `codegraph install` (Copilot targets auto-configured) | MCP: `codegraph serve --mcp`; else CLI `codegraph explore/node/impact` |
| Pipeline invocation | `/goal <request>` | prompt the phases below in order | prompt the phases below in order | prompt the phases below in order |
| KB synthesis (stage 3) | `/llm-wiki ./kb/` | `llm-wiki` skill on `./kb/` | `llm-wiki` skill on `./kb/` | inline `.agents/skills/llm-wiki/SKILL.md` |
| Issue tracking (stage 7) | `gh issue create` / `gh issue comment` | same | same | same |

**Two symlink families, both pointing at one canonical source.**

Instruction entry points — every one resolves to `AGENTS.md`:

```
CLAUDE.md                        -> AGENTS.md
.github/copilot-instructions.md  -> ../AGENTS.md
```

Skill/plugin roots — `.agents/` is canonical, harness dirs point into it.
Current pins: `.agents/skills/root-cause`, bound for Claude Code by
`.claude/agents/investigator.md`.

```
.agents/skills/                  # canonical, tracked
.agents/plugins/                 # canonical, tracked
.claude/skills                   -> ../.agents/skills
.claude/plugins                  -> ../.agents/plugins
```

Adding a harness = two symlinks (`ln -s AGENTS.md <entry-file>` and
`ln -s ../.agents/skills <vendor-dir>/skills`) plus a row in the table above.
Never fork the content, never duplicate a skill per harness.

Everything else installs at **host** level. Pin a skill into `.agents/skills/`
only when a version must travel with the repo — `root-cause` (the gate below
depends on its exact procedure) and `llm-wiki` are the two candidates.
`.claude/agents/investigator.md` binds the *root-cause gate* for Claude Code: a
read-only sub-agent answering "why does X fail / what does X require" from cited
repo evidence, returning an explicit "not found", not a guess. Harnesses without
sub-agents run the same procedure inline from
`.agents/skills/root-cause/SKILL.md`.

---

## Lifecycle — Zero to Deployment (coding-agent entry point)

Every substantive request — doctrine for this repo, or an update to the
launcher — runs two stages in order. The coding agent MUST follow this sequence.

### Development stage — idea → implemented

| # | Step | Do | Done when |
|---|------|----|-----------|
| D0 | Entry | Existing repo: capture code + docs into `kb/raw/`, `codegraph sync` | Project in `kb/raw/`; no placeholder left |
| D1 | Prompt → intent | `/goal` kickoff: triage, then funnel stages 0–4 (`scratchpads/` → `kb/raw/` → `llm-wiki ./kb/` → PRD + SC + verification policy) | SC list with `_Verify:` annotations, each traceable to a `kb/` page |
| D2 | Gaps | Diff `kb/` ↔ PRD ↔ codebase into `docs/gaps/` (stage 5) | Every gap names its Resolution |
| D3 | Implement | `opencode-plan-build-orchestrator`: plan → build → verify via subagents (tests per §5) | SC tests green locally |
| D4 | Empirical docs | `docs/NN-slug.md` + verdict row via `coding-agents-docs-guideline` (stage 6) | Verdict recorded with its verification commands |

**Kickoff prompt:** `/goal <whatever user request>` + the shared footer.

**Shared footer** — append to the kickoff and every sub block (sub2/sub3: prefix
`if problems surface, `):

```
use pm skills for PRD, problem triage, success criteria definition and verification policy.
use karpathy skill for codebase investigation and all resource analysis.
prioritize task delegation over direct execution.
use opencode-plan-build-orchestrator skill for all coding tasks.
```

### Delivery stage — ship to UAT, then production

This repo runs the **UAT variant**: the delivery contract is `sub1`–`sub5`.
Branch order is feature branch → pull request into `main` → `uat` exists as the
UAT stack → promotion from `uat` into `main` as production. Both stacks are
**Dokploy compose applications** deploying this `compose.yaml`: the repo is
deployed from the `uat` branch for UAT and from `main` for production, and this
fork builds its own image for UAT.

**Subsequent prompts (run in order):**

```
## sub1 — docs/tests gap sync
check gaps in docs/ and tests/ against codebase. update + drop obsolescences accordingly.

## sub2 — local CI
run github action locally using https://github.com/nektos/act

## sub3 — PR + CI monitor
PR using yeet. thoroughly provide context in the PR using coding agent docs skill. lastly monitor CI/CD in PR.

## sub4 — merge to uat + redeploy
squash and merge to uat all test-passed PRs (create uat from main if it is missing).
then git checkout uat and pull here.
lastly do full redeployment cycle from pull to serve — the UAT stack on Dokploy.

## sub5 — promote uat → main
open ONE PR from uat into main and monitor its CI to terminal, then squash and merge it.
then git checkout main and pull here.
lastly do full redeployment cycle from pull to serve — the production stack on Dokploy.
```

A repo without a `uat` branch stops at `sub4`, merging into `main` directly;
that is the only permitted deviation, and it must be stated before starting.

### Running the pipeline without `/goal`

`/goal` is a Hermes slash command; a harness without it prompts the same steps
in order — the `D0`–`D4` and `sub1`–`sub5` labels are the cross-harness
contract, so **"go through sub1-5"** is valid everywhere. Or use this table:

| # | Phase | Do | Done when |
|---|-------|----|-----------|
| `sub1` | Docs/tests gap sync | Diff `kb/` ↔ `docs/prd/` ↔ codebase ↔ `tests/`; record divergences, update, drop obsolescences | No SC without a test; no doc claiming behaviour the code lacks; every gap file has a Resolution |
| `sub2` | Local CI | `act push -j rust` (one `-j` per invocation) plus `bash tests/run.sh` | `rust` job green locally + `tests/run.sh` green |
| `sub3` | PR + CI monitor | Open the PR with full context in the body; watch remote CI to completion | Remote CI green |
| `sub4` | Merge to uat + redeploy | Squash-merge green PRs, `git checkout uat && git pull`, redeploy the Dokploy UAT stack | UAT healthy from a clean pull |
| `sub5` | Promote uat → main | One PR `uat` → `main`, CI to terminal, squash-merge, pull on `main`, redeploy the Dokploy production stack | Production healthy from a clean pull |

Report each step's *Done when* before the next; a surfacing problem re-enters D1
triage first.

**Skill-to-phase mapping** (install per README; substitute equivalents your
harness ships):

| Phase | Skill |
|---|---|
| Knowledge synthesis (stage 3) | `llm-wiki` on `./kb/` |
| PRD / triage / criteria / verification policy | `pm` skills — `create-prd`, `identify-assumptions-*`, `test-scenarios` |
| Codebase & resource investigation | `karpathy-guidelines` |
| Root-cause / requirement questions | `root-cause` (Claude Code: `investigator` sub-agent) |
| Empirical doc authoring (planned vs working) | `coding-agents-docs-guideline` |
| Task delegation | harness delegation mechanism (see adapter table) |
| All coding | `opencode-plan-build-orchestrator` |

---

## Standing Orders (ALWAYS apply)

Every session, every agent, every prompt — one line per rule, detail at its
pointer.

### 1. Mandated Skills
`karpathy-guidelines`+`security-best-practices` always;
`coding-agents-docs-guideline` (stage 6); `llm-wiki` (stage 3, only `kb/`
writer); `root-cause` (why-questions — cited evidence); `yeet` (git);
`opencode-plan-build-orchestrator`; per-tier test authoring skills →
*Skill-to-phase mapping* above

### 2. Delegation Rules
`opencode-plan-build-orchestrator`+`karpathy-guidelines` in every delegated
coding goal; delegate over direct execution; the parent NEVER writes
repo-tracked files (docs-only excepted); no delegation mechanism ⇒ parent codes
but still reports the three steps. → *Harness Adapter*

### 3. Code Quality Rules
Rust edition 2024; `cargo fmt` clean and `cargo clippy --all-targets -- -D
warnings` clean before any PR — CI's `rust` job enforces both; no secret inline,
logged, or in a tracked doc (`config.toml`, `.env` or another untracked file);
no new dependency without a reason in the PR; the archive and validation
modules stay fail-closed (zip traversal, absolute names, links, FIFOs,
size/count/ratio limits, exec bits) — that is this project's security boundary,
so a new rule arrives with a test.

### 4. Verification
Build+start (`docker compose up -d`), health check (`GET /healthz`, and
`/readyz/<app>` once an app is installed), the test tiers (`bash tests/run.sh`;
`--with-e2e` adds the container tier), then `craft-host doctor` inside the
container for configuration, permissions, disk space and connectivity. The
doctrine audits (`scripts/audit-chars.py` for 80 columns, `audit-size.py`,
`audit_pyramid.py`) run inside that script. Never report a runtime behaviour
change from a `cargo test` run alone — the compose tier proves serving.

### 5. PRD → Test → CI Pattern
Every SC carries an inline `_Verify:` (file + ID), a Test Mapping table and a
CI/CD gate. Ids: `AC-RUST-0NN` cargo unit tests, `AC-RUST-1NN` smoke tier,
`AC-RUST-2NN` compose integration (`host/tests/compose.rs`,
`tests/integration/compose.test.yaml`), `AC-DOCS-0NN` doctrine checks,
`AC-DEPLOY-0NN` deployment. The hundreds digit names the tier; every tier has a
runner **and** a CI job; the compose tier is opt-in (`cargo test --test compose
-- --ignored`) because it drives a live Docker daemon. → `PRD.md`
§ *Verification Policy*

### 6. CI/CD Pipeline — Local-First, Then Remote
**No PR opens on a known-red local run**: `act push -j rust` (one `-j` per
invocation — see *Development Commands*), then `bash tests/run.sh`. `ci.yml`
has three jobs: `rust` (`cargo fmt --check`, `cargo clippy --all-targets -- -D
warnings`, `cargo test`, working-directory `host`), `secret-scan` (credential
shapes on added lines) and `doctrine` (harness symlinks, hidden documents, gate
scripts). `release.yml` publishes the image; `smoke.yml` pulls a published tag
and runs it non-root, read-only, with bind mounts, checking `/healthz`.
**Never `act push` unqualified, or with a job that runs `docker compose up`, on
a host serving this project live** — the Compose project is named `craft-apps`,
so a build there can replace the live `host` container. Workflow files are
owned outside this document: do not edit `.github/workflows/` from a coding
task.

### 7. Output-Medium Escalation
For any explanatory output, consume the richest useful rung: prose → STE-style
controlled English → diagram → HTML page → explainer video — all code-first,
verified by render → parse (never by looking; works with non-visual engines).
Large custom artifacts are **discardable**: build them in `scratchpads/`, never
cite them (funnel rule 6). → `docs/prd/03-output-medium-doctrine.md`

## Repository Structure

`docs/architecture.md` § *Components* holds the path table and the module table
of `craft-host`; `README.md` lists the documentation set and the CLI. Layout in
one line: `compose.yaml` + `compose.logs.yaml` (the `host` service), `host/`
(crate + `Dockerfile` + `assets/`), `tests/integration/` (compose override),
`unraid/` (template), `scripts/` (catalogue vendoring), `docs/`.

## Development Commands

```bash
cd host && cargo fmt --check
cd host && cargo clippy --all-targets -- -D warnings
cd host && cargo test
cd host && cargo test --test compose -- --ignored --nocapture
docker compose up -d           # from the repo root, after .env and the dirs
bash tests/run.sh              # cargo gates + doctrine audits
bash tests/run.sh --with-e2e   # + builds and smoke-tests the compose stack
```

`docker compose up -d` needs `.env` (copied from `.env.example`) and the
existing host directories `CONFIG_DIR`, `DATA_DIR`, `STATE_DIR`, `CACHE_DIR`,
`WORK_DIR` — Compose never creates or chowns them. `tests/run.sh` is the only
tier entry point (the cargo commands above are what it runs, and what the
`rust` job runs); `docker compose build` builds the image locally instead of
pulling the default.

## Security

- **Never commit `.env`, a GitHub token or an OIDC client secret** — only
  `.env.example` shapes are tracked; `.env` is gitignored.
- The token and the OIDC secret live in `config.toml` under `CONFIG_DIR`, which
  is bind-mounted read-only; record the key name in docs, never the value.
- Accounts live in `users.sqlite3` under `STATE_DIR`; hashes are never
  serialized, and that file is never copied into a document.
- **No live value in `kb/` or `docs/`** (funnel rule 9) — `kb/raw/` is
  add-only, so a leak is uneditable.
- Proxy identity headers are trusted only from configured trusted peers, and
  state-changing requests carry CSRF double-submit plus an Origin check — do
  not widen either to make a test pass.
- Release archives are validated before activation; a rule removed from
  `archive`/`validate` is a security regression, not a simplification.

## codegraph (optional)

[CodeGraph](https://github.com/colbymchenry/codegraph) — graph search over
tree-sitter → SQLite via MCP; not configured in this repo. Where a harness has
it, it is the primary structural search over `host/src/`; the CLI (`codegraph
explore/node/impact`) is the fallback without MCP. No repo artifact depends on
it.

## pr-agent (optional)

Opt-in AI PR review via [PR-Agent](https://github.com/qodo-ai/pr-agent)
(Apache-2.0); not configured in this repo. Enable with repo variable
`PR_AGENT_ENABLED=true` plus secret `OPENAI_API_KEY`, vars `OPENAI_BASE_URL`
and `OPENAI_DEFAULT_MODEL`. It is a review convenience only — the `rust` job
stays the gate.