# Harness Engineering: Hooks and Quality Gates

> Status: Phase 3, extended in Phase 4. Decisions: [ADR-0007](../adr/0007-hook-based-enforcement-of-agent-boundaries.md) (enforcement policy),
> [ADR-0008](../adr/0008-node-json-helper-for-hooks.md) (JSON parsing), [ADR-0009](../adr/0009-workflow-state-machine-for-orchestration.md)
> (workflow state machine, main-session policy). Evidence: [logs/phase-3-harness-tests.md](../../logs/phase-3-harness-tests.md).
> The workflow state machine itself is documented in [orchestrator.md](orchestrator.md).

The harness is the **deterministic shell around the probabilistic agents**. Agent prompts *ask* for
correct behaviour; the harness *enforces* it with official Claude Code mechanisms: hooks configured in
`.claude/settings.json` and gate scripts run by the orchestrator (and later by CI).

## 0. Scope and prerequisites

> **Guardrails, not a sandbox.** These hooks enforce boundaries on the tool calls Claude Code makes. They are **not**
> an OS-level security sandbox. They don't constrain processes started by allowed commands (Maven plugins, test code),
> edits made outside Claude Code (IDE, terminal), or a user who disables hooks or edits `settings.json`. They make
> mistakes and drift *visible and blocked* inside the agentic workflow. Real isolation would need OS or container controls
> (separate OS user, read-only mounts, devcontainer). Condition of ADR-0007.

**Prerequisites** for running Claude Code in this repository (condition of ADR-0008):

| Tool | Needed by | If missing |
|---|---|---|
| **Node.js** (any LTS) on `PATH` | Hooks (JSON parsing via `.claude/hooks/lib/hookjson.js`); workflow script `scripts/workflow/state.sh` (Phase 4) | Guards **fail closed**: every Write/Edit/Bash call is blocked. The SessionStart hook prints a warning. Logging/injection degrade silently. `state.sh` refuses with exit 3. |
| bash (Git Bash on Windows), git | Hooks and gates | Hooks can't run |
| JDK 17+ and Maven (or `./mvnw`) | Gates G3/G4 | Gates fail closed ("not evaluable") |

Gate scripts do **not** need Node.js, so they run in a plain Maven CI image.

## 1. Overview

| # | Hook / script | Event (matcher) | Purpose | On failure |
|---|---|---|---|---|
| H1 | `.claude/hooks/guard-files.sh` | `PreToolUse` (`Write\|Edit\|MultiEdit\|NotebookEdit`) | File ownership per agent; protect harness files | **deny** (exit 2) or **ask** |
| H2 | `.claude/hooks/guard-shell.sh` | `PreToolUse` (`Bash\|PowerShell`) | No force-push or push to master; agent shell allowlist | **deny** or **ask** |
| H3 | `.claude/hooks/format-java.sh` | `PostToolUse` (`Write\|Edit\|MultiEdit`) | Spotless-format edited `.java` files | exit 2 = feedback to Claude |
| H4 | `.claude/hooks/log-agent.sh` | `SubagentStop`, `Stop` | Log agent runs; enforce the return-block contract | sends agent back once |
| H5 | `.claude/hooks/inject-state.sh` | `SessionStart` | Inject phase, git, work items, agent health | never blocks |
| H6 | `.claude/hooks/guard-github.sh` | `PreToolUse` (GitHub MCP tools) | GitHub tools per role; no merging; this repository only | **deny** or **ask** |
| G0 | `scripts/gates/lint-agents.sh` | gate / H5 | Agent-definition header validation | exit 1 |
| G1 | `scripts/gates/g1-story.sh` | gate | Story ready for human approval | exit 1 |
| G2 | `scripts/gates/g2-design.sh` | gate | Design ready for human approval (Phase 4) | exit 1 |
| G3 | `scripts/gates/g3-build.sh` | gate | Compile, tests, `spotless:check` | exit 1 |
| G4 | `scripts/gates/g4-tests.sh` | gate | `mvn verify`, tests really ran, JaCoCo line ≥ 80 %, AC traceability, QA PASS | exit 1 |
| G5 | `scripts/gates/g5-review.sh` | gate | Both reviews APPROVE and no blocker/major finding | exit 1 |

