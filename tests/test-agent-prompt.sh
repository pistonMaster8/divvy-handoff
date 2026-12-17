#!/usr/bin/env bash
# Task 6 presence check: AGENT_PROMPT.md is the two-phase orchestration brief.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
F="$REPO/AGENT_PROMPT.md"
fail=0
need() { grep -Eqi -e "$1" -- "$F" || { printf 'FAIL: agent prompt missing: %s\n' "$2" >&2; fail=1; }; }

[ -f "$F" ] || { printf 'FAIL: AGENT_PROMPT.md missing\ntest-agent-prompt: FAILED\n' >&2; exit 1; }

# Phase 1 — in-root birth via setup-divvy.sh
need 'phase 1|phase one'                 "Phase 1 section"
need 'setup-divvy\.sh'                    "runs setup-divvy.sh"
need 'in-root|write-root|\.hermes'        "stays in-root"

# Front-loaded owner-action batch
need 'anthropic|claude'                   "Anthropic/Claude credential step"
need 'own[^.]*discord bot|divvy.*bot|bot.*token' "own Divvy Discord bot"
need 'approv'                             "approve Phase-2 installs"

# Phase 2 — Divvy self-completes, routing risky steps to Discord
need 'phase 2|phase two'                  "Phase 2 section"
need 'claude code'                        "install Claude Code"
need 'codex'                              "install Codex"
need 'grok'                               "install Grok"
need 'omp|oh my pi'                       "install OMP"
need 'discord'                            "route risky steps to Discord"

# References to the other package files
need 'CHARTER\.md'                        "references CHARTER.md"
need 'DIVVY_OPERATIONS\.md'               "references DIVVY_OPERATIONS.md"
need 'launchers'                          "references launchers/"

# Must not weaken the Terraria Hermes
need 'not weaken|never weaken|do not weaken|without weakening' "do-not-weaken Terraria guardrails rule"
need 'denylist|write-root'                "names the denylist/write-roots to preserve"

# Final-report checklist
need 'final report|report'                "final report section"
need 'acceptance'                         "acceptance test result in report"
need 'toolchain|installed'                "installed toolchains (+ any needing owner auth)"
need 'gateway'                            "gateway/bot status in report"

# Federation: hub/executor install, vault brain, addressing, migration
need 'setup-divvy\.sh --hub|--hub'        "hub install command"
need '--executor|executor install'        "executor install command"
need 'vault|obsidian|icloud'              "shared iCloud vault brain"
need 'on my|address.*machine|machine.*name' "one bot addressed by machine"
need 'machines\.md'                        "machines.md registry"
need 'migrat'                              "migration of existing single-machine Divvy"
need 'which (is )?(the )?hub|each machine' "final report names machines/hub"

if [ "$fail" -ne 0 ]; then printf '\ntest-agent-prompt: FAILED\n' >&2; exit 1; fi
printf 'test-agent-prompt: PASS\n'
