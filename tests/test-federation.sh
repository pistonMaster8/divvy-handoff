#!/usr/bin/env bash
# Fed Task 1: federation protocol in DIVVY_OPERATIONS.md + vault templates.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
OPS="$REPO/DIVVY_OPERATIONS.md"
fail=0
need() { grep -Eqi "$2" "$1" || { printf 'FAIL: %s missing: %s\n' "$1" "$3" >&2; fail=1; }; }

for f in "$REPO/templates/queue.md" "$REPO/templates/machines.md" "$REPO/templates/result.md"; do
  [ -f "$f" ] || { printf 'FAIL: missing template %s\n' "$f" >&2; fail=1; }
done

# Federation protocol content in the operations doc
need "$OPS" 'federation'                                "Federation section"
need "$OPS" 'hub'                                       "hub role"
need "$OPS" 'executor'                                  "executor role"
need "$OPS" 'one (machine )?(is )?active|active machine' "one active machine at a time"
need "$OPS" 'not queue|pass through|without queu'       "active-machine tasks are not queued"
need "$OPS" 'dormant'                                   "other-machine tasks go dormant"
need "$OPS" 'queue\.md'                                 "queue.md"
need "$OPS" 'tagged|labeled|identif'                    "dormant tasks tagged by machine"
need "$OPS" 'active-machine'                            "active-machine marker"
need "$OPS" 'sole writer|only the hub (writes|owns)'    "hub sole writer of queue/active-machine"
need "$OPS" 'result\.md'                                "per-task result.md"
need "$OPS" 'executor writes|written by (its|the) executor|only writer of[^.]*result' "executor writes its own result"
need "$OPS" 'default.*mac mini|mac mini.*default'       "default machine is Mac mini"
need "$OPS" 'unknown|unaddressed|no machine'            "unaddressed/unknown defaults (not broadcast)"
need "$OPS" 'offline|wake|next time'                    "dormant task runs when machine wakes (not lost)"
need "$OPS" 'preempt|override|switch to'                "explicit preempt/override command"
need "$OPS" 'secret'                                    "secrets stay local"
need "$OPS" 'local|never.*vault|not.*icloud'            "secrets not in the vault"
need "$OPS" 'on my|address'                             "address a machine by name"

# Brain self-consistency: CHARTER.md and DIVVY_OPERATIONS.md must describe tasks
# under the shared vault (tasks/<id>/ with result.md), not the pre-federation
# work/tasks/<name>/ layout the vault design replaced.
CH="$REPO/CHARTER.md"
for f in "$OPS" "$CH"; do
  b="$(basename "$f")"
  grep -Eqi 'result\.md' "$f"   || { printf 'FAIL: %s task lifecycle missing result.md\n' "$b" >&2; fail=1; }
  grep -Eq  'work/tasks' "$f"   && { printf 'FAIL: %s still uses stale work/tasks path\n' "$b" >&2; fail=1; }
  grep -Eqi 'tasks/<id>' "$f"   || { printf 'FAIL: %s tasks not described under the vault (tasks/<id>)\n' "$b" >&2; fail=1; }
done

if [ "$fail" -ne 0 ]; then printf '\ntest-federation: FAILED\n' >&2; exit 1; fi
printf 'test-federation: PASS\n'
