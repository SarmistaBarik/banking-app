#!/usr/bin/env bash
# Harness test suite for the workflow state machine (scripts/workflow/state.sh, ADR-0009).
# Runs a COPY of scripts/workflow/ inside a throwaway git repository with fake gate scripts whose
# result is controlled per test, so every transition, guard and refusal is exercised offline and
# nothing touches this repository (state.js has no environment overrides by design).
# Usage: bash scripts/tests/test-workflow.sh        Exit 0 = all pass.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
R="$TMP/repo"
PASS=0; FAIL=0

# ---- fixture repository ------------------------------------------------------------------------------
mkdir -p "$R/scripts/workflow" "$R/scripts/gates" "$R/logs" "$R/docs/adr" "$R/work" "$R/.ctl"
cp "$ROOT"/scripts/workflow/state.{sh,js,schema.json} "$R/scripts/workflow/"
for g in g1-story g2-design g3-build g4-tests g5-review; do
  cat > "$R/scripts/gates/$g.sh" <<'EOF'
#!/usr/bin/env bash
n="$(basename "$0" .sh)"; m="$(cat "$(dirname "$0")/../../.ctl/$n" 2>/dev/null || echo pass)"
case $m in
  pass) echo "  [PASS] fake check"; echo "GATE $n: PASS"; exit 0 ;;
  fail) echo "  [FAIL] fake check failed"; echo "GATE $n: FAIL (1 check(s) failed)"; exit 1 ;;
  ne)   echo "  [FAIL] no pom.xml - project not buildable yet"; echo "GATE $n: FAIL (not evaluable - failing closed)"; exit 1 ;;
esac
EOF
done
printf '| Date | Phase / Feature | Actor | Action | Outcome |\n|---|---|---|---|---|\n' > "$R/logs/execution-log.md"
: > "$R/logs/guard-decisions.jsonl"
printf '| # | Title | Status |\n|---|---|---|\n| [0005](0005-old.md) | Old decision | Accepted |\n| [0009](0009-demo.md) | Demo decision | Proposed |\n' > "$R/docs/adr/README.md"
printf '# ADR-0005: Old\n\n- **Status:** Accepted\n' > "$R/docs/adr/0005-old.md"
printf '.ctl/\n' > "$R/.gitignore"
git -C "$R" init -q -b master && git -C "$R" config core.autocrlf false
git -C "$R" -c user.name=t -c user.email=t@t add -A && git -C "$R" -c user.name=t -c user.email=t@t commit -qm init

