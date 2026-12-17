#!/usr/bin/env bash
# Task 4 presence check: DIVVY_OPERATIONS.md + templates/.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
fail=0
note() { printf 'FAIL: %s\n' "$*" >&2; fail=1; }
need() { grep -Eqi "$2" "$1" || { printf 'FAIL: %s missing: %s\n' "$1" "$3" >&2; fail=1; }; }

OPS="$REPO/DIVVY_OPERATIONS.md"
SPEC="$REPO/templates/task-spec.md"
REQ="$REPO/templates/requests.md"
ROSTER="$REPO/templates/roster.md"

for f in "$OPS" "$SPEC" "$REQ" "$ROSTER"; do [ -f "$f" ] || note "missing file: $f"; done
[ "$fail" -eq 0 ] || { printf '\ntest-operations: FAILED\n' >&2; exit 1; }

# roster lists all five tool types
for tool in 'OMP|Oh My Pi' 'Claude Code' 'Codex' 'Grok' 'Hermes'; do
  need "$ROSTER" "$tool" "roster tool $tool"
done
need "$ROSTER" 'greenfield|from scratch' "roster OMP use-case"
need "$ROSTER" 'prototyp|quick fix|short'  "roster short-task use-case"

# operations policy content
need "$OPS" 'lifecycle|lifecyle|life cycle|task flow' "task lifecycle"
need "$OPS" 'requests\.md'                            "requests.md loop"
need "$OPS" 'watch'                                   "watch step"
need "$OPS" 'escalat'                                 "escalate step"
need "$OPS" 'report'                                  "report-back step"
need "$OPS" 'discord'                                 "Discord owner leg"
need "$OPS" 'scope|scoped|task dir'                   "worker scoping"
need "$OPS" '9:00 ?pm|9 ?pm|21:00'                    "daily-notes time"
need "$OPS" 'america/chicago'                         "daily-notes timezone"
need "$OPS" 'daily'                                   "daily notes"
need "$OPS" 'secret'                                  "no-secrets rule"
need "$OPS" 'vault|icloud'                            "no-secrets-in-vault"

# task-spec template has the key fields
need "$SPEC" 'tool'  "task-spec names chosen tool"
need "$SPEC" 'goal'  "task-spec goal"

# requests template has a request entry format
need "$REQ" 'command' "requests template exact command field"
need "$REQ" 'effect'  "requests template expected effect field"

if [ "$fail" -ne 0 ]; then printf '\ntest-operations: FAILED\n' >&2; exit 1; fi
printf 'test-operations: PASS\n'
