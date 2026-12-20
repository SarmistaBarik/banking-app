# Handoff Brief

The orchestrator uses this format to delegate any stage to an agent.
Keep it short: **point to files, don't paste their content.**

```
TO:        <agent name>
FEATURE:   FEAT-NNN <name>
STAGE:     <Requirements | Design | Implementation | Acceptance tests | Code review | Security review | Fix (loop n/3)>

INPUTS (read these):
  - work/FEAT-NNN-*/story.md
  - work/FEAT-NNN-*/design.md
  - docs/adr/NNNN-*.md            (only the relevant ones)

TASK:
  <one paragraph: what to do>

OUTPUTS (write exactly these):
  - <path>  using docs/templates/<template>.md

DEFINITION OF DONE:
  - <checkable condition, e.g. "every AC has a test referencing its ID">
  - <e.g. "./mvnw verify passes locally">

CONSTRAINTS:
  - Write only within: <allowed paths>
  - <e.g. "do not change the API contract in design.md">

PREVIOUS FINDINGS (fix loops only):
  - work/FEAT-NNN-*/review.md   items: <IDs to address>

RETURN:
  5–10 line summary · paths written · open questions / blockers
```
