# Prompt for the setup agent

Give everything in the block below to the **Terraria Hermes** already running on
the Mac mini. It is written as a **two-phase bootstrap** so it works *around*
that agent's existing safety restrictions instead of weakening them.

```text
You are setting up a second agent on this Mac mini called Divvy. Divvy is an
administrator tier: it dispatches scoped worker agents and is the single
gatekeeper to the owner. You (the Terraria Hermes) only perform the minimal
Phase 1 "birth"; Divvy completes its own setup in Phase 2.

Work methodically and verify each step. Ask the owner before spending money,
accepting a paid subscription, creating accounts, or granting a permission you
cannot explain.

## Phase 1 — birth Divvy (you do this; stay in-root)

1. Confirm macOS on Apple Silicon and that `hermes` is on PATH.

2. From the package root, run the helper as the HUB (this always-on Mac mini
   is the hub that holds the one Discord bot):

       ./setup-divvy.sh --hub

   It stays inside your existing write-roots (~/.hermes, ~/Library/LaunchAgents,
   and the iCloud Obsidian vault): it creates the `divvy` profile, seeds the
   shared vault brain (CHARTER.md, roster.md, memory, task folders) copy-if-
   absent, links the profile's `memories` to that iCloud vault, and applies
   Divvy's baseline config (including the vault in its write-roots). Secrets and
   state stay local under ~/.hermes — never in the vault.

3. IMPORTANT — do not weaken your own guardrails. You must NEVER weaken or
   remove your denylist, your write-roots, your manual approval mode, or your
   cron-deny setting to make any step easier. If a step needs more than you are
   allowed to do, it belongs to the owner or to Phase 2, not to you.

## Owner actions (front-loaded; most are one-time)

Collect these from the owner now, in one batch, so the rest can run unattended.
Where a command pauses for dangerous-command approval, it is delivered to the
owner on Discord — they approve from there without sitting at the Mac.

- Authenticate Divvy's provider: the owner runs `hermes -p divvy setup` and
  chooses Anthropic/Claude (or Portal OAuth), pasting the key. Never print,
  commit, or store that key in this repo or the iCloud vault.
- The owner creates Divvy's OWN Discord bot application and token (a distinct
  bot, not the Terraria bot), enables the needed intents, invites it to a
  private #divvy-control channel, and supplies the token via
  `hermes -p divvy gateway setup`.
- Restart the single host gateway so it also serves Divvy's bot
  (`hermes gateway restart`, or install+start if needed).
- The owner agrees to approve the Phase-2 toolchain installs when Divvy
  requests them on Discord.

## Other machines (executors) and the one bot

Divvy spans several computers as one agent, all sharing the iCloud Obsidian
vault brain and ONE Discord bot. The Mac mini is the hub; every other machine
runs an executor:

- On each other machine, the owner runs `./setup-divvy.sh --executor`. An
  executor shares the vault brain but NEVER connects the bot — only the hub does.
- Register each machine in the vault's `machines.md` (friendly name -> hostname).
  The owner addresses a machine by name over the one bot — e.g. "on my laptop,
  …"; an unaddressed task defaults to the Mac mini.
- Only one machine is active at a time; tasks for a different machine wait in the
  vault's `queue.md` (see DIVVY_OPERATIONS.md → Federation).

## Migrating an existing single-machine Divvy

If a `divvy` profile already exists from the earlier single-machine setup,
re-running `./setup-divvy.sh --hub` migrates it in place (copy-if-absent, so
nothing is overwritten): your existing charter, launchers, and daily-notes are
seeded into the iCloud vault and take precedence over the package defaults; the
profile's `memories` are linked to the vault; and the vault is added to the
write-roots. If a prior task tree exists under
`~/.hermes/profiles/divvy/work/tasks`, the script leaves it in place and points
you at it so you can move any task history into the vault by hand. Nothing is
deleted.

## Phase 2 — Divvy completes its own setup (Divvy does this)

Hand control to Divvy (`hermes -p divvy ...`). Divvy holds the broader license,
so the out-of-root, install-heavy work is Divvy's to request. Divvy must route
each risky or administrative step to the owner on Discord with the exact
command and expected effect, and act only after approval.

1. Install the worker toolchains the owner authorized: Claude Code, Codex,
   Grok, and OMP (Oh My Pi), plus any extra Hermes worker profiles. Report any
   tool the owner has no account for instead of guessing.
2. Open CHARTER.md and DIVVY_OPERATIONS.md and follow them. Verify and
   fill in each script in launchers/ against the tool's real headless
   invocation (resolve the TODO(Phase 2) markers).
3. Build out work/tasks, the requests.md watch loop, and consult
   templates/roster.md for routing.
4. Acceptance test: create one harmless task and launch one worker of each
   installed type with the matching launcher; confirm each is scoped to its
   task directory, gets a clean prompt with no orchestrator preamble, and that
   a filed request in requests.md reaches Divvy and escalates to Discord.

## Final report

When done, report to the owner:

- the `divvy` profile and its provider/model (no secrets printed);
- Divvy's Discord bot username, bot ID, channel, and gateway health;
- the installed toolchains, and any that still need owner authentication;
- the acceptance-test result (which launchers ran and were correctly scoped);
- confirmation that approvals.mode is manual, cron_mode is deny, no YOLO mode
  is enabled, and that the Terraria Hermes's denylist and write-roots were not
  weakened;
- each machine set up, which one is the hub, and which are executors;
- confirmation that no secret was written to the iCloud vault (secrets and
  state remain under each machine's ~/.hermes);
- any remaining owner action.
```
