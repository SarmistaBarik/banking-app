#!/usr/bin/env bash
# G2 pre-check - design is ready for HUMAN approval (it does not replace the human decision).
# Checks: required sections present, no template placeholders left, a non-empty task breakdown,
# the dependency and ADR sections are filled in, and the design names the story it implements.
# Usage: scripts/gates/g2-design.sh work/FEAT-NNN-name
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
DIR="${1:-}"; [[ -n $DIR ]] || abort G2 "usage: g2-design.sh <feature-dir>"
D="$DIR/design.md"; [[ -f $D ]] || abort G2 "design not found: $D"

echo "G2 design pre-check ($D)"
TEXT="$(strip_cr < "$D")"

missing=""
for s in "Summary" "API contract" "Domain model" "Error handling" "Concurrency" "Security" "Test strategy" \
         "Task breakdown" "New dependencies" "New ADRs"; do
  grep -qiE "^## ([0-9]+\. *)?$s" <<< "$TEXT" || missing+="'$s' "
done
[[ -z $missing ]] && ok "all required sections present" || fail "missing sections: $missing"

ph="$(grep -nE '<(2–4 sentences|2-4 sentences|feature name|Classes/records|How concurrent|Input validation|small, test-first step|artifact, version)|ADR-XXXX|ADR-YYYY|None \| <|None \| ADR-NNNN' <<< "$TEXT" | head -3)"
[[ -z $ph ]] && ok "no template placeholders left" || fail "template placeholders remain: $(echo "$ph" | tr '\n' ' ')"

section() { awk -v h="$1" 'tolower($0) ~ "^## ([0-9]+\\. *)?" tolower(h) {s=1; next} /^## / {s=0} s' <<< "$TEXT"; }

tasks="$(section "Task breakdown" | grep -cE '^ *([0-9]+\.|-) *\[[ xX]\] *[^ <]')"
(( tasks > 0 )) && ok "$tasks task(s) in the breakdown" || fail "task breakdown has no tasks ('1. [ ] ...')"

deps="$(section "New dependencies" | grep -cE '[^[:space:]]')"
(( deps > 0 )) && ok "new dependencies stated" || fail "'New dependencies' section is empty (write 'None' or list them)"

adrs="$(section "New ADRs" | grep -cE '[^[:space:]]')"
(( adrs > 0 )) && ok "new ADRs stated" || fail "'New ADRs' section is empty (write 'None' or list them)"

grep -qE '^- \*\*Implements:\*\*.*story\.md' <<< "$TEXT" && ok "design names the story it implements" \
  || fail "missing '- **Implements:** work/FEAT-NNN-*/story.md' line"
finish G2
