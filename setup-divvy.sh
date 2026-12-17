#!/usr/bin/env bash
set -euo pipefail

# setup-divvy.sh — Phase 1 "birth" of the Divvy administrator agent.
#
# Run by the existing (Terraria) Hermes. This does ONLY the minimal work
# that agent is already permitted to do, entirely inside its existing
# write-roots (~/.hermes and ~/Library/LaunchAgents). It never installs
# anything out-of-root, never authenticates a provider, and never creates
# a Discord bot — those are owner / Phase-2 steps printed at the end.
# Safe to re-run.

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
HERMES_HOME_DIR="${HOME}/.hermes"
DIVVY_HOME="${HERMES_HOME_DIR}/profiles/divvy"
DIVVY_WORK="${DIVVY_HOME}/work"
LAUNCH_AGENTS="${HOME}/Library/LaunchAgents"
PROFILE="divvy"

say()  { printf '\n==> %s\n' "$*"; }
warn() { printf 'WARNING: %s\n' "$*" >&2; }
die()  { printf '\nERROR: %s\n' "$*" >&2; exit 1; }

# Best-effort Divvy config: one unknown key must not abort the whole birth.
cfg() {
  if ! hermes -p "$PROFILE" config set "$@" >/dev/null 2>&1; then
    warn "could not set Divvy config: $* (confirm this key during Phase 2)"
  fi
}

# Copy a file only if the destination is absent, so a re-run never clobbers
# edits Divvy made in Phase 2 (e.g. filled-in launchers, an edited charter).
copy_new() {
  if [ -e "$2" ]; then
    say "keeping existing $2 (re-run: not overwriting Phase-2 edits)"
  else
    command cp "$1" "$2"
  fi
}

# --- preflight ---
[ "$(uname -s)" = "Darwin" ] || die "This helper is for macOS."
[ "$(uname -m)" = "arm64" ] || warn "Mac is not reporting arm64; continuing."
command -v hermes >/dev/null 2>&1 || die "Hermes is not on PATH. Activate Hermes first."
[ -f "$SCRIPT_DIR/CHARTER.md" ] || die "CHARTER.md is missing from the package."

# --- create the Divvy profile (idempotent) ---
if hermes profile list 2>/dev/null | grep -q "${PROFILE}"; then
  say "Divvy profile already exists; leaving it in place."
else
  say "Creating the Divvy profile"
  hermes profile create "$PROFILE"
fi

# --- control-plane workspace (in-root, under the profile home) ---
say "Preparing Divvy's control-plane workspace"
mkdir -p "$DIVVY_WORK/tasks" "$DIVVY_WORK/launchers" "$DIVVY_WORK/templates" "$DIVVY_WORK/daily-notes"

# --- install the charter and ship the launcher/template starters ---
say "Installing Divvy's charter and starter files (not overwriting existing)"
copy_new "$SCRIPT_DIR/CHARTER.md" "$DIVVY_HOME/CHARTER.md"
if [ -d "$SCRIPT_DIR/launchers" ]; then
  for src in "$SCRIPT_DIR"/launchers/*.sh; do
    [ -e "$src" ] || continue
    copy_new "$src" "$DIVVY_WORK/launchers/$(basename "$src")"
  done
fi
if [ -d "$SCRIPT_DIR/templates" ]; then
  for src in "$SCRIPT_DIR"/templates/*.md; do
    [ -e "$src" ] || continue
    copy_new "$src" "$DIVVY_WORK/templates/$(basename "$src")"
  done
fi

# one-time workspace readme (idempotency guard)
if [ ! -e "$DIVVY_WORK/README.md" ]; then
  cat > "$DIVVY_WORK/README.md" <<'EOF'
Divvy control-plane workspace.

- tasks/<name>/   one directory per task: spec.md, requests.md, work/
- launchers/      per-tool worker launchers
- templates/      starter task-spec, requests, and tool roster
- daily-notes/    YYYY-MM-DD.md end-of-day notes

See CHARTER.md (in this profile) and DIVVY_OPERATIONS.md (in the handoff
package) for the operating policy.
EOF
fi

# --- safe baseline configuration for Divvy ---
# Keys below mirror the Terraria agent's proven baseline. Provider and
# model selection are deliberately left to the owner's interactive
# `hermes -p divvy setup` (see the next-steps list) rather than guessed.
say "Applying Divvy's baseline configuration"
cfg memory.memory_enabled true
cfg approvals.mode manual
cfg approvals.cron_mode deny
cfg approvals.destructive_slash_confirm true
cfg terminal.backend local
cfg agent.system_prompt_file "$DIVVY_HOME/CHARTER.md"
# Divvy's deliberately broader write-roots (its administrator license):
cfg HERMES_WRITE_SAFE_ROOT "${DIVVY_HOME}:${DIVVY_WORK}:${HERMES_HOME_DIR}:${LAUNCH_AGENTS}:${HOME}/DivvyProjects"

cat <<EOF

Divvy's profile is born (Phase 1 complete).

Profile:        $PROFILE
Charter:        $DIVVY_HOME/CHARTER.md
Workspace:      $DIVVY_WORK
Write-roots:    Divvy home + workspace, ~/.hermes, LaunchAgents, ~/DivvyProjects

These steps need the owner (front-loaded; most are one-time). Where a step
pauses for dangerous-command approval, it arrives on Discord — approve from
there; you do not need to sit at the Mac.

  1. Authenticate Divvy's provider (interactive, secret — never commit it):
         hermes -p $PROFILE setup
     Choose Anthropic/Claude and paste the key, or use Portal OAuth.

  2. Create Divvy's OWN Discord bot application + token, enable the needed
     intents, and invite it to a private #divvy-control channel. Then:
         hermes -p $PROFILE gateway setup

  3. Restart the single host gateway so it also serves Divvy's bot:
         hermes gateway restart    # (or: hermes gateway install && start)

  4. When Divvy requests the Phase-2 toolchain installs (Claude Code, Codex,
     Grok, OMP) on Discord, approve the batch there.

Phase 2 (Divvy self-completes) is described in AGENT_PROMPT.md:
  $SCRIPT_DIR/AGENT_PROMPT.md
EOF
