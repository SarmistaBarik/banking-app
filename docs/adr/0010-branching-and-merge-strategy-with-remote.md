# ADR-0010: Branching and merge strategy with a remote

- **Status:** Accepted (2026-12-21, approved by the human)
- **Date:** 2026-12-21
- **Deciders:** Human (project owner); drafted by the Principal Engineer
- **Supersedes:** ADR-0006 (branching and merge strategy), once accepted. ADRs are immutable once accepted, so
  ADR-0006 is not edited; its status becomes "Superseded by ADR-0010" only after the human accepts this ADR.

## Context

ADR-0006 set the trunk, branch and commit conventions and said that foundation and harness work (Phases 0–4) is
committed to `master` directly *until a remote exists*. A GitHub remote now exists, and the human has protected
`master`. Phase 4 work already runs on a `chore/` branch. The `/feature` orchestrator (ADR-0009) needs a clear rule for
who may push, when, and how the PR for gate G6 is created.

## Decision

Restated from ADR-0006 (unchanged):

- **`master` is the trunk** (no rename to `main`).
- **One branch per feature:** `feature/FEAT-NNN-short-name`, branched from `master`.
- **One commit per completed stage**, Conventional Commits scoped by feature ID
  (e.g. `docs(FEAT-001): requirements (G1 approved)`, `feat(FEAT-001): implementation (G3 passed)`).
- **Merge only via PR** into `master`. Gate G6 (human approval) is the PR approval; agent review reports are linked
  or summarised in the PR description.
- Nobody force-pushes or pushes to `master` directly (enforced by hook H2 for every actor).

Added or changed:

- **The GitHub remote exists, and `master` is protected** on GitHub: a PR is required, force-pushes and deletion are
  blocked. This is configured by the human; agents do not change repository settings.
- **Harness and phase work** runs on `chore/<topic>` branches merged by PR. Direct commits to `master` (allowed by
  ADR-0006 until a remote existed) end.
- **Feature work** runs on `feature/FEAT-NNN-*` through `/feature`.
- **Role agents never push.**
- **The orchestrator pushes** a feature or chore branch only after the human's explicit approval for *that* push
  (an earlier approval does not carry over). It never merges a PR.
- **PR creation:** with `gh` when installed and authenticated; otherwise the human opens the PR from the compare URL
  and gives the orchestrator its URL. The merge is performed by the human and only verified by the orchestrator.

## Consequences

- **+** `master` changes only through reviewed PRs, including harness work, so the human approval is captured by
  GitHub for every change.
- **+** Defence in depth: hook H2 and GitHub branch protection both block force-push and direct pushes to `master`.
- **+** `gh` stays optional; no new dependency.
- **−** Harness changes take an extra step (branch, PR, merge) compared to committing on `master`.
- **−** Without `gh`, the human opens PRs by hand.
- Follow-ups: on acceptance, set ADR-0006 to "Superseded by ADR-0010" and update `docs/adr/README.md`;
  update references (`CLAUDE.md` rule 1, `agentic-architecture.md` §9) to point to ADR-0010.

## Alternatives considered

- **Keep ADR-0006 and commit harness work on `master`:** no longer possible with branch protection, and loses review.
- **Let agents or the orchestrator push and open PRs freely:** faster, but a push is hard to reverse and publishes
  work; per-push human approval keeps it a deliberate decision.
- **Require `gh` (or a Git hosting MCP):** convenient, but a new dependency; deferred to the Phase 7 Git hosting MCP.
