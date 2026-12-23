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
  crash) no_such_command_in_gate; exit 127 ;;
  exit2) echo "  [FAIL] fake syntax error"; exit 2 ;;
esac
EOF
done
printf '| Date | Phase / Feature | Actor | Action | Outcome |\n|---|---|---|---|---|\n' > "$R/logs/execution-log.md"
: > "$R/logs/guard-decisions.jsonl"
printf '| # | Title | Status |\n|---|---|---|\n| [0005](0005-old.md) | Old decision | Accepted |\n| [0009](0009-demo.md) | Demo decision | Proposed |\n' > "$R/docs/adr/README.md"
printf '# ADR-0005: Old\n\n- **Status:** Accepted\n' > "$R/docs/adr/0005-old.md"
printf '.ctl/\nwork/DRYRUN-*/\nwork/*/.state.lock\n' > "$R/.gitignore"
git -C "$R" init -q -b master && git -C "$R" config core.autocrlf false
git -C "$R" config user.name t && git -C "$R" config user.email t@t
git -C "$R" add -A && git -C "$R" commit -qm init
git init -q --bare "$TMP/origin.git"          # stands in for GitHub: PR merges are commits on its master
git -C "$R" remote add origin "$TMP/origin.git" && git -C "$R" push -q origin master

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
PRS=https://github.com/o/r/pull; PRN=0
commit() { git -C "$R" add -A && git -C "$R" commit -qm "${1:-stage}"; }
push() { git -C "$R" push -q origin HEAD; }
commit_push() { commit "$@"; push; }
open_pr() { commit_push; PRN=$((PRN+1)); S pr "$1" --url "$PRS/$PRN"; }
human_merge() { # [squash]: what the human's merge button does to origin/master with the pushed current branch
  local base head c; git -C "$R" fetch -q origin
  base="$(git -C "$R" rev-parse origin/master)"; head="$(git -C "$R" rev-parse "origin/$(git -C "$R" symbolic-ref --short HEAD)")"
  if [[ ${1:-} == squash ]]; then c="$(git -C "$R" commit-tree "$head^{tree}" -p "$base" -m squash)"
  else c="$(git -C "$R" commit-tree "$head^{tree}" -p "$base" -p "$head" -m merge)"; fi
  git -C "$R" push -q origin "+$c:refs/heads/master"
}
merge_pr() { open_pr "$1"; human_merge; S merged "$1" --evidence "merged it"; }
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
t 0 "G1 pre-check PASS → requirements PR to open" --match "STAGE: g1_pr \[active\]" -- gate $F
check "the gate asks for the commit the PR needs"                        "grep -q 'COMMIT: docs(FEAT-001): requirements (G1 check passed)' <<< \"\$OUT\""
check "gate output saved under gates/"                                   "ls $F/gates/G1-2.txt >/dev/null"
t 1 "gate cannot be re-run while a PR is due"                            -- gate $F
t 2 "pr without a GitHub PR URL refused"                                 -- pr $F --url https://example.com/x
t 1 "requirements PR refused without a linked GitHub Issue" --match "no GitHub Issue is recorded" -- pr $F --url $PRS/1
t 2 "issue needs a number"                                               -- issue $F --number abc
t 0 "GitHub Issue linked" --match "ISSUES: #11"                          -- issue $F --number 11
t 1 "PR refused while the story is uncommitted" --match "uncommitted changes" -- pr $F --url $PRS/1
commit
t 1 "PR refused while the branch is not pushed" --match "Push the branch first" -- pr $F --url $PRS/1
push
t 0 "requirements PR recorded → waiting for the human" --match "g1_human \[waiting_human\]" -- pr $F --url $PRS/1; PRN=1
t 0 "show: who, what and why it is waiting" --match "BLOCKED: waiting for the human to merge $PRS/1" -- show $F
check "show: the owner is the human, issue and PR are listed"            "grep -q 'OWNER: the human' <<< \"\$OUT\" && grep -q 'ISSUES: #11' <<< \"\$OUT\" && grep -q 'PRS: $PRS/1 (open)' <<< \"\$OUT\""
t 1 "PE cannot start before the requirements PR is merged"               -- agent-result $F --agent principal-engineer --status DONE
t 1 "a chat approval does not pass G1" --match "approval is the human's merge" -- approve $F --evidence "looks good"
t 1 "claiming a merge that did not happen is refused" --match "is not merged into master yet" -- merged $F --evidence "merged"
t 2 "feedback must be quoted"                                            -- changes-requested $F
t 0 "human requests changes on the PR → requirements"                    -- changes-requested $F --evidence "Add an AC for zero amounts"
check "story Status line records the feedback"                           "grep -q 'Status:\*\* Changes requested (G1' $F/story.md"
t 0 "show: pending feedback, and the BA owns the next step" --match "FEEDBACK: to address: Add an AC for zero amounts" -- show $F
check "show: owner is the Business Analyst"                              "grep -q 'OWNER: Business Analyst (product-owner)' <<< \"\$OUT\""
story $F; S agent-result $F --agent product-owner --status DONE; S gate $F; commit_push
t 1 "a second PR for the same stage is refused" --match "Update that PR" -- pr $F --url $PRS/2
t 0 "the revision updates the same PR" --match "g1_human"                -- pr $F --url $PRS/1
check "feedback cleared once the PR is updated"                          '[[ $(field $F feedback) == null ]]'
human_merge
t 2 "merged needs the human's words"                                     -- merged $F
t 0 "human merged → design; approval commit suggested" --match "COMMIT: docs\(FEAT-001\): record G1 approval \(PR 1 merged\)" -- merged $F --evidence "Approved, go ahead"
check "the merged PR is kept with its merge commit"                      "[[ \$(node -e 'const p=require(\"./$F/state.json\").prs[0];console.log(p.gate,p.number,p.merge_commit)') == \"G1 1 \$(git rev-parse origin/master)\" ]]"
check "the branch now contains the merge"                                "git merge-base --is-ancestor origin/master HEAD"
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
story $F; S agent-result $F --agent product-owner --status DONE; S gate $F; commit_push
t 1 "an already merged PR cannot be reused" --match "already merged"    -- pr $F --url $PRS/1
merge_pr $F
check "back at design after re-approval"                                 '[[ $(field $F stage) == design ]]'

