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
| 2026-12-20 | Phase 3 | Orchestrator | Formal Phase 3 validation, step 1: `scripts/tests/test-hooks.sh` | 118/118, exit 0; missing-Node.js fail-closed cases pass |
| 2026-12-20 | Phase 3 | Orchestrator | Formal Phase 3 validation, step 2: `scripts/tests/probe-hooks-live.sh` (cost approved by human) in a disposable sandbox without git remotes | 24/24 live cases + 4/4 integrity, 0 inconclusive; sandbox removed; real repo verified unchanged |
| 2026-12-21 | Phase 4 | Human | Started Phase 4 (Orchestrator); asked for a design proposal before any implementation | — |
| 2026-12-21 | Phase 4 | Orchestrator | Proposed the `/feature` design: deterministic workflow state machine, `state.json` schema, transition table, retry cap, human gates, logging; decisions D1–D10 | **Approved by human** with the recommended options |
| 2026-12-21 | Phase 4 | Orchestrator | Implemented `scripts/workflow/` (state.sh/js/schema), `g2-design.sh`, `/feature` skill, H1 main-session policy (deny `state.json`, ask on role-owned paths), H5 status/branch, review template "Fix loop", CLAUDE.md, README | test-workflow 98, test-gates 34, test-hooks 131 |
| 2026-12-21 | Phase 4 | Orchestrator | Test-isolation defect: the implicit-push-on-master hook test depended on this repo's checked-out branch; given its own fixture repo, assertion unchanged | test-hooks 131/131 |
| 2026-12-21 | Phase 4 | Orchestrator | Process finding: one orchestrator edit to a protected test file via a python heredoc produced no "ask" (main-session shell heuristic does not see interpreter writes) | Disclosed to human; recorded in harness.md §10 |
| 2026-12-21 | Phase 4 | Principal Engineer | Documented the orchestrator (`orchestrator.md`, architecture and harness updates); drafted ADR-0009 (workflow state machine) and ADR-0010 (branching with a remote, supersedes ADR-0006) | Both **Proposed**; 9 risks reported |
| 2026-12-21 | Phase 4 | Human | Reviewed the full diff; approved fixing risks 1–6 and redacting the username from the decision log | — |
| 2026-12-21 | Phase 4 | Orchestrator | Fixes: withdrawn approvals reset Status lines and return this feature's ADRs to Proposed; dry runs leave tracked logs untouched; only Proposed ADRs hashed; state.sh evidence files denied to the main session; H5 cap includes grants; fix-loop commit subjects. Mutation checks: 6/6 detected | test-workflow 108, test-hooks 135, test-gates 34, G0 PASS |
| 2026-12-21 | Phase 4 | Human + Orchestrator | Committed on `chore/phase-4-orchestrator`: `a810ab7` (human, modified files) + `39f522a` (new files missed by the first commit) | — |
| 2026-12-21 | Phase 4 | **Human** | Approved pushing `chore/phase-4-orchestrator` to origin for a PR into `master` | Pending: PR (G6-style), ADR-0009/0010 decision, session restart, live dry run to G2 |
| 2026-12-21 | Phase 4 | **Human** | **Accepted ADR-0009 (workflow state machine) and ADR-0010 (branching with a remote)**; ADR-0010 supersedes ADR-0006 | ADR-0009/0010 → **Accepted**; ADR-0006 → Superseded; references updated in CLAUDE.md, README, architecture docs |
| 2026-12-21 | Phase 4 | Orchestrator | Independent PE review fixes (human-requested): C1 hook H2 asks before every state.sh human-decision command and denies shell writes to workflow state/evidence (deny rules before ask rules), grants capped 1–3; M1 review diff from working tree incl. untracked files; M2 per-feature lock; M3 gate exits outside 0/1, crashes and 30-min timeout escalate without a fix loop; M5 only declared ADRs accepted, never in dry run; M4 G2 requires filled sections, no TBD, own story. Redacted a local path in one guard-decisions entry | test-workflow 129 (16 new tests fail on the old code), test-hooks 167, test-gates 42, G0 PASS. Open: ADR-0009 amendment and harness/orchestrator docs (PE), live probe re-run |
| 2026-12-21 | FEAT-000 | Orchestrator | created: none → requirements | normal: FEAT-000 walking-skeleton |
| 2026-12-21 | FEAT-000 | Agent | agents_done: requirements → g1_check | product-owner |
| 2026-12-21 | FEAT-000 | Gate | gate_fail: g1_check → requirements | G1 pre-check failed - see work/FEAT-000-walking-skeleton/gates/G1-1.txt |
| 2026-12-21 | FEAT-000 | Agent | agents_done: requirements → g1_check | product-owner |
| 2026-12-21 | FEAT-000 | Gate | gate_pass: g1_check → g1_human | G1 passed |
| 2026-12-21 | FEAT-000 | **Human** | approved: g1_human → design | G1: Approve |
| 2026-12-21 | FEAT-000 | Agent | agents_done: design → g2_check | principal-engineer |
| 2026-12-21 | FEAT-000 | Gate | gate_pass: g2_check → g2_human | G2 passed |
| 2026-12-21 | FEAT-000 | **Human** | approved: g2_human → implementation | G2: Approve (G2 design incl. dependencies: Spring Boot parent 3.5.16 + web/validation/actuator/test starters + Boot Maven plugin, JaCoCo 0.8.14, Spotless 2.46.1, google-java-format 1.28.0; ASCII-only identifier letters) |
| 2026-12-21 | FEAT-000 | Agent | agents_done: implementation → g3 | software-engineer |
| 2026-12-21 | FEAT-000 | Gate | gate_pass: g3 → acceptance | G3 passed |
| 2026-12-21 | FEAT-000 | Agent | agents_done: acceptance → g4 | qa-engineer |
| 2026-12-21 | FEAT-000 | Gate | gate_fail: g4 → g4 | G4 failed - owner to be decided (implementation or acceptance); see work/FEAT-000-walking-skeleton/gates/G4-1.txt |
| 2026-12-21 | FEAT-000 | Gate | gate_fail: g4 → acceptance | G4 fix loop 1/3: routed by orchestrator |
| 2026-12-21 | FEAT-000 | Agent | agents_done: acceptance → g4 | qa-engineer |
| 2026-12-21 | FEAT-000 | Gate | gate_pass: g4 → review | G4 passed |
| 2026-12-21 | FEAT-000 | Agent | agents_done: review → g5 | code-reviewer + security-reviewer |
| 2026-12-21 | FEAT-000 | Gate | gate_pass: g5 → pr_open | G5 passed |
| 2026-12-21 | FEAT-000 | **Human** | pr_opened: pr_open → g6_human | https://github.com/SarmistaBarik/banking-app/pull/4 · yes |
| 2026-12-21 | FEAT-000 | **Human** | merged: g6_human → done | verified: origin/master 6ddfed5 'Merge pull request #4' contains branch head fb6588d (git merge-base --is-ancestor); human: 'merged the PR to master' |
| 2026-12-21 | FEAT-001 | Orchestrator | created: none → requirements | normal: FEAT-001 balance |
| 2026-12-21 | FEAT-001 | Agent | agents_done: requirements → g1_check | product-owner |
| 2026-12-21 | FEAT-001 | Gate | gate_pass: g1_check → g1_human | G1 passed |
| 2026-12-21 | FEAT-001 | **Human** | approved: g1_human → design | G1: Approve |
| 2026-12-21 | FEAT-001 | Agent | agents_done: design → g2_check | principal-engineer |
| 2026-12-21 | FEAT-001 | Gate | gate_pass: g2_check → g2_human | G2 passed |
| 2026-12-21 | FEAT-001 | **Human** | approved: g2_human → implementation | G2: approve |
| 2026-12-21 | FEAT-001 | Agent | agents_done: implementation → g3 | software-engineer |
| 2026-12-21 | FEAT-001 | Gate | gate_pass: g3 → acceptance | G3 passed |
| 2026-12-21 | FEAT-001 | Agent | agents_done: acceptance → g4 | qa-engineer |
| 2026-12-21 | FEAT-001 | Gate | gate_fail: g4 → g4 | G4 failed - owner to be decided (implementation or acceptance); see work/FEAT-001-balance/gates/G4-1.txt |
| 2026-12-21 | FEAT-001 | Gate | gate_fail: g4 → implementation | G4 fix loop 1/3: routed by orchestrator |
| 2026-12-21 | FEAT-001 | Agent | agents_done: implementation → g3 | software-engineer |
| 2026-12-21 | FEAT-001 | Gate | gate_pass: g3 → g4 | G3 passed |
| 2026-12-21 | FEAT-001 | Gate | gate_fail: g4 → g4 | G4 failed - owner to be decided (implementation or acceptance); see work/FEAT-001-balance/gates/G4-2.txt |
| 2026-12-21 | FEAT-001 | Gate | gate_fail: g4 → acceptance | G4 fix loop 2/3: routed by orchestrator |
| 2026-12-21 | FEAT-001 | Agent | agents_done: acceptance → g4 | qa-engineer |
| 2026-12-21 | FEAT-001 | Gate | gate_pass: g4 → review | G4 passed |
| 2026-12-21 | FEAT-001 | Agent | agents_done: review → g5 | code-reviewer + security-reviewer |
| 2026-12-21 | FEAT-001 | Gate | gate_pass: g5 → pr_open | G5 passed |
| 2026-12-23 | FEAT-001 | **Human** | pr_opened: pr_open → g6_human | https://github.com/SarmistaBarik/banking-app/pull/6 · PR #6 was opened by the human on GitHub; recording it approved by the human on 2026-12-23: 'Approve all' |
| 2026-12-23 | FEAT-001 | **Human** | merged: g6_human → done | GitHub API: PR #6 merged_at 2026-12-21T13:45:26Z; merge commit a4bd9ee in origin/master. Recording it approved by the human on 2026-12-23: 'Approve all' |
| 2026-12-23 | FEAT-002 | Orchestrator | created: none → requirements | normal: I want a Deposit REST API as one of the REST APIs in a Spring Boot microservice architecture. Language Java. |
| 2026-12-23 | FEAT-002 | Agent | agents_done: requirements → g1_check | product-owner |
| 2026-12-23 | FEAT-002 | Gate | gate_pass: g1_check → g1_pr | G1 passed |
| 2026-12-23 | FEAT-002 | Orchestrator | pr_opened: g1_pr → g1_human | https://github.com/SarmistaBarik/banking-app/pull/9 at aaa6881 |
| 2026-12-23 | FEAT-002 | **Human** | approved: g1_human → design | G1: PR https://github.com/SarmistaBarik/banking-app/pull/9 merged as 2f2a1df (verified in origin/master) · Merged |
| 2026-12-23 | FEAT-002 | Agent | agents_done: design → g2_check | principal-engineer |
| 2026-12-23 | FEAT-002 | Gate | gate_pass: g2_check → g2_pr | G2 passed |
| 2026-12-23 | FEAT-002 | Orchestrator | pr_opened: g2_pr → g2_human | https://github.com/SarmistaBarik/banking-app/pull/10 at 3fef456 |
| 2026-12-23 | FEAT-002 | **Human** | approved: g2_human → implementation | G2: PR https://github.com/SarmistaBarik/banking-app/pull/10 merged as bdda78d (verified in origin/master) · Merged |
| 2026-12-23 | FEAT-002 | Orchestrator | escalated: implementation → implementation | software-engineer reported DESIGN ISSUES at implementation - human decides (fix design → reopen G2) |
| 2026-12-23 | FEAT-002 | **Human** | resumed: implementation → implementation | DI-1: Accept it, continue (Recommended) |
| 2026-12-23 | FEAT-002 | Agent | agents_done: implementation → g3 | software-engineer |
| 2026-12-23 | FEAT-002 | Gate | gate_pass: g3 → acceptance | G3 passed |
| 2026-12-23 | FEAT-002 | Agent | agents_done: acceptance → g4 | qa-engineer |
| 2026-12-23 | FEAT-002 | Gate | gate_pass: g4 → pr_open | G4 passed |
| 2026-12-23 | FEAT-002 | Orchestrator | pr_opened: pr_open → review | https://github.com/SarmistaBarik/banking-app/pull/11 at 35d1e8e |
| 2026-12-23 | FEAT-002 | Agent | agents_done: review → g5 | principal-engineer + security-reviewer |
| 2026-12-23 | FEAT-002 | Gate | gate_fail: g5 → implementation | G5 fix loop 1/3: see work/FEAT-002-deposit/gates/G5-1.txt |
| 2026-12-23 | FEAT-002 | Agent | agents_done: implementation → g3 | software-engineer |
| 2026-12-23 | FEAT-002 | Gate | gate_pass: g3 → g4 | G3 passed |
| 2026-12-23 | FEAT-002 | Gate | gate_pass: g4 → pr_open | G4 passed |
| 2026-12-23 | FEAT-002 | Orchestrator | pr_updated: pr_open → review | https://github.com/SarmistaBarik/banking-app/pull/11 at 5484236 |
| 2026-12-23 | FEAT-002 | Agent | agents_done: review → g5 | principal-engineer + security-reviewer |
| 2026-12-23 | FEAT-002 | Gate | gate_pass: g5 → g6_human | G5 passed |
