# ADR-0002: Agentic development architecture

- **Status:** Accepted
- **Date:** 2026-12-20
- **Deciders:** Human (project owner)

## Context

The project's main objective is to explore agentic software development with Claude Code across
the whole SDLC: requirements, design, implementation, testing, review, security, release.
LLM agents are strong at judgment but unreliable at following process consistently, especially
as context grows. Banking is a domain where correctness and auditability matter.

Claude Code constraints that shape the design:
- Subagents run in an isolated context and **cannot spawn further subagents**.
- Subagent tool access can be restricted per agent.
- Hooks execute deterministically on lifecycle events (e.g. before/after a tool call).

## Decision

1. **Orchestrator = the main Claude Code session**, driven by a `/feature` skill and `CLAUDE.md`.
   It coordinates, gates and records. It does not write code, tests, requirements or designs.
2. **Six specialised subagents** with explicit ownership and restricted tools: Product Owner,
   Principal Engineer, Software Engineer, QA Engineer, Code Reviewer, Security Reviewer.
   Reviewers are read-only (maker/checker separation).
3. **File-based handoffs**: each feature has `work/FEAT-xxx/` with `state.json` (source of truth
   for stage, gate results and loop counters) plus per-stage artifacts.
4. **Quality gates between stages.** Human gates: G1 requirements, G2 design/ADRs, G6 merge.
   Automated gates: G3 build/unit tests, G4 acceptance tests and coverage, G5 review findings.
5. **Bounded fix loops**: max 3 review→fix iterations, then escalate to the human.
6. **Harness enforces process**: hooks guard write paths per stage, log agent activity and
   inject workflow state at session start.
7. **MCP is introduced late** (Phase 7) as a workflow-state server that enforces legal stage
   transitions, plus a Git hosting MCP for PR/MR operations (see ADR-0006).

Full description: [docs/architecture/agentic-architecture.md](../architecture/agentic-architecture.md).

## Consequences

- **+** Process is auditable: every stage leaves files and a commit.
- **+** Work can resume across sessions, since state lives on disk and not in conversation memory.
- **+** Agents' context stays small and focused, which improves quality.
- **−** More ceremony than a single agent doing everything. This is acceptable because learning the process is the goal.
- **−** Hook-based enforcement depends on Claude Code hook capabilities. If hook payloads don't
  identify the acting subagent, guards key off the current stage in `state.json` instead.

## Alternatives considered

- **Single agent, no roles:** simplest, but teaches nothing about orchestration and has no maker/checker separation.
- **Orchestrator as a subagent:** not possible, because subagents cannot spawn subagents.
- **External orchestration framework (Agent SDK script) from day one:** more control, but hides
  Claude Code's native features, which are the subject of study. Can be revisited later
  (e.g. headless `claude -p` runs in CI).
