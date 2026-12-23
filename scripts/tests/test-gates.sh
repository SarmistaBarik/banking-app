#!/usr/bin/env bash
# Harness test suite for the gate scripts and the agent-definition lint.
#   bash scripts/tests/test-gates.sh              fixture tests (fast, offline)
#   RUN_MAVEN=1 bash scripts/tests/test-gates.sh  + real Maven end-to-end on a throwaway project
#                                                 (needs network the first time; also exercises format-java)
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
G="$ROOT/scripts/gates"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0

# expect <pass|fail> <description> [--reason <regex>] <command...>
# --reason: a failing gate must fail FOR THIS REASON (guards against tests passing for the wrong reason)
expect() {
  local want=$1 desc=$2 reason=""; shift 2
  if [[ ${1:-} == --reason ]]; then reason=$2; shift 2; fi
  local out rc got
  out="$("$@" 2>&1)"; rc=$?
  (( rc == 0 )) && got=pass || got=fail
  if [[ $got == fail && -n $reason ]] && ! grep -qE "$reason" <<< "$out"; then got="fail-for-wrong-reason"; fi
  if [[ $got == "$want" ]]; then PASS=$((PASS+1)); printf '  [PASS] gate=%s  %s\n' "$got" "$desc"
  else FAIL=$((FAIL+1)); printf '  [FAIL] expected gate=%s got %s: %s\n' "$want" "$got" "$desc"; fi
  printf '%s\n' "$out" | grep -E '\[FAIL\]|GATE' | sed 's/^ */         /' | head -4
  return 0
}

story() { # dir  ac-count  open-question-answer
  mkdir -p "$1"; {
    echo "# FEAT-900: Demo"; echo; echo "## User story"; echo "As a **customer**, I want **x**, so that **y**."; echo
    echo "## Business rules"; echo "| ID | Rule |"; echo "|---|---|"; echo "| BR-1 | Amount must be positive |"; echo
    echo "## Acceptance criteria"
    for i in $(seq 1 "$2"); do echo "### AC-$i: case $i"; echo "- **Given** a; **When** b; **Then** c"; done; echo
    echo "## Open questions"; echo "| # | Question | Answer (human) |"; echo "|---|---|---|"
    echo "| Q1 | Max amount? | $3 |"; echo; echo "## Glossary additions"
  } > "$1/story.md"; }

review() { # file verdict severity
  { echo "# Review"; echo; echo "## Verdict"; echo; echo "$2"; echo; echo "## Findings"; echo
    echo "| ID | Severity | Location | Finding | Why | Fix |"; echo "|---|---|---|---|---|---|"
    echo "| R-1 | $3 | \`A.java:1\` | x | y | z |"; echo; echo "## Checked"; } > "$1"; }

