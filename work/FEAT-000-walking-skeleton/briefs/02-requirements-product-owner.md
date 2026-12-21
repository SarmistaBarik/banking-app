TO:        product-owner
FEATURE:   FEAT-000 Walking skeleton
STAGE:     Requirements (revision 1)

INPUTS (read these):
  - work/FEAT-000-walking-skeleton/story.md          (your previous version)
  - work/FEAT-000-walking-skeleton/gates/G1-1.txt    (G1 pre-check failure: Q5 unanswered)
  - docs/templates/story.md

TASK:
  Fold the human's answer into the Open questions table of story.md, and reflect it in the business rules / ACs
  where it changes them (e.g. BR-2 and, if useful, one AC showing that identifiers differing only in letter case are
  different accounts). Answer from the human to Q5, verbatim:
    Q5: "Case-sensitive (Recommended)": identifiers match exactly; 'acc-1' and 'ACC-1' are different accounts.
  Change nothing else.

OUTPUTS (write exactly these):
  - work/FEAT-000-walking-skeleton/story.md  Status "Awaiting approval (G1)"

DEFINITION OF DONE:
  - no unanswered open questions; Q5 carries the human's answer verbatim
  - every BR still covered by an AC; ACs atomic Given/When/Then with "### AC-n:" headings; nothing technical

CONSTRAINTS:
  - Write only within: work/FEAT-000-walking-skeleton/story.md and docs/requirements/**
  - do not answer any new question yourself; raise it as an open question instead

RETURN:
  your standard return block (STATUS first) · 5–10 line summary · paths written · open questions / blockers
