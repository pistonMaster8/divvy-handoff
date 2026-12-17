#!/usr/bin/env bash
set -euo pipefail

# claude-code.sh <task-name>
# Launch Claude Code scoped to one task's working directory, for quick fixes
# and prototyping in an existing codebase.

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

# TODO(Phase 2): confirm Claude Code's exact headless flag on this machine
# (print/non-interactive mode) and any model/permission flags Divvy wants.
echo "launching Claude Code for task '$TASK' in $WORK"
claude -p "$PROMPT"