echo; echo "== design and G2"
design $F "ADR-0009 Demo decision (follows the accepted ADR-0005)"
t 0 "PE DONE → g2_check"                                                 -- agent-result $F --agent principal-engineer --status DONE
t 0 "G2 pre-check PASS → architecture PR to open" --match "STAGE: g2_pr" -- gate $F
commit_push
t 1 "PR refused: design lists ADR-0009 but the file is missing" --match "ADR-0009" -- pr $F --url $PRS/3
printf '# ADR-0009: Demo\n\n- **Status:** Proposed\n- **Date:** x\n' > "$R/docs/adr/0009-demo.md"
open_pr $F
t 1 "Developer cannot start before the architecture PR is merged"        -- agent-result $F --agent software-engineer --status DONE
human_merge squash
t 1 "a squash merge is not accepted as proof, with the reason" --match "Create a merge commit" -- merged $F --evidence "merged"
git -C "$R" push -q origin "+refs/remotes/origin/master^:refs/heads/master"; git -C "$R" fetch -q origin; human_merge
t 0 "human merged the design → implementation, ADR accepted" --match "ADR-0009 → Accepted" -- merged $F --evidence "design approved"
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
mkdir -p "$R/src"; echo x > "$R/src/early.txt"; open_pr $F
check "a design PR that also carries code warns the human"               "grep -q 'WARNING: this G2 PR also contains code' <<< \"\$OUT\""
human_merge
t 0 "re-approved design accepts ADR-0009 again" --match "ADR-0009 → Accepted" -- merged $F --evidence "revised design approved"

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
t 0 "G4 PASS → implementation PR to open" --match "STAGE: pr_open"       -- gate $F
commit_push; PRN=$((PRN+1)); IMPL=$PRS/$PRN
t 0 "implementation PR recorded → review, changes.diff written" --match "DIFF: work/FEAT-001-demo/changes.diff" -- pr $F --url $IMPL
check "changes.diff exists"                                              "[[ -s $F/changes.diff ]]"

