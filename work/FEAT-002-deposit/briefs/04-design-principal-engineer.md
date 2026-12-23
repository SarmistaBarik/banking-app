TO:        principal-engineer
FEATURE:   FEAT-002 Deposit
STAGE:     Design

INPUTS:    work/FEAT-002-deposit/story.md (approved G1) · issue 8 in SarmistaBarik/banking-app ·
           docs/requirements/business-rules.md · docs/templates/design.md · work/FEAT-001-balance/design.md (approved;
           reference unchanged sections, don't restate) · work/FEAT-001-balance/review.md + security.md (findings carried
           forward) · docs/adr/README.md + ADR-0005, ADR-0011 · docs/conventions.md · src/ (read-only)
TASK:      Delta design for the deposit REST API on top of FEAT-001. Decide within ADRs and conventions yourself.
           Must cover: how the deposit key travels in the request; status code and problem type for every rejection
           (invalid amount, currency, key, identifier; unknown account; conflicting reuse; unreadable request); how the
           balance change and the record of the used key succeed or fail together, including simultaneous copies and one
           key used on two accounts at once (AC-7, AC-28, AC-31, AC-33); amounts sent with fewer decimals (AC-21, AC-27);
           growth of the key store, since keys never expire (BR-23), and how a very large amount or body is bounded
           without breaking BR-15; how AC-20, AC-33 and AC-34 are tested. Keep the update shape reusable for FEAT-003
           Withdraw, but design only Deposit. The request says "one of the REST APIs in a Spring Boot microservice
           architecture": state in one or two lines how this service satisfies it; no service split unless you justify it.
OUTPUTS:   work/FEAT-002-deposit/design.md (Status "Awaiting approval (G2)", "Implements:" naming the story) · new ADRs
           only if needed (Proposed, listed under "New ADRs" and in docs/adr/README.md)
DEFINITION OF DONE: every section filled ("None" or "As FEAT-001 §n" where unchanged); every AC traced to a test level;
           small test-first tasks; new dependencies listed with justification (expected: none)
CONSTRAINTS: write only design.md, docs/adr/**, docs/architecture/**, docs/conventions.md · never set Accepted · do not
           change BRs or ACs, report story problems instead
RETURN:    your standard return block (STATUS first; RISKS / STORY ISSUES if the story must change)
