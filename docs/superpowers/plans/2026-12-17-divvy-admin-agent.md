# Divvy Admin/Orchestrator Agent — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Author a git handoff package the existing Terraria Hermes runs to stand up Divvy — a privileged administrator agent that dispatches scoped worker agents.

**Architecture:** A two-phase bootstrap. Phase 1: the locked-down Terraria Hermes does only the minimal, *in-root* birth of a `divvy` Hermes profile (never weakening its own guardrails). Phase 2: Divvy, deliberately granted broad license, self-completes — installs worker toolchains and builds its task machinery, routing each risky step to the owner on Discord. Workers are config-restricted and escalate to Divvy via a watched `requests.md`; Divvy is the sole escalation path to the owner.

**Tech Stack:** Bash (zsh host, macOS/Apple Silicon), Markdown, Hermes Agent profiles/gateway, Discord gateway, Claude as Divvy's provider.

**Spec:** `docs/superpowers/specs/2026-12-17-divvy-admin-agent-design.md`

## Global Constraints

- No secret (API key, token) in the repo or the iCloud Obsidian vault — ever.
- Phase 1 (`setup-divvy.sh`) writes **only** within the Terraria Hermes write-roots: under `~/.hermes` (incl. `~/.hermes/profiles/divvy/`) and `~/Library/LaunchAgents`.
- No script uses a Terraria-Hermes denylisted pattern: `curl …|… sh`, `sudo *`, `su *`, `rm *`, `rmdir *`, `chmod 777*`, `chmod 666*`, `chown -R*`, `* > /dev/*`.
- All scripts start `#!/usr/bin/env bash` + `set -euo pipefail` and are safe to re-run (idempotent).
- Manual approvals preserved on every agent (`approvals.mode manual`, `approvals.cron_mode deny`). No `--yolo`. Gateway stays local/private.
- Divvy gets its **own** Discord bot token, served by the single existing host gateway.
- Soft boundary: workers' `HERMES_WRITE_SAFE_ROOT` = their own task dir only; no computer-use unless the task needs it. Divvy gets broad write-root + computer-use.
- Tool routing: OMP → large greenfield/zero-tech-debt; Claude Code / Codex / Grok → short tasks & prototyping; Hermes worker profile → persistent/stateful/long-running.
- Identity policy: Divvy sends workers clean task prompts with no orchestrator preamble, never creates human-posing accounts, never impersonates a real person, always honestly identifies itself to the owner.
- Divvy control-plane workspace: `~/.hermes/profiles/divvy/work/`. Launcher calling convention: `launchers/<tool>.sh <task-name>` reads `work/tasks/<task-name>/spec.md` and runs the tool scoped to `work/tasks/<task-name>/`.
- Daily-notes default: 9:00 PM America/Chicago.

## Review Focus

- **Out-of-root write in Phase 1** — a path in `setup-divvy.sh` outside `~/.hermes`/`~/Library/LaunchAgents` would silently stall under the Terraria Hermes's write-root. (Task 2)
- **Denylisted pattern at runtime** — any `curl …| sh`, `sudo`, `rm`, broad `chmod` in a script would be blocked/approval-walled. (Task 2 setup; Task 5 launchers)
- **Unscoped worker** — a launcher that forgets to pin `HERMES_WRITE_SAFE_ROOT` to the task dir hands a worker broad power, breaking the soft boundary. (Task 5)
- **Non-idempotent re-run** — re-running setup clobbering an existing `divvy` profile or re-pointing a symlink destructively. (Task 2)
- **Missing identity clause** — CHARTER without the "never create human-posing accounts / always honest to owner" rule reintroduces the exact risk discussed. (Task 3)

---

### Task 1: Repo skeleton, README, .gitignore

**Files:**
- Create: `README.md`, `.gitignore`
- Test: inline shell checks (below)

**Interfaces:**
- Produces: the canonical filename set every later task references — `README.md`, `AGENT_PROMPT.md`, `setup-divvy.sh`, `CHARTER.md`, `DIVVY_OPERATIONS.md`, `launchers/`, `templates/`.

