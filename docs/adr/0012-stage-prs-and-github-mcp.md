# ADR-0012: One PR per stage, merge as approval, GitHub MCP

- **Status:** Accepted (by the human's merge of the PR that adds this ADR)
- **Date:** 2026-12-23
- **Deciders:** Human (project owner, approved the proposal on 2026-12-23); drafted by the orchestrator session
- **Amends:** ADR-0009 (how G1/G2 are approved, stage order), ADR-0010 (push approval, PR creation, one PR per feature).
  Everything else in both stays in force.

## Context

G1 and G2 were approved in chat, and a feature reached GitHub only as one PR at the end. The human wants to review
requirements and architecture as PRs, to comment there, and to be sure that no later agent starts before the merge. A chat
approval is recorded on the orchestrator's word; a merge can be checked. Agents also need GitHub Issues and PR comments,
but MCP tool calls bypass the file and shell guards (H1, H2).

## Decision

1. **Three PRs per feature, from one branch:** requirements (G1), architecture (G2), implementation (G6). The branch is
   fast-forwarded to `master` after each merge. Feedback goes into the same PR.
2. **The human's merge is the approval.** `state.sh merged` proves it with git (the PR's commit is in `origin/master`) and
   refuses otherwise. Chat approvals count only in dry runs. This requires merge commits; squash and rebase are refused.
3. **The implementation PR opens before the review**, after G3 and G4. The **principal-engineer reviews the code** and
   replaces the code-reviewer in the workflow. QA and the security-reviewer stay as independent checks, because the PE
   reviews an implementation of its own design. The PE verdict is posted as a comment; G5 enforces it.
4. **Standing push approval, limited to the active feature's own branch** and to work whose gate has passed. All other
   pushes still need the human's approval. No force-push, no push to `master`, no merging by any agent or session.
5. **GitHub MCP** (GitHub's hosted server, `.mcp.json`) for issues, PRs, comments and reviews. Branches are pushed with git.
   Limits, from strongest to weakest: a token without Contents: write (cannot merge or change files); hook H6
   `guard-github.sh` (tools per role, this repository only); the tool list requested in `.mcp.json`; the agents' `tools:`.
6. **The BA keeps the agent ID `product-owner`**; the human is the Product Owner. A rename would touch 16 files for no
   change in behaviour.

## Consequences

- **+** The next agent cannot start on anyone's say-so, and every approval has a link and a commit.
- **+** Requirements ↔ issue ↔ PRs ↔ merge commits are recorded in `state.json`.
- **−** Three merges per feature instead of one.
- **−** Approval records (`Status:` lines, accepted ADRs) reach `master` one PR later than the merge they describe.
- **−** Features now depend on GitHub, a token and the network. Without them the workflow stops; it doesn't degrade.
- **−** All agents act under the human's GitHub account, so GitHub itself doesn't show which comments came from an agent.

## Alternatives considered

- **Ask GitHub's API for the merge status:** would also accept squash merges, but needs a token in the script or the
  orchestrator's report. Git proves the same fact without either.
- **A branch per stage:** more branches and state for the same result.
- **`gh` CLI:** not installed, and it would give the main session merge rights through the shell.
- **A separate bot account:** would allow formal GitHub approvals; more setup than this project needs now.