# ---- helpers ---------------------------------------------------------------------------------------
OUT=""; RC=0
S() { OUT="$(cd "$R" && bash scripts/workflow/state.sh "$@" 2>&1)"; RC=$?; }
# t <expected-rc> <description> [--match <regex>] -- <state.sh args...>
t() {
  local want=$1 desc=$2 match=""; shift 2
  if [[ $1 == --match ]]; then match=$2; shift 2; fi
  [[ $1 == -- ]] && shift
  S "$@"
  if (( RC == want )) && { [[ -z $match ]] || grep -qE "$match" <<< "$OUT"; }; then
    PASS=$((PASS+1)); printf '  [PASS] %s\n' "$desc"
  else
    FAIL=$((FAIL+1)); printf '  [FAIL] %s (rc=%s, want %s%s)\n' "$desc" "$RC" "$want" "${match:+, match /$match/}"
    printf '%s\n' "$OUT" | sed 's/^/         /' | head -8
  fi
}
check() { # description, then a shell condition evaluated in the fixture
  local desc=$1; shift
  if (cd "$R" && eval "$*"); then PASS=$((PASS+1)); printf '  [PASS] %s\n' "$desc"
  else FAIL=$((FAIL+1)); printf '  [FAIL] %s\n         condition: %s\n' "$desc" "$*"; fi
}
gate_mode() { echo "$2" > "$R/.ctl/$1"; }           # gate_mode g3-build fail|pass|ne
field() { node -e 'const s=JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"));
                   console.log(process.argv[2].split(".").reduce((o,k)=>o==null?o:o[k], s))' "$R/$1/state.json" "$2"; }
story() { printf '# %s\n\n- **Author:** Product Owner agent\n- **Status:** Awaiting approval (G1)\n\nstory v%s\n' "$1" "$RANDOM" > "$R/$1/story.md"; }
design() { printf '# design\n\n- **Status:** Awaiting approval (G2)\n\n## 11. New ADRs\n\n%s\n\n## 12. Risks\n' "${2:-None}" > "$R/$1/design.md"; }
write() { echo "content $RANDOM" > "$R/$1/$2"; }
F=work/FEAT-001-demo; D=work/DRYRUN-001-trial

echo "== prerequisites and creation"
NONODE="$(printf '%s' "$PATH" | tr ':' '\n' | while IFS= read -r d; do [[ -n $d && ( -e "$d/node" || -e "$d/node.exe" ) ]] || printf '%s:' "$d"; done)"
OUT="$(cd "$R" && PATH="$NONODE" bash scripts/workflow/state.sh list 2>&1)"; RC=$?
if (( RC == 3 )) && [[ $OUT == *Node.js* ]]; then PASS=$((PASS+1)); echo "  [PASS] without Node.js: refuses (exit 3), fail closed"
else FAIL=$((FAIL+1)); echo "  [FAIL] without Node.js: rc=$RC $OUT"; fi
t 2 "unknown command is a usage error"                                   -- frobnicate
t 2 "bad slug rejected"                                                  -- create --id FEAT-001 --slug "Bad Slug" --title x --request y
t 1 "normal feature refused while not on its feature branch" --match "git switch -c feature/FEAT-001-demo" \
                                                                         -- create --id FEAT-001 --slug demo --title Demo --request "demo request"
git -C "$R" switch -qc feature/FEAT-001-demo
t 0 "create on the feature branch"                                       -- create --id FEAT-001 --slug demo --title Demo --request "demo request"
t 1 "duplicate feature ID refused"                                       -- create --id FEAT-001 --slug other --title x --request y
t 0 "next-id suggests FEAT-002" --match "NEXT_ID: FEAT-002"              -- next-id
t 0 "show: next step is delegating to the product-owner" --match "delegate to product-owner" -- show $F
check "state.json has inject-state's top-level fields (feature, stage, loop)" '[[ $(field $F feature) == FEAT-001 && $(field $F stage) == requirements && $(field $F loop) == 0 ]]'
check "feature log.md created"                                           "grep -q 'none → requirements' $F/log.md"
check "execution-log row appended"                                       "grep -q '| FEAT-001 | Orchestrator | created' logs/execution-log.md"

echo; echo "== requirements and G1"
t 1 "gate refused at an agent stage"                                     -- gate $F
t 1 "wrong agent refused (no substitution)" --match "Never substitute"   -- agent-result $F --agent software-engineer --status DONE
t 2 "status not in the agent's vocabulary"                               -- agent-result $F --agent product-owner --status APPROVE
t 1 "DONE without story.md written is refused" --match "not written during this stage" -- agent-result $F --agent product-owner --status DONE
t 1 "human approval refused before G1 pre-check"                         -- approve $F --evidence "yes"
story $F; gate_mode g1-story fail
t 0 "PO DONE with story written → g1_check" --match "g1_check"           -- agent-result $F --agent product-owner --status DONE
t 0 "G1 pre-check FAIL → back to requirements" --match "STAGE: requirements" -- gate $F
check "G1 pre-check failures are not capped fix loops"                   '[[ $(field $F loops.G3) == 0 && $(field $F loop) == 0 ]]'
t 1 "stale story.md (not rewritten this stage) is refused" --match "not written during this stage" -- agent-result $F --agent product-owner --status DONE
story $F; gate_mode g1-story pass
t 0 "PO DONE again"                                                      -- agent-result $F --agent product-owner --status DONE
t 0 "G1 pre-check PASS → waiting for the human" --match "g1_human \[waiting_human\]" -- gate $F
check "gate output saved under gates/"                                   "ls $F/gates/G1-2.txt >/dev/null"
t 1 "gate cannot be re-run while waiting for the human"                  -- gate $F
t 2 "approval without the human's evidence is a usage error"             -- approve $F
t 0 "human rejects → requirements"                                       -- reject $F --evidence "Add an AC for zero amounts"
check "story Status line records the rejection"                          "grep -q 'Status:\*\* Changes requested (G1' $F/story.md"
story $F; S agent-result $F --agent product-owner --status DONE; S gate $F
t 0 "human approves → design" --match "COMMIT: docs\(FEAT-001\): requirements \(G1 approved\)" -- approve $F --evidence "Approved, go ahead"
check "story Status line records the approval"                           "grep -q 'Status:\*\* Approved (G1' $F/story.md"
check "approval stores the sha256 of the approved story.md"               "[[ \$(node -e 'const s=require(\"./$F/state.json\");console.log(s.gates.G1.approval.artifacts[\"$F/story.md\"])') == \$(tr -d '\\r' < $F/story.md | sha256sum | cut -c1-64) ]]"
check "approval evidence is verbatim"                                    "grep -q 'Approved, go ahead' $F/state.json"

echo; echo "== approval integrity"
echo "sneaky edit" >> "$R/$F/story.md"
t 1 "story changed after G1 approval → everything refused" --match "invalidated" -- agent-result $F --agent principal-engineer --status DONE
t 0 "show warns about the invalidated approval" --match "WARNING: human approval G1 is invalidated" -- show $F
t 0 "human reopens G1 → requirements, approvals cleared"                 -- reopen $F --gate G1 --evidence "re-approve after edit"
check "reopen also withdraws the story's Approved status line"           "grep -q 'Status:\*\* Changes requested (G1 reopened' $F/story.md"
check "G1 approval cleared"                                              '[[ $(field $F gates.G1.approval) == null ]]'
story $F; S agent-result $F --agent product-owner --status DONE; S gate $F; S approve $F --evidence "approved again"
check "back at design after re-approval"                                 '[[ $(field $F stage) == design ]]'

echo; echo "== design and G2"
design $F "ADR-0009 Demo decision (follows the accepted ADR-0005)"
t 0 "PE DONE → g2_check"                                                 -- agent-result $F --agent principal-engineer --status DONE
t 0 "G2 pre-check PASS → waiting for the human"                          -- gate $F
t 1 "approval refused: design lists ADR-0009 but the file is missing" --match "ADR-0009" -- approve $F --evidence "ok"
printf '# ADR-0009: Demo\n\n- **Status:** Proposed\n- **Date:** x\n' > "$R/docs/adr/0009-demo.md"
t 0 "human approves design → implementation, ADR accepted" --match "ADR-0009 → Accepted" -- approve $F --evidence "design approved"
check "ADR status line flipped to Accepted"                              "grep -q 'Status:\*\* Accepted (.*G2 of FEAT-001)' docs/adr/0009-demo.md"
check "ADR index row flipped to Accepted"                                "grep -q '| \[0009\](0009-demo.md) | Demo decision | Accepted |' docs/adr/README.md"
check "G2 approval hashes design.md and the ADR"                         "grep -q 'docs/adr/0009-demo.md' $F/state.json"
check "an already-accepted ADR mentioned in 'New ADRs' is not hashed"    "! grep -q 'docs/adr/0005-old.md' $F/state.json && grep -q 'Status:\*\* Accepted$' docs/adr/0005-old.md"
t 0 "human reopens G2 → design; ADR-0009 back to Proposed" --match "ADR-0009 → back to Proposed" -- reopen $F --gate G2 --evidence "rethink the design"
check "reopened ADR file is Proposed again"                              "grep -q 'Status:\*\* Proposed$' docs/adr/0009-demo.md"
check "reopened ADR index row is Proposed again"                         "grep -q '| \[0009\](0009-demo.md) | Demo decision | Proposed |' docs/adr/README.md"
check "design Status line records the reopen"                            "grep -q 'Status:\*\* Changes requested (G2 reopened' $F/design.md"
check "the other ADR (0005) is untouched"                                "grep -q 'Status:\*\* Accepted$' docs/adr/0005-old.md && grep -q '| \[0005\](0005-old.md) | Old decision | Accepted |' docs/adr/README.md"
design $F "ADR-0009 Demo decision (follows the accepted ADR-0005)"; S agent-result $F --agent principal-engineer --status DONE; S gate $F
t 0 "re-approved design accepts ADR-0009 again" --match "ADR-0009 → Accepted" -- approve $F --evidence "revised design approved"

echo; echo "== implementation, G3 fix loops and escalation"
t 1 "SE DONE without implementation-notes.md refused" --match "implementation-notes.md was not written" -- agent-result $F --agent software-engineer --status DONE
write $F implementation-notes.md; gate_mode g3-build fail
t 0 "SE DONE → g3"                                                       -- agent-result $F --agent software-engineer --status DONE
for i in 1 2 3; do
  t 0 "G3 FAIL #$i → implementation, fix loop $i/3" --match "fix loop $i/3" -- gate $F
  write $F implementation-notes.md; S agent-result $F --agent software-engineer --status DONE
done
check "top-level loop = 3 (shown by inject-state)"                       '[[ $(field $F loop) == 3 && $(field $F active_loop) == G3 ]]'
t 0 "4th G3 FAIL → escalated, not a 4th loop" --match "ESCALATED: G3 failed again after 3 fix loop" -- gate $F
check "no 4th send-back happened"                                        '[[ $(field $F loops.G3) == 3 && $(field $F stage) == g3 ]]'
t 1 "gate refused while escalated"                                       -- gate $F
t 1 "resume cannot skip forward past a gate"                             -- resume $F --to review --evidence "skip it"
t 2 "resume requires the human decision as evidence"                     -- resume $F --to implementation
t 0 "human resumes with one extra loop granted"                          -- resume $F --to implementation --evidence "one more try" --grant G3=1
check "escalation records the human decision"                            "grep -q 'one more try' $F/state.json"
write $F implementation-notes.md; S agent-result $F --agent software-engineer --status DONE; gate_mode g3-build pass
t 0 "G3 PASS (no QA run yet) → acceptance" --match "STAGE: acceptance" -- gate $F
check "G3 loop closed: top-level loop back to 0"                         '[[ $(field $F loop) == 0 && $(field $F active_loop) == null ]]'

echo; echo "== acceptance, G4 routing"
write $F qa-report.md; gate_mode g4-tests fail
t 0 "QA PASS → g4"                                                       -- agent-result $F --agent qa-engineer --status PASS
t 0 "G4 FAIL → fix_required (owner must be decided)" --match "fix_required" -- gate $F
t 2 "route to a non-owner stage refused"                                 -- route $F --to review
t 0 "route to acceptance → fix loop 1/3 (G4)" --match "fix loop 1/3 \(G4\)" -- route $F --to acceptance
write $F qa-report.md; S agent-result $F --agent qa-engineer --status PASS; gate_mode g4-tests pass
t 0 "G4 PASS → review, changes.diff written" --match "DIFF: work/FEAT-001-demo/changes.diff" -- gate $F
check "changes.diff exists"                                              "[[ -s $F/changes.diff ]]"

echo; echo "== review (parallel) and G5"
write $F review.md
t 0 "code-reviewer alone does not finish the stage" --match "still needed in review: security-reviewer" -- agent-result $F --agent code-reviewer --status APPROVE
write $F security.md
t 0 "both reviewers done → g5" --match "STAGE: g5"                       -- agent-result $F --agent security-reviewer --status "CHANGES REQUESTED"
gate_mode g5-review fail
t 0 "G5 FAIL → implementation (fix loop 1/3, G5)" --match "fix loop 1/3 \(G5\)" -- gate $F
write $F implementation-notes.md; S agent-result $F --agent software-engineer --status DONE
t 0 "after a G5 fix: G3 PASS → g4 (QA already ran)" --match "STAGE: g4" -- gate $F
check "commit subject names the fix loop (no repeated identical subjects)" "grep -q 'COMMIT: feat(FEAT-001): implementation (G3 passed, G5 fix loop 1)' <<< \"\$OUT\""
check "G5 loop still shown as active during the re-check"                '[[ $(field $F active_loop) == G5 && $(field $F loop) == 1 ]]'
S gate $F; write $F review.md; write $F security.md
S agent-result $F --agent code-reviewer --status APPROVE; S agent-result $F --agent security-reviewer --status APPROVE; gate_mode g5-review pass
t 0 "G5 PASS → pr_open, commit suggested" --match "COMMIT: docs\(FEAT-001\): reviews" -- gate $F

echo; echo "== PR and G6"
t 2 "pr without a URL refused"                                           -- pr $F --evidence "push ok"
t 1 "merged refused before a PR exists"                                  -- merged $F --evidence "x"
t 0 "pr recorded with the human's approval → g6_human"                   -- pr $F --url https://github.com/o/r/pull/1 --number 1 --evidence "yes, push and open the PR"
t 0 "merge verified → done"                                              -- merged $F --evidence "gh pr view 1: MERGED"
t 1 "no transitions after done"                                          -- escalate $F --reason x

echo; echo "== branch, tampering and corruption guards"
git -C "$R" switch -qc feature/FEAT-002-x
S create --id FEAT-002 --slug x --title X --request "r"; git -C "$R" switch -q master
t 1 "command refused on the wrong branch" --match "git switch feature/FEAT-002-x" -- escalate work/FEAT-002-x --reason x
git -C "$R" switch -q feature/FEAT-002-x
node -e 'const f=process.argv[1],s=JSON.parse(require("fs").readFileSync(f,"utf8"));s.stage="g5";require("fs").writeFileSync(f,JSON.stringify(s))' "$R/work/FEAT-002-x/state.json"
t 1 "hand-edited state that skips G1/G2 is refused" --match "no human approval is recorded" -- gate work/FEAT-002-x
node -e 'const f=process.argv[1],s=JSON.parse(require("fs").readFileSync(f,"utf8"));s.stage="deploy";require("fs").writeFileSync(f,JSON.stringify(s))' "$R/work/FEAT-002-x/state.json"
t 3 "schema violation → INVALID STATE (exit 3)" --match "violates the schema" -- validate work/FEAT-002-x
echo '{ not json' > "$R/work/FEAT-002-x/state.json"
t 3 "unparseable state.json → INVALID STATE"                             -- show work/FEAT-002-x
t 1 "a path outside work/ is not accepted"                               -- show scripts/workflow

echo; echo "== dry-run mode and agent outcomes"
t 0 "dry-run feature needs no branch"                                    -- create --id DRYRUN-001 --slug trial --title Trial --request "dry run"
check "dry-run has no branch"                                            '[[ $(field $D branch) == null && $(field $D mode) == dry-run ]]'
t 0 "PARTIAL once → re-brief" --match "re-brief product-owner once"     -- agent-result $D --agent product-owner --status PARTIAL
t 0 "PARTIAL twice → escalated" --match "PARTIAL twice"                  -- agent-result $D --agent product-owner --status PARTIAL
S resume $D --evidence "continue"
t 0 "BLOCKED → escalated" --match "ESCALATED: product-owner returned BLOCKED" -- agent-result $D --agent product-owner --status BLOCKED
S resume $D --evidence "continue"
t 0 "missing return block → escalated" --match "MISSING_RETURN_BLOCK"    -- agent-result $D --agent product-owner --status MISSING_RETURN_BLOCK
S resume $D --evidence "continue"
printf '{"ts":"%s","hook":"guard-files","decision":"deny","agent":"product-owner","tool":"Write","target":"x","reason":"y"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$R/logs/guard-decisions.jsonl"
story $D
t 0 "guard blocks during the stage are counted from the hook log" --match "guard blocks during stage: 1" -- agent-result $D --agent product-owner --status DONE
S gate $D
t 0 "dry-run approval: no commit" --match "COMMIT: none \(dry-run\)"    -- approve $D --evidence "ok"
design $D; touch "$R/$D/design.md"
t 0 "PE story issue → requirements, G1 approval withdrawn" --match "STAGE: requirements" -- agent-result $D --agent principal-engineer --status DONE --story-issue --summary "BR-2 contradicts AC-3"
check "G1 approval withdrawn after the story issue"                      '[[ $(field $D gates.G1.approval) == null ]]'
story $D; S agent-result $D --agent product-owner --status DONE; S gate $D; S approve $D --evidence ok
design $D; S agent-result $D --agent principal-engineer --status DONE; gate_mode g2-design fail
t 0 "G2 pre-check FAIL → back to design"  --match "STAGE: design"        -- gate $D
gate_mode g2-design pass; design $D; S agent-result $D --agent principal-engineer --status DONE; S gate $D; S approve $D --evidence ok
write $D implementation-notes.md
t 0 "SE design issue → escalated" --match "DESIGN ISSUES"                -- agent-result $D --agent software-engineer --status DONE --design-issue
S resume $D --evidence "design is fine, continue"; write $D implementation-notes.md; S agent-result $D --agent software-engineer --status DONE
gate_mode g3-build ne
t 0 "not-evaluable gate → escalated without using a fix loop" --match "not evaluable" -- gate $D
check "not-evaluable consumed no loop"                                   '[[ $(field $D loops.G3) == 0 && $(field $D gates.G3.result) == not_evaluable ]]'
t 0 "abandon with the human's decision"                                  -- abandon $D --evidence "dry run finished"
t 1 "no transitions after abandon"                                       -- resume $D --evidence x

echo; echo "== logs"
check "dry runs leave the tracked execution log untouched (tree stays clean)" "! grep -q 'DRYRUN-001' logs/execution-log.md && grep -q 'abandoned' $D/log.md"
check "every transition is in the execution log"                         "[[ \$(grep -c '| FEAT-001 |' logs/execution-log.md) -ge 40 ]]"
check "human decisions are attributed to the human"                      "grep -q '| FEAT-001 | \*\*Human\*\* | approved' logs/execution-log.md"

echo; echo "RESULT: $PASS passed, $FAIL failed"
(( FAIL == 0 ))
