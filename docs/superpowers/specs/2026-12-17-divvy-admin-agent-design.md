# Divvy — Administrator/Orchestrator Agent: Design

**Date:** 2026-12-17
**Status:** Draft for owner approval
**Deliverable:** A git handoff package (like `M1MacMiniArmez--Desmond`) that the
existing Terraria Hermes runs to stand up **Divvy**, a privileged
administrator agent that dispatches scoped worker agents.

---

## 1. Intent and why

The owner runs one Hermes agent on an M1 Mac mini (Terraria servers, deliberately
locked down). They want to get more out of the machine by running many additional
tasks — but without any single task agent having enough power to damage the system,
and without the owner having to babysit each one.

The answer is a **privilege tier**, not a scheduler. One agent — **Divvy** — holds
the elevated license and is the single gatekeeper to the owner. Everything else is a
**worker**: narrow, single-purpose, low-privilege, kept to clean context. Workers
either finish within their restrictions or file a request *up* to Divvy, who decides
whether to escalate to the owner. The owner "divvies up" self-sustaining jobs across
the machine that structurally can't wreck it, because the ability to wreck it lives
in exactly one place.

The owner's safety model is **soft**: real protection comes from keeping each agent
narrow with clean context (agents go off the rails when forced to jump around), not
from hard OS walls. Config guardrails are enough to prevent honest mistakes.

## 2. Goals

- A git package the current Terraria Hermes can run to birth Divvy with minimal owner
  attention.
- Divvy runs as its own isolated Hermes **profile** on Claude, separate from the
  Terraria agent's `~/.hermes` state.
- Divvy dispatches the **right tool per task**: Hermes worker profiles, Claude Code,
  Codex, Grok, or OMP (Oh My Pi).
- Workers are isolated to dedicated task directories with clean, single-purpose
  context so their state and files never collide.
- A single escalation path: worker → Divvy → owner (via the existing Discord gateway).
- Divvy is the only agent that performs administrative/dangerous actions, and only
  after owner approval routed to Discord.
- **Work around the Terraria Hermes's existing restrictions** rather than weakening
  them (see §5 and §6).

## 3. Non-goals

- Hard OS-level isolation (separate macOS users, mandatory Docker jails). Explicitly
  deferred — the owner chose soft.
- A full scheduler / resource-lock / mutual-exclusion system. "Non-overlapping" here
  means *isolation*, not *mutual exclusion*. (This is Approach B, kept in reserve.)
- Divvy managing or touching the Terraria server. Separate concern; out of scope.
- Weakening the Terraria Hermes's denylist or write-safe roots.

## 4. Anti-goals (failure even if it "works")

- Divvy creating fake human accounts or impersonating a specific real person.
- Any secret (API keys, tokens) written into the repo or the iCloud vault.
- A worker ending up with the same license as Divvy.
- Unattended auto-approval of dangerous commands (manual approval must stay on).
- Exposing any gateway to the public internet.
- Relaxing the Terraria Hermes's guardrails to make setup easier.

## 5. Constraints

### 5.1 The Terraria Hermes's existing restrictions (from `setup-hermes-mac.sh`)

| Restriction | Value | Effect on Divvy setup |
|---|---|---|
| `approvals.mode` | `manual` | Every dangerous command pauses for approval (routed to Discord — *not* a blocker if the owner can tap approve). |
| `approvals.cron_mode` | `deny` | Scheduled jobs can't self-approve dangerous commands. |
| `approvals.deny` | denylist incl. `sudo *`, `rm *`, `chmod 777*`, `chown -R*`, `*curl*|*sh*`, `* > /dev/*`, etc. | Blocks the classic `curl … | sh` installer pattern and most destructive ops outright. |
| `HERMES_WRITE_SAFE_ROOT` | Obsidian vault, `~/.hermes`, Terraria dirs, `~/Library/LaunchAgents` | **The current Hermes can only write inside these roots.** Creating a workspace or installing CLIs outside them is blocked. |

**Key consequences:** the current Hermes *can* create `~/.hermes/profiles/divvy`
(in-root) and write launchd agents (in-root), but it *cannot*, unattended, write a
workspace elsewhere, install global CLIs, run `curl … | sh`, or handle the Anthropic
secret. Those are exactly the steps a full solo setup would need.

