TO:        code-reviewer
FEATURE:   FEAT-001 Check balance
STAGE:     Code review (fix loop 0 / 3)

INPUTS:    work/FEAT-001-balance/changes.diff · work/FEAT-001-balance/story.md · docs/requirements/business-rules.md · work/FEAT-001-balance/design.md · docs/adr/0011-*.md, 0005-*.md ·
           docs/conventions.md · work/FEAT-001-balance/qa-report.md · work/FEAT-001-balance/implementation-notes.md · work/FEAT-000-walking-skeleton/review.md (carried-forward findings)
TASK:      Review the change in changes.diff. Focus: correctness, design/ADR-0011 conformance, test quality, conventions. G4 does not separate features: verify every FEAT-001 story AC has its own acceptance test labelled 'FEAT-001 AC-n:' (a match on FEAT-000 labels does not count). UnknownHealthPathFilter was added in a G4 fix loop and is not in the design: judge whether it fits.
           Also verify the FEAT-000 findings the design says are fixed.
OUTPUTS:   work/FEAT-001-balance/review.md using docs/templates/review-report.md ("Fix loop: 0 / 3")
DONE WHEN: verdict set; any blocker/major => CHANGES REQUESTED
CONSTRAINTS: write only your own report; never edit code
RETURN:    your standard return block (VERDICT first)
