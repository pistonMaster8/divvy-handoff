#!/usr/bin/env bash
set -euo pipefail

# setup-divvy.sh [--hub|--executor] — birth or join a Divvy instance.
#
# Divvy spans several machines as one agent. Its brain (charter, roster,
# memory, notes, task folders) lives in a shared iCloud Obsidian vault;
# secrets, sessions, and state stay LOCAL under ~/.hermes and are NEVER
# written to the vault. One machine — the always-on Mac mini — is the HUB
# (holds the single Discord bot and owns the queue); every machine runs an
# EXECUTOR. Default role is executor; pass --hub on the Mac mini.
#
# On the Mac mini this is run by the Terraria Hermes and stays within that
# agent's existing write-roots: ~/.hermes, ~/Library/LaunchAgents, and the
# iCloud Obsidian vault. It never installs out-of-root, never authenticates a
# provider, and never creates a Discord bot. Safe to re-run; shared-brain
# seeds are copy-if-absent so one machine never clobbers another's.

ROLE="executor"
case "${1:-}" in
  --hub) ROLE="hub" ;;
  --executor|"") ROLE="executor" ;;
  *) printf 'usage: %s [--hub|--executor]\n' "$0" >&2; exit 1 ;;
esac

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
HERMES_HOME_DIR="${HOME}/.hermes"
DIVVY_HOME="${HERMES_HOME_DIR}/profiles/divvy"
DIVVY_MEMORIES="${DIVVY_HOME}/memories"
LAUNCH_AGENTS="${HOME}/Library/LaunchAgents"
ICLOUD="${HOME}/Library/Mobile Documents/com~apple~CloudDocs"
VAULT="${ICLOUD}/Desktop/Obsidian/Divvy"
PROFILE="divvy"

say()  { printf '\n==> %s\n' "$*"; }
warn() { printf 'WARNING: %s\n' "$*" >&2; }
die()  { printf '\nERROR: %s\n' "$*" >&2; exit 1; }

# Best-effort config for keys that genuinely live in config.yaml. One unknown
# key must not abort the birth, but failures are collected and surfaced at the
# end — never silently swallowed while still announcing success.
CFG_FAILURES=""
cfg() {
  if ! hermes -p "$PROFILE" config set "$@" >/dev/null 2>&1; then
    CFG_FAILURES="${CFG_FAILURES} '$*'"
  fi
}

# Copy a file only if the destination is absent — a re-run (or a second
# machine) never clobbers an existing shared-brain file or a Phase-2 edit.
copy_new() {
  if [ -e "$2" ]; then
    say "keeping existing $2 (not overwriting)"
  else
    command cp "$1" "$2"
  fi
}

# --- preflight ---
[ "$(uname -s)" = "Darwin" ] || die "This helper is for macOS."
[ "$(uname -m)" = "arm64" ] || warn "Mac is not reporting arm64; continuing."
command -v hermes >/dev/null 2>&1 || die "Hermes is not on PATH. Activate Hermes first."
[ -f "$SCRIPT_DIR/CHARTER.md" ] || die "CHARTER.md is missing from the package."
[ -d "$ICLOUD" ] || die "iCloud Drive not found at $ICLOUD. Enable iCloud Drive (Desktop & Documents), then rerun."

say "Setting up Divvy as: $ROLE (default role is executor; pass --hub on the Mac mini)"

# --- create the Divvy profile, credential-isolated (idempotent) ---
# Divvy must NOT inherit the Terraria agent's credentials. Prefer
# --no-credentials; if this Hermes rejects the flag, fall back and warn loudly
# rather than silently inheriting.
if hermes profile list 2>/dev/null | grep -q "${PROFILE}"; then
  say "Divvy profile already exists; leaving it in place."
