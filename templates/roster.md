# Tool roster & routing

Divvy consults this when choosing a tool for a task. Pick the lightest tool
that fits — not every task needs a whole Hermes agent.

| Tool | Best for | Avoid for | Launcher |
|------|----------|-----------|----------|
| **OMP** (Oh My Pi) | Large **greenfield** builds, big projects **from scratch**, zero-technical-debt work where a methodical best-practice process is the point. | Short tasks and quick fixes — its process overhead gets in the way. | `launchers/omp.sh` |
| **Claude Code** | **Quick fixes**, **prototyping**, short-to-mid edits in an existing codebase. | Huge from-scratch builds that need OMP's rigor. | `launchers/claude-code.sh` |
| **Codex** | Quick fixes and **short tasks**; focused code changes. | Large multi-system greenfield work. | `launchers/codex.sh` |
| **Grok** | Quick fixes, prototyping, short tasks; an alternative provider. | Large greenfield work. | `launchers/grok.sh` |
| **Hermes worker** | **Persistent, stateful, long-running** jobs; anything needing durable memory or its own gateway. | One-shot quick fixes (overkill). | `launchers/hermes-worker.sh` |

## Routing rules

1. Big and from scratch, debt matters → **OMP**.
2. Quick fix / prototype / short task → **Claude Code**, **Codex**, or **Grok**.
3. Ongoing / stateful / needs memory → **Hermes worker**.
4. Record the choice and the reason in the task's `spec.md`.
