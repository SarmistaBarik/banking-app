TO:        qa-engineer
FEATURE:   FEAT-002 Deposit
STAGE:     Acceptance tests

INPUTS:    work/FEAT-002-deposit/story.md (ACs are the source of truth) · work/FEAT-002-deposit/design.md (§8 test
           strategy) · work/FEAT-002-deposit/implementation-notes.md (note for QA; DI-1 was accepted by the human, so it is
           not a defect) · src/ · docs/templates/qa-report.md · work/FEAT-001-balance/review.md (R-3 to R-6 only)
TASK:      Write acceptance tests tracing 1:1 to AC-1..AC-34 of FEAT-002, labelled @DisplayName("FEAT-002 AC-n: …")
           (G4 does not tell features apart, so the prefix is how reviewers check). Use the three classes and the set-up in
           design §8, including the failure and restart tests. Fix the FEAT-001 test findings R-3 to R-6 that are in
           your own files. Run the suite, explore edge cases (concurrency, key reuse, amount formats), write the report.
OUTPUTS:   src/test/**/acceptance/** · work/FEAT-002-deposit/qa-report.md (template; the Result line is exactly
           "- **Result:** PASS" or "- **Result:** FAIL" with nothing after it; defects only, keep it short)
DEFINITION OF DONE: every FEAT-002 AC has a passing test or a reported defect; ./mvnw -B -ntp verify run for real
CONSTRAINTS: write only the paths above · never modify src/main/** or unit tests · no git commits · the shell allows one
           command at a time without operators: ./mvnw -B -ntp <goals>; use Read, Grep and Glob to look at files
RETURN:    your standard return block (STATUS PASS | FAIL | BLOCKED first) · paths written
