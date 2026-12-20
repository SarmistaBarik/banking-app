#!/usr/bin/env bash
# G5 - review gate: code review AND security review both APPROVE, and - independently of the
# verdict the agent wrote - no blocker/major finding exists in either findings table.
# (The gate does not trust a verdict that contradicts its own findings.)
# Usage: scripts/gates/g5-review.sh work/FEAT-NNN-name
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
DIR="${1:-}"; [[ -n $DIR ]] || abort G5 "usage: g5-review.sh <feature-dir>"

echo "G5 review gate ($DIR)"
for r in review security; do
  f="$DIR/$r.md"
  [[ -f $f ]] || { fail "$r.md missing"; continue; }
  verdict="$(strip_cr < "$f" | awk '/^## Verdict/ {s=1; next} s && NF {print; exit}' | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')"
  case "$verdict" in
    '**APPROVE**')            ok "$r: verdict APPROVE" ;;
    '**CHANGES REQUESTED**')  fail "$r: verdict CHANGES REQUESTED" ;;
    *)                        fail "$r: verdict not set (found '$verdict')" ;;
  esac
  blocking="$(strip_cr < "$f" | awk -F'|' '/^## Findings/ {s=1; next} /^## / {s=0}
      s && NF > 3 { sev=tolower($3); gsub(/^ +| +$/,"",sev); id=$2; gsub(/ /,"",id)
                    if (sev=="blocker" || sev=="major") printf "%s(%s) ", id, sev }')"
  [[ -z $blocking ]] && ok "$r: no blocker/major findings" || fail "$r: blocking findings: $blocking"
done
finish G5