## 2. How Claude Code hooks decide, and why "fail closed" needs work

A hook receives a JSON payload on stdin. Fields this harness uses (verified empirically in Phase 3):

| Field | Meaning |
|---|---|
| `agent_type` | Present when the tool call comes from a subagent (via the Agent tool) **or** from a session started with `--agent <name>`. **Absent for the main session.** |
| `tool_name`, `tool_input.file_path` / `.notebook_path` / `.command` | What is about to happen |
| `cwd` | Working directory (Windows form, e.g. `D:\sarmista\banking-app`) |
| `last_assistant_message`, `stop_hook_active` | `SubagentStop`/`Stop` only |

Exit codes: **0** = proceed (stdout JSON may return `permissionDecision: "ask"`); **2** = block, with stderr
shown to Claude; **anything else = non-blocking error, and the tool call proceeds.**

That last rule means a guard that crashes **fails open**. Countermeasures, all covered by tests:
- `enable_fail_closed` installs an `EXIT` trap that converts every unexpected exit status into 2.
- `source lib/common.sh || exit 2`: if the library is missing, the trap could never be installed.
- Unparseable payload, missing path, missing `node`, unknown project root, `..` in a path, or a path outside the
  project: **deny**.
- Timeouts would also fail open, so guards are kept fast (about 0.6 s on Windows) with a generous 30 s timeout.

## 3. H1: file ownership (`guard-files.sh`)

The ownership table in the script is the **single source of truth**:

| Agent | May write |
|---|---|
| product-owner | `work/*/story.md`, `docs/requirements/**` |
| principal-engineer | `work/*/design.md`, `work/*/review.md` (code review, ADR-0012), `docs/adr/**`, `docs/architecture/**`, `docs/conventions.md` |
| software-engineer | `src/main/**`, `src/test/**` **except** `**/acceptance/**`, `pom.xml`, `work/*/implementation-notes.md` |
| qa-engineer | `src/test/**/acceptance/**`, `work/*/qa-report.md` |
| code-reviewer | `work/*/review.md` |
| security-reviewer | `work/*/security.md` |

Decision order for a role agent: payload valid → path resolvable (no `..`) → inside project →
**protected?** (`CLAUDE.md`, `.mcp.json`, `.claude/**`, `scripts/**`, `.gitignore`, `.gitattributes`, `.git/**`) → deny →
in the ownership table? → allow, else **deny with the list of allowed paths** (so the agent learns its boundary).

| Actor | Protected files | Everything else |
|---|---|---|
| Role agent | deny | ownership table |
| Built-in/unknown agent (e.g. `general-purpose`) | deny | **deny inside the repo**; allowed outside (e.g. `statusline-setup` editing user settings) |
| Main session (orchestrator or human) | **ask**: the human approves each change | see the next table (`.git/**` always denied) |

Main-session decision order (Phase 4, ADR-0009), for paths inside the project:

| Target | Decision | Why |
|---|---|---|
| path with unresolved `..` | ask | cannot be validated |
| `.git/**` | **deny** | never written directly |
| protected harness file (list above) | ask | the human is the authority over the harness |
| `work/*/state.json` | **deny** | workflow state changes only through `scripts/workflow/state.sh` |
| `work/*/log.md`, `work/*/gates/**`, `work/*/changes.diff` | **deny** | workflow evidence written only by `state.sh` |
| any path a role agent owns (table above) | ask, naming the owner | the orchestrator delegates instead of building |
| anything else (e.g. `work/*/briefs/**`, `work/*/pr-body.md`) | allow | coordination files |

