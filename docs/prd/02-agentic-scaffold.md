# 02 — Agentic scaffold

> Status: Accepted · Confidence: high · Gate: `doctrine` job
> Funnel stage 4. Grounded in `.github/workflows/ci.yml`, `tests/run.sh`,
> `scripts/audit-chars.py`, `scripts/audit-size.py`,
> `scripts/audit_pyramid.py`, `.gitignore`, `docs/gaps/01-scaffold-gates.md`,
> and the symlinks at the repo root.
> Parent: [`PRD.md`](../PRD.md). Ids: `AC-DOCS-0NN`.

## Context

This repository is legible to a person who reads `README.md` and then the
files under `docs/`. It is not legible to an agent that starts with no
context, and nothing noticed when the structure decayed. Three things were
missing: one instruction entry point that every harness resolves to, a place
where knowledge and intent are kept apart from observation, and machine
checks that fail when either disappears.

The scaffold adds those three. Its constraint is material to every decision
below: this is a Rust repository with binary assets and a pre-existing prose
corpus, and the audit scripts were written for a Python prose repo. Two of
the three fail on first contact. That is measured and recorded in
`docs/gaps/01-scaffold-gates.md` with exit codes — not worked around by
quietly moving a threshold until the gate passes.

## Entry points

One instruction document, several names:

- `AGENTS.md` — the document itself, authored in this change. Both entry
  names are symlinks to it, so a missing or renamed instruction document
  fails the doctrine job instead of leaving a harness silently unconfigured.
- `CLAUDE.md -> AGENTS.md` — the Claude Code entry name. A symlink, never a
  second copy, so one edit serves both harnesses.
- `.github/copilot-instructions.md -> ../AGENTS.md` — the same document for
  the GitHub Copilot harness.
- `.claude/skills -> ../.agents/skills` and `.claude/plugins ->
  ../.agents/plugins` — one skill root and one plugin root under `.agents/`,
  which Claude Code reaches under its own directory names.
- `.claude/agents/investigator.md` — a read-only sub-agent that answers "why
  does X fail, what does X require" from cited repository evidence, or says
  it is not found.

The rule that keeps this true: adding a harness is a symlink plus a row in
the instruction document, never a forked document and never a copied skill.
Two copies of one instruction document diverge within one change, and the
doctrine job exists to notice.

## Document stages

The record is layered so that a claim has a place to live and a direction to
come from.

- **Stage 1 — scratch.** `scratchpads/`: probes, drafts, pasted output.
  Gitignored except `.gitkeep`, deletable at any time, and never cited as
  evidence by a tracked document.
- **Stage 2 — raw knowledge.** `kb/raw/`: source material, add-only.
  `sources-readonly.yml` fails a change that modifies, deletes, renames or
  changes the type of a file there; a new file passes.
- **Stage 3 — knowledge.** `kb/`: `SCHEMA.md` with the domain and its rules,
  plus concept and entity pages regenerated from `kb/raw/` and never written
  by hand. `index.md` and `log.md` are the generated catalog and change log.
- **Stage 4 — intent.** `PRD.md` and `docs/prd/NN-*.md`: what we plan to
  build, with each claim tied to a `_Verify:` line or marked as assumption.
- **Stage 5 — gaps.** `docs/gaps/NN-*.md`: an observed divergence and the
  Resolution that closes it. Transient by design, and owned by whoever
  observed the gap.
- **Stage 6 — reality.** `docs/NN-slug.md`: what a run actually did, with the
  command that showed it. Not part of this change.
- **Stage 7 — everything else.** A GitHub issue, when a note fits no stage
  above.

**Grounding runs downward.** A stage may assert only what a stage above it
supports: a stage-6 claim with no verification command is not a claim, and a
stage-4 requirement with no stage-3 page behind it carries `[ASSUMPTION]`.
This PRD set is a partial case: `kb/` is being populated in the same change,
so most criteria cite the file or command that settles them instead.

## Gate wiring

Six gates. Each is strict, advisory or off, and the reason is the repo's own
measured state, not a preference.

