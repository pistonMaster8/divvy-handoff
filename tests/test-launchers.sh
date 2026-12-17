#!/usr/bin/env bash
# Task 5 check: every launcher is scoped, arg-guarded, and safe.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
DIR="$REPO/launchers"
fail=0
note() { printf 'FAIL: %s\n' "$*" >&2; fail=1; }

EXPECTED="hermes-worker claude-code codex grok omp"
for base in $EXPECTED; do
  [ -f "$DIR/$base.sh" ] || note "missing launcher: $base.sh"
done
[ "$fail" -eq 0 ] || { printf '\ntest-launchers: FAILED\n' >&2; exit 1; }

check_denylist() {
  local f="$1"
  grep -Eqn 'curl[^|]*\|[^|]*sh' "$f" && note "$f: curl-piped-to-shell"
  grep -Eqn '(^|[^[:alnum:]_])(sudo|rm|rmdir)([[:space:]]|$)' "$f" && note "$f: sudo/rm/rmdir"
  grep -Eqn 'chmod (777|666)' "$f" && note "$f: broad chmod"
  grep -Eqn 'chown -R' "$f" && note "$f: chown -R"
  grep -Eo '>[[:space:]]*/dev/[A-Za-z0-9]+' "$f" | grep -Evq '/dev/(null|stdout|stderr|zero|tty)' \
    && note "$f: writes to a /dev/ device node"
  return 0
}

for base in $EXPECTED; do
  f="$DIR/$base.sh"

  bash -n "$f" || note "$base: bash -n failed"
  if command -v shellcheck >/dev/null 2>&1; then shellcheck "$f" || note "$base: shellcheck issues"; fi

  grep -q 'set -euo pipefail' "$f" || note "$base: missing strict mode"
  check_denylist "$f"

  # Must require a <task-name> arg: error (non-zero) when run with none.
  if bash "$f" </dev/null >/dev/null 2>&1; then
    note "$base: did not error when run without a task-name argument"
  fi
  grep -Eq '\$\{1:[?=]|\[ *\$# |usage' "$f" || note "$base: no explicit arg guard"

  # No launcher enables computer-use by default. Match real activation in
  # executable lines (config set ... true / install / -t computer_use),
  # not the word "enable" in an explanatory comment.
  grep -v '^[[:space:]]*#' "$f" \
    | grep -Eqi '(config set[^#]*computer[_-]use[^#]*(true|on))|(computer[_-]use[[:space:]]+install)|(-t[[:space:]]+computer_use)' \
    && note "$base: enables computer-use by default"
done

# The Hermes worker must pin its write-root to the task directory.
HW="$DIR/hermes-worker.sh"
grep -q 'HERMES_WRITE_SAFE_ROOT' "$HW" || note "hermes-worker: does not set HERMES_WRITE_SAFE_ROOT"
grep -Eq 'HERMES_WRITE_SAFE_ROOT[^\n]*(TASK|task)' "$HW" \
  || note "hermes-worker: write-root not pinned to the task dir"
# Scoping is safety-critical and rides on an unverified mechanism: it must be
# marked for Phase-2 verification and fail CLOSED (never launch unscoped).
grep -q 'TODO(Phase 2)' "$HW" \
  || note "hermes-worker: write-root scoping not marked TODO(Phase 2) for verification"
grep -Eqi 'refus|unscoped' "$HW" \
  || note "hermes-worker: no fail-closed guard against launching unscoped"

if [ "$fail" -ne 0 ]; then printf '\ntest-launchers: FAILED\n' >&2; exit 1; fi
printf 'test-launchers: PASS\n'
