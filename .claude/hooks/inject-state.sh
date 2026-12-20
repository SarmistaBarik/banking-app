#!/usr/bin/env bash
# SessionStart hook. Prints a short "harness context" block that Claude Code adds to the main
# session's context: phase, branch, active work items (work/*/state.json) and agent-definition health.
# Role agents (agent_type set) get their context from the handoff brief instead, so nothing is printed.
# Never blocks a session from starting. Documentation: docs/architecture/harness.md §7.
set -uo pipefail
HOOK_NAME=inject-state
source "${BASH_SOURCE[0]%/*}/lib/common.sh"

read_payload agent_type source cwd || exit 0
[[ -z ${HP[0]:-} ]] || exit 0
ROOT_RAW="${CLAUDE_PROJECT_DIR:-${HP[2]:-}}"
cd "$ROOT_RAW" 2>/dev/null || exit 0

phase="$(grep -m1 -E '^\*\*Current phase:\*\*' CLAUDE.md 2>/dev/null | sed -E 's/^\*\*Current phase:\*\* *//; s/\..*$//')"
branch="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo '?')"
dirty="$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')"

items=""
for f in work/*/state.json; do
  [[ -f $f ]] || continue
  v="$(node "$HOOKS_LIB_DIR/hookjson.js" get feature stage loop < "$f" 2>/dev/null)" || { items+=$'\n'"  - $f: UNREADABLE state.json"; continue; }
  IFS=$'\x1e' read -r -d '' -a s <<< "$v" || true
  items+=$'\n'"  - ${s[0]:-$(basename "$(dirname "$f")")}: stage=${s[1]:-?}, fix loop=${s[2]:-0}/3"
done
[[ -n $items ]] || items=" none"

if lint="$(bash scripts/gates/lint-agents.sh 2>&1)"; then agents="OK (6/6 valid)"
else agents="PROBLEMS - role agents may not load:"$'\n'"$(printf '%s\n' "$lint" | grep -F '[FAIL]' | sed 's/^/    /')"; fi

cat <<EOF
## Harness context (injected by the SessionStart hook)
- Roadmap phase: ${phase:-unknown}
- Git: branch ${branch}, ${dirty} uncommitted change(s)
- Active work items:${items}
- Agent definitions: ${agents}
EOF
exit 0