**`rust` — strict.** `cargo fmt --check`, `cargo clippy --all-targets` with
`-D warnings`, and `cargo test`, all with `working-directory: host`. Nothing
here needs judgement: the code either compiles clean and passes its suites or
it does not. This is the only gate that can speak about the product's
behaviour, so it must not be suppressible.

**`secret-scan` — strict.** Greps the added lines of a change for
credential-shaped strings: GitHub, AWS, Google and Slack token shapes,
OpenAI-style keys, private-key headers, JWTs, and quoted secret assignments.
Added lines only, because the repository ships a vendored catalogue and
proudly large icon assets, and a whole-tree grep on every pull request would
report the same noise forever. A leaked key cannot be fixed by a later
commit, which is why this one blocks a merge rather than annotating it.

**`doctrine` — strict.** Shell checks over the harness itself: `CLAUDE.md`
and `.github/copilot-instructions.md` resolve to `AGENTS.md`,
`.claude/skills` resolves into `.agents/skills`, `.gitignore` hides none of
`AGENTS.md`, `docs/`, `kb/`, `.github/`, `tests/`, `.agents/` or `PRD.md`,
and the four machine-gate files exist with `tests/run.sh` executable. Every
check prints its own `PASS` or `FAIL` line before the job decides, so a red
run names the invariant that broke and what it read instead. Strict, because
each check is a symlink, a `git check-ignore` or a file test — one right
answer, no reading required.

**80-column prose — advisory.** `python3 scripts/audit-chars.py` measures
prose width and exits 1 on a wrap-able line over 80 characters. The
pre-existing corpus violates it at first contact: `docs/` and `README.md` are
written to roughly 100 columns, and the recorded run measured several hundred
over-wide lines. CI therefore runs the same script with `--advisory`, which
reports the count and exits 0, and `tests/run.sh` carries
`GATE_CHARS=advisory`. Strict would have meant a red build on a scaffold
that changed no prose.

**20 KB per file — off.** `python3 scripts/audit-size.py` exits 1 when a
tracked file exceeds 20480 bytes, and 37 of 113 files did. Most of them are
fonts, icons and vendored data under `host/assets/`; ten are Rust sources
that are legitimately larger. The cap is the template's budget for a Python
prose repo and this repo ships binary assets by design. The script has no
advisory flag, and raising `--max-kb` until it passed would have been a
policy change dressed as a fix, so it is not wired in CI at all:
`GATE_SIZE=off`, reported by `tests/run.sh` and not gating.

**Three-foundation — off.** `python3 scripts/audit_pyramid.py` reports four
findings: two comment-budget breaches in `.env.example` and `.gitignore`, and
an unverified module for a script with no Python test that names it. Its
third foundation budgets comments in files this repo does not have and looks
for a Python test tier that does not exist. Not wired, `GATE_PYRAMID=off`.

The rule the three audit gates follow: **a gate that fails on first contact
is recorded, never weakened.** Weakening means moving the number until the
gate passes; recording means writing down the exit code, the reason it is not
a bug, the wiring it actually has, and what would make it strict. That record
is `docs/gaps/01-scaffold-gates.md`, and each of its gate sections ends with a
Resolution naming the change that would close it.

## Local mirror

`bash tests/run.sh` is the one local entry point, in three tiers, and it
mirrors the CI wiring through three constants — `GATE_CHARS`, `GATE_SIZE`,
`GATE_PYRAMID` — so the local verdict cannot drift from the CI verdict
without the constants changing too. Tier 1 is the same three cargo commands
the `rust` job runs. Tier 2 runs the three audits and reports each real exit
code, failing the tier only for a gate wired strict. Tier 3 is the smoke
stack, opt-in with `--with-e2e`.

The asymmetry is deliberate: a missing Docker daemon is `SKIP`, since it says
nothing about the code, but a missing `cargo` is `FAIL`, since the default
run claims to verify Rust and a tier that could not run is not a pass.

## Success Criteria

- **AC-DOCS-010** — One instruction document serves every harness:
  `CLAUDE.md` and `.github/copilot-instructions.md` are symlinks resolving to
  `AGENTS.md`, the instruction document authored in the same change.
  _Verify:_ `readlink -f CLAUDE.md` and `readlink -f
  .github/copilot-instructions.md` both equal `readlink -f AGENTS.md`;
  `.github/workflows/ci.yml`, `doctrine` job, checks 1–2.

