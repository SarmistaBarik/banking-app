# FEAT-NNN Design: <feature name>

- **Author:** Principal Engineer agent
- **Status:** Draft | Awaiting approval (G2) | Approved | Changes requested
- **Implements:** `work/FEAT-NNN-*/story.md` (approved YYYY-MM-DD)
- **Constrained by:** ADR-XXXX, ADR-YYYY

## 1. Summary

<2–4 sentences: what changes and why this approach.>

## 2. API contract

| Method | Path | Request body | Success | Errors |
|---|---|---|---|---|
| | | | `200 {…}` | `400`, `404`, `422` (Problem Details) |

Example request/response:

```json
```

## 3. Domain model changes

<Classes/records, invariants they enforce, which business rule (BR-n) each implements.>

## 4. Component changes by layer

| Layer | Class | Change |
|---|---|---|
| domain | | |
| application | | |
| infrastructure | | |
| api | | |

## 5. Error handling

| Condition | Domain exception | HTTP status | Problem `type`/`title` |
|---|---|---|---|

## 6. Concurrency and consistency

<How concurrent requests on the same account stay correct.>

## 7. Security considerations

<Input validation, information disclosure, abuse cases.>

## 8. Test strategy

| AC / BR | Test level | Notes |
|---|---|---|

## 9. Task breakdown (for Software Engineer)

1. [ ] <small, test-first step>
2. [ ]

## 10. New dependencies

None | <artifact, version, justification>, which **requires human approval**.

## 11. New ADRs

None | ADR-NNNN <title> (attached, status Proposed)

## 12. Risks and alternatives considered
