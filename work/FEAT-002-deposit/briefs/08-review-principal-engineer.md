TO:        principal-engineer
FEATURE:   FEAT-002 Deposit
STAGE:     Code review (Fix loop: 0 / 3, initial review)

INPUTS:    work/FEAT-002-deposit/changes.diff · story.md, design.md, implementation-notes.md, qa-report.md (same folder) ·
           docs/requirements/business-rules.md · docs/adr/0013-*.md, 0011-*.md, 0005-*.md · docs/conventions.md ·
           docs/templates/review-report.md · src/ (read-only)
TASK:      Review the change against story, design, ADRs and conventions: correctness, concurrency of recordOnce and update,
           error mapping, test quality, and that the FEAT-002 AC-n labels match what the tests really check.
           Already decided by the human, not findings: DI-1 (JSON numbers over 1,000 characters refused), unbounded key
           store (BR-23), no authentication (BR-12), body limit about 8 KiB, 10.500 rejected.
           Assess the QA observation: text after the JSON body, or a second object, is ignored and the first object is
           deposited; a property sent twice takes the last value. Give it a severity against AC-19, BR-5 and the design.
OUTPUTS:   work/FEAT-002-deposit/review.md using the template · the verdict and findings as one COMMENT review on PR 11 in
           SarmistaBarik/banking-app
DEFINITION OF DONE: verdict set; any blocker/major => CHANGES REQUESTED
CONSTRAINTS: write only review.md; never edit code, design or ADRs
RETURN:    your standard return block (VERDICT first)
