# /feature stage playbook

Ownership comes from the H1 hook table (`.claude/hooks/guard-files.sh`, documented in `docs/architecture/harness.md` §3).
Copy the "may write" column into the brief's CONSTRAINTS so the brief and the hook agree.

| Stage | Agent (`subagent_type`) | Reads | Writes (may write) | Template | Done when (`state.sh` checks) | Then |
|---|---|---|---|---|---|---|
| `requirements` | `product-owner` | request, `docs/requirements/**`, accepted stories | `work/<F>/story.md`, `docs/requirements/**` | `story.md` | STATUS DONE and story.md written this stage | `g1_check` |
| `g1_check` | (gate `g1-story.sh`) | | | | exit 0 | `g1_human`; fail → `requirements` (not capped) |
| `g1_human` | **human** | story.md | | | approve / reject | `design` / `requirements` |
| `design` | `principal-engineer` | approved story, ADRs, architecture, conventions | `work/<F>/design.md`, `docs/adr/**` (new ADRs as *Proposed*), `docs/architecture/**`, `docs/conventions.md` | `design.md` | STATUS DONE and design.md written | `g2_check` |
| `g2_check` | (gate `g2-design.sh`) | | | | exit 0 | `g2_human`; fail → `design` (not capped) |
| `g2_human` | **human** | design.md + new ADRs | | | approve / reject | `implementation` / `design` |
| `implementation` | `software-engineer` | story, design, ADRs, conventions; fix loops: gate log / review findings | `src/main/**`, `src/test/**` (not `acceptance/`), `pom.xml`, `work/<F>/implementation-notes.md` | — | STATUS DONE and implementation-notes.md written | `g3` |
| `g3` | (gate `g3-build.sh`) | | | | exit 0 | `acceptance` (first time) or `g4`; fail → `implementation` (loop ≤ 3) |
| `acceptance` | `qa-engineer` | story ACs (primary), design, code | `src/test/**/acceptance/**`, `work/<F>/qa-report.md` | `qa-report.md` | STATUS PASS/FAIL and qa-report.md written | `g4` |
| `g4` | (gate `g4-tests.sh`) | | | | exit 0 | `review`; fail → **you route** (below), loop ≤ 3 |
| `review` | `code-reviewer` ∥ `security-reviewer` | `work/<F>/changes.diff` (written by `state.sh` on entering review: base → working tree, uncommitted and untracked files included), story, design, ADRs, conventions | `work/<F>/review.md` / `work/<F>/security.md` | `review-report.md` | both VERDICTs recorded and both files written | `g5` |
| `g5` | (gate `g5-review.sh`) | | | | exit 0 | `pr_open` (dry-run: `done`); fail → `implementation` (loop ≤ 3) |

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

**`pr_open`**
1. Write `work/<F>/pr-body.md`: a summary, links to story, design, qa-report, review and security reports, both human
   approvals (from `state.sh show --json`), the fix-loop counts, then the line `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
   Commit it.
2. Ask the human: *"Push `feature/FEAT-NNN-x` to origin and open a PR into master?"* Only on an explicit yes:
   `git push -u origin feature/FEAT-NNN-x`.
3. If `gh` is installed and authenticated: `gh pr create --base master --head <branch> --title "<type>(FEAT-NNN): <title>" --body-file work/<F>/pr-body.md`.
   Otherwise give the human the compare URL (`https://github.com/<owner>/<repo>/compare/master...<branch>`) and ask
   them to open the PR and paste its URL.
4. `state.sh pr <F> --url <PR url> [--number N] --evidence "<the human's approval, verbatim>"`.

**`g6_human`**: the human reviews and merges on GitHub (gate G6). You never merge.
- Verify: `gh pr view <N> --json state,mergedAt`, or ask the human. Only a verified merge counts:
  `state.sh merged <F> --evidence "<how verified>"`, then `git switch master && git pull --ff-only`.
- Changes requested on the PR: `state.sh changes-requested <F> --evidence "<feedback>"` and brief the SE.
  Commit, ask before pushing again (plain push to the feature branch; never force).
