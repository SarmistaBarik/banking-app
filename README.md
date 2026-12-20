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

Phase 0 (Foundations) of the [roadmap](docs/architecture/agentic-architecture.md#10-incremental-roadmap).
No application code exists yet. This is intentional: the process is built before the product.

## Tech decisions at a glance

| Area | Choice | ADR |
|---|---|---|
| Language / framework | Java 17, Spring Boot 3 | — (given) |
| Build tool | Maven | [ADR-0003](docs/adr/0003-use-maven-as-build-tool.md) |
| Hook & gate scripts | bash (Git Bash on Windows) | [ADR-0004](docs/adr/0004-bash-for-hooks-and-gate-scripts.md) |
| Persistence | In-memory (behind a repository interface) | [ADR-0005](docs/adr/0005-in-memory-persistence-initially.md) |
| Branching / merging | `master` trunk, feature branches, PR/MR approval | [ADR-0006](docs/adr/0006-branching-and-merge-strategy.md) |
