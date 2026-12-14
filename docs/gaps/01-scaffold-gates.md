# Scaffold gates: first contact with a Rust repo

Status: transient by doctrine. Every gate below carries a measured exit code
and a Resolution; none of it is meant to survive the Resolution.

The scaffold's three audit scripts are Python-first, copied verbatim. This
repo is Rust plus binary assets, so two of them fail on first contact. Nothing
below weakens a gate silently: a gate is either strict, advisory (and says so
in the workflow), or not wired at all (and says so here).

## Measured evidence

Run from the repo root, on `feat/agentic-scaffold`, before any wiring.

| Gate | Command | Exit | What it reported |
| --- | --- | --- | --- |
| chars | `python3 scripts/audit-chars.py` | 1 | 574/875 lines over 80 chars (65.6%) |
| size | `python3 scripts/audit-size.py` | 1 | 37 of 113 tracked files over 20480 B |
| pyramid | `python3 scripts/audit_pyramid.py` | 1 | 4 findings in 3 files |
| default tier | `bash tests/run.sh` | 1 | rust FAIL (no cargo here), audit PASS, e2e SKIP |
| e2e tier | `bash tests/run.sh --with-e2e` | 1 | e2e PASS on a real stack; rust still FAIL |

The `tests/run.sh` exits are dominated by the rust tier: this host has no
cargo. With a stub cargo on PATH the run ends `RESULT: PASSED`, which is how
the tier logic was exercised; the rust commands themselves are the ones the
existing `rust` job already runs, unchanged.

`--with-e2e` was verified against a real Docker daemon here: the image built,
the stack came up healthy, `/healthz` answered 200, `/` served the launcher,
`craft-host doctor --offline` was green, and teardown left no container, image
or temp directory behind.

## Gate 1 — chars (80-column prose guard)

- Command: `python3 scripts/audit-chars.py`, exit 1.
- Reason: `docs/*.md` and `README.md` are written to roughly 100 columns.
  574 of 875 measured lines are wider than 80 (this file and `AGENTS.md`
  included), worst 1365 columns
  (`docs/configuration.md`, a wide line the markdown stripper does not
  exempt). One line is `unbreakable` (a token wider than the cap).
- Why it is not a bug: the corpus never had an 80-column rule, and reflowing
  574 lines inside a scaffold change would bury the scaffold diff.
- Resolution: wired **advisory** — the `doctrine` job runs
  `python3 scripts/audit-chars.py --advisory` and `tests/run.sh` records
  `GATE_CHARS=advisory`. It reports the count and never fails.
- To make it strict: reflow `docs/` in its own change, then delete
  `--advisory` from the workflow step and set `GATE_CHARS=strict`.

## Gate 2 — size (per-file cap)

- Command: `python3 scripts/audit-size.py`, exit 1.
- Reason: 37 of 113 tracked files exceed 20480 bytes. By group: 22 under
  `host/assets/` (woff2 fonts, webp icons, vendored catalogue and i18n),
  10 Rust sources or tests, `host/Cargo.lock`, 3 files under `docs/`, and
  `scripts/sync-craft-launcher.py`. Largest is 98496 B
  (`docs/images/launcher.webp`).
- Why it is not a bug: 20 KB is the template's cap for a Python prose repo.
  This repo ships fonts and icons by design and has Rust modules that are
  legitimately larger than 20 KB (`host/src/config.rs` is 63593 B).
- Resolution: **not wired in CI**. `audit-size.py` has no advisory flag, and
  raising `--max-kb` until it passes would only hide the 10 Rust files —
  a policy change, not a scaffold fix. `tests/run.sh` runs it and reports the
  real exit code with `wiring: off`, which does not fail the tier.
- To wire it: pick a cap that still says something (a size the owner would
  actually reject), and add the step to `ci.yml` in the same change.

## Gate 3 — pyramid (three foundations)

- Command: `python3 scripts/audit_pyramid.py`, exit 1.
- Reason: 4 findings over 3 files. Foundation 1 (banned patterns) is clean.
  Foundation 2: `.env.example` at 68% comments plus a 4-line comment block,
  `.gitignore` at 42%. Foundation 3: `scripts/sync-craft-launcher.py` has no
  test that names it.
- Why it is not a bug: the gate budgets comments per file, scans
  `service/` + `scripts/`, and requires every module stem to appear under
  `tests/**/*.py`. This repo has no Python test tier and no `service/`, so
  foundation 3 has nothing to verify against. The two foundation-2 findings
  live in files another wave owns (`.env.example`, `.gitignore`).
- Measured follow-on: once the three gate scripts themselves are committed,
  the same command reports 7 findings, the extra 3 being `UNVERIFIED-MODULE`
  for `audit-chars`, `audit-size` and `audit_pyramid`.
- Resolution: **not wired in CI** (no advisory flag, and its verification
  foundation has nothing to match). `tests/run.sh` reports it with
  `wiring: off`.
- To wire it: add a Python test tier that names each script, or drop the
  verification foundation for a repo with no Python; the comment-budget
  findings belong to whoever owns the funnel wave.

## Wiring summary

| Gate | `ci.yml` | `tests/run.sh` |
| --- | --- | --- |
| `cargo fmt` / `clippy` / `test` | strict, existing `rust` job | strict |
| `audit-chars.py` | advisory, in the `doctrine` job | advisory |
| `audit-size.py` | not wired | off |
| `audit_pyramid.py` | not wired | off |
| compose smoke | not in `ci.yml` (`smoke.yml` covers images) | `--with-e2e` only |

## What was added and verified

- `secret-scan` job: greps the added lines of the change for
  credential-shaped strings (GitHub, AWS, Google, Slack, OpenAI-style keys,
  private-key headers, JWTs, and quoted secret assignments). Verified against
  a synthetic repo: clean diff exits 0, a committed `ghp_` token and an
  `AKIA` key exit 1 with file-attributed hits. Base selection was exercised
  for a pull request, a push with `before`, an all-zero `before`, and a root
  commit (empty tree).
- `doctrine` job: 15 individual checks, each printed before the job decides —
  `CLAUDE.md` and `.github/copilot-instructions.md` resolve to `AGENTS.md`,
  `.claude/skills` resolves into `.agents/skills`, `.gitignore` hides none of
  `AGENTS.md`, `docs/`, `kb/`, `.github/`, `tests/`, `.agents/`, `PRD.md`, and
  the four machine-gate files exist with `tests/run.sh` executable. Verified
  both ways: an intact harness prints 15 PASS and exits 0; each broken
  invariant prints its own FAIL line and exits 1.
- `sources-readonly.yml`: `kb/raw/` is add-only; a brand new file passes, a
  modification, deletion, type change or rename fails, and an absent
  `kb/raw/` in the base commit passes with a note. All six paths verified
  against a synthetic repo.
