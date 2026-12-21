TO:        qa-engineer
FEATURE:   FEAT-000 Walking skeleton
STAGE:     Fix (G4 loop 1/3)

INPUTS:    work/FEAT-000-walking-skeleton/gates/G4-1.txt · work/FEAT-000-walking-skeleton/qa-report.md · docs/templates/qa-report.md
TASK:      Fix the one G4 failure: the Result line must be exactly "- **Result:** PASS" with nothing after it on that
           line. Move the run details (60 tests, 0 failures, 23 acceptance) to another line of the report. Change nothing else.
OUTPUTS:   work/FEAT-000-walking-skeleton/qa-report.md
DONE WHEN: the Result line matches the template format; tests unchanged
CONSTRAINTS: write only qa-report.md · no git commits
RETURN:    your standard return block (STATUS first)
