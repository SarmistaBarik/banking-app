# FEAT-NNN <Code | Security> Review

- **Reviewer:** <Code Reviewer | Security Reviewer> agent
- **Fix loop:** n / 3  (0 = initial review; n = re-review after the n-th G5 fix loop)
- **Scope:** commits `<base>..<head>` on `feature/FEAT-NNN-*`
- **Date:** YYYY-MM-DD

## Verdict

**APPROVE** | **CHANGES REQUESTED**

Rule: any `blocker` or `major` finding ⇒ CHANGES REQUESTED (gate G5 fails).

## Findings

| ID | Severity | Location | Finding | Why it matters | Suggested fix |
|---|---|---|---|---|---|
| R-1 | blocker / major / minor | `path/File.java:42` | | | |

### Severity definitions

- **blocker:** incorrect behaviour, data/money loss, security vulnerability, or ADR violation
- **major:** missing test for an AC/BR, broken convention with real impact, poor error handling
- **minor:** style, naming, readability. Does not block; the SE may defer it with a reason.

## Checked

- [ ] Implements every AC in the story
- [ ] Conforms to the design and ADRs
- [ ] Conventions (`docs/conventions.md`)
- [ ] <Security only> input validation · money precision · concurrency · info disclosure · dependencies

## Resolved from previous iteration

| ID | Status |
|---|---|
