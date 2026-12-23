#!/usr/bin/env bash
# PreToolUse hook - matcher: Bash|PowerShell
# 1. Git push protection for everyone: no force-push, no push to master (ADR-0006).
# 2. Role agents: single allowlisted commands only (a shell can write anywhere, so allowlist, not denylist).
# 3. Main session: ask before shell commands that appear to modify protected harness files.
# Fail-closed. Documentation: docs/architecture/harness.md §4.
set -uo pipefail
HOOK_NAME=guard-shell
HERE="${BASH_SOURCE[0]%/*}"; [[ $HERE == "${BASH_SOURCE[0]}" ]] && HERE=.
source "$HERE/lib/common.sh" || { echo "BLOCKED by harness: hook library missing - failing closed" >&2; exit 2; }
enable_fail_closed

read_payload agent_type tool_name tool_input.command cwd \
  || deny "cannot parse hook payload (node missing or invalid JSON)"
AGENT="${HP[0]:-}"; TOOL="${HP[1]:-}"; CMD="${HP[2]:-}"; PCWD="${HP[3]:-}"
ROOT_RAW="${CLAUDE_PROJECT_DIR:-$PCWD}"
TARGET="${CMD:0:200}"
[[ -n ${CMD//[[:space:]]/} ]] || deny "empty command"

trim() { local s="$1"; s="${s#"${s%%[![:space:]]*}"}"; s="${s%"${s##*[![:space:]]}"}"; printf '%s' "$s"; }

current_branch() { # dir [subdir]
  local b
  if [[ -n ${2:-} ]]; then b="$(git -C "$1" -C "$2" symbolic-ref --short -q HEAD 2>/dev/null)"
  else b="$(git -C "$1" symbolic-ref --short -q HEAD 2>/dev/null)"; fi
  printf '%s' "$b"
}

# ---- 1. Git push protection -------------------------------------------------------------------
analyse_push() { # dir subdir args...
  local dir="$1" sub="$2"; shift 2
  local -a pos=(); local a
  for a in "$@"; do
    a="${a//[\"\']/}"
    case "$a" in
      --force|--force-with-lease|--force-with-lease=*|--force-if-includes)
          deny "force push is not allowed ($a)" ;;
      --mirror|--all) deny "'git push $a' would push master - not allowed" ;;
      --prune)        deny "'git push --prune' can delete remote branches - not allowed" ;;
      --*) ;;
      -*) [[ ${a:1} == *f* ]] && deny "force push is not allowed ($a)" ;;
      *) pos+=("$a") ;;
    esac
  done
  local -a refs=("${pos[@]:1}")
  local branch
  if (( ${#refs[@]} == 0 )); then
    branch="$(current_branch "$dir" "$sub")"
    [[ -n $branch && $branch != HEAD ]] || deny "cannot determine the current branch for an implicit push - failing closed"
    [[ ${branch,,} == master ]] && deny "implicit push from master is not allowed; use a feature branch and merge via PR/MR (ADR-0006)"
    return 0
  fi
  local r dst
  for r in "${refs[@]}"; do
    [[ $r == +* ]] && deny "forced refspec '$r' is not allowed"
    dst="${r##*:}"
    if [[ $r != *:* && ( $r == HEAD || $r == @ ) ]]; then dst="$(current_branch "$dir" "$sub")"; fi
    dst="${dst#refs/heads/}"
    [[ ${dst,,} == master ]] && deny "pushing to master is not allowed; merge via PR/MR (ADR-0006)"
  done
}

check_git_push() {
  local segs seg
  segs="$(printf '%s' "$CMD" | tr ';&|\r' '\n\n\n\n')"
  while IFS= read -r seg; do
    local -a t=(); read -ra t <<< "$seg" || true
    local n=${#t[@]} i=0 sub=""
    while (( i < n )) && [[ ${t[i]} == *=* && ${t[i]} != -* ]]; do i=$((i+1)); done   # VAR=x prefixes
    (( i < n )) || continue
    local g="${t[i],,}"; g="${g//\\//}"; g="${g##*/}"
    [[ $g == git || $g == git.exe ]] || continue
    i=$((i+1))
    while (( i < n )) && [[ ${t[i]} == -* ]]; do
      case "${t[i]}" in
        -C) sub="${t[i+1]:-}"; i=$((i+2)) ;;
        -c|--git-dir|--work-tree|--namespace) i=$((i+2)) ;;
        *) i=$((i+1)) ;;
      esac
    done
    (( i < n )) && [[ ${t[i]} == push ]] || continue
    analyse_push "${PCWD:-.}" "$sub" "${t[@]:i+1}"
  done <<< "$segs"
}

