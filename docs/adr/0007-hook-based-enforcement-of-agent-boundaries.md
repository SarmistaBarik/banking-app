# ADR-0007: Hook-based enforcement of agent boundaries

- **Status:** Accepted (2026-12-20, approved by the human with conditions; see below)
- **Date:** 2026-12-20
- **Deciders:** Human (project owner); drafted by the orchestrator during harness work

## Context

Phase 2 showed that agent prompts and tool allowlists alone leave gaps: tools are restricted per *tool*,
not per *path*, so a reviewer with `Write` could write anywhere, and SE/QA `Bash` could touch any file.
All agents complied in the dry runs, but compliance isn't enforcement. Claude Code hooks receive the acting
agent's identity (`agent_type`), verified empirically for both `--agent` sessions and Agent-tool delegation.

## Decision

1. Enforce file ownership with a `PreToolUse` hook keyed on `agent_type`, using one ownership table
   (`.claude/hooks/guard-files.sh`) as the single source of truth.
2. **Fail closed:** any uncertainty (bad payload, unresolvable path, crash, missing library) blocks. Because Claude
   Code treats non-2 exit codes as non-blocking, guards convert every unexpected exit into exit 2.
3. Role agents' shells are restricted by an **allowlist** of single commands, not a denylist.
4. Harness files (`CLAUDE.md`, `.claude/**`, `scripts/**`, `.gitignore`, `.gitattributes`) are **denied** to all agents
   and require **human approval ("ask")** for the main session.
5. Force-push and any push to `master` are denied for every actor (ADR-0006).
6. Unknown or built-in agents may not write inside the repository, so the "never substitute agents" rule is enforced.
7. Gate thresholds live in a protected config file without environment overrides; coverage is computed by the gate.

## Conditions of acceptance (human, 2026-12-20)

1. **Guardrails, not a sandbox.** Hooks enforce boundaries on Claude Code tool calls only. They are *not* an
   OS-level security sandbox. They don't constrain processes started by allowed commands (e.g. Maven plugins,
   test code), edits made outside Claude Code, or a user who disables hooks. Real isolation would need OS or
   container controls (separate user, read-only mounts, devcontainer). See harness.md §10.
2. **Fail closed is mandatory** for missing Node.js, malformed payload JSON and unexpected errors. Each is covered by
   an automated test in `scripts/tests/test-hooks.sh`.
3. **Two kinds of evidence are kept separate.** Probe-agent tests prove *hook enforcement* independently of prompts;
   real-agent dry runs prove the actual agents' *behavioural compliance*. Neither substitutes for the other
   (harness.md §9).

## Consequences

- **+** Boundaries hold even if an agent drifts, is prompt-injected, or misreads its brief (demonstrated with probe agents).
- **+** Every deny/ask is logged (`logs/guard-decisions.jsonl`) for audit and retrospectives.
- **−** About 0.6 s of latency per write/shell tool call on Windows.
- **−** Changing ownership means editing the hook (human-only), which is intentional friction.
- **−** The main session's "don't build" rule remains prompt-level (see harness.md §10).

## Alternatives considered

- **`permissions` rules in `settings.json`** (`Edit(path)` allow/deny): official and simple, but **session-wide**. They can't
  distinguish the software-engineer from the code-reviewer inside one orchestrated session.
- **Stage-keyed enforcement** (allow paths by the current workflow stage in `state.json`): the fallback if `agent_type`
  were unavailable. Weaker, because two agents run in parallel in the review stage.
