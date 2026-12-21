TO:        principal-engineer
FEATURE:   FEAT-001 Check balance
STAGE:     Design

INPUTS:    work/FEAT-001-balance/story.md (approved G1) · docs/requirements/business-rules.md · docs/templates/design.md ·
           work/FEAT-000-walking-skeleton/design.md (approved; reference unchanged sections, don't restate) ·
           work/FEAT-000-walking-skeleton/review.md + security.md (minor findings carried forward) ·
           docs/adr/README.md + ADR-0005 · docs/conventions.md · src/ (read-only)
TASK:      Delta design on top of FEAT-000. Decide within ADRs/conventions yourself; list in §12 only real exceptions.
           Must cover: a Money value type (BigDecimal, EUR, scale 2, reject more decimals, never round) usable by
           FEAT-002/003; balance on Account; the fixed sample accounts (BR-11); a repository update shape that is
           atomic for FEAT-002/003 (FEAT-000 S-5); fixes for the carried-forward minors (handler 5xx logging and
           properties, S-3 client-disconnect logging, validation message, double-encoded test inputs, loose assertions).
           AC-6 needs deposit/withdraw, which do not exist in FEAT-001: say in §8 how it is verified, or raise a STORY ISSUE.
OUTPUTS:   work/FEAT-001-balance/design.md (Status "Awaiting approval (G2)", "Implements:" naming the story) ·
           new ADRs only if needed (Proposed, listed under "New ADRs" and in docs/adr/README.md)
DONE WHEN: every section filled ("None" or "As FEAT-000 §n" where unchanged); every AC traced; small test-first tasks;
           new dependencies listed with justification (expected: none)
CONSTRAINTS: write only design.md, docs/adr/**, docs/architecture/**, docs/conventions.md · never set Accepted
RETURN:    your standard return block (STATUS first; RISKS / STORY ISSUES if the story must change)
