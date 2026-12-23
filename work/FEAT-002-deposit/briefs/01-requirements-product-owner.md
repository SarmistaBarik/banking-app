TO:        product-owner (Business Analyst)
FEATURE:   FEAT-002 Deposit
STAGE:     Requirements

INPUTS:    docs/templates/story.md · docs/requirements/business-rules.md (approved; BR-1..BR-17 and their answered
           questions) · docs/requirements/README.md · work/FEAT-001-balance/story.md (accepted; format and identifier rules)
TASK:      Turn this request into a user story: "I want a Deposit REST API as one of the REST APIs in a Spring Boot
           microservice architecture. Language Java." Reference the approved business rules by ID; don't copy them or ask
           again what they already answer. Raise only questions the approved rules leave open and that change what the
           customer or caller sees, each with your recommended answer. The technology part of the request ("REST",
           "Spring Boot", "microservice", "Java") is a constraint for the Principal Engineer: record it in one line, don't
           design it. Withdraw, transaction history and transfers are out of scope.
OUTPUTS:   work/FEAT-002-deposit/story.md using docs/templates/story.md, Status "Awaiting approval (G1)" ·
           only if NO question is open: the GitHub Issue in SarmistaBarik/banking-app. With open questions, create no issue
           yet, return the questions, and leave the Issue line as "none yet".
DEFINITION OF DONE: every BR in the story covered by an AC; ACs atomic Given/When/Then "### AC-n:"; nothing technical;
           every unclear rule is an open question; no template placeholders
CONSTRAINTS: write only work/FEAT-002-deposit/story.md and, if a rule must be added, docs/requirements/** · do not answer
           your own open questions
RETURN:    your standard return block (STATUS first), listing all open questions with your recommendations
