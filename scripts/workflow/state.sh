#!/usr/bin/env bash
# Workflow state machine entry point for the /feature orchestrator (ADR-0009).
# The ONLY supported way to change work/<FEATURE>/state.json. Logic: scripts/workflow/state.js.
#
# Usage: bash scripts/workflow/state.sh <command> [feature-dir|FEAT-NNN] [options]
#   next-id | list | create --id FEAT-NNN --slug s --title "..." --request "..."
#   show <dir> [--json] | validate <dir>
#   agent-result <dir> --agent <role> --status <STATUS> [--summary ".."] [--brief path] [--story-issue|--design-issue]
#   gate <dir>                                   runs the current stage's gate script and records the result
#   route <dir> --to implementation|acceptance   (after a G4 failure)
#   issue <dir> --number <n>                     links a GitHub Issue to the feature
#   pr <dir> --url <url>                         records the stage's PR (or an update of it) after commit and push
#   merged <dir> --evidence ".."                 the human merged the PR; verified with git in origin/<base>
#   changes-requested <dir> --evidence ".."      PR feedback from the human; back to the stage's agent
#   approve|reject <dir> --evidence ".."         dry runs only (G1, G2): there is no PR to merge
#   escalate <dir> --reason ".." | resume <dir> --to <stage> --evidence ".." [--grant G3=1]
#   reopen <dir> --gate G1|G2 --evidence ".." | abandon <dir> --evidence ".."
# Exit: 0 applied · 1 refused (illegal transition / guard) · 2 usage · 3 invalid state or missing prerequisite.
set -uo pipefail
command -v node >/dev/null 2>&1 || { echo "INVALID STATE: Node.js is not on PATH (harness prerequisite, ADR-0008) - refusing to touch workflow state" >&2; exit 3; }
exec node "$(dirname "${BASH_SOURCE[0]}")/state.js" "$@"