else
  say "Creating the Divvy profile (credential-isolated)"
  if ! hermes profile create "$PROFILE" --no-credentials >/dev/null 2>&1; then
    if hermes profile list 2>/dev/null | grep -q "${PROFILE}"; then
      warn "profile created, but --no-credentials may not have applied — verify Divvy has its OWN credentials (not inherited) in Phase 2."
    else
      warn "this Hermes did not accept --no-credentials; creating a normal profile. You MUST scope Divvy's own provider/bot credentials in Phase 2 so it does not inherit the Terraria agent's."
      hermes profile create "$PROFILE"
    fi
  fi
fi

# --- shared brain in the iCloud Obsidian vault ---
say "Preparing the shared vault brain at $VAULT"
mkdir -p "$VAULT/tasks" "$VAULT/daily-notes" "$VAULT/launchers"

# Migrate an existing single-machine brain FIRST (copy-if-absent), so a real
# edited charter / accumulated history takes precedence over the package
# defaults instead of being orphaned under ~/.hermes.
OLD_WORK="$DIVVY_HOME/work"
if [ -f "$DIVVY_HOME/CHARTER.md" ]; then
  copy_new "$DIVVY_HOME/CHARTER.md" "$VAULT/CHARTER.md"
fi
if [ -d "$OLD_WORK/launchers" ]; then
  for src in "$OLD_WORK"/launchers/*.sh; do
    [ -e "$src" ] || continue
    copy_new "$src" "$VAULT/launchers/$(basename "$src")"
  done
fi
if [ -d "$OLD_WORK/daily-notes" ]; then
  for src in "$OLD_WORK"/daily-notes/*; do
    [ -e "$src" ] || continue
    copy_new "$src" "$VAULT/daily-notes/$(basename "$src")"
  done
fi
if [ -d "$OLD_WORK/tasks" ]; then
  warn "Found a prior task tree at $OLD_WORK/tasks. Charter, launchers, and daily-notes were migrated into the vault; review that folder and move any task history you want into $VAULT/tasks (nothing was deleted)."
fi

# Seed anything still missing from the package defaults (copy-if-absent; the
# migrated files above win because copy_new never overwrites).
copy_new "$SCRIPT_DIR/CHARTER.md" "$VAULT/CHARTER.md"
if [ -d "$SCRIPT_DIR/templates" ]; then
  for t in roster machines queue result; do
    [ -e "$SCRIPT_DIR/templates/$t.md" ] && copy_new "$SCRIPT_DIR/templates/$t.md" "$VAULT/$t.md"
  done
fi
if [ -d "$SCRIPT_DIR/launchers" ]; then
  for src in "$SCRIPT_DIR"/launchers/*.sh; do
    [ -e "$src" ] || continue
    copy_new "$src" "$VAULT/launchers/$(basename "$src")"
  done
fi
# Starter memory/profile files and the active-machine marker (guarded writes).
for seed in MEMORY USER; do
  if [ ! -e "$VAULT/$seed.md" ]; then
    printf '# %s\n\nShared Divvy %s. Non-sensitive only — never secrets.\n' "$seed" "$seed" > "$VAULT/$seed.md"
  fi
done
if [ ! -e "$VAULT/active-machine" ]; then
  printf 'mac mini\n' > "$VAULT/active-machine"
fi

# --- link this profile's memories dir to the shared vault ---
say "Linking Divvy's memories to the shared vault"
if [ -L "$DIVVY_MEMORIES" ]; then
  [ "$(readlink "$DIVVY_MEMORIES")" = "$VAULT" ] \
    || warn "memories symlink points elsewhere ($(readlink "$DIVVY_MEMORIES")); leaving it — confirm in Phase 2."
elif [ -e "$DIVVY_MEMORIES" ]; then
  mv "$DIVVY_MEMORIES" "$DIVVY_MEMORIES.local-backup.$(date +%Y%m%d-%H%M%S)"
  ln -s "$VAULT" "$DIVVY_MEMORIES"
else
  mkdir -p "$DIVVY_HOME"
  ln -s "$VAULT" "$DIVVY_MEMORIES"
fi

# --- install the charter as the profile's SOUL.md (slot-1 agent identity) ---
# Hermes reads the custom agent identity from SOUL.md in the profile home (not
# from any config key). Point it at the shared vault charter so every machine
# shares one identity.
if [ -L "$DIVVY_HOME/SOUL.md" ]; then
  :
elif [ -e "$DIVVY_HOME/SOUL.md" ]; then
  warn "SOUL.md already exists in the profile; leaving it — confirm it reflects the charter in Phase 2."
else
  ln -s "$VAULT/CHARTER.md" "$DIVVY_HOME/SOUL.md"
fi

# --- safe baseline configuration (local to this machine; no secrets in vault) ---
say "Applying Divvy's baseline configuration"
cfg memory.memory_enabled true
cfg approvals.mode manual
cfg approvals.cron_mode deny
cfg approvals.destructive_slash_confirm true
cfg terminal.backend local

# HERMES_WRITE_SAFE_ROOT is an ENVIRONMENT VARIABLE (UPPER_SNAKE -> .env), not a
# config.yaml key. Write it directly to the profile's .env (idempotent). Divvy's
# write-roots: local home, the shared vault, and a projects area. Secrets and
# state.db stay under ~/.hermes and are never written to the vault.
DIVVY_ENV="$DIVVY_HOME/.env"
WRITE_SAFE_ROOT_VALUE="${DIVVY_HOME}:${VAULT}:${HERMES_HOME_DIR}:${LAUNCH_AGENTS}:${HOME}/DivvyProjects"
if [ -f "$DIVVY_ENV" ] && grep -q '^HERMES_WRITE_SAFE_ROOT=' "$DIVVY_ENV"; then
  say "HERMES_WRITE_SAFE_ROOT already set in $DIVVY_ENV; leaving it."
else
  printf 'HERMES_WRITE_SAFE_ROOT=%s\n' "$WRITE_SAFE_ROOT_VALUE" >> "$DIVVY_ENV"
fi

# Surface any config keys this Hermes did not accept (do not claim success).
if [ -n "$CFG_FAILURES" ]; then
  warn "These config.yaml keys were not accepted by this Hermes; verify/set them in Phase 2:${CFG_FAILURES}"
fi

# --- role-specific next steps ---
cat <<EOF

Divvy ($ROLE) is set up on this machine.

Profile:       $PROFILE
Shared brain:  $VAULT  (iCloud Obsidian — charter, roster, memory, tasks)
Memory link:   $DIVVY_MEMORIES -> $VAULT
Secrets/state: under ~/.hermes only (never in the vault)

Owner steps (front-loaded; most one-time; approvals arrive on Discord):

  1. Authenticate Divvy's provider (interactive, secret — never commit it):
         hermes -p $PROFILE setup
EOF
if [ "$ROLE" = "hub" ]; then
cat <<EOF
  2. HUB only — create Divvy's ONE Discord bot + token, invite it to a private
     #divvy-control channel, then:
         hermes -p $PROFILE gateway setup
  3. HUB only — start the single host gateway that serves that one bot:
         hermes gateway restart    # (or: hermes gateway install && start)
  4. Register this and your other machines in $VAULT/machines.md.
  5. Approve Divvy's Phase-2 toolchain installs on Discord when asked.
EOF
else
cat <<EOF
  2. EXECUTOR — do NOT create a bot or gateway; this machine never connects the
     bot. It only watches the vault for tasks addressed to it.
  3. Add this machine to $VAULT/machines.md (friendly name -> hostname).
  4. TODO(Phase 2): wire the vault-watch so this executor picks up tasks
     addressed to it and writes each task's result.md.
EOF
fi
cat <<EOF

Phase 2 (Divvy self-completes) is described in AGENT_PROMPT.md:
  $SCRIPT_DIR/AGENT_PROMPT.md
EOF
