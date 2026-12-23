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
| SE DESIGN ISSUES, continued | after `reopen --gate G2` the PE revises the design, and it goes through a new architecture PR. Don't commit unfinished code with it; `state.sh pr` warns if the PR would carry some |
| PR merged early (before the review was finished) | finish the review; if `merged` is refused: `escalate`, then `resume --to pr_open` and open a follow-up PR with the rest |
| PR closed without merging | ask why: `changes-requested`, `reopen` or `abandon` |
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
| `… is not merged into master yet` | Keep waiting for the human. If GitHub shows it as merged, it was squashed or rebased: tell the human; they decide (usually `escalate`, then a follow-up PR). |
| `merged without the latest local commits` | See "PR merged early" above. |
| `cannot fast-forward` | `master` changed files that have uncommitted changes here. Show the human; after their OK: `git stash`, `git merge --ff-only origin/master`, `git stash pop`, then `merged` again. |
| `no GitHub Issue is recorded` | The BA has not created it: brief the BA, then `state.sh issue`. |
| `not pushed` / `Push the branch first` / `uncommitted changes` | Commit and push the stage's work, then record the PR again. |
| `BLOCKED by harness [guard-github]` | The role may not use that GitHub tool. Use the owner of that step; never another tool. |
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
