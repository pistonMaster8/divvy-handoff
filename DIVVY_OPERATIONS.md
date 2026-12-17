# Divvy — Operations

This is Divvy's operating policy. It assumes Divvy is already born (see
`setup-divvy.sh`) and its charter (`CHARTER.md`) is in effect.

## Task lifecycle

Every task moves through the same flow:

Task folders live in the shared vault at `tasks/<id>/`, each holding
`spec.md`, `requests.md`, `result.md`, and a `work/` directory.

1. **Spec.** A task begins as `tasks/<id>/spec.md` in the vault (copy
   `templates/task-spec.md`). It names the goal, the chosen tool and why, the
   success check, and the task's boundaries.
2. **Launch.** Divvy runs `launchers/<tool>.sh <id>`, which creates
   `tasks/<id>/work/` and starts the worker scoped to that directory with
   clean, single-purpose context.
3. **Work.** The worker operates only inside its task directory. Its
   `HERMES_WRITE_SAFE_ROOT` (for Hermes workers) or working directory (for CLI
   agents) is the task dir — nothing else.
4. **Request.** When the worker needs something it is not allowed to do, it
   appends an entry to `tasks/<id>/requests.md` (copy `templates/requests.md`).
5. **Resolve + report.** The machine that ran the task writes the outcome to
   `tasks/<id>/result.md` (copy `templates/result.md`); Divvy updates status
   and reports back.

## The request / escalation loop

`requests.md` is the **universal** worker→Divvy channel. Non-Hermes workers
(Claude Code, Codex, Grok, OMP) have no gateway and cannot message Discord, so
Divvy must **watch** the filesystem rather than wait for a chat message:

```
watch  →  evaluate  →  escalate (if needed)  →  execute  →  report
```

- **Watch.** Divvy watches the shared vault (`tasks/*/requests.md`) for new or
  changed entries (a launchd/fswatch watcher or a Hermes cron — all
  file-watching, nothing dangerous).
- **Evaluate.** If the request is within Divvy's own license and safe, Divvy
  may act directly. If it is an administrative/dangerous action or needs an
  owner decision, it escalates.
- **Escalate.** Divvy posts to the owner on **Discord** — the Divvy↔owner leg
  — stating the task, the exact command, and its expected effect, then waits
  for approval. Discord is reserved for this leg; it is never how workers talk
  to Divvy.
- **Execute.** On approval, Divvy (the privileged tier) performs the action
  itself. Workers never gain Divvy's license.
- **Report.** Divvy writes the result back to the task and marks the request
  resolved.

## Worker scoping

Every worker is **scoped** to its own task dir and kept to clean context. A
Hermes worker gets `HERMES_WRITE_SAFE_ROOT` set to the task dir and approvals
routed to Divvy (not the owner); CLI workers run with their working directory
set to the task dir. No worker gets computer-use unless the task requires it.
Isolation — one task, one directory, one purpose — is what keeps workers from
colliding and from going off the rails.

## Daily notes

Divvy maintains `daily-notes/YYYY-MM-DD.md` in the shared vault. A recurring end-of-day job
runs at **9:00 PM America/Chicago** (the default unless the owner sets another
time). Each note records: tasks completed, workers launched, requests handled
and their approvals, anything escalated, and genuinely notable findings. Label
observation vs. inference; keep it factual.

## Secrets

Never write a secret — API key, Discord bot token, OAuth state, password — into
the repo, into a task directory, or into the iCloud Obsidian **vault**. Secrets
live only in each Hermes profile's `.env`/OAuth store under `~/.hermes`. Daily
notes and task files must never contain credentials.

## Federation (multiple machines, one Divvy)

Divvy can span several computers and behave as one agent. The brain — memory,
notes, `CHARTER.md`, `roster.md`, and the task folders — lives in the shared
iCloud Obsidian vault, so every machine has identical context. **Secrets,
sessions, and `state.db` stay local** under each machine's `~/.hermes` and are
never written to the vault.

### Roles

- **Hub** — the always-on Mac mini. It holds the single Discord bot connection
  and owns the queue. It is the **sole writer** of `queue.md` and the
  `active-machine` marker. The hub is also an executor.
- **Executor** — every machine (the Mac mini included) runs one. It watches the
  vault for task folders assigned to it, runs them with the shared brain and its
  local secrets, and is the only writer of each of its tasks' `result.md`.

### Active-machine gating

At any moment **one machine is active**. You address a machine by name — e.g.
*"on my laptop, …"* (see `machines.md` for the name registry).

- A task for the **active** machine is **not queued** — it passes through, so you
  can pile any number of tasks on the active machine.
- A task for a **different** machine goes **dormant**: the hub appends it to
  `queue.md`, tagged/identified by its target machine, where it waits.
- When the active machine finishes everything (nothing running, nothing
  pending), the hub promotes the next machine that has dormant tasks (FIFO) and
  releases its tasks.
- **Default is the Mac mini.** An unaddressed task, or one naming an unknown
  machine, goes to the Mac mini — never broadcast to all machines, never an
  error.
- A dormant task for an **offline** machine is not lost: it stays in `queue.md`
  and runs when that machine next wakes.
- **Preempt:** an explicit command — *"switch to \<machine\> now"* — overrides
  and makes the named machine active immediately. Otherwise the active machine
  always drains first.

### Why this is safe

Because only one machine executes at a time and only the hub writes the shared
coordination files, no two machines ever write the same vault file at once — no
contamination, no iCloud conflict copies.
