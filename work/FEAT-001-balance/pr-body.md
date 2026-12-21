## FEAT-001 Check balance (Phase 6)

`GET /accounts/{id}/balance` → `{"accountId":"ACC-1","amount":"100.00","currency":"EUR"}` (`Cache-Control: no-store`).
New `Money` value object (ADR-0011: BigDecimal, EUR, scale 2, never rounds, string amounts in JSON), balance on `Account`,
fixed sample accounts ACC-0 0.00 / ACC-1 100.00 / ACC-2 250.50 (BR-11), atomic `AccountRepository.update` via
`computeIfPresent` (FEAT-000 S-5). FEAT-000 minor findings fixed (handler logging/properties, S-3, S-4, test encoding).
Phase 6 business rules BR-1..BR-17 in `docs/requirements/business-rules.md` (human answered Q1–Q9 once, "Accept").

Also carries the Phase 5 close-out commits (`3674ab9` FEAT-000 done, `4528fed` CLAUDE.md → Phase 6, `0b6b792` log),
since that chore PR was not merged separately.

**Artifacts:** [story](work/FEAT-001-balance/story.md) · [business rules](docs/requirements/business-rules.md) ·
[design](work/FEAT-001-balance/design.md) · [ADR-0011](docs/adr/0011-money-value-object-and-json-amounts.md) ·
[implementation notes](work/FEAT-001-balance/implementation-notes.md) · [QA report](work/FEAT-001-balance/qa-report.md) ·
[code review](work/FEAT-001-balance/review.md) · [security review](work/FEAT-001-balance/security.md) · [log](work/FEAT-001-balance/log.md)

### Execution report

| Gate | Result | Evidence |
|---|---|---|
| G1 story | ✅ human approved ("Approve") | pre-check PASS first run; Q1–Q9 answered before G1 |
| G2 design + ADR-0011 | ✅ human approved ("approve") | no new dependencies; T1 (G4 AC trace not per feature): human "Leave as is" |
| G3 build | ✅ PASS (2 runs) | `mvn test` + `spotless:check` |
| G4 acceptance | ✅ PASS after 2 fix loops | loop 1: D-1 actuator sub-path 404 not Problem Details → SE added `UnknownHealthPathFilter`; loop 2: QA re-verified. 114 tests, 14/14 FEAT-001 ACs (`FEAT-001 AC-n:` labels, checked by code review), line 98 %, branch 100 % |
| G5 review | ✅ PASS first run | code: APPROVE 0/0/8 minor · security: APPROVE 0/0/6 minor |

Fix loops: G3 0/3 · G4 2/3 · G5 0/3. Guard blocks: 5, all denied shell commands outside an agent's allowlist (no impact).

### Carried forward (not blocking)

- **FEAT-002 design must settle:** amount input pre-validation before `Money.of` (exponent input like `1E+999999999` → memory DoS; S-9 / R-7), incl. a maximum number of digits (product decision); `10.500` strict reading.
- **Fix next:** `UnknownHealthPathFilter` not in design, raw-URI matching, would 404 Kubernetes probes if enabled (R-1 / S-8);
  possible NPE in `handleExceptionInternal` on committed responses (S-7); empty 200 on a non-disconnect (S-10); `save` still on the
  interface (S-12); loose `isIn` assertions and remaining FEAT-000 R-5 content-type asserts; test style nits.
- **Accepted:** no authN/authZ (BR-12); Spring Boot 3.5.16 EOL.
- `business-rules.md` still says "Awaiting approval" (R-8): its rules were approved with the story at G1.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
