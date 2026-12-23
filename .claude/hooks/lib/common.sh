#!/usr/bin/env bash
# Shared helpers for the Claude Code hooks. Sourced, never executed directly.
# Documentation: docs/architecture/harness.md
#
# Claude Code hook exit codes:  0 = proceed (stdout JSON may refine the decision)
#                               2 = BLOCK (stderr is shown to Claude)
#                               anything else = non-blocking error -> the tool call PROCEEDS.
# A crashing guard would therefore fail OPEN. Guards call enable_fail_closed, which converts
# every unexpected exit status into 2.

HOOKS_LIB_DIR="${BASH_SOURCE[0]%/*}"
SIX_AGENTS=" product-owner principal-engineer software-engineer qa-engineer code-reviewer security-reviewer "

enable_fail_closed() {
  trap '__rc=$?; if (( __rc != 0 && __rc != 2 )); then
          echo "BLOCKED by harness [${HOOK_NAME:-hook}]: internal guard error (exit ${__rc}) - failing closed" >&2
          exit 2
        fi' EXIT
  # Test seam: lets the test suite prove that a crashing guard blocks instead of allowing.
  if [[ ${HARNESS_SIMULATE_CRASH:-} == 1 ]]; then exit 1; fi
}

is_known_agent() { [[ $SIX_AGENTS == *" $1 "* ]]; }

# read_payload key... : parses the hook JSON on stdin into array HP (same order as keys).
read_payload() {
  PAYLOAD=""; IFS= read -r -d "" PAYLOAD || true
  command -v node >/dev/null 2>&1 || return 10
  local raw
  raw="$(node "$HOOKS_LIB_DIR/hookjson.js" get "$@" <<< "$PAYLOAD")" || return 11
  HP=()
  IFS=$'\x1e' read -r -d '' -a HP <<< "$raw" || true
  return 0
}

# norm_path: backslashes -> slashes, lower-case, /d/x -> d:/x, collapse // and /./, drop trailing /.
# Lower-casing makes matching case-insensitive (Windows paths are case-insensitive).
norm_path() {
  local p="${1//\\//}"
  p="${p,,}"
  if [[ $p =~ ^/([a-z])/(.*)$ ]]; then p="${BASH_REMATCH[1]}:/${BASH_REMATCH[2]}"; fi
  if [[ $p =~ ^/([a-z])$ ]]; then p="${BASH_REMATCH[1]}:"; fi
  while [[ $p == *//* ]]; do p="${p//\/\//\/}"; done
  while [[ $p == *"/./"* ]]; do p="${p//\/.\//\/}"; done
  [[ $p == ./* ]] && p="${p#./}"
  p="${p%/}"
  REPLY="$p"   # returned via REPLY (no subshell fork)
}

is_abs() { [[ $1 == [a-z]:/* || $1 == [a-z]: || $1 == /* ]]; }

# Files only the human may change (agents: deny; main session: ask).
is_protected() {
  case "$1" in
    claude.md|.mcp.json|.claude|.claude/*|scripts|scripts/*|.gitattributes|.gitignore|.git|.git/*) return 0 ;;
  esac
  return 1
}

json_str() {
  local s="${1//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//$'\n'/\\n}"
  printf '"%s"' "$s"
}

log_event() { # decision reason   (audit trail of every deny/ask; never fails the hook)
  local dir="${HARNESS_LOG_DIR:-${ROOT_RAW:+$ROOT_RAW/logs}}"
  [[ -n $dir ]] || return 0
  mkdir -p "$dir" 2>/dev/null || return 0
  node "$HOOKS_LIB_DIR/hookjson.js" obj ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)" hook="${HOOK_NAME:-}" \
    decision="$1" agent="${AGENT:-main}" tool="${TOOL:-}" target="${TARGET:-}" reason="$2" \
    >> "$dir/guard-decisions.jsonl" 2>/dev/null || true
}

deny() {
  log_event deny "$1"
  echo "BLOCKED by harness [${HOOK_NAME}]: $1" >&2
  exit 2
}

ask() {
  log_event ask "$1"
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":%s}}\n' \
    "$(json_str "HARNESS [${HOOK_NAME}]: $1")"
  exit 0
}
