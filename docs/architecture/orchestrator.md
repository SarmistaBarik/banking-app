# Orchestrator: the `/feature` workflow

> Status: Phase 4, as built. Decision: [ADR-0009](../adr/0009-workflow-state-machine-for-orchestration.md) (Proposed).
> Branching: [ADR-0010](../adr/0010-branching-and-merge-strategy-with-remote.md) (Proposed). Context:
> [agentic-architecture.md](agentic-architecture.md) · hooks and gates: [harness.md](harness.md).
> Source of truth where this text and the code disagree: `scripts/workflow/state.js`.

## 1. Purpose and principle

`/feature` drives one feature through the gated SDLC by delegating to the six role agents.
**The LLM requests transitions; a deterministic script refuses illegal ones.** The orchestrator decides *what to
ask for* (which agent, what brief, how to route a G4 failure); `scripts/workflow/state.sh` decides *whether it is
allowed*: stage order, gate results, approvals, loop caps. Rules enforced by code survive long contexts, compaction
and new sessions; rules held only in a prompt do not.

## 2. Architecture

| Part | What | Where |
|---|---|---|
| Orchestrator | The **main session** running the skill (subagents cannot spawn subagents) | `.claude/skills/feature/` `SKILL.md` (procedure), `stages.md` (per-stage playbook, PR), `briefs.md` (brief skeletons), `recovery.md` (escalations, refusals) |
| Role agents | Called with the Agent tool, `subagent_type` = exact role name; never substituted | `.claude/agents/` |
| State machine | Only writer of `state.json`; runs the gates; writes logs and the review diff | `scripts/workflow/state.sh` → `state.js`, schema `state.schema.json` |
| Gates | Bash scripts, exit 0 = PASS | `scripts/gates/g1-story.sh`, `g2-design.sh`, `g3-build.sh`, `g4-tests.sh`, `g5-review.sh` |
| Hooks | File/shell guards, run logging, session context | `.claude/hooks/` ([harness.md](harness.md)) |

The skill has `disable-model-invocation: true`: it runs only when the human types `/feature`.
Invocations: `new "<request>"`, `dry-run "<request>"`, `resume FEAT-NNN`, `status [FEAT-NNN]`.

`state.sh` exit codes: **0** applied · **1** `REFUSED` (illegal transition or failed guard) · **2** `USAGE` ·
**3** `INVALID STATE` (unreadable or schema-violating `state.json`, internal error, or Node.js missing). It prints
`KEY: value` lines; the orchestrator acts on `STAGE`, `NEXT`, `COMMIT`, `ESCALATED`, `WARNING`, `GATE`, `RUN`, `DIFF`, `ADR`.

## 3. Workflow sequence

```
/feature new → preconditions (clean tree, lint-agents) → next-id → git switch -c feature/FEAT-NNN-slug → create
loop:  state.sh show → act on stage kind → state.sh <command> → [COMMIT printed → git commit] → one-line report
  agent stage:  write work/<F>/briefs/NN-<stage>-<agent>.md → Agent tool → read return block → agent-result
  check stage:  state.sh gate   (fail → brief the owner with work/<F>/gates/<G>-<n>.txt)
  human gate:   ≤10-line summary + paths → AskUserQuestion → approve | reject --evidence "<verbatim>"
  pr_open:      pr-body.md → human approves push → push → PR (gh or human) → state.sh pr
  g6_human:     human reviews and merges → orchestrator verifies → merged | changes-requested
stop points: waiting for the human, ESCALATED, REFUSED, INVALID STATE, done, abandoned, end of a dry run
```

Each step re-reads state from disk, so the loop survives compaction and new sessions (H5 lists active items at start).

## 4. `state.json` (schema v1)

Schema: [`scripts/workflow/state.schema.json`](../../scripts/workflow/state.schema.json), `additionalProperties: false`
throughout. `state.js` validates it on every read and before every write (own minimal validator, no dependency) and
writes atomically (temp file + rename).

| Field(s) | Meaning |
|---|---|
| `schema_version` (1), `feature` (`FEAT-NNN`/`DRYRUN-NNN`), `slug`, `title`, `request` (verbatim) | Identity |
| `mode` (`normal`/`dry-run`), `branch` (null in dry-run), `base` (default `master`) | Mode and git |
| `stage`, `status`, `stage_entered`, `created`, `updated` | Position |
| `loops{G3,G4,G5}`, `loop_grants{G3,G4,G5}`, `active_loop` (null/G3/G4/G5), `loop` | Fix loops; `loop` mirrors `loops[active_loop]` for H5 |
| `runs[]` | `{stage, agent, status, at, guard_blocks, summary?, brief?}` per agent result |
| `gates.G1…G6` | `{kind human/auto, result pending/pass/fail/not_evaluable, checks[], approval}`; `checks[]` = `{at, script, exit, output}` (last 15 lines) |
| `gates.Gx.approval` | null or `{decision "approved", at, by "human", evidence, artifacts{path: sha256}}` |
| `pr` | `{url, number, state null/open/merged/closed}` |
| `escalations[]` | `{at, stage, reason, human_decision}` |
| `history[]` | `{at, from, to, event, actor orchestrator/human/gate/agent, detail?}`, one per transition |

