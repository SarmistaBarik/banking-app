#!/usr/bin/env bash
# PreToolUse hook - matcher: GitHub MCP tools (.claude/settings.json)
# MCP calls bypass guard-files and guard-shell, so GitHub gets its own guard (ADR-0012):
#   - allowlist of tools per role; everything else is denied (merging, writing files or branches: nobody)
#   - only this repository; PRs only from feature/ or chore/ branches into master
#   - a review is a comment: approval belongs to the human, who gives it by merging
# Fail-closed. Documentation: docs/architecture/harness.md §4a.
set -uo pipefail
HOOK_NAME=guard-github
HERE="${BASH_SOURCE[0]%/*}"; [[ $HERE == "${BASH_SOURCE[0]}" ]] && HERE=.
source "$HERE/lib/common.sh" || { echo "BLOCKED by harness: hook library missing - failing closed" >&2; exit 2; }
enable_fail_closed

read_payload agent_type tool_name cwd tool_input.owner tool_input.repo tool_input.base tool_input.head \
             tool_input.state tool_input.event \
  || deny "cannot parse hook payload (node missing or invalid JSON)"
AGENT="${HP[0]:-}"; TOOL="${HP[1]:-}"; PCWD="${HP[2]:-}"
OWNER="${HP[3]:-}"; REPO="${HP[4]:-}"; BASE="${HP[5]:-}"; HEAD_REF="${HP[6]:-}"; STATE="${HP[7]:-}"; EVENT="${HP[8]:-}"
ROOT_RAW="${CLAUDE_PROJECT_DIR:-$PCWD}"
NAME="${TOOL##*__}"; TARGET="$OWNER/$REPO"

# ---- Who may use which tool (keep GITHUB_TOOLS in scripts/gates/lint-agents.sh in step) ----------
READ="issue_read list_issues pull_request_read list_pull_requests"
case "$AGENT" in
  product-owner)      ALLOWED="$READ issue_write add_issue_comment add_reply_to_pull_request_comment" ;;
  principal-engineer) ALLOWED="$READ add_issue_comment add_reply_to_pull_request_comment pull_request_review_write add_comment_to_pending_review" ;;
  software-engineer)  ALLOWED="$READ add_issue_comment add_reply_to_pull_request_comment" ;;
  "")                 ALLOWED="$READ get_me issue_write add_issue_comment create_pull_request update_pull_request" ;;
  *)                  ALLOWED="" ;;
esac
case "$NAME" in
  merge_pull_request|enable_pull_request_auto_merge) deny "merging is the human's approval; no agent and no session may merge a PR" ;;
  push_files|create_or_update_file|delete_file|create_branch|update_pull_request_branch)
    deny "'$NAME' would change the repository past the file and shell guards; commit locally and push the branch with git" ;;
esac
[[ " $ALLOWED " == *" $NAME "* ]] || deny "${AGENT:-the orchestrator} may not use GitHub tool '$NAME'. Allowed: ${ALLOWED:-none}"

# ---- Only this repository -------------------------------------------------------------------------
if [[ $NAME != get_me ]]; then
  url="$(git -C "$ROOT_RAW" remote get-url origin 2>/dev/null)"; url="${url%.git}"
  [[ $url =~ github\.com[/:]([^/]+/[^/]+)$ ]] || deny "cannot determine this project's GitHub repository from 'origin' - failing closed"
  [[ ${TARGET,,} == "${BASH_REMATCH[1],,}" ]] || deny "'$TARGET' is not this project's repository (${BASH_REMATCH[1]})"
fi

# ---- Argument rules -------------------------------------------------------------------------------
case "$NAME" in
  create_pull_request)
    [[ $BASE == master ]] || deny "PRs go into master, not '$BASE'"
    [[ $HEAD_REF =~ ^(feature/FEAT-[0-9]{3}-|chore/)[a-z0-9-]+$ ]] || deny "PRs come from feature/FEAT-NNN-* or chore/* branches, not '$HEAD_REF'" ;;
  update_pull_request) [[ -z $BASE ]] || deny "the base branch of a PR is not changed" ;;
  pull_request_review_write)
    case "${EVENT^^}" in ""|COMMENT) ;; *) deny "submit the review with event COMMENT; approval is the human's merge" ;; esac ;;
esac
case "$NAME" in issue_write|update_pull_request)
  [[ ${STATE,,} == closed ]] && ask "this closes an issue or PR of $TARGET. Approve only if you (the human) want that." ;;
esac
exit 0
