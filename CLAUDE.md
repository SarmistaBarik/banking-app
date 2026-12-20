# Banking Service Kata

Java 17 / Spring Boot 3 / Maven REST API: **deposit**, **withdraw**, **check balance**.
The real goal is exploring **agentic software development**: an orchestrator coordinating
specialised agents through a gated SDLC, with human approval for important decisions.

**Current phase:** 3 (Harness). No application code yet. See the roadmap in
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
| `logs/execution-log.md` | Append-only cross-feature audit log | Orchestrator |
| `logs/agent-runs.jsonl`, `logs/guard-decisions.jsonl` | Automatic logs of agent runs and blocked/asked tool calls | Hooks |
| `.claude/agents/` | The six role subagents (prompt, tools, model) | Human approves changes |
| `.claude/settings.json`, `.claude/hooks/` | Harness hooks: ownership guards, logging, context injection | Human only |
| `scripts/gates/`, `scripts/tests/` | Quality-gate scripts and harness tests (`docs/architecture/harness.md`) | Human only |

Read documents **on demand** when your task needs them. Do not load everything up front.

## Rules for every agent and session

1. **ADRs are binding.** Never contradict an accepted ADR. If one seems wrong, stop and raise it;
   don't work around it. Key ones: Maven (0003), bash scripts (0004), in-memory persistence (0005),
   `master` trunk + PR/MR merges (0006).
2. **Stay in your lane.** Write only to the paths your role owns (architecture doc §4). This is **enforced by hooks**:
   a blocked tool call is the harness working. Do not try to work around it; report it.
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

| Purpose | Command |
|---|---|
| Gate G0: agent definitions valid | `bash scripts/gates/lint-agents.sh` |
| Gate G1 pre-check: story ready for human | `bash scripts/gates/g1-story.sh work/FEAT-NNN-x` |
| Gate G3: build, tests, formatting | `bash scripts/gates/g3-build.sh` |
| Gate G4: verify, coverage ≥ 80 %, AC traceability, QA PASS | `bash scripts/gates/g4-tests.sh work/FEAT-NNN-x` |
| Gate G5: both reviews APPROVE, no blocker/major | `bash scripts/gates/g5-review.sh work/FEAT-NNN-x` |
| Harness self-tests | `bash scripts/tests/test-hooks.sh` · `bash scripts/tests/test-gates.sh` |
| Live hook-enforcement probes (API credits; sandboxed) | `bash scripts/tests/probe-hooks-live.sh` |

Gate exit code 0 = PASS, 1 = FAIL. The Maven build (`./mvnw verify`) arrives in Phase 5.
Prerequisite: **Node.js on PATH** (hooks fail closed without it). Hooks are guardrails, not an OS sandbox.

## Working style

This is a learning project: explain the *why* behind design decisions briefly.
Stop for human review at the end of each roadmap phase.