echo; echo "== review (parallel) and G5"
t 1 "merge is not accepted before the review is finished"                -- merged $F --evidence "merged"
t 1 "code-reviewer no longer owns the review"                            -- agent-result $F --agent code-reviewer --status APPROVE
t 1 "PE verdict without review.md is refused" --match "review.md was not written" -- agent-result $F --agent principal-engineer --status APPROVE
write $F review.md
t 2 "PE must answer a review with a verdict, not DONE"                   -- agent-result $F --agent principal-engineer --status DONE
t 0 "PE review alone does not finish the stage" --match "still needed in review: security-reviewer" -- agent-result $F --agent principal-engineer --status APPROVE
write $F security.md
t 0 "both reviewers done → g5" --match "STAGE: g5"                       -- agent-result $F --agent security-reviewer --status "CHANGES REQUESTED"
gate_mode g5-review fail
t 0 "G5 FAIL → implementation (fix loop 1/3, G5)" --match "fix loop 1/3 \(G5\)" -- gate $F
write $F implementation-notes.md; S agent-result $F --agent software-engineer --status DONE
t 0 "after a G5 fix: G3 PASS → g4 (QA already ran)" --match "STAGE: g4" -- gate $F
check "commit subject names the fix loop (no repeated identical subjects)" "grep -q 'COMMIT: feat(FEAT-001): implementation (G3 passed, G5 fix loop 1)' <<< \"\$OUT\""
check "G5 loop still shown as active during the re-check"                '[[ $(field $F active_loop) == G5 && $(field $F loop) == 1 ]]'
reviews_pass() { # from g4: same PR updated, both reviewers approve, G5 passes
  S gate $F; commit_push; S pr $F --url $IMPL; write $F review.md; write $F security.md
  S agent-result $F --agent principal-engineer --status APPROVE; S agent-result $F --agent security-reviewer --status APPROVE
}
reviews_pass; gate_mode g5-review pass
check "fixes went to the same implementation PR"                         "[[ \$(field $F pr.url) == $IMPL && \$(field $F stage) == g5 ]]"
t 0 "G5 PASS → the human's final review" --match "STAGE: g6_human \[waiting_human\]" -- gate $F

echo; echo "== final human approval (G6)"
t 1 "PE approval does not complete the feature" --match "is not merged"  -- merged $F --evidence "PE approved"
t 0 "human feedback → Developer" --match "STAGE: implementation"         -- changes-requested $F --evidence "Rename the method"
check "G3-G5 must pass again"                                            '[[ $(field $F gates.G5.result) == pending ]]'
write $F implementation-notes.md; S agent-result $F --agent software-engineer --status DONE; S gate $F; reviews_pass; S gate $F
commit; human_merge
t 1 "merged without the latest local commits (reviews not pushed) is refused" --match "without the latest local commits" -- merged $F --evidence "merged"
push; human_merge
t 0 "merge verified → done" --match "COMMIT: docs\(FEAT-001\): record G6 approval" -- merged $F --evidence "merged it"
check "three stages, each with its merged PR"                            "[[ \$(node -e 'console.log([...new Set(require(\"./$F/state.json\").prs.map(p=>p.gate))].join())') == G1,G2,G6 ]]"
t 1 "no transitions after done"                                          -- escalate $F --reason x
commit; git -C "$R" push -q origin HEAD:master; git -C "$R" fetch -q origin master:master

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

