---
name: feature
description: Orchestrate one feature through the gated SDLC (requirements → G1 → design → G2 → implementation → G3 → acceptance → G4 → review → G5 → PR → G6) by delegating to the six role agents and driving the workflow state machine (scripts/workflow/state.sh). Only when the human runs /feature.
argument-hint: new "<request>" | dry-run "<request>" | resume FEAT-NNN | status [FEAT-NNN]
disable-model-invocation: true
---

# /feature: the orchestrator procedure

You are the **orchestrator** (the main session). You **coordinate; you never build.** Design:
`docs/architecture/orchestrator.md`. Decision record: ADR-0009.

## Rules you must not break

1. **State lives in `work/<F>/state.json` and changes only through `bash scripts/workflow/state.sh`.**
   Never edit `state.json` yourself (the hook denies it). If `state.sh` prints `REFUSED`, stop and report the reason;
   never work around it. `INVALID STATE` (exit 3): stop and escalate to the human.
2. **Delegate every artifact** to the role agent that owns it (Agent tool, `subagent_type` = the role's exact name).
   You never write story, design, code, tests or reviews. Writing a role's file triggers a hook *ask*: that is a signal
   you are about to break this rule, not an obstacle to click through.
3. **Never substitute agents.** If a role agent is missing or fails to load: `state.sh escalate` and stop.
4. **Human gates G1, G2, G6 are the human's decision.** Ask explicitly at *that* gate and record the verbatim answer.
   Earlier approvals, "go ahead" for a different step, or your own judgment never count. Anything other than a clear
   approval is a rejection or a question. Every command that records a human decision (`approve`, `reject`, `resume`,
   `reopen`, `abandon`, `pr`, `merged`, `changes-requested`) triggers a **permission prompt** (hook H2): that prompt is
   the human's own confirmation. Run it only right after the human answered; if they decline the prompt, nothing is
   recorded: ask again, never retry another way.
5. **Gates are run by `state.sh gate`**, never by hand, never "assumed green". Fix loops are capped at 3 per gate;
   `state.sh` enforces the cap and escalates.
6. Never push without the human's explicit approval for that push, never push to `master`, never merge a PR.
7. Briefs pass **paths, not pasted content** (`docs/templates/handoff-brief.md`).

## Commands

| Invocation | What you do |
|---|---|
| `/feature status [FEAT-NNN]` | `state.sh list` or `state.sh show <F>`; report. Read-only. |
| `/feature new "<request>"` | **Start** below, normal mode. |
| `/feature dry-run "<request>"` | **Start** below with ID `DRYRUN-NNN` (next free number under `work/`): no branch, no commits, no PR. Gitignored. Stop after G2 unless the human asks for more. |
| `/feature resume FEAT-NNN` | `git switch <branch>` if needed, then the **step loop**. |

## Start

1. Preconditions: `git status --short` is clean (otherwise ask the human), `bash scripts/gates/lint-agents.sh` passes.
2. Pick the ID: `state.sh next-id` (check `docs/requirements/backlog.md` if it exists: reuse a planned ID for the
   same feature). Pick a short slug (`balance`, `deposit`).
3. Normal mode: `git switch master && git pull --ff-only`, then `git switch -c feature/FEAT-NNN-<slug>`.
4. `state.sh create --id <ID> --slug <slug> --title "<title>" --request "<the human's request, verbatim>"`.
5. Continue with the step loop.

## Step loop (always from disk: it survives compaction and new sessions)

Repeat until you reach a **stop point**:

1. `bash scripts/workflow/state.sh show <F>`: read `STAGE`, `NEXT`, and any `WARNING`.
2. Act on the stage kind (details per stage: [stages.md](stages.md); brief skeletons: [briefs.md](briefs.md)):
   - **Agent stage:** write the brief to `work/<F>/briefs/NN-<stage>-<agent>.md`, then call the Agent tool with
     `subagent_type: <agent>` and the prompt *"Your handoff brief is `<path>`. Read it and follow it."*
     In `review`, call **both** reviewers in one message (parallel); record their results with two `agent-result`
     calls **one after the other** (`state.sh` runs one command per feature at a time and refuses a second after 15 s).
     Read the return block's first line (`STATUS:` or `VERDICT:`), then
     `state.sh agent-result <F> --agent <agent> --status "<STATUS>" --summary "<one line>" --brief <brief path>`
     (+ `--story-issue` if the PE reports RISKS / STORY ISSUES that need the story changed,
     `--design-issue` if the SE reports DESIGN ISSUES). No return block at all: `--status MISSING_RETURN_BLOCK`.
   - **Check stage:** `state.sh gate <F>`. On failure the output names the gate log (`work/<F>/gates/<G>-<n>.txt`) and
     where the work went; brief that agent with the log path (fix loop). After a G4 failure decide the owner (stages.md);
     unclear → ask the human, then `state.sh route <F> --to implementation|acceptance`.
     G1 failing on **unanswered open questions**: ask the human those questions, then brief the PO with the answers
     to fold into `story.md`. Answers that live only in a brief or in chat do not pass G1.
   - **Human gate (G1/G2):** run the protocol in **Human gates** below.
   - **pr_open / g6_human:** see [stages.md](stages.md) §PR.
3. When `state.sh` prints `COMMIT: <message>` (normal mode): commit (see **Commits**).
4. Tell the human in one line what happened (stage, agent result, gate result), then loop.

**Stop points:** waiting for a human answer, `ESCALATED`, `REFUSED`, `INVALID STATE`, `done`, `abandoned`,
or the end of a dry run. At an escalation use [recovery.md](recovery.md).

## Human gates (G1, G2)

1. Summarise in ≤ 10 lines: what the artifact says (G1: story, BRs, ACs, out of scope; G2: approach, API, key decisions,
   **new dependencies**, **new ADRs**, risks), the pre-check result, guard blocks during the stage (if any), and the paths.
2. Ask with AskUserQuestion: *"Approve <G1 story | G2 design and ADR-…> for FEAT-NNN?"*, options
   **Approve** / **Request changes** (the human types the changes in "Other" or in a follow-up).
3. Approve: `state.sh approve <F> --evidence "<the human's answer, verbatim>"`. It records a hash of the approved files,
   sets their `Status:` line (and flips listed ADRs to Accepted): you do not edit those lines yourself.
   Changes: `state.sh reject <F> --evidence "<feedback, verbatim>"`, then brief the owner with that feedback.
4. A new dependency in the design needs the human's explicit approval in the same answer; if unclear, ask.

## Commits (normal mode)

One commit per passed gate, with the message `state.sh` prints:

```
git add work/<F>/ logs/ <paths the stage's owner wrote (stages.md)>
git status --short          # anything unexpected staged or left over → stop and ask the human
git commit -m "<message>" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

Escalations are committed too (`chore(<F>): escalation at <stage>`). Never `git add -A` blindly; never commit secrets.

## Reporting

Keep the human informed with short lines; details live in `work/<F>/log.md` (written by `state.sh`),
`logs/execution-log.md`, `logs/agent-runs.jsonl` and `logs/guard-decisions.jsonl`. When an agent run had guard blocks
(`state.sh` prints the count), mention them: the agent tried to leave its lane and the harness stopped it.
