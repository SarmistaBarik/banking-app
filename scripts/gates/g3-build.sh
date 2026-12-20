#!/usr/bin/env bash
# G3 - build gate after implementation: compile + all tests green + formatting check (if Spotless configured).
# Usage: scripts/gates/g3-build.sh [--project <dir>]
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
PROJ="$GATE_ROOT"
while (( $# )); do case "$1" in --project) PROJ="$2"; shift 2 ;; *) abort G3 "unknown argument $1" ;; esac; done

echo "G3 build gate ($PROJ)"
[[ -f $PROJ/pom.xml ]] || abort G3 "no pom.xml - project not buildable yet"
run_mvn G3 "$PROJ" test
if grep -q 'spotless-maven-plugin' "$PROJ/pom.xml"; then run_mvn G3 "$PROJ" spotless:check
else info "Spotless not configured - formatting check skipped"; fi
finish G3
