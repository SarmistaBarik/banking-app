#!/usr/bin/env bash
# G1 pre-check - story is ready for HUMAN approval (it does not replace the human decision).
# Usage: scripts/gates/g1-story.sh work/FEAT-NNN-name
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
DIR="${1:-}"; [[ -n $DIR ]] || abort G1 "usage: g1-story.sh <feature-dir>"
S="$DIR/story.md"; [[ -f $S ]] || abort G1 "story not found: $S"

echo "G1 story pre-check ($S)"
acs="$(strip_cr < "$S" | grep -cE '^### AC-[0-9]+')"
(( acs > 0 )) && ok "$acs acceptance criteria" || fail "no acceptance criteria (### AC-n)"

brs="$(strip_cr < "$S" | grep -cE '^\| *BR-[0-9]+ *\| *[^<| ]')"
(( brs > 0 )) && ok "$brs business rules" || fail "no business rules (| BR-n | ... |)"

ph="$(strip_cr < "$S" | grep -nE '<(role|capability|benefit|feature name|context|action|observable outcome|short name)>' | head -3)"
[[ -z $ph ]] && ok "no template placeholders left" || fail "template placeholders remain: $(echo "$ph" | tr '\n' ' ')"

open="$(strip_cr < "$S" | awk -F'|' '
  /^## Open questions/ {s=1; next}  /^## / {s=0}
  s && $2 ~ /^ *Q[0-9]+ *$/ { q=$3; a=$4; gsub(/^ +| +$/,"",q); gsub(/^ +| +$/,"",a); id=$2; gsub(/ /,"",id)
                              if (q != "" && a == "") printf "%s ", id }')"
[[ -z $open ]] && ok "no unanswered open questions" || fail "unanswered open questions: $open(answers must be folded into story.md)"
finish G1