### 5.2 Other constraints

- Provider auth (Anthropic/Claude key or OAuth) is a secret only the owner can supply.
- A Discord bot application / token requires owner action (Discord Developer Terms).
- Installing other agent CLIs (Claude Code, Codex, Grok, OMP) needs out-of-root writes
  and/or installer patterns the Terraria Hermes's denylist blocks.

## 6. Approaches

All approaches deliver the same handoff-package shape (README + `AGENT_PROMPT.md` +
`setup-divvy.sh`) run by the current Hermes, standing up Divvy as a privileged Claude
profile with config-restricted workers. They differ in how Divvy dispatches and
coordinates work.

- **A — Charter + launchers + file-based coordination (CHOSEN).** Divvy gets a charter
  (system prompt defining its tier, escalation, routing, and identity policy), a
  `launchers/` script per agent type that spins each worker up scoped to one task dir
  with clean context and locked-down config, and a `tasks/<name>/` convention holding
  `spec.md`, a working dir, and `requests.md`. Escalation flows through `requests.md`
  and the existing Discord gateway. Light, inspectable in Obsidian, reuses the gateway.
  Trade-off: coordination is convention, not enforced — correct for a soft boundary.
- **B — Same, plus a structured task board/ledger** (SQLite or board file, resource
  locks, dashboard). More robust at dozens of concurrent jobs; more to build and
  maintain. Rejected for day one; kept as a documented upgrade path if volume grows.
- **C — Thin bootstrap, Divvy improvises everything.** Fastest, least reproducible and
  hardest to audit. Rejected: too much drift for an agent that holds elevated license.

**Chosen: A**, structured so it can graduate to B later without a rebuild.

## 7. The design

### 7.1 Two-phase bootstrap — the core workaround for §5.1

The Terraria Hermes is deliberately restricted to protect the server; we don't fight
or weaken it. Instead we use it only for a **minimal, mostly in-root "birth"** of
Divvy, then let **Divvy itself** — which is *designed* to hold broader license — do
the heavy, out-of-root, install-heavy work, routing each risky step to the owner on
Discord.