echo; echo "== Phase 4 review fixes: ADR scope (M5), gate contract (M3), grants (C1), review diff (M1), lock (M2)"
for g in g1-story g2-design g3-build g4-tests g5-review; do gate_mode $g pass; done
git -C "$R" switch -qc feature/FEAT-003-fix master
S create --id FEAT-003 --slug fix --title Fix --request "review fixes"; F3=work/FEAT-003-fix
printf '# ADR-0010: Context\n\n- **Status:** Proposed\n' > "$R/docs/adr/0010-ctx.md"
printf '# ADR-0012: New\n\n- **Status:** Proposed\n' > "$R/docs/adr/0012-new.md"
S issue $F3 --number 31
story $F3; S agent-result $F3 --agent product-owner --status DONE; S gate $F3; merge_pr $F3
design $F3 "$(printf 'ADR-0012 New thing (attached, status Proposed)\nThis also relates to ADR-0010, which stays open.')"
S agent-result $F3 --agent principal-engineer --status DONE; S gate $F3; open_pr $F3; human_merge
t 0 "M5: G2 accepts the ADR the design declares" --match "ADR-0012 → Accepted" -- merged $F3 --evidence ok
check "M5: an ADR only mentioned in a sentence stays Proposed and is not hashed" "grep -q 'Status:\*\* Proposed$' docs/adr/0010-ctx.md && ! grep -q '0010-ctx.md' $F3/state.json"

mkdir -p "$R/src/main"; echo 'class Committed {}' > "$R/src/main/Committed.java"; echo 'class App {}' > "$R/src/main/App.java"
write $F3 implementation-notes.md; S agent-result $F3 --agent software-engineer --status DONE
gate_mode g3-build crash
t 0 "M3: a crashing gate (exit 127) escalates as not evaluable" --match "not evaluable: gate script exited 127" -- gate $F3
check "M3: the crash used no fix loop and was not sent to the agent" '[[ $(field $F3 loops.G3) == 0 && $(field $F3 gates.G3.result) == not_evaluable && $(field $F3 status) == escalated && $(field $F3 stage) == g3 ]]'
t 2 "C1: a grant above 3 loops is refused" --match "grant 1 to 3"   -- resume $F3 --evidence "x" --grant G3=500
t 2 "C1: a zero grant is refused"                                    -- resume $F3 --evidence "x" --grant G3=0
check "C1: refused grants changed nothing"                           '[[ $(field $F3 loop_grants.G3) == 0 ]]'
gate_mode g3-build exit2; S resume $F3 --evidence "gate fixed"
t 0 "M3: exit 2 is outside the gate contract → not evaluable" --match "exited 2, outside the gate contract" -- gate $F3
gate_mode g3-build pass; S resume $F3 --evidence "gate fixed again"
t 0 "G3 PASS after the harness fix → acceptance" --match "STAGE: acceptance" -- gate $F3
commit "feat(FEAT-003): implementation"
echo 'class App { int uncommitted; }' > "$R/src/main/App.java"
mkdir -p "$R/src/test/acceptance"; echo 'class FixAcceptanceTest {}' > "$R/src/test/acceptance/FixAcceptanceTest.java"
write $F3 qa-report.md; S agent-result $F3 --agent qa-engineer --status PASS
S gate $F3; PRN=$((PRN+1))
t 1 "M1: the PR is refused while QA's work is uncommitted" --match "FixAcceptanceTest|src/test" -- pr $F3 --url $PRS/$PRN
commit_push
t 0 "implementation PR → review"                                     -- pr $F3 --url $PRS/$PRN
check "M1: changes.diff has the acceptance test's content"            "grep -q '^+class FixAcceptanceTest' $F3/changes.diff"
check "M1: changes.diff has later edits to tracked files"             "grep -q '^+class App { int uncommitted; }' $F3/changes.diff"
check "changes.diff leaves out what the earlier PRs already merged"   "! grep -q 'ADR-0010: Context' $F3/changes.diff"
check "M1: changes.diff has committed changes since the base"         "grep -q '^+class Committed' $F3/changes.diff"
check "M1: workflow bookkeeping (feature folder, logs/) is left out"  "! grep -qE '^diff --git a/($F3|logs)/' $F3/changes.diff"