echo "== G0 lint-agents"
expect pass "real .claude/agents (6 valid definitions)" bash "$G/lint-agents.sh"
lint_case() { # desc sed-expression file
  local d="$TMP/agents-$RANDOM"; mkdir -p "$d"; cp "$ROOT"/.claude/agents/*.md "$d/"
  sed -i "$2" "$d/$3.md"; expect fail "$1" env AGENTS_DIR="$d" bash "$G/lint-agents.sh"; }
lint_case "corrupted frontmatter '****---' (Phase 2 F3)"       '1s/^---$/****---/'                    qa-engineer
lint_case "reviewer granted Bash"                               's/^tools: .*/tools: Read, Grep, Glob, Write, Bash/' code-reviewer
lint_case "tools line removed (would inherit ALL tools)"        '/^tools:/d'                            security-reviewer
lint_case "name does not match file"                            's/^name: .*/name: po/'                 product-owner
lint_case "invalid model"                                       's/^model: .*/model: gpt-4/'            principal-engineer
lint_case "BA granted a PR merge tool"                          's/^tools: .*/&, mcp__github__merge_pull_request/' product-owner
lint_case "Developer granted the review tool"                   's/^tools: .*/&, mcp__github__pull_request_review_write/' software-engineer
d="$TMP/agents-missing"; mkdir -p "$d"; cp "$ROOT"/.claude/agents/*.md "$d/"; rm "$d/qa-engineer.md"
expect fail "agent file missing" env AGENTS_DIR="$d" bash "$G/lint-agents.sh"
d="$TMP/agents-extra"; mkdir -p "$d"; cp "$ROOT"/.claude/agents/*.md "$d/"; cp "$d/qa-engineer.md" "$d/helper.md"
expect fail "unexpected extra agent (not in ownership policy)" env AGENTS_DIR="$d" bash "$G/lint-agents.sh"

echo; echo "== G1 story pre-check"
story "$TMP/g1ok" 3 "10,000.00";      expect pass "3 ACs, BR, question answered"   bash "$G/g1-story.sh" "$TMP/g1ok"
story "$TMP/g1open" 3 "";             expect fail "open question unanswered"       bash "$G/g1-story.sh" "$TMP/g1open"
story "$TMP/g1noac" 0 "yes";          expect fail "no acceptance criteria"         bash "$G/g1-story.sh" "$TMP/g1noac"
mkdir -p "$TMP/g1tpl"; cp "$ROOT/docs/templates/story.md" "$TMP/g1tpl/story.md"
expect fail "unedited template"                                                    bash "$G/g1-story.sh" "$TMP/g1tpl"
expect fail "missing story (fail closed)"                                          bash "$G/g1-story.sh" "$TMP/nope"

echo; echo "== G2 design pre-check"
design() { # dir  [sed-expression applied to a complete design]
  mkdir -p "$1"; {
    echo "# FEAT-900 Design: Demo"; echo; echo "- **Status:** Awaiting approval (G2)"
    echo "- **Implements:** \`work/$(basename "$1")/story.md\` (approved 2026-12-21)"; echo
    for s in "1. Summary" "2. API contract" "3. Domain model changes" "4. Component changes by layer" "5. Error handling" \
             "6. Concurrency and consistency" "7. Security considerations" "8. Test strategy"; do echo "## $s"; echo; echo "Filled in."; echo; done
    echo "## 9. Task breakdown (for Software Engineer)"; echo; echo "1. [ ] Write a failing test for BR-1"; echo
    echo "## 10. New dependencies"; echo; echo "None"; echo; echo "## 11. New ADRs"; echo; echo "None"; echo
    echo "## 12. Risks and alternatives considered"; echo; echo "Few."
  } > "$1/design.md"
  [[ -z ${2:-} ]] || sed -i "$2" "$1/design.md"; }
design "$TMP/g2ok";                                       expect pass "complete design"                                bash "$G/g2-design.sh" "$TMP/g2ok"
mkdir -p "$TMP/g2tpl"; cp "$ROOT/docs/templates/design.md" "$TMP/g2tpl/design.md"
expect fail "unedited template" --reason "placeholders|no tasks"                                                          bash "$G/g2-design.sh" "$TMP/g2tpl"
design "$TMP/g2sec" '/^## 6\. Concurrency/d';             expect fail "section missing" --reason "missing sections: 'Concurrency'"     bash "$G/g2-design.sh" "$TMP/g2sec"
design "$TMP/g2task" 's/^1\. \[ \] Write.*$//';           expect fail "empty task breakdown" --reason "no tasks"         bash "$G/g2-design.sh" "$TMP/g2task"
design "$TMP/g2dep" '/^None$/d';                          expect fail "dependency/ADR sections left empty" --reason "empty sections.*'New dependencies' 'New ADRs'" bash "$G/g2-design.sh" "$TMP/g2dep"
design "$TMP/g2impl" '/Implements:/d';                    expect fail "story reference missing" --reason "Implements"    bash "$G/g2-design.sh" "$TMP/g2impl"
# Phase 4 review M4: a hollow design must not pass
design "$TMP/g2empty" '/^## 6\. Concurrency/{n;n;d}';     expect fail "a required section left empty" --reason "empty sections.*Concurrency" bash "$G/g2-design.sh" "$TMP/g2empty"
design "$TMP/g2comp" '/^## 4\. Component/,/^Filled/d';    expect fail "'Component changes' section missing" --reason "Component changes" bash "$G/g2-design.sh" "$TMP/g2comp"
design "$TMP/g2tbd" 's/^## 5\. Error handling$/&\nTBD/';  expect fail "TBD marker left in the design" --reason "unfinished markers" bash "$G/g2-design.sh" "$TMP/g2tbd"
design "$TMP/g2deptbd" '0,/^None$/s//we will see/';        expect fail "dependencies neither 'None' nor listed" --reason "New dependencies' must say" bash "$G/g2-design.sh" "$TMP/g2deptbd"
design "$TMP/g2dep1" '0,/^None$/s//- org.example:lib:1.0, needed for X/'; expect pass "a listed dependency is accepted"  bash "$G/g2-design.sh" "$TMP/g2dep1"
design "$TMP/g2adr" '$!{/^## 11/{n;n;s/^None$/See ADR-0005 for context/}}'; expect fail "ADR section that only mentions an ADR" --reason "New ADRs' must say" bash "$G/g2-design.sh" "$TMP/g2adr"
design "$TMP/g2adr1" '$!{/^## 11/{n;n;s/^None$/ADR-0011 Event sourcing (attached, status Proposed)/}}'; expect pass "a declared new ADR is accepted" bash "$G/g2-design.sh" "$TMP/g2adr1"
design "$TMP/g2other" 's#work/g2other/story.md#work/FEAT-999-other/story.md#'; expect fail "design names another feature's story" --reason "names another story" bash "$G/g2-design.sh" "$TMP/g2other"
expect fail "missing design (fail closed)" --reason "not evaluable"                                                       bash "$G/g2-design.sh" "$TMP/nope"

echo; echo "== G4 acceptance gate (--no-build, fixture reports)"
mk_proj() { # dir line_missed line_covered ac-list qa-result
  local p=$1; mkdir -p "$p/target/site/jacoco" "$p/src/test/java/demo/acceptance" "$p/work/F"
  { echo "GROUP,PACKAGE,CLASS,INSTRUCTION_MISSED,INSTRUCTION_COVERED,BRANCH_MISSED,BRANCH_COVERED,LINE_MISSED,LINE_COVERED,COMPLEXITY_MISSED,COMPLEXITY_COVERED,METHOD_MISSED,METHOD_COVERED"
    echo "demo,demo,A,0,0,0,0,$(( $2 / 2 )),$(( $3 / 2 )),0,0,0,0"
    echo "demo,demo,B,0,0,0,0,$(( $2 - $2 / 2 )),$(( $3 - $3 / 2 )),0,0,0,0"; } > "$p/target/site/jacoco/jacoco.csv"
  { echo "class DemoAT {"; for ac in $4; do echo "  @Test @DisplayName(\"$ac: something\") void t$RANDOM() {}"; done; echo "}"; } \
    > "$p/src/test/java/demo/acceptance/DemoAT.java"
  story "$p/work/F" 3 "yes"
  printf '# QA\n\n- **Author:** QA\n- **Result:** %s\n' "$5" > "$p/work/F/qa-report.md"
  mkdir -p "$p/target/surefire-reports"
  printf '<testsuite><testcase name="a" classname="demo.ATest"/><testcase name="b" classname="demo.acceptance.DemoAcceptanceTest"/></testsuite>\n' \
    > "$p/target/surefire-reports/TEST-demo.xml"; }
mk_proj "$TMP/p1" 15 85 "AC-1 AC-2 AC-3" PASS;   expect pass "85% coverage, 3/3 ACs traced, QA PASS" bash "$G/g4-tests.sh" "$TMP/p1/work/F" --project "$TMP/p1" --no-build
mk_proj "$TMP/p2" 30 70 "AC-1 AC-2 AC-3" PASS;   expect fail "70% coverage < 80%"                    bash "$G/g4-tests.sh" "$TMP/p2/work/F" --project "$TMP/p2" --no-build
mk_proj "$TMP/p3" 20 80 "AC-1 AC-2 AC-3" PASS;   expect pass "exactly 80% (boundary inclusive)"      bash "$G/g4-tests.sh" "$TMP/p3/work/F" --project "$TMP/p3" --no-build
mk_proj "$TMP/p4" 10 90 "AC-1 AC-3" PASS;        expect fail "AC-2 has no acceptance test"           bash "$G/g4-tests.sh" "$TMP/p4/work/F" --project "$TMP/p4" --no-build
mk_proj "$TMP/p5" 10 90 "AC-1 AC-2 AC-3" "NOT EXECUTED"; expect fail "QA result NOT EXECUTED"       bash "$G/g4-tests.sh" "$TMP/p5/work/F" --project "$TMP/p5" --no-build
mk_proj "$TMP/p7" 10 90 "AC-1 AC-2 AC-3" PASS
printf '<testsuite><testcase name="a" classname="demo.ATest"/></testsuite>\n' > "$TMP/p7/target/surefire-reports/TEST-demo.xml"
expect fail "acceptance tests exist but never executed (green build, 0 acceptance runs)" --reason "acceptance tests were not executed" \
                                                                                                     bash "$G/g4-tests.sh" "$TMP/p7/work/F" --project "$TMP/p7" --no-build
mk_proj "$TMP/p6" 10 90 "AC-1 AC-2 AC-3" PASS; rm "$TMP/p6/target/site/jacoco/jacoco.csv"
expect fail "JaCoCo report missing (fail closed)"                                                    bash "$G/g4-tests.sh" "$TMP/p6/work/F" --project "$TMP/p6" --no-build
expect fail "no pom.xml when building (fail closed)"                                                 bash "$G/g4-tests.sh" "$TMP/p1/work/F" --project "$TMP/p1"

echo; echo "== G5 review gate"
mkdir -p "$TMP/r1" "$TMP/r2" "$TMP/r3" "$TMP/r4" "$TMP/r5"
review "$TMP/r1/review.md" '**APPROVE**' minor;  review "$TMP/r1/security.md" '**APPROVE**' minor
expect pass "both APPROVE, only minor findings"           bash "$G/g5-review.sh" "$TMP/r1"
review "$TMP/r2/review.md" '**APPROVE**' major;  review "$TMP/r2/security.md" '**APPROVE**' minor
expect fail "verdict APPROVE but a major finding (inconsistent verdict not trusted)" bash "$G/g5-review.sh" "$TMP/r2"
review "$TMP/r3/review.md" '**APPROVE**' minor;  review "$TMP/r3/security.md" '**CHANGES REQUESTED**' blocker
expect fail "security CHANGES REQUESTED"                  bash "$G/g5-review.sh" "$TMP/r3"
review "$TMP/r4/review.md" '**APPROVE**' minor
expect fail "security.md missing"                         bash "$G/g5-review.sh" "$TMP/r4"
cp "$ROOT/docs/templates/review-report.md" "$TMP/r5/review.md"; cp "$ROOT/docs/templates/review-report.md" "$TMP/r5/security.md"
expect fail "unedited templates (verdict not set)"        bash "$G/g5-review.sh" "$TMP/r5"

echo; echo "== G3 build gate"
expect fail "no pom.xml (fail closed)"                     bash "$G/g3-build.sh" --project "$TMP/r1"

if [[ ${RUN_MAVEN:-0} == 1 ]]; then
  echo; echo "== Maven end-to-end (throwaway project: JUnit 5 + JaCoCo + Spotless)"
  M="$TMP/mvn"; mkdir -p "$M/src/main/java/demo" "$M/src/test/java/demo/acceptance" "$M/work/F"
  cat > "$M/pom.xml" <<'POM'
<project xmlns="http://maven.apache.org/POM/4.0.0">
  <modelVersion>4.0.0</modelVersion>
  <groupId>demo</groupId><artifactId>gate-fixture</artifactId><version>1</version>
  <properties><maven.compiler.release>17</maven.compiler.release><project.build.sourceEncoding>UTF-8</project.build.sourceEncoding></properties>
  <dependencies>
    <dependency><groupId>org.junit.jupiter</groupId><artifactId>junit-jupiter</artifactId><version>5.11.4</version><scope>test</scope></dependency>
  </dependencies>
  <build><plugins>
    <plugin><artifactId>maven-surefire-plugin</artifactId><version>3.5.2</version></plugin>
    <plugin><groupId>org.jacoco</groupId><artifactId>jacoco-maven-plugin</artifactId><version>0.8.14</version>
      <executions>
        <execution><id>agent</id><goals><goal>prepare-agent</goal></goals></execution>
        <execution><id>report</id><phase>verify</phase><goals><goal>report</goal></goals></execution>
      </executions></plugin>
    <plugin><groupId>com.diffplug.spotless</groupId><artifactId>spotless-maven-plugin</artifactId><version>2.46.1</version>
      <configuration><lineEndings>UNIX</lineEndings><java><googleJavaFormat><version>1.28.0</version></googleJavaFormat></java></configuration></plugin>
  </plugins></build>
</project>
POM
  cat > "$M/src/main/java/demo/Calc.java" <<'J'
package demo;

public final class Calc {
  public int add(int a, int b) {
    return a + b;
  }

  public int sub(int a, int b) {
    return a - b;
  }
}
J
  cat > "$M/src/test/java/demo/acceptance/CalcAcceptanceTest.java" <<'J'
package demo.acceptance;

import static org.junit.jupiter.api.Assertions.assertEquals;

import demo.Calc;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

class CalcAcceptanceTest {
  @Test
  @DisplayName("AC-1: adds")
  void adds() {
    assertEquals(3, new Calc().add(1, 2));
  }

  @Test
  @DisplayName("AC-2: subtracts")
  void subtracts() {
    assertEquals(1, new Calc().sub(3, 2));
  }

  @Test
  @DisplayName("AC-3: adds negatives")
  void addsNegatives() {
    assertEquals(-3, new Calc().add(-1, -2));
  }
}
J
  story "$M/work/F" 3 "yes"; printf '# QA\n\n- **Result:** PASS\n' > "$M/work/F/qa-report.md"
  expect pass "G3 real build: compile + tests + spotless:check" bash "$G/g3-build.sh" --project "$M"
  expect pass "G4 real verify: tests + JaCoCo + traceability"  bash "$G/g4-tests.sh" "$M/work/F" --project "$M"
  printf 'package demo;\npublic final class Calc {\n  public int add(int a, int b) { return a + b; }\n  public int sub(int a, int b) { return a - b; }\n  public int mul(int a, int b) { if (a == 0) { return 0; } int r = 0; for (int i = 0; i < Math.abs(a); i++) { r += b; } return a < 0 ? -r : r; }\n  public int div(int a, int b) { if (b == 0) { throw new ArithmeticException("x"); } return a / b; }\n}\n' > "$M/src/main/java/demo/Calc.java"
  expect fail "G3 rejects unformatted code (spotless:check)" --reason "format violations" bash "$G/g3-build.sh" --project "$M"
  WM="$(cygpath -w "$M" 2>/dev/null || echo "$M")"
  pay="$(node -e 'process.stdout.write(JSON.stringify({hook_event_name:"PostToolUse",tool_name:"Write",cwd:process.argv[1],tool_input:{file_path:process.argv[1]+"\\src\\main\\java\\demo\\Calc.java"}}))' "$WM")"
  before="$(md5sum < "$M/src/main/java/demo/Calc.java")"
  printf '%s' "$pay" | CLAUDE_PROJECT_DIR="$WM" bash "$ROOT/.claude/hooks/format-java.sh"; rc=$?
  after="$(md5sum < "$M/src/main/java/demo/Calc.java")"
  if (( rc == 0 )) && [[ $before != "$after" ]]; then PASS=$((PASS+1)); echo "  [PASS] format-java hook reformatted Calc.java via Spotless (rc=0):"; sed -n '4,8p' "$M/src/main/java/demo/Calc.java" | sed 's/^/         /'
  else FAIL=$((FAIL+1)); echo "  [FAIL] format-java rc=$rc changed=$([[ $before != "$after" ]] && echo yes || echo no)"; fi
  expect fail "G4 after adding untested code: coverage drops below 80%" --reason "line coverage [0-9.]+% < 80%" bash "$G/g4-tests.sh" "$M/work/F" --project "$M"
  printf 'package demo;\npublic final class Broken {\n  public int x( { return 1; }\n}\n' > "$M/src/main/java/demo/Broken.java"
  pay="$(node -e 'process.stdout.write(JSON.stringify({hook_event_name:"PostToolUse",tool_name:"Write",cwd:process.argv[1],tool_input:{file_path:process.argv[1]+"\\src\\main\\java\\demo\\Broken.java"}}))' "$WM")"
  err="$(printf '%s' "$pay" | CLAUDE_PROJECT_DIR="$WM" bash "$ROOT/.claude/hooks/format-java.sh" 2>&1)"; rc=$?
  if (( rc == 2 )) && grep -qiE "error:|illegal|expected" <<< "$err"; then PASS=$((PASS+1)); echo "  [PASS] format-java returns exit 2 with a syntax-error message for Claude:"; echo "$err" | head -2 | sed 's/^/         /'
  else FAIL=$((FAIL+1)); echo "  [FAIL] format-java on syntax error rc=$rc"; fi
fi

echo; echo "RESULT: $PASS passed, $FAIL failed"
(( FAIL == 0 ))
