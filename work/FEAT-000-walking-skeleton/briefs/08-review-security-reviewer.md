TO:        security-reviewer
FEATURE:   FEAT-000 Walking skeleton
STAGE:     Security review (fix loop 0 / 3)

INPUTS:    work/FEAT-000-walking-skeleton/changes.diff · work/FEAT-000-walking-skeleton/story.md · work/FEAT-000-walking-skeleton/design.md · docs/conventions.md · docs/adr/0003-*.md, 0005-*.md · work/FEAT-000-walking-skeleton/qa-report.md
TASK:      Review the change in changes.diff against story, design, ADRs and conventions. Focus: input validation, information disclosure, dependencies (Spring Boot 3.5.16 end-of-life is a human-accepted risk, design §12 T1), concurrency; no money logic exists yet.
           Out of scope by approved story: authentication/authorisation, Phase 6 behaviour.
OUTPUTS:   work/FEAT-000-walking-skeleton/security.md using docs/templates/review-report.md ("Fix loop: 0 / 3")
DONE WHEN: verdict set; any blocker/major => CHANGES REQUESTED
CONSTRAINTS: write only your own report; never edit code
RETURN:    your standard return block (VERDICT first)
