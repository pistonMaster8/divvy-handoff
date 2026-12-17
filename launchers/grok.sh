#!/usr/bin/env bash
set -euo pipefail

# grok.sh <task-name>
# Launch Grok scoped to one task's working directory, for quick fixes,
# prototyping, and short tasks on an alternative provider.

TASK="${1:?usage: $0 <task-name>}"
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
DIVVY_WORK="${DIVVY_WORK:-$(cd -- "$SCRIPT_DIR/.." && pwd)}"
TASK_DIR="$DIVVY_WORK/tasks/$TASK"
WORK="$TASK_DIR/work"

[ -f "$TASK_DIR/spec.md" ] || { echo "ERROR: no spec at $TASK_DIR/spec.md" >&2; exit 1; }
mkdir -p "$WORK"
cd "$WORK"

# Clean, self-contained task prompt only — no orchestrator preamble.
PROMPT="$(cat "$TASK_DIR/spec.md")"

# TODO(Phase 2): confirm Grok's exact non-interactive invocation and flags.
echo "launching Grok for task '$TASK' in $WORK"
grok "$PROMPT"
