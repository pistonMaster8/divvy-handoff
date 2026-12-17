# Divvy Multi-Machine Federation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Evolve the published Divvy handoff package so one Divvy spans several computers — a shared iCloud/Obsidian vault brain, one Discord bot addressed by machine name, and machine-level active gating with a vault-resident queue.

**Architecture:** Hub + named executors (design §8-B). The always-on Mac mini runs the hub (sole bot connection + queue owner); every machine runs an executor sharing the vault brain. One machine is active at a time; tasks for the active machine pass through, tasks for another machine go dormant in `queue.md` tagged by machine until the active one drains. Deliverables are package artifacts (docs, templates, the setup script, the agent prompt) with static invariant/presence tests; runtime mechanisms (watcher, Discord parse, completion detection) remain Divvy's marked Phase-2 work per spec §10.

**Tech Stack:** Bash (bash-3.2, macOS/Apple Silicon), Markdown, Hermes profiles/gateway, iCloud Obsidian vault, Discord.

**Spec:** `docs/superpowers/specs/2026-12-17-divvy-federation-design.md`

## Global Constraints

- One Discord bot; the hub (Mac mini) is the only bot connection — other machines never connect the bot.
- Shared brain lives in the iCloud Obsidian vault under a Divvy subfolder: `MEMORY.md`, `USER.md`, `CHARTER.md`, `roster.md`, `machines.md`, `queue.md`, `active-machine`, `tasks/<id>/{spec.md,requests.md,result.md,work/}`, `daily-notes/`.
- Secrets, sessions, and `state.db` stay under each machine's `~/.hermes`; **never** written into the vault.
- Single-writer discipline: only the hub writes `queue.md` and `active-machine`; only a task's owning executor writes that task's `result.md`.
- Machine-level gating: active machine's tasks pass through un-queued; a task for a different machine is dormant in `queue.md` tagged by machine; on drain the hub promotes the next machine FIFO. Default machine is the Mac mini. An explicit command preempts; no preemption otherwise.
- `setup-divvy.sh` writes only within: `~/.hermes`, `~/Library/LaunchAgents`, and the iCloud Obsidian vault (`~/Library/Mobile Documents/com~apple~CloudDocs/…`). Shared-vault seeds are copy-if-absent — never clobber another machine's brain.
- Carried over unchanged from `2026-12-17-divvy-admin-agent-design.md`: privilege tiers, soft boundary, tool routing (OMP/Claude Code/Codex/Grok/Hermes), launchers, identity/disclosure policy.
- All scripts: `#!/usr/bin/env bash`, `set -euo pipefail`, bash-3.2 compatible, no denylisted pattern (`curl …| sh`, `sudo`, `rm`, broad `chmod`, `chown -R`, device `/dev/` writes).

## Review Focus

- **Clobbered shared brain** — a second machine's setup overwriting `MEMORY.md`/`CHARTER.md`/`roster.md` the first machine seeded; seeds must be copy-if-absent. (Task 2)
- **Secret in the vault** — setup writing a token/key/`.env`/`state.db` under the iCloud vault path. (Task 2)
- **Concurrent same-file write** — two machines writing `queue.md`/`active-machine`, or two writing one task file; protocol must keep single-writer. (Task 1)
- **Lost dormant task** — a task for an offline machine dropped instead of running when that machine wakes. (Task 1)
- **Addressing ambiguity** — no machine named or an unknown name must default to the Mac mini, not error or broadcast to all. (Task 1, Task 4)

---

### Task 1: Federation protocol doc + vault templates

**Files:**
- Modify: `DIVVY_OPERATIONS.md` (add a "Federation" section)
- Create: `templates/queue.md`, `templates/machines.md`, `templates/result.md`
- Test: `tests/test-federation.sh`

**Interfaces:**
- Produces: the vault layout names (`queue.md`, `machines.md`, `active-machine`, `tasks/<id>/{spec,requests,result,work}`), the active-machine gating protocol, and the addressing rules — consumed by Tasks 2, 3, 4, 5.

- [ ] **Step 1: Write the failing test** `tests/test-federation.sh` — the three templates exist, and `DIVVY_OPERATIONS.md`'s Federation section asserts: hub vs executor roles; one active machine at a time; active-machine tasks are NOT queued while other-machine tasks go dormant in `queue.md` tagged by machine; hub is sole writer of `queue.md`/`active-machine`; each task's `result.md` is written by its executor; default machine is the Mac mini; an unknown/unaddressed machine defaults to the Mac mini (not error, not broadcast); a dormant task for an offline machine runs when it wakes (not lost); an explicit preempt/override command; secrets stay local and never enter the vault.
- [ ] **Step 2: Run it, verify it fails.**
- [ ] **Step 3: Write the Federation section and templates.** `machines.md`: friendly-name → machine id/hostname registry. `queue.md`: ordered dormant tasks, each with id, target machine, arrival time, status. `result.md`: executor-written status/output block.
- [ ] **Step 4: Run the test, verify it passes.**
- [ ] **Step 5: Commit** (`feat: federation protocol and vault templates`).

