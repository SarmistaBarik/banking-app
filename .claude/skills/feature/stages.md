# /feature stage playbook

Ownership comes from the H1 hook table (`.claude/hooks/guard-files.sh`, documented in `docs/architecture/harness.md` §3).
Copy the "may write" column into the brief's CONSTRAINTS so the brief and the hook agree.

| Stage | Agent (`subagent_type`) | Reads | Writes (may write) | Template | Done when (`state.sh` checks) | Then |
|---|---|---|---|---|---|---|
| `requirements` | `product-owner` | request, `docs/requirements/**`, accepted stories | `work/<F>/story.md`, `docs/requirements/**` | `story.md` | STATUS DONE and story.md written this stage | `g1_check` |
| `g1_check` | (gate `g1-story.sh`) | | | | exit 0 | `g1_pr`; fail → `requirements` (not capped) |
| `g1_pr` | (you: §PR) | | | | issue linked, committed, pushed | `g1_human` |
| `g1_human` | **human** | requirements PR | | | merged / changes requested | `design` / `requirements` |
| `design` | `principal-engineer` | approved story, its issue, ADRs, architecture, conventions | `work/<F>/design.md`, `docs/adr/**` (new ADRs as *Proposed*), `docs/architecture/**`, `docs/conventions.md` | `design.md` | STATUS DONE and design.md written | `g2_check` |
| `g2_check` | (gate `g2-design.sh`) | | | | exit 0 | `g2_pr`; fail → `design` (not capped) |
| `g2_pr` | (you: §PR) | | | | committed, pushed | `g2_human` |
| `g2_human` | **human** | architecture PR (design.md + new ADRs) | | | merged / changes requested | `implementation` / `design` |
| `implementation` | `software-engineer` | story, design, ADRs, conventions; fix loops: gate log / review findings | `src/main/**`, `src/test/**` (not `acceptance/`), `pom.xml`, `work/<F>/implementation-notes.md` | — | STATUS DONE and implementation-notes.md written | `g3` |
| `g3` | (gate `g3-build.sh`) | | | | exit 0 | `acceptance` (first time) or `g4`; fail → `implementation` (loop ≤ 3) |
| `acceptance` | `qa-engineer` | story ACs (primary), design, code | `src/test/**/acceptance/**`, `work/<F>/qa-report.md` | `qa-report.md` | STATUS PASS/FAIL and qa-report.md written | `g4` |
| `g4` | (gate `g4-tests.sh`) | | | | exit 0 | `pr_open`; fail → **you route** (below), loop ≤ 3 |
| `pr_open` | (you: §PR) | | | | committed, pushed | `review` |
| `review` | `principal-engineer` ∥ `security-reviewer` | `work/<F>/changes.diff` (written by `state.sh` on entering review: base → working tree, uncommitted and untracked files included), story, design, ADRs, conventions | `work/<F>/review.md` / `work/<F>/security.md` | `review-report.md` | both VERDICTs recorded and both files written | `g5` |
| `g5` | (gate `g5-review.sh`) | | | | exit 0 | `g6_human` (dry-run: `done`); fail → `implementation` (loop ≤ 3) |
| `g6_human` | **human** | implementation PR, reviews | | | merged / changes requested | `done` / `implementation` |

A dry run skips the PR stages.

Reviewer iteration: put `Fix loop: <n> / 3 (0 = initial review)` in the review brief, where n is `loops.G5` from `state.sh show`.

## Routing a G4 failure (`state.sh route`)

Read `work/<F>/gates/G4-<n>.txt`:

| Failing check | Owner |
|---|---|
| ACs without an acceptance test · acceptance tests not executed (naming) · QA report missing / not PASS because tests are wrong or missing | `acceptance` (QA) |
| A failing acceptance test caused by production behaviour · line coverage below the threshold · build/compile failure in `src/main` | `implementation` (SE) |
| Anything else, or both | **ask the human** |

A QA report of FAIL listing defects usually means production code is wrong → `implementation`, with the defect IDs.

## Commit paths per gate

| Gate passed | `git add` (besides `work/<F>/` and `logs/`) |
|---|---|
| G1 | `docs/requirements/` (if the PO changed it) |
| G2 | `docs/adr/` `docs/architecture/` `docs/conventions.md` (whatever the PE changed) |
| G3 | `src/` `pom.xml` (plus `mvnw`, `.mvn/` when first created) |
| G4 | `src/test/` |
| G5 | (reports are in `work/<F>/`) |

## PR

GitHub tools are `mcp__github__*`. One PR per stage; feedback goes into the same PR.

**`g1_pr`, `g2_pr`, `pr_open`: open or update the stage's PR**
1. Make sure the gate's `COMMIT:` is done, then `git push -u origin feature/FEAT-NNN-x` (standing approval; never force).
2. No PR open for this stage (`show` → `PRS`): `create_pull_request`, base `master`, head the feature branch.

   | Stage | Title | Body (≤ 25 lines, links instead of copies) |
   |---|---|---|
   | `g1_pr` | `docs(FEAT-NNN): requirements - <title>` | what the story says, BRs/ACs count, out of scope, `Refs #<issue>` |
   | `g2_pr` | `docs(FEAT-NNN): architecture - <title>` | approach, API contract, **new dependencies**, **new ADRs**, risks, `Refs #<issue>` |
   | `pr_open` | `feat(FEAT-NNN): <title>` | what was built, links to story, design, QA report, G3/G4 results, fix loops, `Closes #<issue>` |

   End the body with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`. A PR is already open: the push updated
   it; update the body only if it is no longer true.
3. `state.sh pr <F> --url <PR url>`. It refuses if something reviewed is uncommitted or unpushed.
4. At `g1_pr`/`g2_pr`: stop and tell the human the PR is ready. At `pr_open`: continue with the review; the PR number goes
   into the PE's brief so it can post its verdict.

**After G5:** commit the reviews and push, so the PR contains them. Then stop: PE review complete, the human decides.

**`g1_human`, `g2_human`, `g6_human`: the human reviews on GitHub.** You never merge. When the human comes back:
1. Read the PR (`pull_request_read`: state, reviews, comments, review comments).
2. **Merged:** `state.sh merged <F> --evidence "<the human's words>"`. It verifies the merge with git and moves on; commit
   what it prints. After G6 this last commit stays on the branch and travels with the next feature (SKILL.md, Start 3).
3. **Comments by the repository owner:** list them to the human in one line each, then
   `state.sh changes-requested <F> --evidence "<feedback, verbatim>"` and brief the stage's agent with the comments and
   their IDs. The gates run again, and the same PR is updated.
4. **Neither:** say that it is still waiting, and for what. Unanswered questions in comments: answer or ask, don't advance.
