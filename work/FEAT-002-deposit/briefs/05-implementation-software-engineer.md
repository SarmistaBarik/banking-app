TO:        software-engineer (Developer)
FEATURE:   FEAT-002 Deposit
STAGE:     Implementation

INPUTS:    work/FEAT-002-deposit/story.md · work/FEAT-002-deposit/design.md (approved G2; §9 is your plan) ·
           docs/adr/0013-idempotency-key-for-deposits.md (Accepted) · docs/adr/0011-*.md · docs/adr/0005-*.md ·
           docs/conventions.md · src/
TASK:      Implement the design's task breakdown (§9, steps 1 to 9) test-first, unit and integration tests included.
           Tasks 6 and 7 verify two framework assumptions: if real behaviour differs from the design, report a DESIGN
           ISSUE instead of working around it. Existing acceptance tests must stay green and unchanged.
OUTPUTS:   src/main/** · unit and integration tests in src/test/** (not acceptance/) ·
           work/FEAT-002-deposit/implementation-notes.md (deviations and DESIGN ISSUES only)
DEFINITION OF DONE: bash mvnw -B -ntp verify green; spotless:check clean; money is BigDecimal via Money; no new dependency
CONSTRAINTS: write only the paths above · never edit acceptance tests, story, design or ADRs · no git commits
RETURN:    your standard return block (STATUS first; DESIGN ISSUES if the design is wrong)
