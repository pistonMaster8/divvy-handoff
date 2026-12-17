#!/usr/bin/env bash
set -euo pipefail

# omp.sh <task-name>
# Launch OMP (Oh My Pi) scoped to one task's working directory, for large
# greenfield builds and projects from scratch where zero technical debt
# matters. Do not use for short tasks — its process overhead is the point.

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

# TODO(Phase 2): confirm OMP's exact non-interactive invocation and how it
# takes a project brief; OMP orchestrates many provider agents itself.
echo "launching OMP for task '$TASK' in $WORK"
omp "$PROMPT"
