# ADR-0006: Branching and merge strategy

- **Status:** Superseded by [ADR-0010](0010-branching-and-merge-strategy-with-remote.md) (2026-12-21)
- **Date:** 2026-12-20
- **Deciders:** Human (project owner)

## Context

The workflow needs a version-control strategy that makes each lifecycle stage visible, supports
a human merge approval (gate G6), and works with remote hosting via Pull Requests (GitHub) or
Merge Requests (GitLab).

## Decision

- **`master` is the trunk** (kept as-is; no rename to `main`).
- **One branch per feature:** `feature/FEAT-NNN-short-name`, branched from `master`.
- **One commit per completed stage**, [Conventional Commits](https://www.conventionalcommits.org/) style,
  scoped by feature ID, e.g.
  `docs(FEAT-001): requirements`, `docs(FEAT-001): design and ADR-0007`,
  `test(FEAT-001): acceptance tests`, `feat(FEAT-001): deposit endpoint`.
- **Merge only via PR/MR** into `master`. Gate G6 (human approval) is the PR/MR approval.
  Agent review reports (`review.md`, `security.md`) are linked or summarised in the PR/MR description.
- Agents never merge, never force-push, and never push to `master` directly (enforced by hooks in Phase 3).
- Foundation and harness work (Phases 0–4) is committed on `master` directly until a remote exists.
  The PR/MR flow starts once the remote is configured.

## Consequences

- **+** Git history reads like the workflow and doubles as an audit trail.
- **+** The human approval is captured by the hosting platform, not just in chat.
- **−** Host-specific tooling (GitHub `gh` / MCP vs GitLab `glab` / MCP) must be chosen once the remote is known.
