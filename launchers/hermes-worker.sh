#!/usr/bin/env bash
set -euo pipefail

# hermes-worker.sh <task-name>
# Launch a persistent, stateful Hermes worker scoped to one task directory.
# The worker is low-privilege: its write-root is the task dir, approvals are
# routed to Divvy (not the owner), and it has no computer-use by default.

TASK="${1:?usage: $0 <task-name>}"
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
DIVVY_WORK="${DIVVY_WORK:-$(cd -- "$SCRIPT_DIR/.." && pwd)}"
TASK_DIR="$DIVVY_WORK/tasks/$TASK"
WPROFILE="w-$TASK"

[ -f "$TASK_DIR/spec.md" ] || { echo "ERROR: no spec at $TASK_DIR/spec.md" >&2; exit 1; }
mkdir -p "$TASK_DIR/work"

# Create the worker profile once (idempotent).
if ! hermes profile list 2>/dev/null | grep -q "$WPROFILE"; then
  hermes profile create "$WPROFILE"
fi

# Scope and restrict the worker.
hermes -p "$WPROFILE" config set HERMES_WRITE_SAFE_ROOT "$TASK_DIR/work"
hermes -p "$WPROFILE" config set approvals.mode manual
hermes -p "$WPROFILE" config set approvals.cron_mode deny
# no computer-use by default — enable per-task only if the spec requires it.

# Clean, self-contained task prompt only — no orchestrator preamble
# (see CHARTER.md: identity and disclosure).
PROMPT="$(cat "$TASK_DIR/spec.md")"

# TODO(Phase 2): confirm the exact non-interactive invocation for a Hermes
# worker run (headless/once-off vs. gateway-attached) and wire it here.
echo "launching Hermes worker '$WPROFILE' for task '$TASK'"
hermes -p "$WPROFILE" chat "$PROMPT"
