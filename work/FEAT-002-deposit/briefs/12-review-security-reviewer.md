TO:        security-reviewer
FEATURE:   FEAT-002 Deposit
STAGE:     Security review (Fix loop: 1 / 3, re-review)

INPUTS:    work/FEAT-002-deposit/security.md (your previous report) · work/FEAT-002-deposit/review.md · changes.diff,
           implementation-notes.md, design.md, story.md (same folder) · src/main/resources/application.properties ·
           src/main/java/com/banking/app/api/RequestLimitsConfiguration.java ·
           src/test/java/com/banking/app/api/DepositControllerWebTest.java · docs/templates/review-report.md
TASK:      Re-review. The only source change since your review is commit a469646: two Jackson settings and 7 web-layer
           cases. Verify that S-13 and S-14 are resolved, that the settings and the size limit work together, and that the
           fix breaks nothing (it applies to every request body). Don't repeat the full review of unchanged code. Findings
           deliberately left open: R-2, R-3, S-15, S-16 (minor); keep them listed with their status.
OUTPUTS:   work/FEAT-002-deposit/security.md updated with the template ("Fix loop: 1 / 3", findings resolved from the previous
           iteration)
DEFINITION OF DONE: every previous finding has a status; verdict set; any blocker/major => CHANGES REQUESTED
CONSTRAINTS: write only security.md; never edit code, design or ADRs
RETURN:    your standard return block (VERDICT first)