- [ ] **Step 1: Write the failing check** — a script asserting `README.md` and `.gitignore` exist, README names each package file above, and the repo contains no obvious secret (grep for `sk-`, `token`, `api_key` with a value).
- [ ] **Step 2: Run it, verify it fails** (`README.md` absent).
- [ ] **Step 3: Write `.gitignore`** (ignore `*.env`, `.DS_Store`, local scratch) and `README.md` — human overview + fast-handoff block (clone → read `AGENT_PROMPT.md` → run `setup-divvy.sh`), the two-phase model in two sentences, and the secret/iCloud boundary. Mirror the tone of the existing `M1MacMiniArmez--Desmond` README.
- [ ] **Step 4: Run the check, verify it passes.**
- [ ] **Step 5: Commit** (`feat: package skeleton, README, gitignore`).

---

### Task 2: `setup-divvy.sh` — Phase 1 birth script

**Files:**
- Create: `setup-divvy.sh`
- Test: `tests/test-setup-divvy.sh`

**Interfaces:**
- Produces: a Divvy profile at `~/.hermes/profiles/divvy` with `work/` created, CHARTER installed as its system prompt, Anthropic provider wiring stubbed for owner auth, and a launchd gateway plist in `~/Library/LaunchAgents`. Later docs reference the profile name `divvy` and workspace `~/.hermes/profiles/divvy/work/`.

- [ ] **Step 1: Write the failing invariant test** `tests/test-setup-divvy.sh`:
  - `bash -n setup-divvy.sh` passes;
  - `shellcheck setup-divvy.sh` passes (or documents accepted codes);
  - grep asserts **no** write path outside `~/.hermes` or `~/Library/LaunchAgents`;
  - grep asserts **no** denylisted pattern (`curl` piped to a shell, `sudo`, `^rm `, `chmod 777`, `chown -R`);
  - grep asserts `set -euo pipefail` present;
  - grep asserts an idempotency guard before profile create and before any symlink/plist write (e.g. `hermes profile list | grep -q divvy` guard; plist written only if absent or identical).
- [ ] **Step 2: Run it, verify it fails** (script absent).
- [ ] **Step 3: Write `setup-divvy.sh`.** Follow the established pattern of `M1MacMiniArmez--Desmond/setup-hermes-mac.sh`. It must: verify macOS/arm64 + `hermes` on PATH; guard-create the `divvy` profile; `mkdir -p ~/.hermes/profiles/divvy/work/{tasks,launchers,templates}`; install `CHARTER.md` into Divvy's profile as its system prompt/personality; set Divvy config (provider anthropic, broad `HERMES_WRITE_SAFE_ROOT` incl. the workspace, `approvals.mode manual`, `cron_mode deny`); write the Divvy gateway launchd plist into `~/Library/LaunchAgents` only if absent; print the owner's front-loaded action list (provide Anthropic credential via `hermes -p divvy setup`, create the Divvy Discord bot, approve the batched Phase-2 installs). It must **not** attempt provider auth, bot creation, or any out-of-root install itself.
- [ ] **Step 4: Run the test, verify it passes.**
- [ ] **Step 5: Commit** (`feat: Phase-1 in-root Divvy birth script`).

---

### Task 3: `CHARTER.md` — Divvy's system prompt

**Files:**
- Create: `CHARTER.md`
- Test: `tests/test-charter.sh`

**Interfaces:**
- Consumes: the launcher calling convention and routing table from Global Constraints.
- Produces: the authoritative statement of Divvy's tier, escalation, routing, and identity policy that `AGENT_PROMPT.md` (Task 6) installs and refers to.

- [ ] **Step 1: Write the failing presence test** `tests/test-charter.sh` — grep asserts CHARTER contains: the two-tier privilege model; "only Divvy performs administrative/dangerous actions"; escalation via watched `requests.md`; the routing table naming OMP, Claude Code, Codex, Grok, and Hermes worker with their use-cases; and the identity clause ("no orchestrator preamble", "never create human-posing accounts", "never impersonate a real person", "always honestly identified to the owner").
- [ ] **Step 2: Run it, verify it fails.**
- [ ] **Step 3: Write `CHARTER.md`** covering exactly those elements plus Divvy's duty to route each risky/admin action to the owner on Discord with the exact command and expected effect before executing.
- [ ] **Step 4: Run the test, verify it passes.**
- [ ] **Step 5: Commit** (`feat: Divvy charter / system prompt`).

---

### Task 4: `DIVVY_OPERATIONS.md` + `templates/`

**Files:**
- Create: `DIVVY_OPERATIONS.md`, `templates/task-spec.md`, `templates/requests.md`, `templates/roster.md`
- Test: `tests/test-operations.sh`

