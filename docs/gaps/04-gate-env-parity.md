# 04 — Gate env parity check is local-only

**Layers:** `tests ↔ CI` — what Tier 2 of `tests/run.sh` checks against what
`.github/workflows/ci.yml` runs
**Status:** open — closes with a workflow change
**Opened:** 2026-12-14

[`tests/run.sh`](../../tests/run.sh) Tier 2 carries a *gate env parity* check:
every variable `compose.gate.yaml` interpolates must be named in
`.env.example`. Seven of them are interpolated with `:?`, so a name missing from
the example turns enabling the overlay into a start-up failure.

## Observation

- **Local:** `bash tests/run.sh` runs the check in Tier 2, prints
  `PASS  every variable compose.gate.yaml interpolates is named`, and fails
  the tier when a name is missing.
- **CI:** `.github/workflows/ci.yml` does not run `tests/run.sh`. Its three
  jobs are `rust`, `secret-scan` and `doctrine`; the `doctrine` job checks
  that `tests/run.sh` exists and is executable and runs
  `python3 scripts/audit-chars.py --advisory`, and runs no parity check.
  Workflow files are owned outside coding tasks (`AGENTS.md`, Standing
  Order 6), so the check cannot be wired from the change that added it.
- **Wording:** Tier 2 is still described by its three audit scripts in
  `README.md`'s Testing table (`audit | the three audit scripts`), and
  `AGENTS.md` § *Verification* names the three audits running inside the
  script. The `tests/run.sh` header does name the parity check and marks it
  local-only.
- **Platform state:** a Dokploy domain record routes a hostname to a service
  and port, and it lives in the platform, not in the repository. A record can
  therefore route a hostname around the gate — at `host:8080` instead of
  `gate:4180` — and nothing in the repository checks that a record points at
  `gate`. UAT carried this exact divergence: both records still pointed at
  `host:8080` from the earlier public deployment.
  `docs/prd/03-gated-access.md` lists the host name and redirect URI as
  platform state in its assumptions. **Resolution:** an operator check in the
  deployment run order; this closes when the PRD's run order names the
  domain-record step, and the PRD is not edited from this record.

## Impact

A variable name that falls out of `.env.example` is caught by a local
`bash tests/run.sh` run and by a reviewer reading the diff, not by a pull
request's CI. A pull request that breaks the parity can be green on the
runner. Nothing else reads `.env.example` for those names.

## Resolution

An issue to add the parity check to the `doctrine` job in `ci.yml` — a plain
`grep` and `comm`, the same commands the Tier 2 check runs — or to run
`tests/run.sh` Tier 2 from CI. The record closes with that workflow change
and no other: neither a workflow file nor `AGENTS.md` is edited from the
change that opened this record.

**To close:** the issue lands a `ci.yml` step that runs the parity command,
and a pull request that drops a name from `.env.example` fails the `doctrine`
job.
