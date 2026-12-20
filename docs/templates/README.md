# Templates

Fixed formats for agent outputs and orchestrator handoffs.
*Why fixed formats:* predictable structure makes agent output easier to review, lets gates check
it mechanically (e.g. "no open questions", "verdict = APPROVE") and makes handoffs lossless.

| Template | Written by | Gate that checks it |
|---|---|---|
| [story.md](story.md) | Product Owner | G1 (human): no open questions |
| [design.md](design.md) | Principal Engineer | G2 (human) |
| [handoff-brief.md](handoff-brief.md) | Orchestrator | — |
| [qa-report.md](qa-report.md) | QA Engineer | G4: every AC traced and passing |
| [review-report.md](review-report.md) | Code Reviewer, Security Reviewer | G5: verdict APPROVE |
