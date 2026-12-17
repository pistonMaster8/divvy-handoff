#!/usr/bin/env bash
# Task 3 presence check: CHARTER.md states Divvy's tier, escalation,
# routing, and identity policy.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
F="$REPO/CHARTER.md"
fail=0
need() { grep -Eqi "$1" "$F" || { printf 'FAIL: charter missing: %s\n' "$2" >&2; fail=1; }; }

[ -f "$F" ] || { printf 'FAIL: CHARTER.md missing\ntest-charter: FAILED\n' >&2; exit 1; }

# Privilege tier model
need 'two-tier|privilege tier|administrator tier'  "two-tier privilege model"
need 'only divvy'                                  "'only Divvy' performs admin/dangerous actions"
need 'administrative|dangerous'                    "admin/dangerous action statement"
need 'worker'                                      "worker tier"

# Escalation via watched requests.md
need 'requests\.md'                                "requests.md escalation channel"
need 'watch'                                       "Divvy watches the filesystem for requests"

# Routing table — all five tool types
need 'OMP|Oh My Pi'                                "OMP routing"
need 'Claude Code'                                 "Claude Code routing"
need 'Codex'                                       "Codex routing"
need 'Grok'                                        "Grok routing"
need 'Hermes'                                      "Hermes worker routing"
need 'greenfield|from scratch'                     "OMP greenfield use-case"
need 'prototyp|quick fix|short task'               "short-task use-case"

# Identity / disclosure policy
need 'preamble'                                    "no orchestrator preamble rule"
need 'human-posing|pose as a human|posing'         "never create human-posing accounts"
need 'impersonat'                                  "never impersonate a real person"
need 'honest'                                      "always honestly identified to the owner"

# Escalation to owner with exact command + effect
need 'exact command|expected effect'               "route risky actions with exact command/effect"

# Federation: one Divvy across machines
need 'across machines|multiple machines|one agent' "one agent across machines"
need 'vault|shared brain'                          "shared vault brain"
need 'one (machine )?(is )?active|active machine'  "one active machine at a time"
need 'address|on my'                               "address a machine by name"
need 'hub'                                          "hub owns the queue"
need 'concurrent|at (the same )?time|simultaneous' "no concurrent brain writes"
need 'secret'                                       "secrets stay local"

if [ "$fail" -ne 0 ]; then printf '\ntest-charter: FAILED\n' >&2; exit 1; fi
printf 'test-charter: PASS\n'
