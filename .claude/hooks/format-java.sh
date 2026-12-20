#!/usr/bin/env bash
# PostToolUse hook - matcher: Write|Edit|MultiEdit
# After a .java file is written, format it with Spotless (if the project configures it).
# - not a .java file / no Spotless in pom.xml / no Maven -> no-op (exit 0)
# - formatting fails (usually a syntax error)          -> exit 2: stderr goes back to Claude to fix
# Documentation: docs/architecture/harness.md §5.
set -uo pipefail
HOOK_NAME=format-java
source "${BASH_SOURCE[0]%/*}/lib/common.sh"

read_payload tool_input.file_path cwd || exit 0
FILE="${HP[0]:-}"; PCWD="${HP[1]:-}"
[[ ${FILE,,} == *.java ]] || exit 0

ROOT_RAW="${CLAUDE_PROJECT_DIR:-$PCWD}"
cd "$ROOT_RAW" 2>/dev/null || exit 0
if [[ ! -f pom.xml ]] || ! grep -q 'spotless-maven-plugin' pom.xml; then
  echo "format-java: formatter not configured (no spotless-maven-plugin in pom.xml) - skipped" >&2
  exit 0
fi
if [[ -f mvnw ]]; then MVN=(bash ./mvnw); elif command -v mvn >/dev/null 2>&1; then MVN=(mvn); else
  echo "format-java: Maven not available - skipped" >&2; exit 0; fi

NAME="$(basename "${FILE//\\//}")"
PATTERN=".*${NAME//./\\.}"
if OUT="$("${MVN[@]}" -q -B -ntp spotless:apply "-DspotlessFiles=$PATTERN" 2>&1)"; then
  exit 0
fi
echo "format-java: Spotless could not format $NAME (syntax error?). Fix the file:" >&2
# Show the formatter/compiler diagnostics rather than the Maven stack trace; fall back to the tail.
DIAG="$(printf '%s\n' "$OUT" | grep -E 'error:|\.java:[0-9]+' | grep -vE '^[[:space:]]+at ' | head -10)"
printf '%s\n' "${DIAG:-$(printf '%s\n' "$OUT" | tail -15)}" >&2
exit 2
