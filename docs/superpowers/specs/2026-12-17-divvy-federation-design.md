# Divvy Multi-Machine Federation: Design

**Date:** 2026-12-17
**Status:** Draft for owner approval
**Supersedes:** the single-machine topology in
`2026-12-17-divvy-admin-agent-design.md`. The privilege-tier, charter,
routing, launcher, and identity decisions from that spec still hold; this
spec changes *where Divvy lives and how one bot addresses many machines*.

---

## 1. Intent and why

The owner wants one Divvy that spans several computers and behaves like a
single agent, not a separate bot per machine. Divvy's "brain" —
memory, notes, charter, task specs, roster — lives in an iCloud Obsidian
vault shared by every machine, so no machine has superior context. One
Discord bot addresses any machine by name ("on my laptop…", "on my mac
mini…"). Only one machine executes at a time, and the owner should be able
to pile tasks on the active machine freely while tasks for other machines
wait their turn.

## 2. The model

**Roles.** The always-on Mac mini runs the **hub**: it holds the single
Discord bot connection and owns the task queue. Every machine (including
the Mac mini) runs a Divvy **executor** that shares the vault brain and runs
tasks locally.

**Active-machine gating.** At any moment at most one machine is **active**.
- A task addressed to the **active** machine passes straight through — the
  owner can give any number of tasks to the active machine and they are not
  queued against each other.
- A task addressed to a **different** machine becomes **dormant**: the hub
  writes it into the vault **queue doc**, tagged with its target machine.
- When the active machine finishes all its tasks (none running, none
  pending), the hub promotes the next machine that has dormant tasks (FIFO
  by arrival) to active and releases its tasks.
- Default machine is the Mac mini: an unaddressed task, or a task sent when
  no machine is active, goes to the Mac mini.
- **Override:** an explicit command (e.g. "switch to laptop now") preempts —
  the hub makes the named machine active even if the current one has not
  drained. No preemption otherwise.

**Shared brain.** The Obsidian/iCloud vault holds the human-readable,
durable layer: `MEMORY.md`, `USER.md`, `CHARTER.md`, `roster.md`, notes,
daily notes, and the task folders. Every machine's Divvy links its memory to
this vault, so context is identical everywhere.

**Local-only, per machine.** Secrets (provider keys, the bot token, OAuth),
sessions, and the live SQLite state stay under each machine's `~/.hermes`
and are **never** synced to iCloud. "As much as possible in the vault" stops
at the secret/state boundary.

## 3. Why "one at a time" makes the vault safe

Concurrent agents sharing one Hermes home is the contamination case (issue
#6320), and two devices writing one iCloud file makes conflict copies. The
owner's rule — one active machine at a time — removes both hazards by
construction: there is never more than one executor writing the brain at
once. The design preserves this by (a) serializing execution across machines
and (b) giving the **hub sole write access** to the central queue doc and the
active-machine marker, while each task's results are written by its executor
into that task's **own** folder — so the hub and an executor never write the
same file.

## 4. Goals

- One Discord bot addresses any machine by name; no per-machine bot.
- A shared iCloud/Obsidian vault brain; identical context on every machine.
- Machine-level gating: free piling on the active machine; other-machine
  tasks wait in a vault queue doc tagged by machine.
- Exactly one machine executes at a time; no double replies.
- Secrets/state stay local per machine.

## 5. Non-goals

- Concurrent cross-machine execution (two machines running at once).
- Real-time shared live state / a shared live Hermes home.
- A second (or per-machine) Discord bot.
- Changing the privilege-tier, routing, launcher, or identity policy from the
  first spec — those carry over unchanged.

## 6. Anti-goals (failure even if it "works")

- Double-replies from one bot answering on two machines.
- Two executors writing the brain at once → iCloud conflict copies.
- Any secret in the vault/iCloud.
- A dormant task silently lost when its machine is offline (it must run when
  the machine next wakes).

## 7. Constraints

- iCloud sync is not instantaneous or lock-based; dispatch→pickup latency is
  seconds and the design must tolerate it (no real-time assumptions).
- One Discord bot token cannot safely hold two live gateway connections — the
  hub is the single connection; other machines never connect the bot.
- The Mac mini must stay on to be the hub (it already is, for Terraria).
- Hermes links `~/.hermes/profiles/<p>/memories` to a vault folder (as the
  original M1 package already does) — build on that mechanism.

## 8. Approaches

- **A — Baton (one bot connection that moves).** Each machine runs an
  identical Divvy; a vault "active-machine" file is a baton, and only its
  holder connects the bot. Addressing a machine hands it the baton.
  Rejected: no central place for a cross-machine queue; a "nobody is awake to
  hear you" gap; handoff + reconnect latency and failure modes.
- **B — Hub + named executors + vault queue (CHOSEN).** The always-on Mac
  mini permanently holds the one bot connection and the queue; other machines
  run dormant executors that watch the vault for tasks addressed to them.
  Chosen: a single stable bot connection, always something listening, offline
  machines catch up on wake, and one natural home (the hub) for the
  machine-level queue the owner asked for.
- **C — Every machine logs into the same bot token at once.** Rejected:
  Discord double-fires; fragile.

**Chosen: B**, with active-machine gating and a vault-resident queue doc.

## 9. The design

### 9.1 Topology
- **Hub** (Mac mini): one bot connection; owns `queue.md` (the dormant-task
  queue) and `active-machine` marker in the vault; parses machine addressing;
  dispatches; relays results to Discord. The hub is also an executor.
- **Executors** (every machine, Mac mini included): watch the vault for task
  folders assigned to this machine; run them with the shared brain and local
  secrets; write results back into the task folder.

### 9.2 Vault layout (shared, iCloud)
```
<vault>/
  MEMORY.md  USER.md  CHARTER.md  roster.md
  machines.md            # registry: friendly name -> machine id/hostname
  queue.md               # hub-owned: ordered dormant tasks, each tagged machine
  active-machine         # hub-owned: name of the currently active machine
  tasks/<id>/
    spec.md              # hub-written: goal, target machine, chosen tool
    requests.md          # worker->Divvy escalations
    result.md            # executor-written: status/output for this task
    work/                # the task's working dir
  daily-notes/YYYY-MM-DD.md
```
Single-writer discipline: only the hub writes `queue.md` and
`active-machine`; only the owning executor writes a task's `result.md`.

### 9.3 Local, per machine (never synced)
`~/.hermes/profiles/divvy/` secrets, sessions, `state.db`; the bot token
(hub only). Each machine's `…/memories` symlinks to the vault.

### 9.4 Addressing & flow
1. Owner messages the bot, optionally prefixed "on my <machine>…".
2. Hub resolves `<machine>` via `machines.md` (default: Mac mini).
3. If `<machine>` is the active machine (or none active → it becomes active),
   the hub creates `tasks/<id>/` and the executor runs it.
4. If `<machine>` differs from the active machine, the hub appends the task to
   `queue.md` tagged with `<machine>`; it stays dormant.
5. When the active machine has no running and no pending tasks, the hub sets
   `active-machine` to the next machine with dormant tasks (FIFO) and releases
   its queued tasks into `tasks/`.
6. The hub posts a status line to Discord ("running on mac-mini; queued:
   laptop:2") so the owner can see the line and cancel/reorder, or "switch to
   <machine> now" to preempt.

### 9.5 Carried over from the first spec (unchanged)
Privilege tiers, soft boundary, tool routing (OMP/Claude Code/Codex/Grok/
Hermes), per-tool launchers, the worker→Divvy `requests.md` escalation, and
the identity/disclosure policy all apply within each machine's executor.

## 10. Left to the builder

- The executor's vault-watch mechanism (launchd/fswatch/Hermes cron) and how a
  machine is woken for a dispatched task.
- Exact Discord parse for "on my <machine>" and the `machines.md` format.
- How the hub detects task completion (executor writes `result.md` status;
  hub tracks per-machine running/pending counts).
- The preempt/cancel/reorder command surface.
- Whether the Mac-mini executor and the hub are one process or two.
- Migration of the already-published single-machine package to this topology
  (what setup-divvy.sh does for a hub vs. an executor install).
