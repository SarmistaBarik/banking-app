TO:        qa-engineer
FEATURE:   FEAT-001 Check balance
STAGE:     Acceptance tests

INPUTS:    work/FEAT-001-balance/story.md (ACs are the source of truth) · work/FEAT-001-balance/design.md (§8 test
           strategy, incl. the QA-owned FEAT-000 test fixes) · work/FEAT-001-balance/implementation-notes.md · src/ ·
           docs/templates/qa-report.md
TASK:      Write acceptance tests tracing 1:1 to AC-1..AC-14 of FEAT-001, labelled @DisplayName("FEAT-001 AC-n: …")
           (G4 does not tell features apart, so the prefix is how reviewers check). Apply the FEAT-000 test fixes the
           design assigns to QA. Run the suite, explore edge cases (amount scale/format, concurrency), write the report.
OUTPUTS:   src/test/**/acceptance/** · work/FEAT-001-balance/qa-report.md (template; the Result line is exactly
           "- **Result:** PASS" or "- **Result:** FAIL" with nothing after it; defects only, keep it short)
DONE WHEN: every FEAT-001 AC has a passing test; ./mvnw -B -ntp verify green
CONSTRAINTS: write only the paths above · never modify src/main/** or unit tests · no git commits
RETURN:    your standard return block (STATUS first) · paths written
