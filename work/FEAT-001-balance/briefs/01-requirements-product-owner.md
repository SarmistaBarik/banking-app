TO:        product-owner
FEATURE:   FEAT-001 Check balance
STAGE:     Requirements

INPUTS:    docs/templates/story.md · docs/requirements/README.md · work/FEAT-000-walking-skeleton/story.md (accepted; reuse
           BR-1..BR-5, identifier format, glossary) · work/FEAT-000-walking-skeleton/security.md (S-2 only)
TASK:      Request: "FEAT-001 balance". Two outputs, one pass:
           (1) docs/requirements/business-rules.md: the product rules for ALL of Phase 6 (FEAT-001 balance, FEAT-002
               deposit, FEAT-003 withdraw), so the human decides them once. Rules you can state from accepted stories go
               in as rules; everything undecided (e.g. currency, amount scale/rounding, how accounts come to exist and
               their opening balance, overdraft, deposit/withdraw limits, who may see a balance given S-2) goes in an
               "Open questions" table with your recommended answer per question. Stories reference rules by ID, not copy them.
           (2) the FEAT-001 story: a customer checks the balance of an existing account. Reference the business-rules
               IDs; its open questions are only those FEAT-001 needs (same IDs as in business-rules.md).
OUTPUTS:   docs/requirements/business-rules.md · work/FEAT-001-balance/story.md (Status "Awaiting approval (G1)")
DONE WHEN: every BR covered by an AC; ACs atomic Given/When/Then "### AC-n:"; nothing technical; no self-answered questions
CONSTRAINTS: write only those two files (and docs/requirements/** if a glossary entry is needed)
RETURN:    your standard return block (STATUS first), listing ALL open questions with your recommendations
