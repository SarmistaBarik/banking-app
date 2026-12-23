TO:        security-reviewer
FEATURE:   FEAT-002 Deposit
STAGE:     Security review (Fix loop: 0 / 3, initial review)

INPUTS:    work/FEAT-002-deposit/changes.diff · story.md, design.md, implementation-notes.md, qa-report.md (same folder) ·
           docs/requirements/business-rules.md · docs/adr/0013-*.md, 0011-*.md, 0005-*.md · docs/conventions.md ·
           docs/templates/review-report.md · src/ (read-only) · work/FEAT-001-balance/security.md (S-7 to S-12)
TASK:      Review the change for input validation, money precision, concurrency and double crediting, information disclosure,
           resource use, logging and dependencies. Check that S-7, S-9, S-10 and S-12 are really resolved.
           Already decided by the human, not findings: DI-1 (JSON numbers over 1,000 characters refused), unbounded key
           store (BR-23), no authentication (BR-12), body limit about 8 KiB, 10.500 rejected.
           Assess the QA observation: text after the JSON body, or a second object, is ignored and the first object is
           deposited; a property sent twice takes the last value. Give it a severity against AC-19, BR-5 and the design.
OUTPUTS:   work/FEAT-002-deposit/security.md using the template
DEFINITION OF DONE: verdict set; any blocker/major => CHANGES REQUESTED
CONSTRAINTS: write only security.md; never edit code
RETURN:    your standard return block (VERDICT first)