---

### Task 2: `setup-divvy.sh` — hub/executor roles + vault brain

**Files:**
- Modify: `setup-divvy.sh`
- Modify: `tests/test-setup-divvy.sh`

**Interfaces:**
- Consumes: vault layout from Task 1.
- Produces: a `--hub`/`--executor` install that links `~/.hermes/profiles/divvy/memories` to the vault Divvy folder, seeds the shared brain copy-if-absent, keeps secrets local, and includes the vault in Divvy's write-roots.

- [ ] **Step 1: Extend `tests/test-setup-divvy.sh`** to additionally assert: the in-root check allows the iCloud vault path (`Mobile Documents`) alongside `.hermes`/`LaunchAgents`; a role argument is parsed (`hub`/`executor`); shared-brain seeds use the copy-if-absent helper (no bare `cp` — already enforced) and target the vault; and NO secret-shaped write into the vault (no `.env`, `auth`, `state.db`, or token value written under the vault path). Keep all existing checks (bash -n, denylist, pipefail, idempotency guards, WRITE_SAFE_ROOT exemption).
- [ ] **Step 2: Run it, verify the new assertions fail.**
- [ ] **Step 3: Implement.** Add `VAULT` resolution to the iCloud Obsidian Divvy subfolder; `--hub`/`--executor` (default `executor`); `copy_new` seeds of `CHARTER.md`/`roster.md` (and `MEMORY.md`/`USER.md` starters) into the vault only if absent; symlink the profile's `memories` to the vault; add `VAULT` to Divvy's `HERMES_WRITE_SAFE_ROOT`; print role-specific owner steps (hub: provider auth + Divvy bot + gateway + queue; executor: provider auth + vault-watch, no bot). Secrets and `state.db` remain under `~/.hermes`.
- [ ] **Step 4: Run the test, verify it passes.**
- [ ] **Step 5: Commit** (`feat: hub/executor setup with shared iCloud vault brain`).

---

### Task 3: `CHARTER.md` — federation addendum

**Files:**
- Modify: `CHARTER.md`
- Modify: `tests/test-charter.sh`

**Interfaces:**
- Consumes: the federation model from Task 1. Produces: the charter Divvy follows on every machine.

- [ ] **Step 1: Extend `tests/test-charter.sh`** to assert the charter now also states: Divvy is one agent across machines sharing a vault brain; only one machine is active at a time; the owner addresses a machine by name; the hub owns the queue; Divvy must not write the shared brain concurrently; secrets stay local. Keep all existing assertions (tiers, routing, identity clause).
- [ ] **Step 2: Run it, verify the new assertions fail.**
- [ ] **Step 3: Add the federation paragraph to `CHARTER.md`.**
- [ ] **Step 4: Run the test, verify it passes.**
- [ ] **Step 5: Commit** (`feat: charter covers multi-machine federation`).

---

### Task 4: `AGENT_PROMPT.md` — hub/executor install + migration

**Files:**
- Modify: `AGENT_PROMPT.md`
- Modify: `tests/test-agent-prompt.sh`

**Interfaces:**
- Consumes: all of the above by filename and the `--hub`/`--executor` interface from Task 2.

- [ ] **Step 1: Extend `tests/test-agent-prompt.sh`** to assert the prompt now also covers: a hub install on the Mac mini vs an executor install on other machines (`setup-divvy.sh --hub` / `--executor`); the shared iCloud vault brain; one bot addressed by machine name and the `machines.md` registry; migrating the existing single-machine Divvy to this topology; and a final report that names each machine, which is the hub, and that no secret reached the vault. Keep existing assertions (two-phase, do-not-weaken, approve installs, references to CHARTER/OPERATIONS/launchers).
- [ ] **Step 2: Run it, verify the new assertions fail.**
- [ ] **Step 3: Update `AGENT_PROMPT.md`** with the hub/executor/migration content.
- [ ] **Step 4: Run the test, verify it passes.**
- [ ] **Step 5: Commit** (`feat: agent prompt covers hub/executor install and migration`).

---

### Task 5: `README.md` — federation overview

**Files:**
- Modify: `README.md`
- Modify: `tests/test-skeleton.sh`

**Interfaces:**
- Consumes: the federation model. Produces: the human entry point.

- [ ] **Step 1: Extend `tests/test-skeleton.sh`** to assert README now also mentions: multiple machines, the iCloud/Obsidian vault brain, one bot addressed by machine, and the hub/executor split. Keep the existing file-name and no-false-gateway-claim checks.
- [ ] **Step 2: Run it, verify the new assertions fail.**
- [ ] **Step 3: Update `README.md`.**
- [ ] **Step 4: Run the test, verify it passes.**
- [ ] **Step 5: Commit** (`docs: README covers multi-machine federation`).
