# ADR-0009: Workflow state machine for orchestration

- **Status:** Accepted (2026-12-21, approved by the human)
- **Date:** 2026-12-21
- **Deciders:** Human (project owner); drafted by the Principal Engineer from the Phase 4 implementation
- **Relates to:** ADR-0002 (agentic architecture), ADR-0004 (bash for hooks and gates), ADR-0007 (hook-based
  enforcement), ADR-0008 (Node.js helper for hooks). Design: `docs/architecture/orchestrator.md`.

## Context

Phase 4 adds the orchestrator: the main Claude Code session running the `/feature` skill, which delegates to the six
role agents through a gated lifecycle (G1–G6). The orchestrator is an LLM. Left to a prompt alone it can skip a stage,
report a gate as green without running it, treat an earlier "go ahead" as a gate approval, lose count of fix loops
after compaction, or edit `state.json` into whatever state it believes is correct. The architecture (§1) puts
*process* in the harness, not in prompts. ADR-0002 deferred a state-enforcing MCP server to Phase 7, which would leave
Phases 4–6 with no enforcement of the workflow itself.

## Decision

1. **One writer.** `scripts/workflow/state.sh` (logic in `state.js`, schema `state.schema.json`) is the only writer of
   `work/<F>/state.json`. Every read and write is schema-validated; writes are atomic.
2. **Legal transitions only.** A fixed transition table refuses anything else (exit 1). Exit codes: 0 applied,
   1 refused, 2 usage, 3 invalid state or missing prerequisite.
3. **Gate results come from running the gate scripts inside the state machine** (`state.sh gate`), never from the
   orchestrator's report. Output is kept under `work/<F>/gates/`.
4. **Approvals are bound to artifacts.** G1/G2 approvals require the human's verbatim answer as evidence and store
   the sha256 (CR stripped) of the approved story or design and its new ADRs. A later change refuses every further
   transition until the human reopens the gate.
5. **The fix-loop cap is enforced in code:** 3 send-backs per gate for G3, G4, G5; a further failure escalates.
   Only the human can grant extra loops (`resume --grant`).
6. **Node.js** use is extended from the hooks (ADR-0008) to the workflow script. It is already a harness prerequisite,
   so this adds **no new dependency**. Gate scripts stay Node-free so they still run in a plain Maven CI image.
   Without Node.js, `state.sh` refuses (fail closed).
7. **Recording human gate decisions.** `state.sh` sets the `- **Status:**` line of `story.md` / `design.md` (approved
   or changes requested) and, at G2 approval, flips the ADRs listed under the design's "New ADRs" that are still
   Proposed to Accepted in the ADR file and in `docs/adr/README.md` (already-accepted ADRs mentioned there are ignored).
   Withdrawing an approval (reopen, story issue, resume to an earlier stage) reverses this: the Status line becomes
   "Changes requested (Gx reopened, date)" and the ADRs accepted by *that feature's* G2 approval return to Proposed.
   This is a narrow exception to file ownership: it *records* the human's decision and authors no content. Neither
   the orchestrator nor the owning agent edits these lines.
8. **Main-session hook policy** (H1, `guard-files.sh`): direct writes to `work/*/state.json` and to the evidence
   `state.sh` writes (`work/*/log.md`, `work/*/gates/**`, `work/*/changes.diff`) are denied; writes to any path owned
   by a role agent require the human's approval ("ask"). Briefs and `pr-body.md` remain the orchestrator's to write.
9. **Phase 7:** the planned workflow-state MCP server is expected to reuse this transition logic rather than
   re-implement it.

## Consequences

- **+** The orchestrator cannot skip a gate, invent a gate result, reuse a stale approval or exceed the loop cap,
  whatever its context contains. Tested offline (`scripts/tests/test-workflow.sh`).
- **+** State, history and logs survive compaction and new sessions; every transition is recorded in `state.json`,
  `work/<F>/log.md` and `logs/execution-log.md`.
- **+** Enforcement is available now, not in Phase 7, and the Phase 7 server has a tested core to wrap.
- **−** A second Node.js script in the harness; a JSON-Schema subset is validated by hand-written code.
- **−** File ownership gains an exception (Status lines and ADR acceptance written by `state.sh`).
- **−** The script enforces *what* may happen, not that the orchestrator asks for the right thing (e.g. G4 routing);
  that remains judgment, checked by the live dry run.
- **−** Like all hooks, this is a guardrail inside Claude Code, not a sandbox (ADR-0007 condition 1): a process outside
  the tool guards could still edit `state.json`; hash and schema checks make such edits visible, not impossible.
- Follow-ups: live `/feature` dry run to G2 as behavioural evidence; the human accepts or rejects this ADR.

## Alternatives considered

- **Skill only (prompt-enforced state):** simplest, but no enforcement of the workflow until Phase 7, exactly where
  LLM drift is most likely (long sessions, loops, compaction).
- **bash + jq state script:** consistent with ADR-0004, but `jq` is not installed and installing it would be a new
  dependency (rejected in ADR-0008 for the same reason).
- **Separate approval script behind a permission prompt:** human approvals via a dedicated command the human must
  confirm. Adds a second entry point and still needs the transition table; binding approvals to artifact hashes in
  the one state machine gives the same assurance with less surface.
