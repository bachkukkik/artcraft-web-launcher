#!/usr/bin/env bash
# Machine gates for the ArtCraft Web Launcher, in three tiers.
#
#   bash tests/run.sh              # Rust gates (fmt, clippy, test) + doctrine audits
#   bash tests/run.sh --with-e2e   # also build the compose stack and smoke-test it
#
# Tier 1 runs cargo inside host — the same three commands the rust job of
# .github/workflows/ci.yml runs. Tier 2 runs the three audit scripts and reports
# each one's real exit code, plus the gate env parity check; only a gate wired
# strict in CI can fail the tier (see docs/gaps/01-scaffold-gates.md for the
# wiring and the evidence). The parity check is local-only: CI does not run it
# (the workflow is owned outside coding tasks).
# Tier 3 needs Docker with Compose v2 and is the only tier that is skipped
# rather than failed when its prerequisite is absent: it is opt-in, and a
# missing container runtime says nothing about the code.
#
# A missing cargo is NOT skipped: the default gate claims to verify Rust, so a
# tier that could not run is reported FAIL, never a quiet PASS.
#
# Exit 0 only when every tier that ran passed. Every tier prints one summary
# line of the form '<tier> PASS|FAIL|SKIP <detail>' and the run ends with
# RESULT: PASSED or RESULT: FAILED.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

WITH_E2E=0
case "${1:-}" in
  "") ;;
  --with-e2e) WITH_E2E=1 ;;
  *)
    echo "usage: bash tests/run.sh [--with-e2e]" >&2
    exit 2
    ;;
esac

# Gate wiring, mirroring .github/workflows/ci.yml exactly. strict = a failure
# fails the tier; advisory = CI runs it with --advisory and reports only;
# off = not in CI at all, so the tier reports it without gating.
GATE_CHARS=advisory
GATE_SIZE=off
GATE_PYRAMID=off

fail=0
declare -a SUMMARY=()

report() {  # report <tier> <PASS|FAIL|SKIP> <detail>
  local line
  line=$(printf '%-6s %-4s %s' "$1" "$2" "$3")
  SUMMARY+=("$line")
  echo "$line"
}

status_of() {  # status_of <wiring> — the gating rule in one place
  case "$1" in
    strict) echo FAIL ;;
    advisory|off) echo "not gating" ;;
    *) echo FAIL ;;
  esac
}

echo "==> Tier 1/3: rust (cargo fmt, clippy, test in host)"
tier_fail=0
if command -v cargo >/dev/null 2>&1; then
  run_cargo() {  # run_cargo <label> <cargo args...>
    local label="$1"
    shift
    echo "--- cargo $* (host)"
    if ( cd host && cargo "$@" ); then
      echo "    PASS  $label"
    else
      echo "    FAIL  $label"
      tier_fail=1
    fi
  }
  run_cargo formatting fmt --check
  run_cargo lint clippy --all-targets -- -D warnings
  run_cargo test test
else
  echo "    FAIL  cargo is not installed — the Rust gates cannot run here"
  echo "          install Rust (https://rustup.rs) or let CI run the rust job"
  tier_fail=1
fi
if [ "$tier_fail" -eq 0 ]; then
  report rust PASS "fmt, clippy, test"
else
  report rust FAIL "see the failing step above"
  fail=1
fi

