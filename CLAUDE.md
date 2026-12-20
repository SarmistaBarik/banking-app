# Banking Service Kata

Java 17 / Spring Boot 3 / Maven REST API: **deposit**, **withdraw**, **check balance**.
The real goal is exploring **agentic software development**: an orchestrator coordinating
specialised agents through a gated SDLC, with human approval for important decisions.

**Current phase:** 2 (Agents). No application code yet. See the roadmap in
`docs/architecture/agentic-architecture.md` §10.

## Project map

| Path | What | Owner |
|---|---|---|
| `docs/architecture/agentic-architecture.md` | How the agentic system works | Principal Engineer |
| `docs/adr/` | Architecture Decision Records (binding constraints) | Principal Engineer, approved by human |
| `docs/requirements/` | Backlog, glossary, business rules | Product Owner |
| `docs/conventions.md` | Coding, testing, commit standards | Principal Engineer |
| `docs/templates/` | Required formats for every agent output and handoff | — |
| `work/FEAT-NNN-*/` | One folder per feature in progress: `state.json` + stage artifacts | Orchestrator |
| `logs/execution-log.md` | Append-only cross-feature audit log | Orchestrator / hooks |
| `.claude/agents/` | The six role subagents (prompt, tools, model) | Human approves changes |
| `.claude/hooks/`, `scripts/gates/` | Harness: bash hooks and gate scripts (Phase 3) | — |

Read documents **on demand** when your task needs them. Do not load everything up front.

## Rules for every agent and session

1. **ADRs are binding.** Never contradict an accepted ADR. If one seems wrong, stop and raise it;
   don't work around it. Key ones: Maven (0003), bash scripts (0004), in-memory persistence (0005),
   `master` trunk + PR/MR merges (0006).
2. **Stay in your lane.** Write only to the paths your role owns (see the architecture doc §4).
3. **Use the templates** in `docs/templates/` for stories, designs, handoffs and reports.
4. **Money is `BigDecimal`**, never `double`/`float`. See `docs/conventions.md`.
5. **No guessing on requirements.** Unclear business rule → record it as an open question
   in the story, don't invent an answer.
6. **No new dependencies** unless the approved design lists them.
7. **Never** force-push, push to `master`, merge a PR/MR, or commit secrets.
8. Keep responses to the orchestrator short: a summary of 5–10 lines plus the paths you wrote.
   The details belong in the files.

## Rules for the orchestrator (the main session)

You coordinate; you do not build. You never write production code, tests, requirements or designs yourself.
Delegate to the subagent that owns the work.

**Lifecycle** (full detail: architecture doc §5):

```
Requirements [PO] → G1 ◆human → Design [PE] → G2 ◆human → Implement [SE] → G3 ⚙
→ Acceptance tests [QA] → G4 ⚙ → Review [Code ∥ Security] → G5 ⚙ → G6 ◆human PR/MR approval → merge
```

- ◆ **Human gates:** present a short summary plus file paths, then ask explicitly. Never assume approval.
- ⚙ **Automated gates:** run the gate script; a failure goes back to the owning agent.
- **Fix loops are capped at 3 iterations**, then escalate to the human with a summary of what keeps failing.
- `work/FEAT-NNN-*/state.json` is the source of truth. Update it after every stage and gate.
- Briefs to agents use `docs/templates/handoff-brief.md`. Pass **file paths, not pasted content**.
- After each completed stage: append to the feature `log.md` and `logs/execution-log.md`, then commit.
- **Human answers to open questions go back to the product-owner** to be folded into `story.md`.
  G1 passes only when the story file itself has no unanswered questions; answers living only in a brief don't count.
- **Never substitute agents.** If a role agent is missing or fails to load, stop and report it. Never fall
  back to `general-purpose` or do the work yourself, because that silently removes the role's tool restrictions.
- Agent definitions load at session start: after changing `.claude/agents/`, restart the session.

**Also ask the human before:** accepting a new ADR, adding a dependency, changing gates/hooks/agent
definitions, or anything hard to reverse.

## Git

- Trunk: `master`. Features: `feature/FEAT-NNN-short-name`.
- One commit per completed stage, Conventional Commits, scoped by feature:
  `docs(FEAT-001): requirements`, `feat(FEAT-001): deposit endpoint`.
- Commit trailer: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`

## Commands

Not yet available. Added in Phase 5 (`./mvnw verify`) and Phase 3 (`scripts/gates/*.sh`).

## Working style

This is a learning project: explain the *why* behind design decisions briefly.
Stop for human review at the end of each roadmap phase.
