# Agentic Development Architecture

> Status: Accepted (see [ADR-0002](../adr/0002-agentic-development-architecture.md)). Last updated 2026-12-20.

## 1. Guiding principle

**LLMs are probabilistic, so wrap them in deterministic structure.**

| Concern | Owned by | Why |
|---|---|---|
| Judgment (what to build, how, is it good) | **Agents** (subagents with focused prompts) | Where LLMs add value |
| Process (stage order, gates, permissions) | **Harness** (hooks, gate scripts, state file) | Rules enforced by code don't get forgotten when context grows |
| Important decisions | **Human** (approval gates) | Accountability, and a check on agents being confidently wrong |

## 2. Overview

```
                         ┌──────────────────────┐
                         │        HUMAN         │  approves requirements,
                         │                      │  design/ADRs, PR/MR merge
                         └──────────▲───────────┘
                                    │ approval requests
┌───────────────────────────────────┴──────────────────────────────────┐
│  ORCHESTRATOR = main Claude Code session + /feature skill            │
│  reads state.json → picks next stage → delegates → runs gate →       │
│  records result → asks human when required                           │
└──┬──────────┬───────────┬───────────┬────────────┬────────────┬──────┘
┌──▼───┐  ┌───▼─────┐ ┌───▼────┐  ┌───▼───┐  ┌─────▼────┐  ┌────▼─────┐
│  PO  │  │Principal│ │Software│  │  QA   │  │  Code    │  │ Security │
│      │  │Engineer │ │Engineer│  │Engineer│ │ Reviewer │  │ Reviewer │
└──┬───┘  └───┬─────┘ └───┬────┘  └───┬───┘  └─────┬────┘  └────┬─────┘
   └──────────┴───────────┴─────┬─────┴────────────┴────────────┘
                                │ read/write files only
              ┌─────────────────▼───────────────────┐
              │  SHARED ARTIFACTS (git-versioned)   │
              │  work/FEAT-xxx/  docs/  src/        │
              └─────────────────────────────────────┘
 HARNESS: hooks (PreToolUse / PostToolUse / SubagentStop / SessionStart),
          gate scripts (mvn verify, coverage, static analysis), execution log
```

The orchestrator is the **main session**, not a subagent, because Claude Code subagents cannot spawn subagents.

## 3. Orchestrator responsibilities

1. **Read state:** `work/FEAT-xxx/state.json` (current stage, gate results, loop counters).
2. **Route:** delegate to the right agent with a brief of file paths plus the task (paths, not pasted content).
3. **Run gates:** execute deterministic gate scripts and interpret the results.
4. **Manage loops:** send failures back to the right agent. Max **3** iterations, then escalate to the human.
5. **Request approval:** at human gates, summarise and ask explicitly.
6. **Record:** update `state.json`, append to the logs, commit the stage.
7. **Never** writes production code, tests, requirements or designs itself.

## 4. Agents

Principle: **maker/checker separation.** Reviewers are read-only, and builders cannot change their own requirements.

| Agent | Owns (may write) | Reads | Must NOT | Returns |
|---|---|---|---|---|
| Product Owner | `work/*/story.md`, `docs/requirements/` | Human request, requirements | Design or code | Story, Given/When/Then ACs, business rules, open questions |
| Principal Engineer | `work/*/design.md`, `docs/architecture/`, `docs/adr/` | Story, architecture, code | Write production code | Design, ADRs, task breakdown |
| Software Engineer | `src/main/**`, `src/test/**` (unit) | Story, design, ADRs | Change requirements/ADRs; add undesigned dependencies | TDD code, implementation notes |
| QA Engineer | `src/test/**` (acceptance/integration), `work/*/qa-report.md` | Story ACs, code | Modify `src/main/**` | Acceptance tests mapped 1:1 to ACs, QA report |
| Code Reviewer | `work/*/review.md` | Diff, design, conventions | Edit code | Findings (blocker/major/minor) and a verdict |
| Security Reviewer | `work/*/security.md` | Diff, dependencies, config | Edit code | Findings (validation, money precision, concurrency, info leakage, CVEs) |

**Enforcement layers** (weakest to strongest): system prompt → tool allowlist in agent frontmatter → `PreToolUse` path-guard hook.

### Agent definitions (`.claude/agents/`)

| Agent | File | Model | Tools | Rationale |
|---|---|---|---|---|
| Product Owner | `product-owner.md` | sonnet | Read, Grep, Glob, Write, Edit | Writes documents; no shell needed |
| Principal Engineer | `principal-engineer.md` | opus | Read, Grep, Glob, Write, Edit | Deepest reasoning; errors here compound downstream |
| Software Engineer | `software-engineer.md` | sonnet | Read, Grep, Glob, Write, Edit, Bash | Needs a shell to build and test; high volume, so a cost-efficient model |
| QA Engineer | `qa-engineer.md` | sonnet | Read, Grep, Glob, Write, Edit, Bash | Needs a shell to run tests |
| Code Reviewer | `code-reviewer.md` | opus | Read, Grep, Glob, Write | No Edit/Bash: `Write` only for its report; the diff is prepared by the orchestrator |
| Security Reviewer | `security-reviewer.md` | opus | Read, Grep, Glob, Write | Same; scan output comes from harness gate scripts |

