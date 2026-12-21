TO:        product-owner
FEATURE:   FEAT-001 Check balance
STAGE:     Requirements (fold human answers)

INPUTS:    docs/requirements/business-rules.md · work/FEAT-001-balance/story.md (your previous versions)
TASK:      The human answered all nine open questions on 2026-12-21 with "Accept" (= your recommendations, verbatim):
           Q1 single currency EUR, shown with every amount, no conversion · Q2 exactly 2 decimal places; balances always
           shown with 2 places; amounts with more places are rejected, never rounded · Q3 account creation is a later
           feature; for Phase 6 the service starts with a small fixed set of sample accounts (some zero, some positive) ·
           Q4 no authentication or ownership checks for this kata, recorded as a known limitation, with a later feature
           before any real use · Q5 a balance never goes below zero · Q6 only amounts strictly greater than zero; zero,
           negative and non-numeric amounts rejected · Q7 no maximum single deposit · Q8 no withdrawal maximum beyond the
           available balance · Q9 withdrawing the exact full balance is allowed, leaving zero.
           Record each answer in both files' Open questions tables (answer: "Accept" + the rule), turn answered questions
           into BR rows in business-rules.md, and make story ACs concrete where they depended on them (e.g. AC-2: EUR,
           2 decimals; sample accounts as the Given). Change nothing else.
OUTPUTS:   docs/requirements/business-rules.md · work/FEAT-001-balance/story.md (Status "Awaiting approval (G1)")
DONE WHEN: no unanswered open questions in either file; every story BR covered by an AC; nothing technical
CONSTRAINTS: write only those two files
RETURN:    your standard return block (STATUS first)
