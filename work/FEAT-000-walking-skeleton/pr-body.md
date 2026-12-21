## FEAT-000 Walking skeleton (Phase 5)

Spring Boot 3.5.16 / Java 17 / Maven project built end to end through the agentic pipeline.
One read-only `GET /accounts/{id}` (identity only) across all layers (`api → application → domain ← infrastructure`),
in-memory `ConcurrentHashMap` store (ADR-0005), Actuator health only, RFC 7807 errors with fixed generic details.
No Phase 6 behaviour (no money, balance or account creation).

**Artifacts:** [story](work/FEAT-000-walking-skeleton/story.md) · [design](work/FEAT-000-walking-skeleton/design.md) ·
[implementation notes](work/FEAT-000-walking-skeleton/implementation-notes.md) · [QA report](work/FEAT-000-walking-skeleton/qa-report.md) ·
[code review](work/FEAT-000-walking-skeleton/review.md) · [security review](work/FEAT-000-walking-skeleton/security.md) ·
[feature log](work/FEAT-000-walking-skeleton/log.md)

### Execution report

| Gate | Result | Evidence |
|---|---|---|
| G1 story | ✅ human approved 2026-12-21 11:37Z ("Approve") | pre-check failed once on open question Q5 (identifier case), answered by human, then PASS |
| G2 design | ✅ human approved 2026-12-21 11:45Z ("Approve" incl. dependencies, ASCII-only identifiers) | no new ADRs; Boot 3.5.16 EOL accepted risk T1 |
| G3 build | ✅ PASS first run | `mvn test` + `spotless:check` |
| G4 acceptance | ✅ PASS after 1 fix loop | loop 1: QA report Result-line format only; 60 tests (23 acceptance), 14/14 ACs, line coverage 94.3 % |
| G5 review | ✅ PASS first run | code: APPROVE, 0 blocker / 0 major / 7 minor · security: APPROVE, 0 / 0 / 6 minor |

Fix loops: G3 0/3 · G4 1/3 · G5 0/3. Guard blocks: 6, all agents trying shell commands outside their allowlist (denied, no impact).
Approvals are bound to SHA-256 hashes of `story.md` and `design.md` in `state.json`.

### Minor findings carried forward (not blocking)

- **Decide before Phase 6:** S-2 no authentication (account IDs can be probed); S-5 `save` is last-write-wins, so
  deposit/withdraw need an atomic update.
- **Fix in FEAT-001:** `ApiExceptionHandler` 5xx-from-base-class not logged and `properties` not cleared (S-4 / code review);
  ERROR log for client disconnects (S-3); validation message is identifier-specific; acceptance-test inputs for space/`é`
  are likely double-encoded (domain unit tests do cover them); loose `isIn(...)` status assertions; two test names.
- **Accepted:** S-1 Spring Boot 3.5.16 end-of-life; S-6 `instance` echoes the request path.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