Principle: **running things belongs to the harness; judgment belongs to the agents.** Reviewers have no shell, so
"read-only" isn't undermined by `echo > file`. Tool allowlists are per *tool*, not per *path*: path boundaries are
prompt-only until the Phase 3 hooks. Dry-run evidence: `logs/phase-2-agent-dry-runs.md`.

## 5. Workflow and handoffs

```
 Intake ─► [PO] Requirements ─► G1 ◆HUMAN approves story
        ─► [PE] Design + ADRs ─► G2 ◆HUMAN approves design/ADRs
        ─► [SE] Implement (TDD) ─► G3 ⚙ build + unit tests + format + static analysis
        ─► [QA] Acceptance tests ─► G4 ⚙ tests green + coverage ≥ threshold + every AC has a test
        ─► [CR ∥ SR] Review (parallel) ─► G5 ⚙ no blocker/major findings
                 ▲                                   │ fail (max 3 loops → escalate)
                 └──────────── [SE] fix ◄────────────┘
        ─► G6 ◆HUMAN approves PR/MR ─► merge to master
```

◆ = human gate, ⚙ = automated gate.

### Work-item folder (the handoff contract)

```
work/FEAT-001-deposit/
  state.json     ← source of truth: stage, gate results, loop counters
  story.md       ← PO
  design.md      ← PE
  qa-report.md   ← QA
  review.md      ← Code Reviewer
  security.md    ← Security Reviewer
  log.md         ← append-only feature log
```

Why files: subagents start cold, files avoid paraphrase loss, they are durable and auditable in git,
and work can resume across sessions.

Every brief follows `docs/templates/handoff-brief.md`: **Inputs · Task · Outputs · Definition of done · Constraints**.

## 6. Context management

| Layer | Content | Loaded |
|---|---|---|
| `CLAUDE.md` | Purpose, conventions, workflow rules, project map (target < 150 lines) | Always (main session) |
| `.claude/agents/*.md` | Role, boundaries, output format | When that agent runs |
| `.claude/skills/*` | Procedures (`/feature`, `/adr`, `/gate`, `/retro`) | When invoked |
| `work/FEAT-xxx/*` | Stage artifacts | By path, only as needed |
| `docs/` | Architecture, ADRs, requirements | On demand |

Techniques: subagents as context firewalls; only summaries come back (artifacts stay on disk);
a `SessionStart` hook injects current state; everything important lives in files, so `/compact` and new sessions lose nothing.

## 7. Claude Code mechanisms

Implemented in Phase 3; details, policy tables and test instructions in [harness.md](harness.md).

| Mechanism | Use |
|---|---|
| Hooks | `PreToolUse` path guards per stage, block force-push / direct push to `master` / secrets; `PostToolUse` Java formatting; `SubagentStop` logging; `SessionStart` state injection |
| Skills | `/feature`, `/adr`, `/gate`, `/retro` |
| Subagents | The six roles |
| MCP | Phase 7: custom workflow-state server (`get_state`, `advance_stage`, `record_gate`, which refuses illegal transitions); Git hosting MCP for PR/MR |

## 8. Repository structure

```
banking-app/
├── CLAUDE.md
├── README.md
├── .gitignore
├── .claude/
│   ├── settings.json        # hooks, permissions (committed)
│   ├── agents/              # six subagent definitions
│   ├── skills/              # feature/, adr/, gate/, retro/
│   └── hooks/               # bash hook scripts
├── docs/
│   ├── requirements/
│   ├── architecture/
│   ├── adr/
│   └── templates/
├── work/                    # one folder per feature
├── logs/execution-log.md
├── scripts/gates/           # bash gate scripts
├── tools/workflow-mcp/      # Phase 7
├── pom.xml, mvnw            # Phase 5
└── src/                     # Phase 5+
```

`docs/` = lasting truth; `work/` = history of how each change came about.

## 9. Version control

See [ADR-0006](../adr/0006-branching-and-merge-strategy.md): `master` trunk, `feature/FEAT-NNN-*` branches,
one Conventional Commit per stage, merge via PR/MR only (= gate G6).

## 10. Incremental roadmap

| Phase | Deliverable | Concepts |
|---|---|---|
| 0. Foundations | `.gitignore`, README, docs skeleton, ADR-0001…0006 | ADRs, repo hygiene |
| 1. Context | `CLAUDE.md`, conventions, templates | Context engineering |
| 2. Agents | Six subagent definitions, each dry-run in isolation | Subagents, tool restriction |
| 3. Harness | Hooks and gate scripts; prove a guard blocks a forbidden write | Harness engineering |
| 4. Orchestrator | `/feature` skill, `state.json` schema; dry run to G2 | Orchestration, handoffs, HITL |
| 5. Walking skeleton | Spring Boot 3 / Java 17 / Maven project built through the pipeline | First full loop on low-stakes work |
| 6. Features | FEAT-001 Balance → FEAT-002 Deposit → FEAT-003 Withdraw, with PR/MR flow | Real loops, review cycles |
| 7. MCP | Workflow-state MCP server; Git hosting MCP | MCP, tool design |
| 8. Loop improvement | `/retro` skill that proposes prompt/harness improvements from logs | Meta-level loop engineering |

Each phase ends with a commit and human review.
