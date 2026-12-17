# Divvy — an administrator agent for the M1 Mac mini

This is a **handoff package**, not an application. You give it to the Hermes agent
already running on the Mac mini (the one that runs the Terraria servers), and it stands
up a second Hermes agent called **Divvy**.

Divvy is an *administrator* tier. Its whole job is to divvy work out across the machine:
it picks the right tool for each task, spins up a scoped worker to do it, and is the
single gatekeeper between those workers and you. Only Divvy makes administrative or
dangerous changes, and only after asking you. Workers stay narrow, single-purpose, and
low-privilege — they either finish within their limits or file a request up to Divvy.

## One Divvy across many machines

Divvy can span several computers and behave as **one agent**, not a separate bot per
machine. Its brain — charter, roster, memory, notes, and task folders — lives in a
shared **iCloud Obsidian vault**, so every machine has the same context. There is **one
Discord bot**, and you address a machine by name ("on my laptop…", "on my mac mini…");
an unaddressed request goes to the Mac mini.

- The always-on **Mac mini is the hub** — it holds the one bot and owns the queue
  (`setup-divvy.sh --hub`).
- Every other machine runs an **executor** (`setup-divvy.sh --executor`) that shares the
  vault brain but never connects the bot.
- **One machine is active at a time:** pile tasks on the active machine freely; a task
  for a different machine waits in the vault's `queue.md` until the active one finishes.
- Secrets and live state stay local on each machine under `~/.hermes` — never in the
  vault.

## Fast handoff

Give the Terraria Hermes the file [`AGENT_PROMPT.md`](AGENT_PROMPT.md) (or this repo's
URL and tell it to read that file first), then let it run:

```zsh
git clone <this-repo-url>
cd divvy-handoff
./setup-divvy.sh --hub      # the always-on Mac mini is the hub
# on every other machine, instead run:  ./setup-divvy.sh --executor
```

The prompt is intentionally explicit. It is written as a **two-phase bootstrap** so it
works *around* the Terraria Hermes's existing safety restrictions instead of weakening
them:

- **Phase 1 — birth (Terraria Hermes).** `setup-divvy.sh` does only the minimal work the
  Terraria Hermes is already allowed to do, entirely inside its existing write-roots:
  it creates the `divvy` Hermes profile, installs Divvy's charter, and applies Divvy's
  config. Bringing Divvy's gateway online — its own Discord bot, served by the existing
  single host gateway — is an owner step, not something this script does. It never
  touches the Terraria agent's denylist or write-roots.
- **Phase 2 — self-completion (Divvy).** Divvy, which is deliberately given broader
  license, finishes its own setup: it installs the worker toolchains and builds its task
  machinery, routing each risky step to you on Discord for approval.

Net effect: the Terraria agent keeps every guardrail, and your attention is a small,
front-loaded set of Discord approvals plus a one-time credential and bot setup.

## What's in this package

| File | Role |
|------|------|
| [`AGENT_PROMPT.md`](AGENT_PROMPT.md) | The two-phase brief you hand to the Terraria Hermes. |
| [`setup-divvy.sh`](setup-divvy.sh) | The minimal, in-root Phase-1 birth script. |
| [`CHARTER.md`](CHARTER.md) | Divvy's system prompt: its privilege tier, escalation, tool routing, and identity policy. |
| [`DIVVY_OPERATIONS.md`](DIVVY_OPERATIONS.md) | Operating policy: task lifecycle, the request/escalation loop, daily notes. |
| [`launchers/`](launchers) | One script per agent type that spins up a scoped worker. |
| [`templates/`](templates) | Starter `task-spec.md`, `requests.md`, and the tool `roster.md`. |

## Boundaries

- **No secrets in this repo or in iCloud.** API keys, Discord bot tokens, and OAuth
  state live in each Hermes profile's `.env`/OAuth store under `~/.hermes`, never here
  and never in the Obsidian vault.
- **Divvy gets its own Discord bot**, served by the existing single host gateway, so its
  administrator traffic is cleanly separated from the Terraria server bot.
- **Soft boundary by design.** Workers are restricted by config and kept to clean,
  single-purpose context; real safety comes from narrow scope, not OS walls. Manual
  approval stays on everywhere, and no gateway is exposed to the public internet.