write $F3 review.md; write $F3 security.md
(cd "$R" && { bash scripts/workflow/state.sh agent-result $F3 --agent principal-engineer --status APPROVE >/dev/null 2>&1 &
              bash scripts/workflow/state.sh agent-result $F3 --agent security-reviewer --status APPROVE >/dev/null 2>&1 &
              bash scripts/workflow/state.sh agent-result $F3 --agent principal-engineer --status APPROVE >/dev/null 2>&1 & wait; })
check "M2: parallel reviewer results are all kept (no lost update) → g5" '[[ $(field $F3 stage) == g5 && $(node -e "console.log(require(\"./$F3/state.json\").runs.filter(r=>r.stage===\"review\").length)") -ge 2 ]]'
check "M2: no lock or temp file left behind"                         "[[ ! -e $F3/.state.lock ]] && ! ls $F3/state.json.*.tmp >/dev/null 2>&1"
echo "999999 2026-01-01T00:00:00Z" > "$R/$F3/.state.lock"
t 0 "M2: a lock left by a crashed process (dead PID) is cleared"    -- escalate $F3 --reason "lock test"
node -e 'require("fs").writeFileSync(process.argv[1], process.pid + " held\n"); setTimeout(() => {}, 30000)' "$R/$F3/.state.lock" & HOLDER=$!
sleep 1
t 1 "M2: while another command holds the lock, a command waits, then is refused" --match "still running" -- resume $F3 --evidence "continue"
kill $HOLDER 2>/dev/null; wait $HOLDER 2>/dev/null; rm -f "$R/$F3/.state.lock"
t 0 "M2: works again once the lock is released"                     -- resume $F3 --evidence "continue"
human_merge; S gate $F3; commit_push   # the human merged before the review was finished
t 1 "PR merged early: the review reports are not in it, so not done" --match "without the latest local commits" -- merged $F3 --evidence "merged"
S escalate $F3 --reason "PR merged before the review was finished"; S resume $F3 --to pr_open --evidence "open a follow-up PR"
t 0 "PR merged early: a follow-up PR is accepted and reviewed"      -- pr $F3 --url $PRS/99

printf '# ADR-0013: Dry\n\n- **Status:** Proposed\n' > "$R/docs/adr/0013-dry.md"
S create --id DRYRUN-002 --slug adr --title A --request r; D2=work/DRYRUN-002-adr
story $D2; S agent-result $D2 --agent product-owner --status DONE; S gate $D2; S approve $D2 --evidence ok
design $D2 "ADR-0013 Dry decision"; S agent-result $D2 --agent principal-engineer --status DONE; S gate $D2
t 0 "M5: dry-run G2 approval never changes tracked ADR files" --match "ADR-0013 stays Proposed" -- approve $D2 --evidence ok
check "M5: the dry-run ADR is still Proposed in file and index"      "grep -q 'Status:\*\* Proposed$' docs/adr/0013-dry.md"
echo 'class Untracked {}' > "$R/src/main/Untracked.java"
write $D2 implementation-notes.md; S agent-result $D2 --agent software-engineer --status DONE; S gate $D2
write $D2 qa-report.md; S agent-result $D2 --agent qa-engineer --status PASS
t 0 "dry run goes from G4 to review without a PR" --match "STAGE: review" -- gate $D2
check "M1: a dry run's changes.diff has untracked files"             "grep -q '^+class Untracked' $D2/changes.diff"
write $D2 review.md; write $D2 security.md
S agent-result $D2 --agent principal-engineer --status APPROVE; S agent-result $D2 --agent security-reviewer --status APPROVE
t 0 "dry run ends after G5" --match "STAGE: done"                    -- gate $D2

echo; echo "== logs"
check "dry runs leave the tracked execution log untouched (tree stays clean)" "! grep -q 'DRYRUN-001' logs/execution-log.md && grep -q 'abandoned' $D/log.md"
check "every transition is in the execution log"                         "[[ \$(grep -c '| FEAT-001 |' logs/execution-log.md) -ge 40 ]]"
check "human decisions are attributed to the human"                      "grep -q '| FEAT-001 | \*\*Human\*\* | approved' logs/execution-log.md"

echo; echo "RESULT: $PASS passed, $FAIL failed"
(( FAIL == 0 ))
