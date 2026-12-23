# Architecture Decision Records

An ADR captures one significant decision: its context, the decision, and its consequences.
ADRs are **immutable once accepted**. To change a decision, write a new ADR that supersedes the old one
and update the old one's status to `Superseded by ADR-XXXX`.

Format: [Michael Nygard's template](0001-record-architecture-decisions.md#format).
Owner: the **Principal Engineer** agent drafts; the **human** approves (gate G2).

| # | Title | Status |
|---|---|---|
| [0001](0001-record-architecture-decisions.md) | Record architecture decisions | Accepted |
| [0002](0002-agentic-development-architecture.md) | Agentic development architecture | Accepted |
| [0003](0003-use-maven-as-build-tool.md) | Use Maven as build tool | Accepted |
| [0004](0004-bash-for-hooks-and-gate-scripts.md) | Bash for hooks and gate scripts | Accepted |
| [0005](0005-in-memory-persistence-initially.md) | In-memory persistence initially | Accepted |
| [0006](0006-branching-and-merge-strategy.md) | Branching and merge strategy | Superseded by ADR-0010 |
| [0007](0007-hook-based-enforcement-of-agent-boundaries.md) | Hook-based enforcement of agent boundaries | Accepted (with conditions) |
| [0008](0008-node-json-helper-for-hooks.md) | Node.js JSON helper for hook scripts | Accepted (with conditions) |
| [0009](0009-workflow-state-machine-for-orchestration.md) | Workflow state machine for orchestration | Accepted |
| [0010](0010-branching-and-merge-strategy-with-remote.md) | Branching and merge strategy with a remote | Accepted |
| [0011](0011-money-value-object-and-json-amounts.md) | Money value object and string amounts in the API | Accepted |
| [0012](0012-stage-prs-and-github-mcp.md) | One PR per stage, merge as approval, GitHub MCP | Accepted (amends 0009, 0010) |
| [0013](0013-idempotency-key-for-deposits.md) | Idempotency-Key header and once-only recording of deposits | Accepted |