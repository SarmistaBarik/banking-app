# Banking Service Kata

Java 17 / Spring Boot 3 / Maven REST API: **deposit**, **withdraw**, **check balance**.
The real goal is exploring **agentic software development**: an orchestrator coordinating
specialised agents through a gated SDLC, with human approval for important decisions.

**Current phase:** 6 (Features). Phase 5 walking skeleton merged (FEAT-000, PR #4). See the roadmap in
`docs/architecture/agentic-architecture.md` §10.

## Project map

| Path | What | Owner |
|---|---|---|
| `docs/architecture/agentic-architecture.md` | How the agentic system works | Principal Engineer |
| `docs/architecture/orchestrator.md` | `/feature` skill, workflow states and transitions | Principal Engineer |
| `docs/adr/` | Architecture Decision Records (binding constraints) | Principal Engineer, approved by human |
| `docs/requirements/` | Backlog, glossary, business rules | Product Owner |
| `docs/conventions.md` | Coding, testing, commit standards | Principal Engineer |
| `docs/templates/` | Required formats for every agent output and handoff | — |
| `work/FEAT-NNN-*/` | One folder per feature: `state.json` (via `state.sh` only), `log.md`, briefs, gate logs + stage artifacts | Orchestrator / role agents |
| `logs/execution-log.md` | Append-only cross-feature audit log (feature rows written by `state.sh`) | Orchestrator |
| `logs/agent-runs.jsonl`, `logs/guard-decisions.jsonl` | Automatic logs of agent runs and blocked/asked tool calls | Hooks |
| `.claude/agents/` | The six role subagents (prompt, tools, model) | Human approves changes |
| `.claude/skills/feature/` | The `/feature` orchestration procedure | Human approves changes |
| `.claude/settings.json`, `.claude/hooks/`, `.mcp.json` | Harness hooks (ownership and GitHub guards, logging, context injection), GitHub MCP server | Human only |
| `scripts/gates/`, `scripts/workflow/`, `scripts/tests/` | Gates, workflow state machine, harness tests (`docs/architecture/harness.md`) | Human only |

Read documents **on demand** when your task needs them. Do not load everything up front.

## Rules for every agent and session

1. **ADRs are binding.** Never contradict an accepted ADR. If one seems wrong, stop and raise it;
   don't work around it. Key ones: Maven (0003), bash scripts (0004), in-memory persistence (0005),
   `master` trunk + PR merges (0010, supersedes 0006), hook enforcement (0007), workflow state machine (0009),
   one PR per stage and GitHub MCP (0012).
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
Delegate to the subagent that owns the work. **Run features with the `/feature` skill** (`.claude/skills/feature/`).

**Lifecycle** (full detail: `docs/architecture/orchestrator.md`):

```
Requirements [BA] → G1 ⚙ → PR ◆human merges → Design [PE] → G2 ⚙ → PR ◆human merges
→ Implement [Developer] → G3 ⚙ → Acceptance tests [QA] → G4 ⚙ → PR → Review [PE ∥ Security] → G5 ⚙ → G6 ◆human merges
```

Agent IDs: BA = `product-owner` (the human is the Product Owner), Developer = `software-engineer`.

- **`work/FEAT-NNN-*/state.json` is the source of truth and changes only through `bash scripts/workflow/state.sh`**
  (the hook denies direct edits). It refuses illegal transitions; a `REFUSED` is the harness working: report it.
- ◆ **Human gates:** the human approves by **merging the stage's PR**, nothing else. No later agent starts before
  `state.sh merged` has verified the merge; it also sets the `Status:` lines and accepts the design's new ADRs.
  Feedback on the PR: `state.sh changes-requested`, fixed in the same PR. Approvals are bound to a hash of the files.
- **Every stop tells the human what is done, what they do now (with the link) and which agent follows.**
- ⚙ **Automated gates:** `state.sh gate` runs the gate script and routes a failure back to the owning agent.
- **Fix loops are capped at 3 per gate** (enforced by `state.sh`), then escalate to the human with a summary of what keeps failing.
- Briefs to agents use `docs/templates/handoff-brief.md`. Pass **file paths, not pasted content**.
- `state.sh` appends every transition to the feature `log.md` and `logs/execution-log.md`; commit after each passed gate.
- **Human answers to open questions go back to the product-owner** to be folded into `story.md`.
  G1 passes only when the story file itself has no unanswered questions; answers living only in a brief don't count.
- **Never substitute agents.** If a role agent is missing or fails to load, stop and report it. Never fall
  back to `general-purpose` or do the work yourself, because that silently removes the role's tool restrictions.
- Agent definitions and skills load at session start: after changing `.claude/agents/` or `.claude/skills/`, restart the session.

**Also ask the human before:** accepting a new ADR, adding a dependency, changing gates/hooks/agent
definitions, pushing (except the active feature's own branch after a passed gate, ADR-0012), or anything hard to reverse.

## Git

- Trunk: `master` (protected: PR required). Features: `feature/FEAT-NNN-short-name`; harness work: `chore/<topic>`. Both merge via PR.
- One commit per completed stage, Conventional Commits, scoped by feature:
  `docs(FEAT-001): requirements (G1 check passed)`, `feat(FEAT-001): implementation (G3 passed)`.
- Commit trailer: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`

## Commands

| Purpose | Command |
|---|---|
| Run a feature through the lifecycle | `/feature` (continue) · `/feature new "<request>"` · `/feature resume FEAT-NNN` · `/feature status` · `/feature dry-run "<request>"` |
| Workflow state (show, transitions) | `bash scripts/workflow/state.sh show work/FEAT-NNN-x` (no args: command list) |
| Gate G0: agent definitions valid | `bash scripts/gates/lint-agents.sh` |
| Gate G1 pre-check: story ready for human | `bash scripts/gates/g1-story.sh work/FEAT-NNN-x` |
| Gate G2 pre-check: design ready for human | `bash scripts/gates/g2-design.sh work/FEAT-NNN-x` |
| Gate G3: build, tests, formatting | `bash scripts/gates/g3-build.sh` |
| Gate G4: verify, coverage ≥ 80 %, AC traceability, QA PASS | `bash scripts/gates/g4-tests.sh work/FEAT-NNN-x` |
| Gate G5: both reviews APPROVE, no blocker/major | `bash scripts/gates/g5-review.sh work/FEAT-NNN-x` |
| Harness self-tests | `bash scripts/tests/test-hooks.sh` · `bash scripts/tests/test-gates.sh` · `bash scripts/tests/test-workflow.sh` |
| Live hook-enforcement probes (API credits; sandboxed) | `bash scripts/tests/probe-hooks-live.sh` |

Gate exit code 0 = PASS, 1 = FAIL. The Maven build (`./mvnw verify`) arrives in Phase 5.
Prerequisite: **Node.js on PATH** (hooks and `state.sh` fail closed without it) and, for features, the GitHub MCP server
(`docs/architecture/orchestrator.md` §11). Hooks are guardrails, not an OS sandbox.

## Working style

This is a learning project: explain the *why* behind design decisions briefly.
Stop for human review at the end of each roadmap phase.
