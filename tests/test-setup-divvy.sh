#!/usr/bin/env bash
# Task 2 invariant check for setup-divvy.sh (Phase-1 birth script).
# Enforces the Global Constraints: in-root writes only, no denylisted
# patterns, pipefail, and idempotency guards. Static analysis only.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$REPO/setup-divvy.sh"
fail=0
note() { printf 'FAIL: %s\n' "$*" >&2; fail=1; }

[ -f "$SCRIPT" ] || { printf 'FAIL: setup-divvy.sh missing\ntest-setup-divvy: FAILED\n' >&2; exit 1; }

# 1. Syntax gate (always available).
bash -n "$SCRIPT" || note "bash -n syntax check failed"

# 2. shellcheck is opportunistic (absent in this env); bash -n is the hard gate.
if command -v shellcheck >/dev/null 2>&1; then
  shellcheck "$SCRIPT" || note "shellcheck reported issues"
else
  printf 'note: shellcheck not installed — skipping (bash -n is the enforced gate)\n'
fi

# 3. Strict-mode header present.
grep -q 'set -euo pipefail' "$SCRIPT" || note "missing 'set -euo pipefail'"

# 4. No denylisted patterns (would be blocked / approval-walled at runtime).
if grep -Eqn 'curl[^|]*\|[^|]*sh' "$SCRIPT"; then note "contains curl-piped-to-shell"; fi
if grep -Eqn '(^|[^[:alnum:]_])(sudo|rm|rmdir)([[:space:]]|$)' "$SCRIPT"; then note "contains sudo/rm/rmdir"; fi
if grep -Eqn 'chmod (777|666)' "$SCRIPT"; then note "contains broad chmod"; fi
if grep -Eqn 'chown -R' "$SCRIPT"; then note "contains chown -R"; fi
# Writing to a real device node is dangerous; the standard streams are not.
if grep -Eo '>[[:space:]]*/dev/[A-Za-z0-9]+' "$SCRIPT" \
     | grep -Evq '/dev/(null|stdout|stderr|zero|tty)'; then
  note "writes to a /dev/ device node"
fi

# 5. In-root writes only: every HOME-relative path the script itself uses
#    must live under ~/.hermes or ~/Library/LaunchAgents. The line that
#    sets Divvy's own HERMES_WRITE_SAFE_ROOT is exempt: that value names
#    Divvy's (deliberately broader) roots and is passed as data, not a
#    place this script writes.
while IFS= read -r line; do
  case "$line" in *WRITE_SAFE_ROOT*) continue ;; esac
  for p in $(printf '%s\n' "$line" | grep -oE '\$\{?HOME\}?/[A-Za-z0-9._/-]*' || true); do
    case "$p" in
      *'/.hermes'*|*'/Library/LaunchAgents'*|*'/Library/Mobile'*) : ;;
      *) note "home-relative path outside allowed roots: $p" ;;
    esac
  done
done < "$SCRIPT"

# 6. Idempotency guards: a profile-existence guard and a conditional file guard.
grep -Eq 'profile list' "$SCRIPT" && grep -Eq 'grep -q' "$SCRIPT" \
  || note "no 'hermes profile list | grep -q' idempotency guard before profile create"
grep -Eq '\[ *! *-e|\[ *-e ' "$SCRIPT" \
  || note "no '[ -e ]/[ ! -e ]' guard for symlink/plist writes"

# 7. Re-run must not clobber Divvy's Phase-2 edits: no bare 'cp' into the
#    profile. All copies go through a copy-if-absent helper ('command cp'
#    inside it is exempt).
if grep -En '(^|[^_[:alnum:]])cp ' "$SCRIPT" | grep -vq 'command cp'; then
  note "bare 'cp' can clobber Divvy's Phase-2 edits; use a copy-if-absent helper"
fi

# 8. Federation: hub vs executor role handling and a parsed role argument.
grep -Eq '(^|[^[:alnum:]])hub([^[:alnum:]]|$)' "$SCRIPT" \
  && grep -Eq '(^|[^[:alnum:]])executor([^[:alnum:]]|$)' "$SCRIPT" \
  || note "no hub/executor role handling"
grep -Eq '\-\-hub|\-\-executor|ROLE=|role=' "$SCRIPT" \
  || note "no role argument parsed"

# 9. Shared iCloud vault brain: a vault path and a memories symlink to it.
grep -Eq 'Mobile Documents|VAULT' "$SCRIPT" || note "no iCloud vault path"
grep -Eq 'ln -s' "$SCRIPT" && grep -Eq 'memories' "$SCRIPT" \
  || note "no memories symlink to the shared vault"

# 10. No secret FILE or key VALUE is ever written into the vault. (Matches
#     secret-bearing files/values, not the word "secret" in guidance prose.)
if grep -En 'VAULT' "$SCRIPT" \
     | grep -Eq '(\.env|auth\.json|auth\.toml|\.credentials|state\.db|sk-ant-|sk-[A-Za-z0-9]{20,})'; then
  note "a secret file/value is written into the vault"
fi

# 11. Migration: re-running on an existing single-machine profile seeds the
#     vault from the existing brain, not only the package default.
grep -Eq 'copy_new "\$DIVVY_HOME/CHARTER.md"' "$SCRIPT" \
  || note "migration does not seed the vault charter from an existing \$DIVVY_HOME charter"
grep -Eq 'DIVVY_HOME/work|OLD_WORK' "$SCRIPT" \
  || note "migration does not reference the old single-machine work dir"

# 12. Installed-Hermes correctness (ground truth from the real binary):
#     HERMES_WRITE_SAFE_ROOT is an env var (-> .env), the charter is SOUL.md,
#     the profile is created credential-isolated, and config failures surface.
grep -Eq 'config set[^#]*HERMES_WRITE_SAFE_ROOT' "$SCRIPT" \
  && note "HERMES_WRITE_SAFE_ROOT set via 'config set' — it is an env var; write it to .env"
grep -Eq 'HERMES_WRITE_SAFE_ROOT=' "$SCRIPT" && grep -Eq '\.env' "$SCRIPT" \
  || note "HERMES_WRITE_SAFE_ROOT is not written to a .env file"
grep -Eq 'agent\.system_prompt_file' "$SCRIPT" \
  && note "uses the non-existent agent.system_prompt_file config key"
grep -Eq 'SOUL\.md' "$SCRIPT" \
  || note "charter is not installed as SOUL.md (the profile's slot-1 identity)"
grep -Eq 'no-credentials' "$SCRIPT" \
  || note "profile create does not attempt --no-credentials isolation"
grep -Eqi 'CFG_FAILURES|verify.*phase 2|not accepted|could not be set' "$SCRIPT" \
  || note "config-set failures are not surfaced (silent-fail-but-claim-success)"

if [ "$fail" -ne 0 ]; then
  printf '\ntest-setup-divvy: FAILED\n' >&2
  exit 1
fi
printf 'test-setup-divvy: PASS\n'