check_git_push

# ---- 2. Agents: allowlist -----------------------------------------------------------------------
META='[;&|<>`$]'
RE_MVNW='^(\./)?mvnw(\.cmd)?([[:space:]].*)?$'
RE_MVN='^mvn([[:space:]].*)?$'
RE_GATE='^(bash[[:space:]]+)?(\./)?scripts/gates/[a-z0-9-]+\.sh([[:space:]].*)?$'
RE_GIT_RO='^git[[:space:]]+(status|diff|log|show)([[:space:]].*)?$'
RE_READONLY='^(git[[:space:]]+(status|diff|log|show|branch|rev-parse)|ls|cat|head|tail|wc|grep|rg|find)([[:space:]].*)?$'

agent_policy() {
  [[ $TOOL == Bash ]] || deny "agent '$AGENT' may not use $TOOL"
  [[ $CMD == *$'\n'* || $CMD == *$'\r'* ]] && deny "multi-line commands are not allowed for agents"
  [[ $CMD =~ $META ]] && deny "shell operators ; & | < > \` \$ are not allowed for agents - run one allowlisted command"
  local c; c="$(trim "$CMD")"
  if is_known_agent "$AGENT"; then
    case "$AGENT" in
      software-engineer|qa-engineer) ;;
      *) deny "$AGENT is a role without shell access" ;;
    esac
    [[ $c =~ (exec:|antrun:|--output) ]] && deny "'$c' can run arbitrary code or write files - not allowed"
    if [[ $c =~ $RE_MVNW || $c =~ $RE_MVN || $c =~ $RE_GATE || $c =~ $RE_GIT_RO ]]; then exit 0; fi
    deny "'$c' is not in the $AGENT allowlist: ./mvnw|mvn <goals>, scripts/gates/<gate>.sh, git status|diff|log|show"
  fi
  # built-in / unknown agents: read-only commands only
  [[ $c =~ (-exec|-delete|-fprint|-ok|--output) ]] && deny "'$c' can write or execute - not allowed for agent '$AGENT'"
  [[ $c =~ $RE_READONLY ]] && exit 0
  deny "agent '$AGENT' is not a role agent; only read-only commands are allowed"
}