- **AC-DOCS-011** — `.claude/skills` and `.claude/plugins` resolve into
  `.agents/skills` and `.agents/plugins`, so one skill set serves both
  harnesses.
  _Verify:_ `readlink -f .claude/skills` and `readlink -f .claude/plugins`;
  `ci.yml`, `doctrine` job, check 3.

- **AC-DOCS-012** — `.gitignore` hides none of the roots the funnel depends
  on: `AGENTS.md`, `docs/`, `kb/`, `.github/`, `tests/`, `.agents/`,
  `PRD.md`.
  _Verify:_ the loop below prints nothing; `ci.yml`, `doctrine`, check 4.

- **AC-DOCS-013** — The four machine-gate files exist and `tests/run.sh` is
  executable: `tests/run.sh`, `scripts/audit-chars.py`,
  `scripts/audit-size.py`, `scripts/audit_pyramid.py`.
  _Verify:_ `ci.yml`, `doctrine` job, check 5.

- **AC-DOCS-014** — The 80-column gate is advisory: the strict run exits 1
  today, the advisory run exits 0, and CI runs the advisory form.
  _Verify:_ `python3 scripts/audit-chars.py` exits 1 while
  `python3 scripts/audit-chars.py --advisory` exits 0; and
  `grep -n 'audit-chars.py --advisory' .github/workflows/ci.yml` finds the
  step.

- **AC-DOCS-015** — The 20 KB gate is off, not advisory: the script exits 1,
  no CI step runs it, and the local runner states the wiring.
  _Verify:_ `python3 scripts/audit-size.py` exits 1;
  `grep -nE 'run:.*audit-size' .github/workflows/ci.yml` prints nothing; and
  `grep -n 'GATE_SIZE=off' tests/run.sh` finds the constant.

- **AC-DOCS-016** — The three-foundation gate is off for the same reason: it
  exits 1 with four findings, no CI step runs it, and the local runner states
  the wiring.
  _Verify:_ `python3 scripts/audit_pyramid.py` exits 1;
  `grep -nE 'run:.*audit_pyramid' .github/workflows/ci.yml` prints nothing;
  and `grep -n 'GATE_PYRAMID=off' tests/run.sh` finds the constant.

- **AC-DOCS-017** — Stage 2 is add-only: a change that modifies, deletes,
  renames or retypes a file under `kb/raw/` fails, and a new file passes.
  _Verify:_ `.github/workflows/sources-readonly.yml`.

- **AC-DOCS-018** — Stage 3 states its own generation rule: `kb/SCHEMA.md`
  names `llm-wiki` as the generator and marks the page directories as never
  hand-written, so a page has one author.
  _Verify:_ `grep -n 'llm-wiki' kb/SCHEMA.md` and
  `grep -n 'never hand-written' kb/SCHEMA.md`.

- **AC-DOCS-019** — Stage 4 is complete in this change: every criterion in
  `PRD.md` and `docs/prd/*.md` carries exactly one `_Verify:` line and one
  row in its file's Test Mapping table.
  _Verify:_ the per-file count below prints three equal numbers per file.

- **AC-DOCS-020** — Stage 5 is transient and self-closing: each gate section
  in `docs/gaps/01-scaffold-gates.md` names a measured command, its exit code
  and a Resolution.
  _Verify:_ `grep -c '^## Gate' docs/gaps/01-scaffold-gates.md` and
  `grep -c '^- Resolution:' docs/gaps/01-scaffold-gates.md` agree.

- **AC-DOCS-021** — Stage 1 is scratch: `scratchpads/` is gitignored except
  its `.gitkeep` placeholder, so a probe can be deleted without touching the
  record.
  _Verify:_ `git check-ignore -q scratchpads/probe.md` exits 0, and
  `git check-ignore -q scratchpads/.gitkeep` exits 1.

