#!/usr/bin/env bash
# Task 1 invariant check: repo skeleton, README, .gitignore, no secrets.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
fail=0
note() { printf 'FAIL: %s\n' "$*" >&2; fail=1; }

# --- files exist ---
[ -f "$REPO/README.md" ]   || note "README.md missing"
[ -f "$REPO/.gitignore" ]  || note ".gitignore missing"

# --- README names each package file ---
if [ -f "$REPO/README.md" ]; then
  for f in AGENT_PROMPT.md setup-divvy.sh CHARTER.md DIVVY_OPERATIONS.md launchers templates; do
    grep -q "$f" "$REPO/README.md" || note "README.md does not mention '$f'"
  done
fi

# --- no obvious secret committed anywhere tracked ---
# Scan real secret-shaped values, not the mere word "token".
# Specific prefixes/shapes only, to avoid false positives on git SHAs/hashes.
secret_re='sk-ant-[A-Za-z0-9_-]{16,}|sk-[A-Za-z0-9]{20,}|gh[pousr]_[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}|[MNO][A-Za-z0-9_-]{23}\.[A-Za-z0-9_-]{6}\.[A-Za-z0-9_-]{27}'
while IFS= read -r file; do
  if grep -E -nq "$secret_re" "$file" 2>/dev/null; then
    note "possible secret in $file"
  fi
done < <(find "$REPO" -type f \( -name '*.md' -o -name '*.sh' -o -name '.gitignore' \) \
           -not -path '*/.git/*' -not -path '*/.superpowers/*')

# README must not claim setup-divvy.sh writes a gateway service (it doesn't;
# gateway bring-up is an owner step).
if grep -Eqi 'writes [^.]*gateway service' "$REPO/README.md"; then
  note "README falsely claims setup writes a gateway service"
fi

# README covers the multi-machine federation.
rneed() { grep -Eqi -e "$1" -- "$REPO/README.md" || note "README missing: $2"; }
rneed 'machines|laptop|multiple computers|across'   "multiple machines"
rneed 'vault|obsidian|icloud'                        "iCloud/Obsidian vault brain"
rneed 'one bot|single bot|one discord bot'           "one bot across machines"
rneed 'on my|address.*machine|by (machine )?name'    "addressed by machine name"
rneed 'hub'                                          "hub role"
rneed 'executor'                                     "executor role"
# The quickstart must not run bare ./setup-divvy.sh (defaults to executor);
# the Mac mini is the hub, so the invocation must carry a role flag.
if grep -Eq '\./setup-divvy\.sh[[:space:]]*$' "$REPO/README.md"; then
  note "README runs bare ./setup-divvy.sh; the Mac mini quickstart must pass --hub"
fi

if [ "$fail" -ne 0 ]; then
  printf '\ntest-skeleton: FAILED\n' >&2
  exit 1
fi
printf 'test-skeleton: PASS\n'