# ---- 3. Main session: protected-file heuristic (best effort; the file guard is authoritative) ---
# Evaluated per command segment (split on ; & | newline): the writing command and the protected
# path must appear in the SAME segment. (Phase 3 finding: whole-command matching asked about
# "rm -rf work/x; bash scripts/tests/t.sh > out", which touches nothing protected.)
#
# Phase 4 (ADR-0009 §8) adds, for the workflow state machine:
#   deny  shell writes to work/*/state.json and the evidence state.sh writes (log.md, gates/, changes.diff, lock):
#         redirects, writer commands, sed -i, and any interpreter (node, python, ...) naming such a file
#   ask   state.sh commands that record a HUMAN decision (approve, reject, resume, reopen, abandon, merged,
#         changes-requested): the permission prompt is the human's own confirmation, which the orchestrator
#         cannot supply for itself
#   ask   git checkout/restore of workflow state (rolling it back would reset fix-loop counts)
#   ask   shell writes (incl. touch) to role artifacts in work/*/ (story.md, design.md, ...), as guard-files does
# All deny rules are checked on every segment before any ask rule, so an approvable segment cannot carry a
# denied one through.
main_policy() {
  local lc="${CMD,,}"; lc="${lc//\\//}"
  local prot='(claude\.md|\.mcp\.json|\.claude/|scripts/|\.gitattributes|\.gitignore)'
  local redirect=">>?[[:space:]]*[\"']?[^[:space:]]*${prot}"
  local writer='(^|[[:space:](])(tee|rm|mv|cp|truncate|touch|set-content|add-content|out-file|remove-item|move-item|copy-item|new-item|rename-item)([[:space:]]|$)'
  local sed_inplace='(^|[[:space:](])sed[[:space:]].*-i'
  local interp='(^|[[:space:](/])(node|python[0-9.]*|py|perl|ruby|pwsh|powershell)(\.exe)?([[:space:]]|$)'
  local wf='work/[^[:space:]]*(state\.json|/log\.md|/changes\.diff|/gates/|\.state\.lock)'
  local wf_redirect=">>?[[:space:]]*[\"']?[^[:space:]]*${wf}"
  local artifact='work/[^[:space:]]*/(story|design|implementation-notes|qa-report|review|security)\.md'
  local art_redirect=">>?[[:space:]]*[\"']?[^[:space:]]*${artifact}"
  local rollback='(^|[[:space:](])git[[:space:]]+(checkout|restore)([[:space:]]|$)'
  local decide="(^|[[:space:]/\"'])state\\.(sh|js)[\"']?[[:space:]]+(approve|reject|resume|reopen|abandon|merged|changes-requested)([[:space:]]|$)"
  local gh_merge="(^|[[:space:](/\"'])gh(\\.exe)?[\"']?[[:space:]]+(pr[[:space:]]+(.*[[:space:]])?merge|api[[:space:]].*/merge)([[:space:]\"']|$)"
  local -a segs=(); local seg
  while IFS= read -r seg; do segs+=("$seg"); done < <(printf '%s\n' "$lc" | tr ';&|' '\n\n\n')

  for seg in "${segs[@]}"; do   # deny pass
    [[ $seg =~ $gh_merge ]] && deny "merging a PR is the human's approval; no session may do it (ADR-0012)"
    if [[ $seg =~ $wf_redirect ]] || { [[ $seg =~ $wf ]] && [[ $seg =~ $writer || $seg =~ $sed_inplace || $seg =~ $interp ]]; }; then
      deny "workflow state and its evidence (work/*/state.json, log.md, gates/, changes.diff) change only through 'bash scripts/workflow/state.sh' (ADR-0009); read them with 'state.sh show <F> [--json]'"
    fi
  done
  for seg in "${segs[@]}"; do   # ask pass
    if [[ $seg =~ $decide ]]; then
      ask "this records a HUMAN decision in the workflow state (state.sh ${BASH_REMATCH[3]}). Approve only if you (the human) gave exactly this decision and the --evidence text is your own answer."
    fi
    if [[ $seg =~ $rollback && $seg =~ $wf ]]; then
      ask "this rolls workflow state back with git (fix-loop counts and approvals would revert). Approve only if you (the human) decided this."
    fi
    if [[ $seg =~ $art_redirect ]] || { [[ $seg =~ $artifact ]] && [[ $seg =~ $writer || $seg =~ $sed_inplace || $seg =~ $interp ]]; }; then
      ask "this command appears to write a role agent's artifact in work/; the orchestrator delegates instead. Approve only if you (the human) asked for it."
    fi
    if [[ $seg =~ $redirect ]] || { [[ $seg =~ $writer || $seg =~ $sed_inplace ]] && [[ $seg =~ $prot ]]; }; then
      ask "this command appears to modify protected harness files. Approve only if you (the human) asked for it."
    fi
  done
}

if [[ -n $AGENT ]]; then agent_policy; else main_policy; fi
exit 0
