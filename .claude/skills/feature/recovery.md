# /feature recovery: escalations, refusals, resuming

## At an escalation (`ESCALATED:` or status `escalated`)

Stop and give the human: the reason `state.sh` printed, what failed in each iteration (gate logs
`work/<F>/gates/*.txt`, repeating finding IDs), and the agent results. Then offer the options and record their answer:

| Human decides | Command |
|---|---|
| Try again at the same stage | `state.sh resume <F> --evidence "<answer>"` |
| Try again with more fix loops | `state.sh resume <F> --to implementation --grant G3=1 --evidence "<answer>"` (G3/G4/G5) |
| Go back to an earlier stage | `state.sh resume <F> --to design --evidence "<answer>"` (earlier than a human gate ⇒ that approval is withdrawn) |
| The story/design must change | `state.sh reopen <F> --gate G1|G2 --evidence "<answer>"` |
| Stop the feature | `state.sh abandon <F> --evidence "<answer>"` |

Commit the escalation in normal mode (`chore(<F>): escalation at <stage>`).

| Typical cause | Usual human options |
|---|---|
| Gate not evaluable (no Maven, no `pom.xml`; or the gate script crashed, exited outside 0/1, timed out after 30 min) | fix the environment or gate, then resume at the gate (no fix loop was used) |
| Agent BLOCKED / PARTIAL twice / no return block | answer the blocker, resume (re-brief) |
| SE DESIGN ISSUES | reopen G2 (PE revises design) or resume if the human rules the design fine |
| Fix-loop cap reached | grant loops, go back to design, or abandon |
| Agent failed to load / missing | fix `.claude/agents/`, restart the session, resume. **Never substitute another agent.** |

## When `state.sh` refuses (`REFUSED`, exit 1)

Report the message verbatim to the human. Common ones:

| Message | Meaning / what to do |
|---|---|
| `… was not written during this stage` | The agent claimed DONE without writing its file. Re-brief once; then escalate. |
| `human approval G… is invalidated` | An approved file changed. Ask the human; `reopen` on their decision. Never "restore" the file to make the hash match. |
| `on branch … but … lives on …` | `git switch <branch>` (ask if there are uncommitted changes). |
| `owned by …, not '…'. Never substitute agents.` | You called the wrong role. Use the owner. |
| `needs status …` | You skipped a step. Run `state.sh show` and follow `NEXT`. |
| `another state.sh command … is still running` | Two commands ran at once. Wait for the first to finish, then retry this one. |
| `--grant …: grant 1 to 3 extra loops` | The human grants at most 3 loops per decision; ask again for more. |
| `BLOCKED by harness … workflow state` (hook) | You tried to change `state.json` or its evidence outside `state.sh`. Use the `state.sh` command instead. |

`INVALID STATE` (exit 3): `state.json` is corrupt or violates the schema. Do not repair it by hand. Show the error;
the human may restore it from git (`git checkout -- work/<F>/state.json`).

## Resuming in a new session

The SessionStart hook lists active work items. `/feature resume FEAT-NNN`: switch to the feature branch, run
`state.sh show`, and continue from `NEXT`. An agent stage interrupted mid-run is simply re-briefed (the agent rewrites
its file; the freshness check accepts only output written after the stage was entered).
