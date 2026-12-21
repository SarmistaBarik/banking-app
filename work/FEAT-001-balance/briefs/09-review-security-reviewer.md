TO:        security-reviewer
FEATURE:   FEAT-001 Check balance
STAGE:     Security review (fix loop 0 / 3)

INPUTS:    work/FEAT-001-balance/changes.diff · work/FEAT-001-balance/story.md · docs/requirements/business-rules.md · work/FEAT-001-balance/design.md · docs/adr/0011-*.md, 0005-*.md ·
           docs/conventions.md · work/FEAT-001-balance/qa-report.md · work/FEAT-001-balance/implementation-notes.md · work/FEAT-000-walking-skeleton/security.md (carried-forward findings)
TASK:      Review the change in changes.diff. Focus: money precision and rounding (ADR-0011, BR-9/BR-10), atomicity of AccountRepository.update (FEAT-000 S-5), information disclosure incl. Cache-Control on balances, input validation, UnknownHealthPathFilter (added in a fix loop). Accepted by the human: no authN/authZ (BR-12), Spring Boot 3.5.16 EOL.
           Also verify the FEAT-000 findings the design says are fixed.
OUTPUTS:   work/FEAT-001-balance/security.md using docs/templates/review-report.md ("Fix loop: 0 / 3")
DONE WHEN: verdict set; any blocker/major => CHANGES REQUESTED
CONSTRAINTS: write only your own report; never edit code
RETURN:    your standard return block (VERDICT first)