echo
echo "==> Tier 2/3: doctrine audits (scripts/)"
tier_fail=0
gate_parity_failed=0
audit_run() {  # audit_run <script> <wiring> [args...]
  local script="$1" wiring="$2"
  shift 2
  local rc=0
  echo "--- python3 $script $* [wiring: $wiring]"
  python3 "$script" "$@" || rc=$?
  local verdict
  verdict=$(status_of "$wiring")
  if [ "$rc" -eq 0 ]; then
    echo "    PASS  $script (exit 0, wiring: $wiring)"
    return 0
  fi
  if [ "$rc" -gt 1 ]; then
    echo "    FAIL  $script (exit $rc — the script itself did not run cleanly)"
    tier_fail=1
    return 0
  fi
  echo "    FAIL  $script (exit $rc, wiring: $wiring — $verdict in this tier)"
  echo "          evidence and Resolution: docs/gaps/01-scaffold-gates.md"
  case "$wiring" in
    strict) tier_fail=1 ;;
  esac
  return 0
}
audit_run scripts/audit-chars.py "$GATE_CHARS"
audit_run scripts/audit-size.py "$GATE_SIZE"
audit_run scripts/audit_pyramid.py "$GATE_PYRAMID"
# Gate parity: the optional sign-in overlay may only interpolate variables a
# fresh .env (copied from .env.example) already names, or `:?` turns enabling
# it into a start-up failure nobody can diagnose.
echo "--- gate env parity (compose.gate.yaml against .env.example)"
if [ ! -f compose.gate.yaml ] || [ ! -f .env.example ]; then
  gate_files_missing=""
  [ -f compose.gate.yaml ] || gate_files_missing="compose.gate.yaml"
  if [ ! -f .env.example ]; then
    gate_files_missing="${gate_files_missing:+$gate_files_missing, }"
    gate_files_missing="${gate_files_missing}.env.example"
  fi
  echo "    FAIL  missing file(s): $gate_files_missing"
  tier_fail=1
  gate_parity_failed=1
else
  gate_used=$(grep -oE '\$\{[A-Z0-9_]+' compose.gate.yaml | tr -d '${' \
    | sort -u || true)
  gate_named=$(grep -oE '^#?[A-Z0-9_]+=' .env.example | cut -d= -f1 \
    | sed 's/^#//' | sort -u)
  gate_missing=$(comm -23 <(printf '%s\n' "$gate_used") \
    <(printf '%s\n' "$gate_named"))
  if [ -z "$gate_missing" ]; then
    echo "    PASS  every variable compose.gate.yaml interpolates is named"
  else
    echo "    FAIL  missing from .env.example:"
    printf '          %s\n' $gate_missing
    tier_fail=1
    gate_parity_failed=1
  fi
fi
if [ "$GATE_SIZE" = off ] || [ "$GATE_PYRAMID" = off ]; then
  echo "    note: a gate wired off is reported here but does not fail this tier"
  echo "          or CI — evidence and Resolution: docs/gaps/01-scaffold-gates.md"
fi
if [ "$tier_fail" -eq 0 ]; then
  report audit PASS \
    "chars=$GATE_CHARS size=$GATE_SIZE pyramid=$GATE_PYRAMID gate-env=pass"
elif [ "$gate_parity_failed" -eq 1 ]; then
  report audit FAIL "gate env parity check failed"
  fail=1
else
  report audit FAIL "a strict gate failed"
  fail=1
fi

