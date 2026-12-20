#!/usr/bin/env bash
# G4 - acceptance gate after QA:
#   1. mvn verify green (all unit + acceptance tests)          [skip with --no-build to reuse reports]
#   2. JaCoCo LINE coverage >= COVERAGE_MIN_LINE (gates.conf), computed HERE from jacoco.csv -
#      the threshold lives in the protected harness, not in pom.xml where an agent could lower it
#   3. every story AC-n has an acceptance test (@DisplayName "AC-n: ...")
#   4. qa-report.md Result is PASS
# Usage: scripts/gates/g4-tests.sh work/FEAT-NNN-name [--project <dir>] [--no-build]
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
DIR=""; PROJ="$GATE_ROOT"; BUILD=1
while (( $# )); do case "$1" in
  --project) PROJ="$2"; shift 2 ;; --no-build) BUILD=0; shift ;;
  -*) abort G4 "unknown option $1" ;; *) DIR="$1"; shift ;; esac; done
[[ -n $DIR ]] || abort G4 "usage: g4-tests.sh <feature-dir> [--project dir] [--no-build]"
[[ -f $DIR/story.md ]] || abort G4 "story not found: $DIR/story.md"

echo "G4 acceptance gate ($DIR, project $PROJ)"
if (( BUILD )); then
  [[ -f $PROJ/pom.xml ]] || abort G4 "no pom.xml - project not buildable yet"
  run_mvn G4 "$PROJ" verify
else info "--no-build: reusing existing test/coverage reports"; fi

# A green build proves nothing if no tests ran (e.g. test classes not matching Surefire's
# naming patterns are silently skipped). Count executed test cases from the XML reports.
REPORTS=("$PROJ"/target/surefire-reports/TEST-*.xml "$PROJ"/target/failsafe-reports/TEST-*.xml)
executed=0; acc_executed=0
for r in "${REPORTS[@]}"; do
  [[ -f $r ]] || continue
  n="$(grep -o '<testcase ' "$r" | wc -l)"; executed=$((executed + n))
  a="$(grep -oE '<testcase [^>]*classname="[^"]*\.acceptance\.' "$r" | wc -l)"; acc_executed=$((acc_executed + a))
done
(( executed > 0 ))     && ok "$executed test case(s) executed" || fail "no executed tests found in surefire/failsafe reports"
(( acc_executed > 0 )) && ok "$acc_executed acceptance test case(s) executed" \
                       || fail "acceptance tests were not executed (check class naming vs Surefire/Failsafe includes)"

CSV="$PROJ/target/site/jacoco/jacoco.csv"
if [[ -f $CSV ]]; then
  cov="$(awk -F, 'NR>1 {m+=$8; c+=$9} END {if (m+c==0) print "NA"; else printf "%.1f", 100*c/(m+c)}' "$CSV")"
  if [[ $cov == NA ]]; then fail "JaCoCo report contains no lines"
  elif awk -v c="$cov" -v t="$COVERAGE_MIN_LINE" 'BEGIN {exit !(c+0 >= t+0)}'; then ok "line coverage $cov% >= $COVERAGE_MIN_LINE%"
  else fail "line coverage $cov% < $COVERAGE_MIN_LINE%"; fi
else fail "JaCoCo report missing ($CSV) - jacoco-maven-plugin must run 'report' during verify"; fi

mapfile -t ACS < <(strip_cr < "$DIR/story.md" | grep -oE '^### AC-[0-9]+' | sed 's/^### //')
mapfile -t ATS < <(find "$PROJ/src/test" -path '*/acceptance/*' -name '*.java' 2>/dev/null)
if (( ${#ACS[@]} == 0 )); then fail "story has no acceptance criteria"
elif (( ${#ATS[@]} == 0 )); then fail "no acceptance tests found (src/test/**/acceptance/**)"
else
  traced="$(cat "${ATS[@]}" | grep -oE 'AC-[0-9]+:' | sort -u | tr -d ':' | tr '\n' ' ')"
  missing=""; for ac in "${ACS[@]}"; do [[ " $traced " == *" $ac "* ]] || missing+="$ac "; done
  [[ -z $missing ]] && ok "all ${#ACS[@]} ACs traced to acceptance tests" || fail "ACs without an acceptance test: $missing"
fi

QA="$DIR/qa-report.md"
if [[ -f $QA ]]; then
  if strip_cr < "$QA" | grep -qE '^- \*\*Result:\*\*[[:space:]]*PASS[[:space:]]*$'; then ok "QA report result PASS"
  else fail "QA report result is not PASS ($(strip_cr < "$QA" | grep -m1 -E 'Result:' | sed 's/^- //'))"; fi
else fail "QA report missing ($QA)"; fi
finish G4
