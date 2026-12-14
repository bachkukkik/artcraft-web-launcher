# Documentation map and verdict catalog

ArtCraft Web Launcher keeps three kinds of document side by side. They answer
different questions, they are written by different processes, and each has its
own index. This file is the index of one of them — verified reality — and the
map of the whole set.

The product guides come first, because they are the product documentation.

## The eight product guides

These guides predate the documentation doctrine of this repo and are
**normative for behaviour**: where a guide and any other document disagree, the
guide is right until it is re-measured and corrected. They keep their names
and their place; see [gap 02](gaps/02-scaffold-adoption.md).

| Guide | The question it answers | Normative |
| --- | --- | --- |
| [install.md](install.md) | How do I deploy it, and what does it need? | yes |
| [configuration.md](configuration.md) | Every setting and its default? | yes |
| [admin.md](admin.md) | How does sign-in and `/admin/` work? | yes |
| [permissions.md](permissions.md) | Which identity owns which files? | yes |
| [operations.md](operations.md) | Updates, retention, backup, recovery? | yes |
| [apps.md](apps.md) | Which apps ship, and what do they store? | yes |
| [architecture.md](architecture.md) | How is the container laid out? | yes |
| [verification.md](verification.md) | What was tested, and when? | yes |

`docs/images/` holds the screenshots the guides embed.

## Three document layers

| Layer | Lives in | Governed by |
| --- | --- | --- |
| Knowledge — sourced facts | `kb/`, sources in `kb/raw/` | `kb/index.md` |
| Intent — what we plan | `PRD.md`, `docs/prd/` | `PRD.md` |
| Reality — what was measured | `docs/`, `docs/gaps/` | this file |

The knowledge layer is written only by the wiki synthesis step, never by hand;
its sources are add-only. The intent layer states what we mean to build and is
compared against both other layers. This layer records what actually happened
when a command was run, and a claim here without a command is not a claim.

`kb/` and `PRD.md` are part of the layout this repo is moving to. When one of
them is not yet present, the layer is empty rather than absent: nothing in this
layer may cite it as evidence until it exists.

## Naming

- A new verified-reality record is `docs/NN-slug.md` — `NN` zero-padded and
  unique, shared with the same topic's PRD and gap files so one number walks
  intent → gap → reality.
- The eight guides above are grandfathered: fixed names, no number, indexed in
  the table above, never renamed to fit the scheme.
- A gap record is `docs/gaps/NN-slug.md`: one observed divergence, transient,
  never carrying the fix itself.
- A `.md` under `docs/` that matches none of these is a defect — file an issue
  instead of adding a file.

## Verdict catalog

| Topic | Verdict | Command that proved it |
| --- | --- | --- |
| Compose stack, end to end | `works` | `bash tests/run.sh --with-e2e` |
| Rust suites, recorded 2026-10-08 | `works` | `cd host && cargo test` |
| 80-column width | `partial` — advisory | `python3 scripts/audit-chars.py` |
| 20 KB per file | `not enforced` — off | `python3 scripts/audit-size.py` |
| Pyramid findings | `not enforced` — off | `python3 scripts/audit_pyramid.py` |
| UAT stack | `partial` — push deploy missed once | `curl -sS https://artcraft-uat.bachkukkik.com/healthz` |
| Second runtime, Mac mini M2 | `works` — published arm64 image | `docker ps` |
| [02 — Gated deployments](02-gated-deployments.md) | `works` — UAT, production; m2 pre-tracking | `curl -sS -o /dev/null -w '%{http_code}\n' https://artcraft-uat.bachkukkik.com/healthz` |

What each command returned:

- **Compose e2e** — the image built, the stack came up healthy, `/healthz`
  answered 200, `/` served the launcher, `craft-host doctor --offline` was
  green, and teardown left no container, image or temporary directory. The
  run's non-zero exit came from the `rust` tier, which needs cargo.
- **Rust suites** — `cargo test` (unit, lifecycle, HTTP/admin) and the ignored
  Compose integration test were recorded as passing in
  [verification.md](verification.md). They were not re-run for this record:
  this host has no Rust toolchain, so the `rust` CI job is the authority.
- **80 columns** — exit 1: 574 of 875 measured lines are over 80 columns
  (65.6%), worst 1365 columns in `configuration.md`. Wired advisory in the
  `doctrine` CI job and in `tests/run.sh`, so it reports and never fails.
- **20 KB per file** — exit 1: 37 of 113 tracked files are over 20480 bytes,
  largest 98496 bytes (`docs/images/launcher.webp`). Not wired: reported by
  `tests/run.sh` with the real exit code, gating nothing.
- **Pyramid** — exit 1: 4 findings over 3 files, all in the static-analysis and
  verification foundations. Not wired, same reporting rule.

The wiring of all three gates is owned by
[gap 01](gaps/01-scaffold-gates.md); the adoption of the documentation doctrine
on an existing corpus is owned by
[gap 02](gaps/02-scaffold-adoption.md).

## Verdict vocabulary

| Verdict | Meaning |
| --- | --- |
| `works` | Verified end to end by the named command; no known failure |
| `partial` | Some paths verified, some do not meet the stated rule |
| `not enforced` | Measured, failing, and deliberately not gating yet |
| `broken` | The primary path fails; do not build on it until resolved |
| `stale` | Last verification predates a change to what it covers |

## Rules

1. **A row is a promise.** The command must be runnable as written and must
   have been run — this catalog is not a wish list.
2. **One row per numbered record.** A record with no row is invisible to the
   next agent; a row with no record is a lie. Both are defects.
3. **A failing gate is recorded, not hidden.** Advisory or off is a wiring
   statement; the measured number still appears here.
4. **No guide is reflowed to satisfy a gate** inside an unrelated change; the
   eight guides are normative text and the reflow gets its own change.

## Gap records

| # | Gap | Status |
| --- | --- | --- |
| 01 | [Scaffold gates](gaps/01-scaffold-gates.md) | measured, wiring recorded |
| 02 | [Scaffold adoption](gaps/02-scaffold-adoption.md) | resolved |
| 03 | [UAT routing](gaps/03-uat-routing.md) | resolved — explicit labels |
| 04 | [Gate env parity](gaps/04-gate-env-parity.md) | open — local-only check |