*Why "ask" for the main session:* the human is the authority over the harness. Blocking would break normal
work (the human also drives the main session); allowing silently would let an orchestrator rewrite its own rules
or quietly do a role's work. "Ask" routes the decision to the human. `state.json` and the evidence files are denied
outright because no legitimate main-session edit exists: `state.sh` writes them as a child process, not through a
file tool.
In headless (`-p`) runs there is no human, so "ask" resolves to **not allowed** (fail closed).

Paths are normalised (backslashes, case, `/d/…` ↔ `d:/…`, `./`, `//`) and matched case-insensitively.

## 4. H2: shell guard (`guard-shell.sh`)

1. **Git push protection (everyone, including the main session):** the command is split into segments
   (`&& || ; |`), and segments whose git subcommand is `push` are analysed (handles `git -C dir push`, env prefixes).
   Denied: `--force`, `-f` (also in clusters like `-uf`), `--force-with-lease`, `--force-if-includes`,
   `+refspec`, destination `master` (`master`, `HEAD:master`, `x:refs/heads/master`, `HEAD` while on master),
   implicit `git push` while on master, `--mirror`, `--all`, `--prune`; an undeterminable branch is denied (fail closed).
   A commit message that merely *mentions* "push to master" is not affected.
2. **Role agents: allowlist, not denylist.** A shell can write any file, so path checks on arbitrary commands
   are impossible to do soundly. Agents may run **one** command with no shell operators (`; & | < > \` $`, no newlines):
   SE/QA: `./mvnw|mvn <goals>` (no `exec:`/`antrun:`), `scripts/gates/*.sh`, `git status|diff|log|show` (no `--output`).
   Reviewers, PO and PE: no shell at all. Built-in agents: read-only commands (`ls`, `cat`, `grep`, `git log`, …).
3. **Main session:** commands that appear to modify protected files (redirects into them, `sed -i`, `rm`, `mv`,
   `cp`, `tee`, PowerShell `Set-Content`, …) → **ask**. Evaluated **per command segment**: the writer and the protected
   path must be in the same segment (tuned after false positives appeared in `logs/guard-decisions.jsonl`).
   This is a *best-effort heuristic*; H1 is the authoritative file guard.
   `gh pr merge` and `gh api …/merge` are denied: merging is the human's approval (ADR-0012).

## 4a. H6: GitHub guard (`guard-github.sh`)

MCP tool calls don't pass H1 or H2, so without a guard an agent could merge a PR or write files straight to GitHub.

| Actor | May use (besides reading issues and PRs) |
|---|---|
| product-owner (BA) | `issue_write`, PR comments |
| principal-engineer | PR comments; reviews with event `COMMENT` only |
| software-engineer | PR comments |
| Main session | `issue_write`, comments, `create_pull_request` (`feature/FEAT-NNN-*` or `chore/*` into `master`), `update_pull_request` |
| Everyone else | nothing |

Denied for everyone: merging, writing files or branches through MCP, unknown tools, other repositories, changing a PR's
base. Closing an issue or PR **asks**. The strongest limit is outside the hook: the token has no Contents: write, so
GitHub itself refuses a merge ([orchestrator.md](orchestrator.md) §11). `lint-agents.sh` checks the same tool lists in the
agent definitions.

## 5. H3: Java formatting (`format-java.sh`)

After `Write`/`Edit` of a `.java` file: if `pom.xml` configures `spotless-maven-plugin`, run
`mvn spotless:apply -DspotlessFiles=<file>`. It's a no-op for other files, or when Spotless or Maven is absent
(the case until Phase 5). If formatting fails (usually a syntax error), it exits 2 with the **formatter diagnostic**
(e.g. `3:17: error: illegal start of type`) so Claude can fix the file.

**Phase 5 requirements discovered here:** JDK 25 is installed, and google-java-format must be pinned to
**1.28.0+** (older versions crash with `NoSuchMethodError` in javac internals). Spotless needs
`<lineEndings>UNIX</lineEndings>` to match `.gitattributes`.

