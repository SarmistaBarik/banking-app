#!/usr/bin/env bash
# SubagentStop + Stop hook. Two jobs (docs/architecture/harness.md §6):
#   1. Append one line per finished role-agent run to logs/agent-runs.jsonl (audit trail, input for /retro).
#   2. Enforce the output contract: a role agent that ends WITHOUT its return block (STATUS:/VERDICT:)
#      is sent back once (exit 2 makes it continue). stop_hook_active prevents an endless loop.
# Logging is observability, not enforcement: on internal errors this hook lets the agent stop (exit 0).
set -uo pipefail
HOOK_NAME=log-agent
source "${BASH_SOURCE[0]%/*}/lib/common.sh"

read_payload agent_type agent_id session_id last_assistant_message stop_hook_active cwd hook_event_name \
  || { echo "log-agent: cannot parse payload - not logged" >&2; exit 0; }
AGENT="${HP[0]:-}"; AGENT_ID="${HP[1]:-}"; SESSION="${HP[2]:-}"; MSG="${HP[3]:-}"
ACTIVE="${HP[4]:-}"; PCWD="${HP[5]:-}"; EVENT="${HP[6]:-}"
ROOT_RAW="${CLAUDE_PROJECT_DIR:-$PCWD}"

[[ -n $AGENT ]] || exit 0            # plain main session (orchestrator) stopping: nothing to log

STATUS="$(printf '%s\n' "$MSG" | grep -m1 -E '^[[:space:]]*(STATUS|VERDICT):' \
          | sed -E 's/^[[:space:]]*(STATUS|VERDICT):[[:space:]]*//' | grep -oE '^[A-Z]+( [A-Z]+)?' || true)"

if is_known_agent "$AGENT" && [[ -z $STATUS ]]; then
  if [[ $ACTIVE != true ]]; then
    echo "Output contract violation: your final message has no return block. Finish by re-sending your final answer ending with the standard return block from your agent instructions (STATUS: or VERDICT: line first)." >&2
    STATUS="MISSING_RETURN_BLOCK(retry)"
    RC=2
  else
    STATUS="MISSING_RETURN_BLOCK"
    RC=0
  fi
else
  RC=0
fi

DIR="${HARNESS_LOG_DIR:-${ROOT_RAW:+$ROOT_RAW/logs}}"
if [[ -n $DIR ]] && mkdir -p "$DIR" 2>/dev/null; then
  SUMMARY="$(printf '%s' "$MSG" | tr '\r\n' '  ' | cut -c1-300)"
  node "$HOOKS_LIB_DIR/hookjson.js" obj ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)" event="$EVENT" \
    agent="$AGENT" agent_id="$AGENT_ID" session="$SESSION" status="${STATUS:-n/a}" summary="$SUMMARY" \
    >> "$DIR/agent-runs.jsonl" 2>/dev/null || echo "log-agent: could not write log" >&2
fi
exit "$RC"
