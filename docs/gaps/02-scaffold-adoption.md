# 02 — Scaffold adoption on a product that predates the doctrine

**Layers:** `prd ↔ code` — the documented doctrine against the existing corpus
**Status:** resolved — every gap below names its Resolution and its artefact
**Opened:** 2026-12-14

[01](01-scaffold-gates.md) owns the wiring of the three machine gates and what
CI does with them. This record owns the corpus those gates measure, the naming
scheme the doctrine asks for, and the decision taken for each divergence.
Neither record carries the fix in the other's territory.

## Observation

- **Doctrine** (`AGENTS.md`, funnel stage 6): a new reality record is
  `docs/NN-slug.md`, held to 80 columns and 20 KB.
- **Corpus** (`docs/*.md`, `README.md`): eight human guides with no number,
  written to roughly 100 columns, one of them at 30 KB.
- **Doctrine** (`AGENTS.md`, harness section): test tiers named `unit`,
  `e2e` and `integration` under `tests/`.
- **Corpus** (`host/tests/`, `tests/`): cargo suites, a Compose override,
  and a smoke tier — no bats tier, no `tests/e2e/`.
- **Gates** (`scripts/audit-*.py`): all three exit 1 on first contact.

## Evidence

Run from the repository root on `feat/agentic-scaffold`.

| Command | Exit | Reported |
| --- | --- | --- |
| `python3 scripts/audit-chars.py` | 1 | 574/875 lines over 80 |
| `python3 scripts/audit-size.py` | 1 | 37/113 files over 20480 B |
| `python3 scripts/audit_pyramid.py` | 1 | 4 findings over 3 files |
| `bash tests/run.sh --with-e2e` | 1 | e2e PASS, rust FAIL |

The chars figure is 65.6% of measured lines, worst 1365 columns
(`docs/configuration.md`). The size figure's largest file is 98496 bytes
(`docs/images/launcher.webp`). The `tests/run.sh` exit is dominated by the
Rust tier, which cannot run on a host without cargo.

The `--with-e2e` run is the adoption's positive evidence: the image built, the
stack came up healthy, `/healthz` answered 200, `/` served the launcher,
`craft-host doctor --offline` was green, and teardown left no container, image
or temporary directory behind. Its non-zero exit comes from the Rust tier only,
which this host cannot run.

## Gap 1 — 80 columns

**Measured:** `python3 scripts/audit-chars.py` exits 1 with 574 of 875 lines
over the cap. The corpus was never written to a width rule; the guides wrap at
about 100 columns, and `docs/configuration.md` carries a 1365-column line that
the markdown stripper does not exempt.

**Why the pre-existing files are not reformatted here:** the eight guides are
normative text ([docs/README.md](../README.md)), they are cross-linked by
section anchor from `README.md` and from each other, and reflowing 574 lines
inside a scaffold change would bury the scaffold itself in the diff. A reflow
is a content change to the product documentation and needs its own review.

**Resolution:** the gate is wired **advisory** — the `doctrine` CI job runs
`python3 scripts/audit-chars.py --advisory` and `tests/run.sh` records
`GATE_CHARS=advisory`. It prints the count and fails nothing. The stricter step
is tracked as a follow-up issue, *docs: reflow `docs/` and `README.md` to 80
columns*; that issue, not this record, owns the reflow. **Status:** resolved —
the divergence is now a measured, visible number instead of an unwired gate.

**To close the follow-up:** reflow the corpus in its own change, then drop
`--advisory` from the workflow step and set `GATE_CHARS=strict`.

## Gap 2 — 20 KB per file

**Measured:** `python3 scripts/audit-size.py` exits 1 with 37 of 113 tracked
files over 20480 bytes. By group: 22 under `host/assets/` (fonts, icons, the
vendored catalogue and translations), 10 Rust sources or tests,
`host/Cargo.lock`, 3 under `docs/`, and `scripts/sync-craft-launcher.py`.
Largest is 98496 bytes, a WebP screenshot.

**Why this is not a corpus defect:** 20 KB is the template's cap for a prose
repository. This product ships fonts and icons by design, and its Rust modules
are legitimately larger than 20 KB — `host/src/config.rs` is 63593 bytes and is
not a document at all. Raising `--max-kb` until the run passes would hide the
ten Rust files without saying anything about them.

**Why nothing is split here:** splitting `host/src/config.rs` is a code change
with its own tests, and splitting a guide to satisfy a byte count is exactly
the "reflow to pass a gate" move this adoption refuses.

**Resolution:** the gate is **not wired in CI**. `audit-size.py` has no
advisory flag, so `tests/run.sh` runs it, keeps the real exit code in its
output, and marks it `wiring: off` — it does not fail the tier. The cap itself
is tracked as a follow-up issue, *chore: choose a file-size cap that fits a
Rust repo with binary assets*; that issue picks a number the owner would
actually reject at. **Status:** resolved — measured, reported, not gating.

