# Banking Service Kata

A Java 17 / Spring Boot REST API offering three operations:

1. Deposit money
2. Withdraw money
3. Check account balance

**The banking service is the vehicle, not the destination.** The main goal is to explore
*agentic software development* with Claude Code across the full software development lifecycle:
an orchestrator coordinating specialised AI agents (Product Owner, Principal Engineer,
Software Engineer, QA Engineer, Code Reviewer, Security Reviewer), with quality gates
between stages and human approval for important decisions.

## Where to start

| You want to… | Read |
|---|---|
| Understand the agentic architecture | [docs/architecture/agentic-architecture.md](docs/architecture/agentic-architecture.md) |
| See why decisions were made | [docs/adr/](docs/adr/README.md) |
| See what happened and when | [logs/execution-log.md](logs/execution-log.md) |
| See the requirements | [docs/requirements/](docs/requirements/README.md) |

## Status

Phase 4 (Orchestrator) of the [roadmap](docs/architecture/agentic-architecture.md#10-incremental-roadmap).
No application code exists yet. This is intentional: the process is built before the product.

## Prerequisites

- **Node.js** on `PATH`: required by the Claude Code hooks (ADR-0008). Without it, the guards block all writes (fail closed).
- bash (Git Bash on Windows) and git; JDK 17+ and Maven for the build and the quality gates.

Hooks are guardrails inside Claude Code, not an OS-level sandbox ([harness.md](docs/architecture/harness.md#0-scope-and-prerequisites)).

## Tech decisions at a glance

| Area | Choice | ADR |
|---|---|---|
| Language / framework | Java 17, Spring Boot 3 | — (given) |
| Build tool | Maven | [ADR-0003](docs/adr/0003-use-maven-as-build-tool.md) |
| Hook & gate scripts | bash (Git Bash on Windows) | [ADR-0004](docs/adr/0004-bash-for-hooks-and-gate-scripts.md) |
| Agent boundaries | Hook enforcement, fail-closed | [ADR-0007](docs/adr/0007-hook-based-enforcement-of-agent-boundaries.md) |
| Hook JSON parsing | Node.js helper | [ADR-0008](docs/adr/0008-node-json-helper-for-hooks.md) |
| Persistence | In-memory (behind a repository interface) | [ADR-0005](docs/adr/0005-in-memory-persistence-initially.md) |
| Branching / merging | `master` trunk (protected), feature and chore branches, PR approval | [ADR-0010](docs/adr/0010-branching-and-merge-strategy-with-remote.md) (supersedes ADR-0006) |
| Workflow orchestration | `/feature` skill + deterministic state machine (`scripts/workflow/state.sh`) | [ADR-0009](docs/adr/0009-workflow-state-machine-for-orchestration.md) |