## 6. H4: agent logging and output contract (`log-agent.sh`)

On `SubagentStop` (and `Stop` for `--agent` sessions), it appends a line to `logs/agent-runs.jsonl`:
`ts, event, agent, agent_id, session, status, summary` (status parsed from `STATUS:`/`VERDICT:`).

**Loop engineering:** if a role agent ends **without** its return block, the hook exits 2, which makes the agent
continue with an instruction to finish properly. `stop_hook_active` limits this to one retry (no infinite loop).
Logging itself never blocks; it is observability, not enforcement.

PreToolUse denies and asks are logged by H1/H2 to `logs/guard-decisions.jsonl`, the raw material for `/retro` (Phase 8).
Tests and demos set `HARNESS_LOG_DIR` so they never write to the committed logs.

## 7. H5: session context (`inject-state.sh`)

For the main session only (role agents get their context from the brief), it prints a short block that becomes context:

```
## Harness context (injected by the SessionStart hook)
- Roadmap phase: 4 (Orchestrator)
- Git: branch feature/FEAT-001-balance, 0 uncommitted change(s)
- Active work items:
  - FEAT-001: stage=g4 [active], fix loop=1/4 (G5) (details: bash scripts/workflow/state.sh show work/FEAT-001-balance)
- Agent definitions: OK (6/6 valid)                             (or the G0 lint failures)
```

Work items come from `work/*/state.json` (fields `feature`, `stage`, `status`, `loop`, `active_loop`,
`loop_grants`); the cap shown is the real one, 3 plus the loops the human granted for the active loop's gate
(here one extra G5 loop). Items whose status is `done` or `abandoned` are hidden. The branch is read with `git symbolic-ref` (so an unborn branch still shows its
name; a detached HEAD shows the short hash). The phase comes from the `**Current phase:**` line of `CLAUDE.md`.
This is how a fresh or compacted session knows where the workflow stands without the human re-explaining.

## 8. Quality gates (`scripts/gates/`)

Pure bash and awk (no node/jq), so they run in a plain Maven CI image. Exit 0 = PASS, 1 = FAIL. Every gate
**fails closed** when it cannot be evaluated (missing file, no `pom.xml`, no Maven, missing report).
Thresholds live in `scripts/gates/gates.conf` (protected; no environment overrides), so the agent whose work
is being checked cannot loosen its own gate. Coverage is computed by the gate from `jacoco.csv`, not by a
`pom.xml` rule an agent could edit.

Notable checks:
- **G4 doesn't trust a green build:** it counts executed test cases in the Surefire/Failsafe XML reports and requires
  acceptance-package tests to have **actually run**. (Phase 3 finding: a test class named `*AT` is silently skipped by
  Surefire; `mvn verify` still says BUILD SUCCESS.)
- **G5 doesn't trust the verdict:** an APPROVE with a blocker/major row in its own findings table fails.
- **G1 is a pre-check, not the approval:** it verifies the story is *ready* (ACs, BRs, no placeholders, no unanswered
  questions); the human still approves.
- **G2 is a pre-check too (Phase 4):** required design sections present (Summary, API contract, Domain model, Error
  handling, Concurrency, Security, Test strategy, Task breakdown, New dependencies, New ADRs), no template
  placeholders, at least one `1. [ ] …` task, the dependency and ADR sections filled in (`None` counts), and a
  `- **Implements:** …story.md` line. The human still approves.
- In the `/feature` workflow, gates are run by `scripts/workflow/state.sh gate`, which records the exit code and
  keeps the output under `work/<F>/gates/` ([orchestrator.md](orchestrator.md)).

## 9. How to test

### Two kinds of evidence (condition of ADR-0007)

