# ADR-0001: Record architecture decisions

- **Status:** Accepted
- **Date:** 2026-12-20
- **Deciders:** Human (project owner)

## Context

This project is built largely by AI agents. Agents start each task without memory of earlier
conversations, so the reasoning behind a decision is lost unless it is written down. Human
contributors face the same problem over time. We need a lightweight, durable, reviewable record
of *why* the system is the way it is.

## Decision

We record every significant architectural or process decision as an ADR in `docs/adr/`,
numbered sequentially, in Markdown, versioned in git.

A decision is "significant" if it is costly to reverse, affects multiple components or agents,
introduces a dependency, or changes the development workflow.

### Format

```
# ADR-NNNN: <title>
- Status: Proposed | Accepted | Superseded by ADR-XXXX | Deprecated
- Date, Deciders
## Context      — forces at play, the problem
## Decision     — what we will do
## Consequences — positive, negative, and follow-ups
## Alternatives considered (optional)
```

## Consequences

- Agents get explicit context: the Principal Engineer and reviewers read relevant ADRs instead of guessing.
- New ADRs are a natural human-approval point (gate G2).
- Small overhead per decision; mitigated by a `/adr` skill (Phase 4).
