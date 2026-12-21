TO:        product-owner
FEATURE:   FEAT-000 Walking skeleton
STAGE:     Requirements

INPUTS (read these):
  - docs/templates/story.md
  - docs/architecture/phase-5-walking-skeleton.md   (planning input: §1 scope, §2 FRs, §6 proposed ACs, §10 questions)
  - docs/requirements/                              (if anything relevant is present)

TASK:
  Turn this request into a user story: "FEAT-000 walking-skeleton". The planning input above proposes the scope,
  functional requirements and acceptance criteria; restate them in business terms (who needs what and why),
  not as technical design. The human already decided the product questions from planning input §10 on 2026-12-21.
  Their verbatim answer was "approved" to these recommendations; record them as answered open questions:
    Q2 slice: read-only lookup of an existing account's identity only (no balance, no money, no account creation).
    Q7 identifier format: an account identifier is 1 to 64 characters, letters, digits and hyphens only.
    Q8 business rules: BR-1 an unknown identifier is reported as not found; BR-2 the identifier format above;
       BR-3 the service reports its health.
    Q10: authentication and authorisation are explicitly out of scope for this item.
  Phase 6 behaviour (balance, deposit, withdraw, money, account creation) is out of scope.

OUTPUTS (write exactly these):
  - work/FEAT-000-walking-skeleton/story.md  using docs/templates/story.md, Status "Awaiting approval (G1)"

DEFINITION OF DONE:
  - every BR covered by at least one AC; ACs atomic Given/When/Then with "### AC-n:" headings
  - nothing technical (no frameworks, classes, libraries)
  - every unclear rule is an open question; answered ones carry the human's answer verbatim
  - no template placeholders left

CONSTRAINTS:
  - Write only within: work/FEAT-000-walking-skeleton/story.md and docs/requirements/**
  - do not answer your own open questions; do not change the planning input

RETURN:
  your standard return block (STATUS first) · 5–10 line summary · paths written · open questions / blockers
