TO:        software-engineer
FEATURE:   FEAT-001 Check balance
STAGE:     Implementation

INPUTS:    work/FEAT-001-balance/story.md · work/FEAT-001-balance/design.md (approved G2; §9 is your plan) ·
           docs/adr/0011-money-value-object-and-json-amounts.md (Accepted) · docs/adr/0005-*.md · docs/conventions.md
TASK:      Implement the design's SE tasks test-first (incl. the carried-forward fixes the design assigns to SE).
           QA-owned items (acceptance tests, FEAT-000 test fixes) are not yours.
OUTPUTS:   src/main/**, unit tests in src/test/** (not acceptance/) · work/FEAT-001-balance/implementation-notes.md
           (deviations and DESIGN ISSUES only)
DONE WHEN: ./mvnw -B -ntp verify green incl. the existing FEAT-000 acceptance tests; spotless:check clean; money is
           BigDecimal via Money; no new dependency
CONSTRAINTS: write only the paths above · never edit acceptance tests, story, design, ADRs · no git commits
RETURN:    your standard return block (STATUS first; DESIGN ISSUES if the design is wrong)