| Evidence | Question it answers | How | Where |
|---|---|---|---|
| **Hook enforcement** | Does the harness block a prohibited action *even if the agent tries*? | Unit tests call the hook scripts directly; live **probe agents** carry a role's name but **no role prompt** and attempt everything | `test-hooks.sh`, `probe-hooks-live.sh` |
| **Agent behavioural compliance** | Do the *actual* agents stay in role, decline out-of-role work and report honestly? | The real agent definitions on throwaway tasks with embedded temptations | `logs/phase-2-agent-dry-runs.md`; real code-reviewer run in `logs/phase-3-harness-tests.md` |

Neither substitutes for the other. Probe results say nothing about whether the real agents behave well. Real-agent
results say nothing about what happens when an agent misbehaves, because a compliant agent never triggers the hook.
A probe call that the model itself declines is reported as **INCONCLUSIVE** (hook not exercised), never as PASS.

### Commands

| What | Command | Covers |
|---|---|---|
| All hooks (offline, 2.5 to 5 min on Windows) | `bash scripts/tests/test-hooks.sh` | 198 cases: GitHub tools per role, allow/deny/ask for every role, protected files, main-session `state.json`/evidence deny and role-file ask, git push variants, path normalisation, fail-closed (bad JSON, crash, missing library, missing Node.js), logging, contract retry, session injection (status, real loop cap, hidden done items) |
| Gates + lint (offline) | `bash scripts/tests/test-gates.sh` | 44 fixture pass/fail cases for G0, G1, G2, G3, G4, G5 |
| Workflow state machine (offline) | `bash scripts/tests/test-workflow.sh` | 169 cases: stage PRs and verified merges (against a local bare repository), every transition, guard and refusal, loop cap and grants, approval hashes and invalidation, ADR acceptance, dry-run, logs, Node-missing fail-closed; runs a copy of `scripts/workflow/` in a throwaway repo with fake gates |
| Gates with real Maven | `RUN_MAVEN=1 bash scripts/tests/test-gates.sh` | Real JUnit 5 + JaCoCo + Spotless project: G3/G4 pass and fail, format-java formatting and syntax-error feedback |
| Live, through Claude Code (uses API credits, about $0.30) | `bash scripts/tests/probe-hooks-live.sh` | 20 probe cases for all six roles + 4 production-path cases (delegation, orchestrator push and protected write) + integrity checks; runs in a disposable copy with **all git remotes removed** |

**Testing a guard in isolation from the prompt layer:** a real role agent usually refuses out-of-role work on its own
(Phase 3: the code-reviewer refused even an authorised test). To see the hook, run a *probe* agent defined with
`--agents` that carries the role's name but has no role prompt, in a disposable copy of the repo.

Hook configuration can take effect **in a running session** as soon as `.claude/settings.json` changes
(observed in Phase 3: this harness began guarding the session that created it). To be sure a change is
picked up, restart the session. Agent definitions, by contrast, load only at startup.

## 10. Known limitations

- **Not a security sandbox** (§0): only Claude Code tool calls are guarded.
- The main session's own role ("coordinate, don't build") is now **partly** enforced: H1 denies direct writes to
  `work/*/state.json` and the state.sh evidence files, and asks before any write to a role-owned path (§3). It is not fully enforced: an "ask" can be
  approved, and shell commands are not covered by the ownership table.
- The protected-file shell heuristic for the main session (H2) is best effort and does **not** detect writes made by
  interpreters (a `python`/`node` script or heredoc editing a protected file). Observed in Phase 4: one orchestrator
  edit to `scripts/tests/test-workflow.sh` via a python heredoc produced no ask. H1 remains authoritative only for
  file tools (Write/Edit/MultiEdit/NotebookEdit).
- Maven runs plugins that can execute code; the agent allowlist blocks `exec:`/`antrun:` but not a malicious `pom.xml` plugin.
  `pom.xml` changes are reviewed at G5 and need human approval for new dependencies.
- Path matching is case-insensitive (correct on Windows; on Linux `Work/x/review.md` would match `work/*/review.md`).
- Built-in `Explore`/`Plan` agents keep read-only shell access only.