## 5. Stages and statuses

Stages (in order): `requirements` → `g1_check` → `g1_human` → `design` → `g2_check` → `g2_human` →
`implementation` → `g3` → `acceptance` → `g4` → `review` → `g5` → `pr_open` → `g6_human` → `done`; plus `abandoned`.
Kinds: **agent** (requirements, design, implementation, acceptance, review), **check** (g1_check, g2_check, g3, g4, g5),
**human** (g1_human, g2_human, g6_human), **pr** (pr_open), **final** (done, abandoned).

| Status | Set when |
|---|---|
| `active` | Entering an agent or check stage |
| `waiting_human` | Entering a human or pr stage |
| `fix_required` | G4 failed and the owner (implementation or acceptance) must be chosen with `route` |
| `escalated` | Any escalation; the stage stays where it was |
| `done` / `abandoned` | Final; every further mutating command is refused |

## 6. Transition table

**Global guards** on every mutating command: `state.json` exists under `work/(FEAT|DRYRUN)-NNN-slug/` and is
schema-valid (else exit 3); status not `done`/`abandoned`; normal mode: current branch = `state.branch`; G1/G2
approvals intact (§8), except for `reopen`, `escalate`, `abandon`. Commands that need no state: `next-id`, `list`,
`show [--json]`, `validate`, `create`.

| From (status) | Command | Guard | To |
|---|---|---|---|
| none | `create --id --slug --title --request [--base]` | ID free under `work/`; normal mode: on `feature/<ID>-<slug>` | `requirements` |
| agent stage (active) | `agent-result --agent A --status S` | A owns the stage ("Never substitute agents"); S in A's vocabulary or `MISSING_RETURN_BLOCK`; completed S requires A's output file written after `stage_entered` | see below |
| ″ | ″ completed (`DONE`, `PASS`, `FAIL`, `APPROVE`, `CHANGES REQUESTED`) | all stage agents completed (review: both) | `g1_check` / `g2_check` / `g3` / `g4` / `g5` |
| ″ | ″ `PARTIAL` | first in this stage → stays (re-brief once); second → | `escalated` |
| ″ | ″ `BLOCKED` or `MISSING_RETURN_BLOCK` | | `escalated` |
| `design` | `agent-result --agent principal-engineer --story-issue` | (freshness check skipped) | `requirements`; G1+G2 approvals withdrawn (§8) |
| `implementation` | `agent-result --agent software-engineer --status DONE --design-issue` | | `escalated` |
| `g1_check` / `g2_check` (active) | `gate` | exit 0 / exit ≠ 0 (uncapped) | `g1_human`/`g2_human` / `requirements`/`design` |
| `g3` (active) | `gate` | pass: no QA run yet / QA has run | `acceptance` / `g4` |
| ″ | ″ | fail, loops < cap / at cap | `implementation` (loop+1) / `escalated` |
| `g4` (active) | `gate` | pass / fail < cap / fail at cap | `review` (writes `changes.diff`) / stays `g4` `fix_required` / `escalated` |
| `g4` (fix_required) | `route --to implementation\|acceptance [--reason]` | target in G4's fix owners | target (loop+1) |
| `g5` (active) | `gate` | pass (normal / dry-run) / fail < cap / at cap | `pr_open` / `done` / `implementation` (loop+1) / `escalated` |
| any check (active) | `gate` | exit ≠ 0 and output says "not evaluable" | `escalated`, result `not_evaluable`, no loop used |
| `g1_human` / `g2_human` (waiting_human) | `approve --evidence` | G2: every ADR listed under "New ADRs" exists as `docs/adr/NNNN-*.md` | `design` / `implementation` |
| ″ | `reject --evidence` | | `requirements` / `design` |
| `pr_open` (waiting_human) | `pr --url https://… [--number] --evidence` | | `g6_human` |
| `g6_human` (waiting_human) | `merged --evidence` | | `done` (G6 pass, PR merged) |
| ″ | `changes-requested --evidence` | | `implementation` (G3–G5 results reset to pending) |
| escalated | `resume [--to S] [--grant G3=n[,G4=n,G5=n]] --evidence` | S = current or earlier, non-final stage | S; S ≤ `g1_human` withdraws G1+G2, S ≤ `g2_human` withdraws G2 (§8) |
| any non-final | `reopen --gate G1\|G2 --evidence` | stage is past that human gate | `requirements` / `design`; withdraws G2 (and G1) (§8) |
| any non-final, not escalated | `escalate --reason` | | `escalated` |
| any non-final | `abandon --evidence` | | `abandoned` |

