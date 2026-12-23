TO:        product-owner (Business Analyst)
FEATURE:   FEAT-002 Deposit
STAGE:     Requirements (revision 2: human answers)

INPUTS:    work/FEAT-002-deposit/story.md (your draft) · docs/requirements/business-rules.md · docs/templates/story.md
TASK:      Fold these answers from the human, verbatim, into the Open questions table, and adjust rules and ACs to match:
           Q10 (what an accepted deposit reports): "Account and new balance (Recommended)" - account identifier and new
               balance in EUR with 2 decimals, no transaction reference.
           Q11 (same deposit sent twice): "No, detect duplicates" - shown to the human as: the caller sends a unique key and
               a repeat is not counted again. This differs from your recommendation.
           Q12 (fewer than 2 decimals): "Yes, accept them (Recommended)" - 10 is read as 10.00 and 10.5 as 10.50.
           BR-9 reading: "Yes, EUR is required (Recommended)" - a deposit without a currency, or with another one, is
               rejected (AC-14/15 stand).
           Add the resulting product rules to business-rules.md (next free BR numbers) and clarify BR-9 for Q12.
           Q11 opens new business questions. Raise ALL that are still undecided in this one pass, with recommendations, for
           example: is the key mandatory; what is reported for a repeat; the same key with a different amount or account;
           is a key used up by a rejected deposit; how long and in what scope a key is remembered. Merge or drop any that
           the answers above already settle; aim for the fewest questions. Stay non-technical (no headers, status codes).
OUTPUTS:   work/FEAT-002-deposit/story.md, Status "Awaiting approval (G1)" · docs/requirements/business-rules.md ·
           the GitHub Issue in SarmistaBarik/banking-app ONLY if no question is open
DEFINITION OF DONE: as in brief 01; ACs for everything the answers settle
CONSTRAINTS: write only work/FEAT-002-deposit/story.md and docs/requirements/** · do not answer your own open questions
RETURN:    your standard return block (STATUS first), listing all open questions with your recommendations
