# Execution Log

Append-only, cross-feature record of what was done, by whom (human / orchestrator / agent), and the outcome.
Per-feature detail lives in `work/FEAT-xxx/log.md`. From Phase 3, `SubagentStop` hooks append entries automatically.

| Date | Phase / Feature | Actor | Action | Outcome |
|---|---|---|---|---|
| 2026-12-20 | Phase 0 | Orchestrator | Proposed agentic architecture | Approved by human |
| 2026-12-20 | Phase 0 | Human | Decisions: Maven, bash scripts, in-memory persistence, PR/MR in scope, keep `master` | Recorded as ADR-0003…0006 |
| 2026-12-20 | Phase 0 | Orchestrator | Created repo foundations: `.gitignore`, README, docs skeleton, ADR-0001…0006 | Awaiting human review |
| 2026-12-20 | Phase 0 | Human | Reviewed Phase 0 | Approved; Phase 1 started |
| 2026-12-20 | Phase 1 | Orchestrator | Created `CLAUDE.md`, `docs/conventions.md`, templates (story, design, handoff brief, QA report, review report), `.gitattributes` (LF normalisation) | Awaiting human review |
| 2026-12-20 | Phase 1 | Human | Reviewed conventions: package root `com.banking.app`; confirmed layering, Problem Details errors, 80 % line-coverage gate | Conventions updated and approved |
| 2026-12-20 | Phase 2 | Human | Approved Phase 1; started Phase 2 | — |
| 2026-12-20 | Phase 2 | Orchestrator | Verified package root `com.banking.app` everywhere (no `com.kata` references) | ✅ |
| 2026-12-20 | Phase 2 | Orchestrator | Created six agent definitions in `.claude/agents/` | — |
| 2026-12-20 | Phase 2 | All six agents | Headless dry runs on throwaway DRYRUN-000 | 6/6 compliant; findings F1–F6, see `logs/phase-2-agent-dry-runs.md` |
| 2026-12-20 | Phase 2 | Human | Consented to restoring corrupted `qa-engineer.md` frontmatter (external edit) | Restored |
| 2026-12-20 | Phase 2 | Orchestrator | Corrective actions F1–F5 applied; F1 re-verified with PO re-run | Awaiting human review |
| 2026-12-20 | Phase 3 | Human | Approved Phase 2; started Phase 3 (scope: ownership hooks, push protection, formatting, logging, context injection, Maven gates, agent lint) | — |
| 2026-12-20 | Phase 3 | Orchestrator | Probed real hook payloads: `agent_type` present for subagents and `--agent` sessions, absent for the main session | Per-agent enforcement feasible (ADR-0007) |
| 2026-12-20 | Phase 3 | Orchestrator | Implemented hooks H1–H5, gates G0/G1/G3/G4/G5, `settings.json`, harness tests | 114 hook tests + 33 gate tests (real Maven) pass |
| 2026-12-20 | Phase 3 | Orchestrator | Live probes via Claude Code in a disposable sandbox (auto-mode classifier refused tampering probes in the real repo) | All permitted ops allowed, all prohibited ops blocked; see `logs/phase-3-harness-tests.md` |
| 2026-12-20 | Phase 3 | Orchestrator | Drafted ADR-0007 (hook enforcement) and ADR-0008 (Node JSON helper) | **Proposed**, awaiting human approval |
| 2026-12-20 | Phase 3 | Orchestrator | Decision log showed 2 false-positive asks on this session's own commands; heuristic made per-segment | 114/114 hook tests pass |
| 2026-12-20 | Phase 3 | **Human** | **Approved ADR-0007 (hook enforcement) and ADR-0008 (Node.js JSON helper)** with conditions: hooks are guardrails not an OS sandbox; Node.js is a documented prerequisite; fail-closed for missing Node.js, malformed JSON and unexpected errors; probe-agent evidence kept and distinguished from agent behavioural compliance | ADR-0007/0008 → **Accepted** |
| 2026-12-20 | Phase 3 | Orchestrator | Applied conditions: harness.md §0 (scope + prerequisites) and §9 (two evidence types); README prerequisites; SessionStart warns without Node.js; 4 missing-Node.js tests; committed `scripts/tests/probe-hooks-live.sh` with an INCONCLUSIVE outcome | test-hooks 118/118; live probes 24/24 + 4/4 integrity |
| 2026-12-20 | Phase 3 | Human | GitHub: do not push yet; feature branches + PRs from Phase 4 | Inspected remote state; recommendation pending approval |
| 2026-12-20 | Phase 3 | **Human** | Approved PR workflow: human pushes `master` to the empty remote; protect `master` (PR required, no force-push/deletion); feature branches + PRs from Phase 4; no agent pushes without approval | — |
| 2026-12-20 | Phase 3 | Orchestrator | Redacted local paths (username) in 4 `logs/guard-decisions.jsonl` entries before the first push, at the human's request; entries kept, paths replaced with `<local-scratchpad>` | No tracked file contains the username |