**To wire it:** choose the cap, then add the step to `ci.yml` in the same
change that sets `GATE_SIZE=strict` in `tests/run.sh`.

## Gap 3 — pyramid findings

**Measured:** `python3 scripts/audit_pyramid.py` exits 1 with 4 findings over 3
files. Foundation 1 (banned patterns) is clean. Foundation 2 reports
`.env.example` at 68% comments with a 4-line comment block and `.gitignore` at
42%. Foundation 3 reports that `scripts/sync-craft-launcher.py` has no test that
names it. Once the three gate scripts are committed the same command reports 7
findings, the extra three being unverified modules for the audit scripts
themselves.

**Why this is not a code defect:** the gate budgets comments per file and
requires every module stem under `scripts/` to appear under a Python test tree.
This repo has no Python test tier, so foundation 3 has nothing to match
against; and the two comment-budget findings sit in `.env.example` and
`.gitignore`, files a different change owns.

**Resolution:** **not wired in CI**, reported with `wiring: off` by
`tests/run.sh`. The follow-up issue, *chore: replace the pyramid verification
foundation with a map over the Rust test suite*, owns either adding a test tier
that names each script or dropping the foundation for this repo. The two
comment-budget findings live in `.env.example` and `.gitignore`, which another
change owns, and are not touched here. **Status:** resolved — measured and
reported.

## Gap 4 — the eight guides carry no number

**Observation:** the doctrine expects `docs/NN-slug.md`, numbered uniquely and
shared with the topic's PRD and gap file. The eight guides are
`admin.md`, `apps.md`, `architecture.md`, `configuration.md`, `install.md`,
`operations.md`, `permissions.md`, `verification.md` — no number, and they are
addressed by name from `README.md`, from each other, and by anchor from
`README.md`'s Documentation list. `verification.md` is additionally a
verification record, a role the doctrine would give to a numbered status doc.

**Why they are not renumbered:** their names are the public interface of the
documentation. Renaming them breaks inbound links from `README.md`, from
`docs/prd/`, and from anything already bookmarked; a number added to a stable
name buys an ordering nobody asked for and costs every link.

**Resolution:** the eight guides are **grandfathered** — fixed names, no
number, indexed by table in [docs/README.md](../README.md) so a reader reaches
them by question rather than by number. New records use the numbered scheme.
`verification.md` remains the record that answers "what was tested and when" and
is not duplicated into a numbered file. **Status:** resolved — the naming
divergence is a stated rule, not an accident.

## Gap 5 — the test tiers do not use the doctrine's directory names

**Observation:** the doctrine describes `tests/unit/`, `tests/integration/`,
`tests/e2e/`, each with a runner and a CI job. This repo runs its unit,
lifecycle and HTTP suites inside the crate (`host/tests/` with `cargo test`),
keeps `tests/integration/compose.test.yaml` as the Compose override its Docker
integration test uses (as recorded in `docs/architecture.md`), and has no
`tests/e2e/` bats directory at all — its
end-to-end tier is tier 3 of `tests/run.sh`, which builds the stack and smokes
it. `tests/run.sh` prints one summary line per tier and is the single entry
point the doctrine asks for.

**Why the layout stays:** the crate's suites cannot live in a Python-shaped
tree, the Compose tier needs no bats dependency, and the three tiers the
doctrine wants are all present under different names.

**Resolution:** the mapping is documented rather than changed — README
`Testing` names the tiers and their commands, and the verdict catalog in
[docs/README.md](../README.md) carries the end-to-end result. A bash e2e tier,
if ever wanted, arrives as its own change with its own CI job. **Status:**
resolved — the intent is recorded, the code is unchanged.

## Not a gap

- **No local Rust toolchain.** `bash tests/run.sh` reports `rust FAIL` on a
  host without cargo, by design: a gate that could not run must never read as
  PASS. The `rust` CI job runs the same three commands and is the authority.
  No change is wanted.
- **`kb/`, `PRD.md` and `docs/prd/` arrive with the same scaffold change.**
  They are described by layout, not inventory, and this record cites none of
  them as evidence.

## Resolution summary

| Gap | Resolution | Artefact |
| --- | --- | --- |
| 1 | advisory wiring, reflow deferred | `ci.yml`, `GATE_CHARS=advisory` |
| 2 | not wired, cap re-chosen later | `tests/run.sh` `wiring: off` |
| 3 | not wired, foundation re-thought | `tests/run.sh` `wiring: off` |
| 4 | grandfathered, indexed by question | `docs/README.md` table |
| 5 | mapping documented, code unchanged | README `Testing` |
