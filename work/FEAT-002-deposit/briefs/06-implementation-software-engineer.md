TO:        software-engineer (Developer)
FEATURE:   FEAT-002 Deposit
STAGE:     Implementation (resumed after DI-1)

INPUTS:    work/FEAT-002-deposit/implementation-notes.md
TASK:      The human decided on DI-1, verbatim: "Accept it, continue (Recommended)". The behaviour stays as built: an
           amount sent as a JSON number of more than 1,000 characters is refused with 400. Record in the notes that DI-1 is
           resolved: accepted by the human on 2026-12-23, no design change. No code change.
OUTPUTS:   work/FEAT-002-deposit/implementation-notes.md
DEFINITION OF DONE: DI-1 marked resolved with the decision; no open design issue. No build needed, the G3 gate runs next.
CONSTRAINTS: write only implementation-notes.md · no git commits
RETURN:    your standard return block (STATUS first)