Output vocabularies: PO, PE, SE `DONE|PARTIAL|BLOCKED`; QA `PASS|FAIL|BLOCKED`; reviewers `APPROVE|CHANGES REQUESTED`.
A QA `FAIL` is a completed run; G4 then judges it.

## 7. Fix loops and escalation

- **Capped gates G3, G4, G5:** each send-back increments `loops.Gx`. Cap = 3 + `loop_grants.Gx`. A failure with
  `loops.Gx` already at the cap escalates instead of sending back (3 fix loops; the 4th failure escalates).
- `active_loop` is the gate with an open loop; it closes when that gate passes (the next still-failed gate in
  G5, G4, G3 order becomes active). During a G5 loop the change re-passes G3 and G4 before re-review.
- **G1/G2 pre-checks are uncapped**: a failure returns to the author; the human gate follows anyway.
- **Not evaluable** (gate output contains "not evaluable", e.g. no `pom.xml`/Maven): escalates without using a loop.
- **Human options after an escalation** (`recovery.md`): `resume` (same or earlier stage, optionally `--grant`),
  `reopen --gate G1|G2`, `abandon`. The decision is recorded in `escalations[-1].human_decision`.

## 8. Human approvals (G1, G2)

- The orchestrator summarises, asks explicitly (AskUserQuestion) and passes the human's **verbatim** answer as
  `--evidence`; an empty evidence is a usage error.
- `approve` sets the document's `- **Status:**` line to `Approved (Gx, <date>, by the human)`. At G2 it also sets
  each ADR listed under the design's "New ADRs" **that is still Proposed** to
  `Accepted (<date>, approved by the human at G2 of <F>)` and flips its row in `docs/adr/README.md`; already-accepted
  ADRs merely mentioned there are ignored. `reject` sets `Changes requested (Gx, <date>)`. Only `state.sh`
  edits these lines: it records the human's decision, it does not author content.
- The approval stores **sha256** of each approved file (story or design plus the ADRs it accepted), read as UTF-8
  with CR removed, computed *after* the Status line is set.
- **Withdrawing an approval** (`reopen`, `--story-issue`, `resume` to a stage at or before the human gate) undoes
  what `approve` recorded: the document's Status line becomes `Changes requested (Gx reopened, <date>)`, and for G2
  the ADRs that *this feature's* approval accepted go back to Proposed in the file and in `docs/adr/README.md`
  (state.sh prints `ADR: ADR-NNNN → back to Proposed`). ADRs accepted by anything else are untouched.
- Every later mutating command re-hashes them. A change refuses everything with "human approval Gx is invalidated";
  `show` warns. Recovery is the human's decision via `reopen` (never restoring the file to match the hash).
- A hand-edited state that is past G1/G2 without a recorded approval is refused ("integrity").

## 9. Handoffs

- Briefs follow `docs/templates/handoff-brief.md` (skeletons in `briefs.md`) and are written to
  `work/<F>/briefs/NN-<stage>-<agent>.md`. The Agent prompt only names the brief path: **paths, not content**.
- The orchestrator reads the first line of the return block (`STATUS:` / `VERDICT:`) and reports it with
  `agent-result … --summary --brief`; no return block → `MISSING_RETURN_BLOCK` (H4 has already retried once).
- **Freshness:** a completed status is refused unless the agent's file (`story.md`, `design.md`,
  `implementation-notes.md`, `qa-report.md`, `review.md`, `security.md`) has an mtime after `stage_entered`.
- **Guard blocks:** `agent-result` counts that agent's `deny` entries in `logs/guard-decisions.jsonl` since
  `stage_entered` into `runs[].guard_blocks`; the orchestrator mentions them to the human.
- Reviewers get `work/<F>/changes.diff`, written by `state.sh` on entering `review` (normal: `base...HEAD`;
  dry-run: working tree vs `base` plus a list of untracked files).

## 10. Logging and commits

Every transition is recorded three times: `history[]` in `state.json`, a line in `work/<F>/log.md` (created on first
use; agent results are logged there too), and a row `| date | feature | actor | event: from → to | detail |` in
`logs/execution-log.md` (human actions attributed as **Human**; only if the file exists; never in dry-run). Gate output is kept in full
in `work/<F>/gates/<G>-<n>.txt`. Hooks add `logs/agent-runs.jsonl` and `logs/guard-decisions.jsonl`.

