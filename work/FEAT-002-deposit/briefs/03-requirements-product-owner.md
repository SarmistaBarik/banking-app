TO:        product-owner (Business Analyst)
FEATURE:   FEAT-002 Deposit
STAGE:     Requirements (revision 3: remaining human answers)

INPUTS:    work/FEAT-002-deposit/story.md · docs/requirements/business-rules.md · docs/templates/story.md
TASK:      Fold these answers from the human, verbatim, into the Open questions table, and complete rules and ACs:
           Q13: "Yes, mandatory (Recommended)" - a deposit without a key is rejected; same format as an account identifier
                (1-64 letters, digits, hyphens, case-sensitive).
           Q14: "Original confirmation (Recommended)" - same answer as the first time, with the balance as it was right
                after that deposit, even if it has changed since.
           Q15: "Reject it (Recommended)" - a used key with a different amount or account is rejected as conflicting reuse,
                no balance changes; one key means one deposit across all accounts; 10 and 10.00 are the same amount.
           Q16 and Q17 (asked together): "Accept both (Recommended)" - only an accepted deposit uses up its key, so after a
                rejected or failed one the key can be reused; keys never expire while the service runs and are remembered as
                long as balances are, so both reset on restart.
           Update the rules in business-rules.md. Add ACs for all of this, including the same deposit sent twice at the
           same moment. Check earlier ACs still hold now that a key is mandatory (state once that a valid, unused key is
           sent unless an AC says otherwise), and merge ACs that test the same thing.
           Then create the GitHub Issue in SarmistaBarik/banking-app and put its number in the story's Issue line.
OUTPUTS:   work/FEAT-002-deposit/story.md, Status "Awaiting approval (G1)" · docs/requirements/business-rules.md · 1 issue
DEFINITION OF DONE: every BR covered by an AC; ACs atomic Given/When/Then; nothing technical; no unanswered question; no
           template placeholders; exactly one issue exists for FEAT-002 (check first)
CONSTRAINTS: write only work/FEAT-002-deposit/story.md and docs/requirements/** · a truly new gap is an open question,
           not a guess; then create no issue
RETURN:    your standard return block (STATUS first, ISSUES with number and URL)
