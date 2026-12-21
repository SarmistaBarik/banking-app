TO:        qa-engineer
FEATURE:   FEAT-001 Check balance
STAGE:     Fix (G4 loop 2/3)

INPUTS:    work/FEAT-001-balance/gates/G4-2.txt · work/FEAT-001-balance/qa-report.md · work/FEAT-001-balance/implementation-notes.md
           (D-1 fix: UnknownHealthPathFilter) · src/
TASK:      The SE fixed D-1. Re-run ./mvnw -B -ntp verify, re-verify D-1 and update the QA report. Change tests only if a
           test itself is wrong.
OUTPUTS:   work/FEAT-001-balance/qa-report.md (Result line exactly "- **Result:** PASS" or "- **Result:** FAIL", nothing after it)
DONE WHEN: report reflects the new run; D-1 marked verified fixed or still open
CONSTRAINTS: write only qa-report.md (and src/test/**/acceptance/** if a test is wrong) · no git commits
RETURN:    your standard return block (STATUS first)