Commits (normal mode, one per passed gate): `state.sh` prints `COMMIT: <message>` and the orchestrator commits the
paths listed in `stages.md` with the Co-Authored-By trailer. Messages: `docs(<F>): requirements (G1 approved)`,
`docs(<F>): design (G2 approved)`, `feat(<F>): implementation (G3 passed)`, `test(<F>): acceptance tests (G4 passed)`,
`docs(<F>): reviews (G5 passed)`, and `chore(<F>): escalation at <stage>`. A capped gate passed while a fix loop is
open names it, e.g. `feat(FEAT-001): implementation (G3 passed, G5 fix loop 1)`. Pre-check passes print no commit.
In dry-run every `COMMIT` line reads `none (dry-run)`.

## 11. PR and G6

At `pr_open` the orchestrator writes and commits `work/<F>/pr-body.md`, then asks the human to approve **that push**.
Only on an explicit yes: `git push -u origin feature/FEAT-NNN-x` (H2 still denies force and `master`). PR creation:
`gh pr create` when installed and authenticated; otherwise the human opens the PR from the compare URL and pastes
its URL. `state.sh pr` records URL and approval. At `g6_human` the human reviews and merges on GitHub; the
orchestrator **verifies** (`gh pr view` or asks) and records `merged`, and never merges itself. PR feedback →
`changes-requested` → the SE fixes; the work passes G3–G5 and `pr_open` again (a new push approval).

## 12. Dry-run mode

`/feature dry-run "<request>"` uses `DRYRUN-NNN`: `mode: dry-run`, `branch: null`, no branch check, no commits,
no PR (G5 pass goes straight to `done`), and no rows in `logs/execution-log.md`: the only log is the gitignored
`work/DRYRUN-*/log.md`, so a dry run leaves the tracked tree clean. The skill stops after G2 unless the human
asks for more; briefs tell the PO and PE to write only the feature files and "New ADRs: None".

## 13. File ownership at runtime

| Writer | Writes |
|---|---|
| `state.sh` | `work/<F>/state.json`, `log.md`, `gates/*.txt`, `changes.diff`; rows in `logs/execution-log.md` (normal mode); Status lines of `story.md`, `design.md`, the ADRs a G2 approval accepts (or withdraws) and their `docs/adr/README.md` rows |
| Orchestrator (main session) | `work/<F>/briefs/*.md`, `work/<F>/pr-body.md`, git commits, the approved push; nothing role-owned (H1 *asks*); never `state.json`, `log.md`, `gates/*` or `changes.diff` (H1 *denies*) |
| Role agents | Their H1 paths ([harness.md](harness.md) §3), e.g. PO `story.md`, SE `src/main/**` + `implementation-notes.md` |
| Hooks | `logs/agent-runs.jsonl`, `logs/guard-decisions.jsonl` |
| Human | Answers at G1/G2/G6, push approval, PR merge, escalation decisions, harness changes |

## 14. Failure scenarios

| Scenario | Handling |
|---|---|
| Agent claims DONE but wrote nothing this stage | `REFUSED` (freshness); re-brief once, then escalate |
| Wrong agent reported for a stage | `REFUSED` "Never substitute agents" |
| Role agent missing / fails to load | `state.sh escalate`; human fixes `.claude/agents/` and restarts |
| Agent PARTIAL twice, BLOCKED, or no return block | Escalated |
| PE finds a story issue / SE finds a design issue | Back to `requirements` with G1 withdrawn / escalated for the human |
| Gate fails | Uncapped pre-check → author; capped → owner (G4: `route`), 4th failure escalates |
| Gate not evaluable | Escalated, no loop used |
| Approved file edited later | All commands refused until the human `reopen`s |
| `state.json` hand-edited or corrupt | Schema violation → exit 3; skipped approval → `REFUSED`; human restores from git |
| Wrong branch | `REFUSED` with the `git switch` command |
| Orchestrator tries to write `state.json` or evidence (`log.md`, `gates/*`, `changes.diff`) / a role file | H1 deny / ask |
| Node.js missing | `state.sh` exit 3 (and the hooks fail closed) |
| Session compacted or restarted | `/feature resume`; state is on disk; H5 lists active items |

## 15. Testing strategy and evidence

| Evidence | What it proves | How |
|---|---|---|
| Deterministic state-machine tests | Every transition, guard, refusal, loop cap, approval hash, log line, dry-run path and the Node-missing fail-closed | `bash scripts/tests/test-workflow.sh` (108 cases): a copy of `scripts/workflow/` in a throwaway git repo with fake gates |
| Hook and gate tests | Main-session `state.json`/evidence deny and role-file ask; H5 status and cap display; G2 pre-check | `test-hooks.sh` (135), `test-gates.sh` (34 offline) |
| Live dry run to G2 (**still to come**) | The real orchestrator and agents follow the skill end to end: briefs, return blocks, human gates | `/feature dry-run` with the real agents; evidence to be recorded under `logs/` |

The script tests prove that illegal transitions are refused regardless of what the orchestrator asks; they say nothing
about whether the orchestrator asks for the right ones. Only the live run answers that (ADR-0007, two kinds of evidence).
