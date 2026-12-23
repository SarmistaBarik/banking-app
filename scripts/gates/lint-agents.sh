#!/usr/bin/env bash
# G0 - agent-definition header validation (Phase 2 finding F3).
# Checks every role agent in .claude/agents/: frontmatter well-formed, name matches file,
# description present, explicit tools list (omitting it would grant ALL tools), no tool that
# breaks the role's boundary (e.g. Bash/Edit for reviewers), valid model, no unexpected agents.
# Usage: scripts/gates/lint-agents.sh        Exit 0 = valid, 1 = problems.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
DIR="${AGENTS_DIR:-$GATE_ROOT/.claude/agents}"   # AGENTS_DIR: test seam only

EXPECTED="product-owner principal-engineer software-engineer qa-engineer code-reviewer security-reviewer"
KNOWN_TOOLS=" Read Grep Glob Write Edit MultiEdit NotebookEdit Bash "
declare -A FORBID=(
  [product-owner]="Bash" [principal-engineer]="Bash"
  [software-engineer]="" [qa-engineer]=""
  [code-reviewer]="Edit MultiEdit NotebookEdit Bash" [security-reviewer]="Edit MultiEdit NotebookEdit Bash"
)
# GitHub MCP tools per role (ADR-0012); the runtime guard is .claude/hooks/guard-github.sh - keep both in step.
GH_COMMON="issue_read list_issues pull_request_read list_pull_requests add_issue_comment add_reply_to_pull_request_comment"
declare -A GITHUB_TOOLS=(
  [product-owner]="$GH_COMMON issue_write"
  [principal-engineer]="$GH_COMMON pull_request_review_write add_comment_to_pending_review"
  [software-engineer]="$GH_COMMON" [qa-engineer]="" [code-reviewer]="" [security-reviewer]=""
)

echo "G0 agent definitions ($DIR)"
for a in $EXPECTED; do
  f="$DIR/$a.md"
  [[ -f $f ]] || { fail "$a: file missing ($a.md)"; continue; }
  first="$(head -n1 "$f" | strip_cr)"
  [[ $first == '---' ]] || { fail "$a: line 1 must be exactly '---' (found '$first') - agent will not load"; continue; }
  end="$(strip_cr < "$f" | awk 'NR>1 && /^---$/ {print NR; exit}')"
  [[ -n $end ]] || { fail "$a: frontmatter is not closed with '---'"; continue; }
  fm="$(strip_cr < "$f" | sed -n "2,$((end-1))p")"
  field() { printf '%s\n' "$fm" | sed -n "s/^$1:[[:space:]]*//p" | head -1; }
  name="$(field name)"; desc="$(field description)"; tools="$(field tools)"; model="$(field model)"
  errs=$FAILS
  [[ $name == "$a" ]] || fail "$a: name '$name' does not match file name"
  [[ -n $desc ]]      || fail "$a: description missing (orchestrator cannot route to it)"
  if [[ -z $tools ]]; then fail "$a: tools missing - the agent would inherit ALL tools"
  else
    IFS=', ' read -ra tl <<< "$tools"
    for t in "${tl[@]}"; do
      [[ -z $t ]] && continue
      if [[ $t == mcp__github__* ]]; then
        [[ " ${GITHUB_TOOLS[$a]} " == *" ${t#mcp__github__} "* ]] || fail "$a: GitHub tool '$t' breaks this role's boundary"
        continue
      fi
      [[ $KNOWN_TOOLS == *" $t "* ]] || fail "$a: unknown tool '$t'"
      [[ " ${FORBID[$a]} " == *" $t "* ]] && fail "$a: tool '$t' breaks this role's boundary"
    done
  fi
  [[ $model =~ ^(sonnet|opus|haiku|inherit|claude-[a-z0-9.-]+)$ ]] || fail "$a: invalid or missing model '$model'"
  (( FAILS == errs )) && ok "$a (tools: $tools; model: $model)"
done

for f in "$DIR"/*.md; do
  [[ -f $f ]] || continue
  b="$(basename "$f" .md)"
  [[ " $EXPECTED " == *" $b "* ]] || fail "unexpected agent '$b' - not in the harness ownership policy (update guard-files.sh and this lint first)"
done
finish G0
