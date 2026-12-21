#!/usr/bin/env bash
# G2 pre-check - design is ready for HUMAN approval (it does not replace the human decision).
# Checks: every required section present AND filled in, no template placeholders or TBD/TODO left, a non-empty
# task breakdown, the dependency and ADR sections state "None" or list concrete items, and the design names
# THIS feature's story (work/<this folder>/story.md).
# Usage: scripts/gates/g2-design.sh work/FEAT-NNN-name
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
DIR="${1:-}"; [[ -n $DIR ]] || abort G2 "usage: g2-design.sh <feature-dir>"
D="$DIR/design.md"; [[ -f $D ]] || abort G2 "design not found: $D"
FEATURE_DIR="$(basename "$(cd "$DIR" && pwd)")"

echo "G2 design pre-check ($D)"
TEXT="$(strip_cr < "$D")"

# Prints the body of the first section whose heading starts with $1 ("## 6. Concurrency ..." matches "Concurrency").
section() { awk -v h="$1" 'tolower($0) ~ "^## ([0-9]+\\. *)?" tolower(h) {s=1; next} /^## / {s=0} s' <<< "$TEXT"; }
# Meaningful lines of a section: not blank, not an HTML comment, not a template placeholder line "<...>".
content() { section "$1" | grep -vE '^[[:space:]]*$|^[[:space:]]*<!--.*-->[[:space:]]*$|^[[:space:]]*<[^>]*>[[:space:]]*$'; }

REQUIRED=("Summary" "API contract" "Domain model" "Component changes" "Error handling" "Concurrency" "Security" \
          "Test strategy" "Task breakdown" "New dependencies" "New ADRs")
missing=""; empty=""
for s in "${REQUIRED[@]}"; do
  if ! grep -qiE "^## ([0-9]+\. *)?$s" <<< "$TEXT"; then missing+="'$s' "
  elif [[ -z "$(content "$s")" ]]; then empty+="'$s' "; fi
done
[[ -z $missing ]] && ok "all required sections present" || fail "missing sections: $missing"
[[ -z $empty ]] && ok "every required section has content" || fail "empty sections (write 'None' where nothing applies): $empty"

ph="$(grep -nE '<(2–4 sentences|2-4 sentences|feature name|Classes/records|How concurrent|Input validation|small, test-first step|artifact, version)|ADR-XXXX|ADR-YYYY|None \| <|None \| ADR-NNNN' <<< "$TEXT" | head -3)"
[[ -z $ph ]] && ok "no template placeholders left" || fail "template placeholders remain: $(echo "$ph" | tr '\n' ' ')"

tbd="$(grep -nwiE 'TBD|TODO|FIXME' <<< "$TEXT" | head -3)"
[[ -z $tbd ]] && ok "no TBD/TODO markers" || fail "unfinished markers remain: $(echo "$tbd" | tr '\n' ' ')"

tasks="$(section "Task breakdown" | grep -cE '^ *([0-9]+\.|-) *\[[ xX]\] *[^ <]')"
(( tasks > 0 )) && ok "$tasks task(s) in the breakdown" || fail "task breakdown has no tasks ('1. [ ] ...')"

# "None" (optionally explained), or at least one concrete item: a list item or a table row.
stated() { content "$1" | head -1 | grep -qiE '^[[:space:]]*(\*\*)?none\b' || content "$1" | grep -qE '^[[:space:]]*([-*+]|[0-9]+\.|\|)[[:space:]]*[^[:space:]|-]'; }
stated "New dependencies" && ok "new dependencies stated" \
  || fail "'New dependencies' must say 'None' or list each dependency as an item (artifact, version, justification)"
adr_ok=1
if ! content "New ADRs" | head -1 | grep -qiE '^[[:space:]]*(\*\*)?none\b'; then
  content "New ADRs" | grep -qE '^[[:space:]]*([-*+][[:space:]]+|[0-9]+\.[[:space:]]+|\|[[:space:]]*)?(\*\*|\[)?ADR-[0-9]{4}\b' || adr_ok=0
fi
(( adr_ok )) && ok "new ADRs stated" || fail "'New ADRs' must say 'None' or list each ADR as a line starting with 'ADR-NNNN <title>'"

impl="$(grep -m1 -E '^- \*\*Implements:\*\*' <<< "$TEXT")"
if [[ -z $impl ]]; then fail "missing '- **Implements:** work/$FEATURE_DIR/story.md' line"
elif [[ $impl == *"work/$FEATURE_DIR/story.md"* ]]; then ok "design names this feature's story ($FEATURE_DIR)"
else fail "'Implements:' names another story ($impl); expected work/$FEATURE_DIR/story.md"; fi
finish G2