echo
echo "==> Tier 3/3: e2e smoke (compose stack)"
# Cleanup runs from an EXIT trap after smoke() has returned, so these live at
# script scope: a `local` would be out of scope and set -u would kill the trap.
SMOKE_PROJ=""
SMOKE_TMP=""
SMOKE_IMAGE=""
smoke_cleanup() {
  if [ -n "$SMOKE_PROJ" ] && [ -n "$SMOKE_TMP" ]; then
    docker compose --env-file "$SMOKE_TMP/env" -p "$SMOKE_PROJ" -f compose.yaml \
      down --volumes --remove-orphans >/dev/null 2>&1 || true
    if [ -n "$SMOKE_IMAGE" ]; then
      docker image rm -f "$SMOKE_IMAGE" >/dev/null 2>&1 || true
    fi
    rm -rf "$SMOKE_TMP"
    SMOKE_PROJ=""
  fi
  return 0
}
smoke() {
  local tmp proj port uid gid
  if ! command -v docker >/dev/null 2>&1; then
    echo "SKIP: docker is not installed"
    return 77
  fi
  if ! docker info >/dev/null 2>&1; then
    echo "SKIP: the docker daemon is not reachable"
    return 77
  fi
  if ! docker compose version >/dev/null 2>&1; then
    echo "SKIP: docker compose v2 is not installed"
    return 77
  fi
  if ! command -v curl >/dev/null 2>&1; then
    echo "SKIP: curl is not installed"
    return 77
  fi

  tmp=$(mktemp -d)
  proj="craft-smoke-$$"
  SMOKE_TMP="$tmp"
  SMOKE_PROJ="$proj"
  SMOKE_IMAGE="artcraft-web-launcher:smoke-$$"
  uid=$(id -u)
  gid=$(id -g)
  port=$(python3 -c 'import socket
s = socket.socket()
s.bind(("127.0.0.1", 0))
print(s.getsockname()[1])
s.close()')

  trap smoke_cleanup EXIT

  # The compose file never creates or chowns bind mounts; do it here, as
  # docs/install.md tells an operator to.
  local d
  for d in config data state cache work; do
    mkdir -p "$tmp/$d"
    chmod 2770 "$tmp/$d"
  done
  chmod 2750 "$tmp/config"
  # Hermetic: no updater traffic and no built-in app, per .github/workflows/smoke.yml.
  {
    printf '[updater]\ncheck_on_startup = false\n'
    local app
    for app in photocraft vectorcraft filmcraft lightcraft pdfcraft effectcraft designcraft; do
      printf '[apps.%s]\nenabled = false\n' "$app"
    done
  } >"$tmp/config/config.toml"
  chmod 0640 "$tmp/config/config.toml"

  {
    printf 'IMAGE=%s\n' "$SMOKE_IMAGE"
    printf 'RUN_UID=%s\nRUN_GID=%s\n' "$uid" "$gid"
    printf 'FILE_UMASK=0002\n'
    printf 'CONFIG_DIR=%s\nDATA_DIR=%s\nSTATE_DIR=%s\n' \
      "$tmp/config" "$tmp/data" "$tmp/state"
    printf 'CACHE_DIR=%s\nWORK_DIR=%s\n' "$tmp/cache" "$tmp/work"
    printf 'BIND_ADDRESS=127.0.0.1\nPORT=%s\n' "$port"
  } >"$tmp/env"

  echo "--- docker compose up --build (project $proj, port $port)"
  if ! timeout 1500 docker compose --env-file "$tmp/env" -p "$proj" -f compose.yaml \
    up -d --build --wait --wait-timeout 900; then
    echo "    FAIL  the compose stack did not come up"
    docker compose --env-file "$tmp/env" -p "$proj" -f compose.yaml \
      logs --tail 60 || true
    return 1
  fi
  echo "    PASS  stack up and healthy"

  local i
  for i in $(seq 1 30); do
    if curl -fsS "http://127.0.0.1:$port/healthz" >/dev/null 2>&1; then
      break
    fi
    sleep 1
  done
  if ! curl -fsS "http://127.0.0.1:$port/healthz" >/dev/null; then
    echo "    FAIL  /healthz never answered"
    return 1
  fi
  echo "    PASS  /healthz"
  if ! curl -fsS -o /dev/null "http://127.0.0.1:$port/"; then
    echo "    FAIL  / did not serve the launcher"
    return 1
  fi
  echo "    PASS  / serves the launcher"
  if ! docker compose --env-file "$tmp/env" -p "$proj" -f compose.yaml \
    exec -T host /usr/local/bin/craft-host doctor --offline; then
    echo "    FAIL  craft-host doctor --offline"
    return 1
  fi
  echo "    PASS  craft-host doctor --offline"
  return 0
}

if [ "$WITH_E2E" -eq 0 ]; then
  echo "SKIP: needs a container — re-run with --with-e2e"
  report e2e SKIP "not requested (--with-e2e)"
else
  rc=0
  smoke || rc=$?
  if [ "$rc" -eq 0 ]; then
    report e2e PASS "compose stack, /healthz, /, doctor --offline"
  elif [ "$rc" -eq 77 ]; then
    report e2e SKIP "no container runtime on this host"
  else
    report e2e FAIL "see the failing step above"
    fail=1
  fi
fi

echo
echo "==> summary (the audit reports above are long; this is the verdict)"
if [ "${#SUMMARY[@]}" -gt 0 ]; then
  for line in "${SUMMARY[@]}"; do
    echo "    $line"
  done
fi
echo "==> wiring: chars=$GATE_CHARS size=$GATE_SIZE pyramid=$GATE_PYRAMID"
echo "    (strict, advisory or off — see docs/gaps/01-scaffold-gates.md)"
if [ "$fail" -ne 0 ]; then
  echo "RESULT: FAILED"
  exit 1
fi
echo "RESULT: PASSED"
