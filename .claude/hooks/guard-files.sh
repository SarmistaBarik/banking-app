#!/usr/bin/env bash
# PreToolUse hook - matcher: Write|Edit|MultiEdit|NotebookEdit
# Enforces file ownership per agent (docs/architecture/harness.md §3). Fail-closed.
set -uo pipefail
HOOK_NAME=guard-files
HERE="${BASH_SOURCE[0]%/*}"; [[ $HERE == "${BASH_SOURCE[0]}" ]] && HERE=.
source "$HERE/lib/common.sh" || { echo "BLOCKED by harness: hook library missing - failing closed" >&2; exit 2; }
enable_fail_closed

read_payload agent_type tool_name tool_input.file_path tool_input.notebook_path cwd \
  || deny "cannot parse hook payload (node missing or invalid JSON)"
AGENT="${HP[0]:-}"; TOOL="${HP[1]:-}"; TARGET="${HP[2]:-}"; PCWD="${HP[4]:-}"
[[ -n $TARGET ]] || TARGET="${HP[3]:-}"

ROOT_RAW="${CLAUDE_PROJECT_DIR:-$PCWD}"
[[ -n $ROOT_RAW ]] || deny "project root unknown - cannot validate path"
[[ -n $TARGET ]] || deny "no file path in $TOOL input - cannot validate"

norm_path "$ROOT_RAW"; ROOT="$REPLY"
norm_path "$TARGET"; P="$REPLY"
if ! is_abs "$P"; then norm_path "${PCWD:-$ROOT_RAW}/$P"; P="$REPLY"; fi
UNRESOLVED=0; [[ "/$P/" == *"/../"* ]] && UNRESOLVED=1
INSIDE=0; REL="$P"
if [[ $P == "$ROOT" || $P == "$ROOT"/* ]]; then INSIDE=1; REL="${P#"$ROOT"}"; REL="${REL#/}"; fi
TARGET="$REL"

# ---- Ownership table: the single source of truth for who may write where -----------------
allowed_for() { # agent relpath
  case "$1" in
    product-owner)      case "$2" in work/*/story.md|docs/requirements/*) return 0;; esac ;;
    principal-engineer) case "$2" in work/*/design.md|work/*/review.md|docs/adr/*|docs/architecture/*|docs/conventions.md) return 0;; esac ;;
    software-engineer)  case "$2" in */acceptance/*) return 1;;
                                     src/main/*|src/test/*|pom.xml|work/*/implementation-notes.md) return 0;; esac ;;
    qa-engineer)        case "$2" in src/test/*/acceptance/*|work/*/qa-report.md) return 0;; esac ;;
    code-reviewer)      case "$2" in work/*/review.md) return 0;; esac ;;
    security-reviewer)  case "$2" in work/*/security.md) return 0;; esac ;;
  esac
  return 1
}
allowed_desc() {
  case "$1" in
    product-owner)      echo "work/*/story.md, docs/requirements/**" ;;
    principal-engineer) echo "work/*/design.md, work/*/review.md, docs/adr/**, docs/architecture/**, docs/conventions.md" ;;
    software-engineer)  echo "src/main/**, src/test/** (not acceptance/), pom.xml, work/*/implementation-notes.md" ;;
    qa-engineer)        echo "src/test/**/acceptance/**, work/*/qa-report.md" ;;
    code-reviewer)      echo "work/*/review.md" ;;
    security-reviewer)  echo "work/*/security.md" ;;
  esac
}

owner_of() { # relpath -> prints the owning role, returns 1 if no role owns it
  local a
  for a in $SIX_AGENTS; do allowed_for "$a" "$1" && { echo "$a"; return 0; }; done
  return 1
}

# ---- Main session (orchestrator or human-driven): protect harness, ask the human -----------
# Phase 4 (ADR-0009): the orchestrator coordinates and never builds. Workflow state changes only through
# scripts/workflow/state.sh (deny), and writing a role's artifact needs the human's approval (ask).
if [[ -z $AGENT ]]; then
  if (( UNRESOLVED )); then ask "path '$TARGET' contains '..' and cannot be validated - approve only if intended"; fi
  if (( INSIDE )); then
    [[ $REL == .git || $REL == .git/* ]] && deny "direct writes into .git/ are never allowed"
    is_protected "$REL" && ask "'$REL' is protected harness configuration. Approve only if you (the human) asked for this change."
    [[ $REL == work/*/state.json ]] && deny "workflow state is changed only through 'bash scripts/workflow/state.sh' (ADR-0009), never edited directly"
    case "$REL" in work/*/log.md|work/*/gates/*|work/*/changes.diff)
      deny "'$REL' is workflow evidence written only by 'bash scripts/workflow/state.sh' (ADR-0009); it is never edited directly" ;;
    esac
    if owner="$(owner_of "$REL")"; then
      ask "'$REL' is owned by the $owner agent; the orchestrator delegates instead of writing it. Approve only if you (the human) asked for this change."
    fi
  fi
  exit 0
fi

# ---- Built-in / unknown agents (e.g. general-purpose): no writes inside the repository ------
if ! is_known_agent "$AGENT"; then
  if (( INSIDE || UNRESOLVED )); then
    deny "agent '$AGENT' is not one of the six roles and may not write inside the repository (never substitute role agents)"
  fi
  exit 0
fi

# ---- The six role agents: strict ownership ---------------------------------------------------
(( UNRESOLVED )) && deny "path '$TARGET' contains '..' - cannot be validated"
(( INSIDE ))     || deny "'$TARGET' is outside the project"
[[ -n $REL ]]    || deny "refusing to write the project root itself"
is_protected "$REL" && deny "'$REL' is protected harness configuration; agents may never modify it"
allowed_for "$AGENT" "$REL" || deny "$AGENT may not write '$REL'. Allowed: $(allowed_desc "$AGENT")"
exit 0