**Interfaces:**
- Consumes: workspace layout and routing table (Global Constraints).
- Produces: the `tasks/<name>/{spec.md,requests.md,work/}` convention and the roster Divvy consults when routing; referenced by launchers (Task 5) and AGENT_PROMPT (Task 6).

- [ ] **Step 1: Write the failing test** `tests/test-operations.sh` — asserts the three template files exist; `templates/roster.md` lists all five tool types with routing rules; `DIVVY_OPERATIONS.md` documents the task lifecycle, the `requests.md` watch→escalate→execute→report loop, the Discord Divvy↔owner leg, worker scoping, daily-notes at 9 PM America/Chicago, and the no-secrets-in-vault rule.
- [ ] **Step 2: Run it, verify it fails.**
- [ ] **Step 3: Write the four files.** `task-spec.md`: task name, goal, chosen tool + why, success check, boundaries. `requests.md`: a request entry format (what/why/exact command/expected effect/status). `roster.md`: the routing table. `DIVVY_OPERATIONS.md`: the operating policy above.
- [ ] **Step 4: Run the test, verify it passes.**
- [ ] **Step 5: Commit** (`feat: Divvy operations policy and templates`).

---

### Task 5: `launchers/` — one scoped launcher per agent type

**Files:**
- Create: `launchers/hermes-worker.sh`, `launchers/claude-code.sh`, `launchers/codex.sh`, `launchers/grok.sh`, `launchers/omp.sh`
- Test: `tests/test-launchers.sh`

**Interfaces:**
- Consumes: calling convention `launchers/<tool>.sh <task-name>` → reads `work/tasks/<task-name>/spec.md`, runs in `work/tasks/<task-name>/`.
- Produces: the scoped-worker launch mechanism Divvy invokes; AGENT_PROMPT (Task 6) tells Divvy to verify/fill these in Phase 2.

- [ ] **Step 1: Write the failing test** `tests/test-launchers.sh` — for every launcher: `bash -n` + `shellcheck` pass; it requires a `<task-name>` arg and errors without one; no denylisted pattern; and each Hermes-based launcher pins the worker's `HERMES_WRITE_SAFE_ROOT` to the task dir and leaves computer-use off by default. (Templates may mark provider install/auth as a Phase-2 owner-approved step rather than performing it.)
- [ ] **Step 2: Run it, verify it fails.**
- [ ] **Step 3: Write the five launcher templates.** Each resolves the task dir, asserts `spec.md` exists, creates `work/`, and invokes the tool in **headless/non-interactive** mode scoped to the task dir with clean context — with a clearly marked `TODO(Phase 2): verify this tool's exact headless invocation` where the real CLI flags must be confirmed by Divvy after install. `hermes-worker.sh` additionally creates a restricted worker profile (task-dir write-root, approvals routed to Divvy).
- [ ] **Step 4: Run the test, verify it passes.**
- [ ] **Step 5: Commit** (`feat: scoped per-tool worker launchers`).

---

### Task 6: `AGENT_PROMPT.md` — the two-phase orchestration brief

**Files:**
- Create: `AGENT_PROMPT.md`
- Test: `tests/test-agent-prompt.sh`

**Interfaces:**
- Consumes: every artifact above by filename.
- Produces: the top-level instructions the owner hands to the Terraria Hermes.

- [ ] **Step 1: Write the failing test** `tests/test-agent-prompt.sh` — grep asserts the prompt contains: a Phase-1 section that runs `setup-divvy.sh` and stays in-root; the front-loaded owner-action batch (Anthropic credential, **own** Divvy Discord bot, approve Phase-2 installs); a Phase-2 section instructing Divvy to install the toolchains and route each risky step to Discord; references to `CHARTER.md`, `DIVVY_OPERATIONS.md`, and `launchers/`; the rule that the Terraria Hermes must not weaken its own denylist/write-roots; and a final-report checklist (profile, provider, gateway/bot, installed toolchains + any needing owner auth, acceptance test result).
- [ ] **Step 2: Run it, verify it fails.**
- [ ] **Step 3: Write `AGENT_PROMPT.md`** with the explicit Phase-1 → owner-actions → Phase-2 → acceptance-test → final-report structure, mirroring the numbered-step style of the existing package's prompt.
- [ ] **Step 4: Run the test, verify it passes.**
- [ ] **Step 5: Commit** (`feat: two-phase agent orchestration prompt`).