- **AC-DOCS-022** — The `secret-scan` job fails on a credential-shaped string
  in an added line and passes a clean diff, and the `doctrine` job prints one
  `PASS` or `FAIL` line per invariant before deciding.
  _Verify:_ `.github/workflows/ci.yml`, jobs `secret-scan` and `doctrine`;
  the synthetic-repo runs for both are recorded in
  `docs/gaps/01-scaffold-gates.md`.

Three commands the criteria lean on. The hidden-root loop behind
AC-DOCS-012:

```sh
for p in AGENTS.md docs/ kb/ .github/ tests/ .agents/ PRD.md; do
  if git check-ignore -q --no-index "$p"; then echo "HIDDEN $p"; fi
done
```

The per-file census behind AC-DOCS-019 — criterion bullets, `_Verify:` lines
and mapping rows, which must match:

```sh
for f in PRD.md docs/prd/*.md; do
  printf '%s %s %s %s\n' "$f" \
    "$(grep -c '^- \*\*AC-' "$f")" \
    "$(grep -c '^  _Verify:_' "$f")" \
    "$(grep -c '^| AC-' "$f")"
done
```

The wiring line behind AC-DOCS-014 to 016, printed by every local run:

```sh
bash tests/run.sh 2>&1 | grep '^==> wiring:'
```

## Test Mapping

| AC id | Proof | Tier |
| --- | --- | --- |
| AC-DOCS-010 | `readlink -f`, `ci.yml` | doctrine |
| AC-DOCS-011 | `readlink -f`, `ci.yml` | doctrine |
| AC-DOCS-012 | `git check-ignore` loop | doctrine |
| AC-DOCS-013 | `ci.yml` existence check | doctrine |
| AC-DOCS-014 | `audit-chars.py` exit codes | doctrine |
| AC-DOCS-015 | `audit-size.py`, `GATE_SIZE` | doctrine |
| AC-DOCS-016 | `audit_pyramid.py`, `GATE_PYRAMID` | doctrine |
| AC-DOCS-017 | `sources-readonly.yml` | doctrine |
| AC-DOCS-018 | `kb/SCHEMA.md` generation rule | doctrine |
| AC-DOCS-019 | per-file census above | doctrine |
| AC-DOCS-020 | `grep` on `docs/gaps/01` | doctrine |
| AC-DOCS-021 | `git check-ignore`, both ways | doctrine |
| AC-DOCS-022 | `ci.yml`, synthetic runs | doctrine |

Every criterion here is a file-state assertion, so the tier is doctrine
throughout; `AC-RUST-102` in the parent PRD covers the local runner's own
behaviour.

## CI/CD gate

| Gate | Job | Fails when |
| --- | --- | --- |
| format, lint, test | `rust` | any of the three commands fails |
| credential shapes | `secret-scan` | an added line matches a pattern |
| harness structure | `doctrine` | a symlink, hidden root or gate file breaks |
| prose width | `doctrine`, advisory | never; it reports a count |

No pull request merges on a red `rust`, `secret-scan` or `doctrine`. A
deliberately advisory step inside a strict job is the one shape that keeps
a known-bad corpus from either blocking every change or going unmeasured.

## Assumptions

- [ASSUMPTION] `AGENTS.md` and the `kb/` pages are authored by the parallel
  scaffold work. This PRD states the invariants the gates check and the
  stages the directories belong to, not their prose.
- [ASSUMPTION] The 80-column and 20 KB caps are template policy for a Python
  prose repo. Nothing in this repository's history argues for those exact
  numbers, which is why both are recorded as inherited caps rather than
  derived ones.
- [ASSUMPTION] The audit scripts stay dependency-free (`python3` stdlib
  only), so the doctrine tier can run anywhere a checkout exists.

## Confidence

**High.** Each wiring claim was read from the workflow and the runner, and
each exit code quoted here was produced by running the script in this working
tree: `audit-chars.py` exits 1 strict and 0 with `--advisory`, and
`audit-size.py` and `audit_pyramid.py` exit 1. Every criterion names a path
that exists in the tree: `readlink -f` resolves both entry names to
`AGENTS.md`, and `kb/SCHEMA.md` states the generation rule AC-DOCS-018
checks.