**Phase 1 — Birth (current Terraria Hermes, minimal, in-root):**
1. `hermes profile create divvy` → writes `~/.hermes/profiles/divvy` (in-root ✓).
2. Install `CHARTER.md` as Divvy's system prompt/personality (in Divvy's home ✓).
3. Apply Divvy's config: provider = Anthropic/Claude; broad `HERMES_WRITE_SAFE_ROOT`
   (Divvy's workspace + project areas); `approvals.mode = manual` routed to the owner's
   Discord; `cron_mode = deny` preserved (in Divvy's home ✓).
4. Create Divvy's control-plane workspace **under `~/.hermes/profiles/divvy/work/`** so
   the Terraria Hermes can create it in-root — sidestepping its write-root limit.
5. Write Divvy's gateway launchd agent (`~/Library/LaunchAgents` ✓).

**Owner one-time actions in Phase 1 (front-loaded, batched, Discord-approvable where
possible):**
- Provide the Anthropic credential for Divvy (`divvy setup` — interactive, secret).
- Create the Divvy Discord bot + token and invite it to a private control channel.
- Approve the small set of out-of-root / dangerous commands the birth genuinely needs
  (these pause for approval and arrive on Discord — the owner taps approve, not sits
  at the Mac).

**Phase 2 — Self-completion (Divvy, privileged):**
1. Divvy installs the worker toolchains: Claude Code, Codex, Grok, OMP, and any extra
   Hermes worker profiles. These are the out-of-root / installer-pattern steps the
   Terraria Hermes couldn't do — now they are Divvy's to request, each routed to the
   owner on Discord for a one-time batch approval.
2. Divvy fills in and verifies each `launchers/` script against the tool's real
   headless/non-interactive invocation.
3. Divvy builds out `tasks/`, the `requests.md` protocol, and the roster/routing doc.
4. Divvy runs an acceptance test: spin up one worker of each type on a harmless task;
   confirm scoping, clean context, and the escalation path.

Net: the Terraria Hermes keeps every guardrail intact; the owner's attention is a
small, front-loaded set of Discord approvals plus credential/bot creation.

### 7.2 Privilege tiers (soft boundary)

- **Divvy:** broad write-safe root, computer-use available, `approvals.mode = manual`
  with approvals routed to the **owner** via Discord. Only agent that performs admin
  actions. Sole escalation path to the owner.
- **Workers:** write-safe root = their own task dir only; no computer-use unless the
  task requires it; `approvals.mode = manual` routed to **Divvy** (not the owner);
  denylist inherited. Single-purpose, clean context.

### 7.3 Tool routing (Divvy's dispatch logic, in the charter)

- **OMP (Oh My Pi):** large greenfield builds where zero technical debt matters; its
  methodical, best-practice process is the point. Avoid for short tasks/quick fixes.
- **Claude Code / Codex / Grok:** quick fixes, prototyping, short and mid-size tasks
  where OMP's overhead gets in the way.
- **Hermes worker profile:** persistent, stateful, long-running jobs; anything needing
  durable memory or its own gateway.
- Divvy chooses per task spec and records the choice.

### 7.4 Isolation / "non-overlapping"

Each task gets its own `tasks/<name>/` dir and working directory; Hermes workers get
their own profile home. Divvy assigns distinct directories so state and files never
collide. No locks/scheduler (soft model).

### 7.5 Escalation flow

`requests.md` is the **universal** worker→Divvy channel, because non-Hermes workers
(Claude Code, Codex, Grok, OMP) have no gateway and cannot message Discord. Divvy
**watches the filesystem** (`tasks/*/requests.md`) via a lightweight watcher; Discord
is reserved for the **Divvy↔owner** leg only.

Worker writes to its `requests.md` → Divvy (watching) evaluates → if an admin action
or an owner decision is needed, Divvy posts to the owner's Discord with the exact
command and expected effect → owner approves/denies → Divvy (privileged tier) executes
and reports back, updating the task.

### 7.6 Identity / disclosure policy (in the charter)

Divvy issues workers clean, self-contained task prompts with **no orchestrator
preamble** — it neither claims to be human nor volunteers that it's an agent. It never
creates human-posing accounts and never impersonates a real person. It is always
honestly identified as Divvy to the owner. (Agent-to-agent non-disclosure only;
bot-disclosure law concerns bot-to-human interaction, not tool-to-tool.)

### 7.7 Package contents

- `README.md` — human overview + fast handoff.
- `AGENT_PROMPT.md` — explicit Phase-1 instructions for the Terraria Hermes, then the
  Phase-2 self-completion brief for Divvy.
- `setup-divvy.sh` — the minimal in-root birth script.
- `CHARTER.md` — Divvy's system prompt: tier, escalation, routing, identity policy.
- `DIVVY_OPERATIONS.md` — operating policy: task lifecycle, `requests.md` protocol,
  Discord escalation, daily notes, worker scoping, secret boundaries.
- `launchers/` — one script per agent type (templates; completed/verified by Divvy in
  Phase 2).
- `templates/` — `task-spec.md`, `requests.md`, and the roster/routing doc.

### 7.8 Safety baseline (reused from the existing package)

No secrets in repo or iCloud; secrets live in each profile's `.env`/OAuth store.
Gateway stays local/private. No `--yolo`. Manual approvals preserved. Denylist and
scoped write roots preserved for every agent.

## 8. Left to the builder (plan stage)

- Exact per-tool headless/non-interactive invocation for Claude Code, Codex, Grok, OMP
  (verify each during Phase 2 build-out).
- Exact value of Divvy's broader `HERMES_WRITE_SAFE_ROOT`.
- Final `tasks/`, `requests.md`, and roster file formats.
- Daily-notes schedule for Divvy (default: 9:00 PM America/Chicago unless owner says
  otherwise).
- Whether any worker type needs computer-use by default.
- The watcher mechanism Divvy uses for `tasks/*/requests.md` (launchd watch, fswatch,
  or a Hermes cron — all file-watching, none dangerous).
- Which worker toolchains the owner already has accounts/subscriptions for; Divvy
  installs what it can in Phase 2 and reports any that need owner authentication.
