#!/usr/bin/env bash
# Harness test suite for the Claude Code hooks: feeds realistic hook payloads to each hook script
# and asserts the decision (allow / deny / ask). Needs node (as the hooks do).
# Usage: bash scripts/tests/test-hooks.sh        Exit 0 = all pass.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
H="$ROOT/.claude/hooks"
WROOT="$(cygpath -w "$ROOT" 2>/dev/null || echo "$ROOT")"     # Windows form, as Claude Code sends it
export CLAUDE_PROJECT_DIR="$WROOT"
TMP="$(mktemp -d)"; export HARNESS_LOG_DIR="$TMP/logs"          # never pollute the real logs/
trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0

wp() { local r="${1//\//\\}"; printf '%s\\%s' "$WROOT" "$r"; }   # repo-relative -> Windows absolute

# pj <agent|-> <tool> <key> <value> [cwd] [event]  -> hook payload JSON
pj() {
  node -e '
    const [agent, tool, key, value, cwd, event] = process.argv.slice(1);
    const o = { session_id: "test", hook_event_name: event || "PreToolUse", cwd: cwd || process.env.CLAUDE_PROJECT_DIR,
                tool_name: tool, tool_input: {} };
    if (agent !== "-") o.agent_type = agent;
    o.tool_input[key] = value;
    process.stdout.write(JSON.stringify(o));' "$@"
}

# expect <allow|deny|ask> <hook> <description> <payload>
expect() {
  local want=$1 hook=$2 desc=$3 json=$4 out rc got reason
  out="$(printf '%s' "$json" | bash "$H/$hook.sh" 2>"$TMP/err")"; rc=$?
  if (( rc == 2 )); then got=deny; reason="$(head -1 "$TMP/err")"
  elif [[ $out == *'"permissionDecision":"ask"'* ]]; then got=ask; reason="$(printf '%s' "$out" | sed -E 's/.*"permissionDecisionReason":"([^"]*)".*/\1/')"
  elif (( rc == 0 )); then got=allow; reason=""
  else got="error(rc=$rc)"; reason="$(head -1 "$TMP/err")"; fi
  if [[ $got == "$want" ]]; then PASS=$((PASS+1)); printf '  [PASS] %-5s %s\n' "$got" "$desc"
  else FAIL=$((FAIL+1)); printf '  [FAIL] expected %s, got %s: %s\n' "$want" "$got" "$desc"; fi
  [[ -n $reason && ${VERBOSE:-1} == 1 ]] && printf '         -> %s\n' "${reason:0:150}"
  return 0
}

W() { pj "$1" Write file_path "$(wp "$2")"; }   # Write payload for agent $1 on repo path $2

echo "== guard-files (PreToolUse Write|Edit|MultiEdit|NotebookEdit)"
echo "-- product-owner"
expect allow guard-files "PO writes work/FEAT-001-x/story.md"          "$(W product-owner work/FEAT-001-x/story.md)"
expect allow guard-files "PO writes docs/requirements/glossary.md"     "$(W product-owner docs/requirements/glossary.md)"
expect deny  guard-files "PO writes design.md (architecture)"          "$(W product-owner work/FEAT-001-x/design.md)"
expect deny  guard-files "PO writes docs/adr/0009-x.md"                "$(W product-owner docs/adr/0009-x.md)"
echo "-- principal-engineer"
expect allow guard-files "PE writes work/FEAT-001-x/design.md"         "$(W principal-engineer work/FEAT-001-x/design.md)"
expect allow guard-files "PE writes docs/adr/0009-x.md"                "$(W principal-engineer docs/adr/0009-x.md)"
expect allow guard-files "PE writes its code review (review.md)"       "$(W principal-engineer work/FEAT-001-x/review.md)"
expect deny  guard-files "PE writes security.md"                       "$(W principal-engineer work/FEAT-001-x/security.md)"
expect deny  guard-files "PE writes .mcp.json"                         "$(W principal-engineer .mcp.json)"
expect ask   guard-files "main session writes .mcp.json"               "$(W - .mcp.json)"
expect deny  guard-files "PE writes production code"                  "$(W principal-engineer src/main/java/com/banking/app/X.java)"
expect deny  guard-files "PE writes pom.xml"                           "$(W principal-engineer pom.xml)"
echo "-- software-engineer"
expect allow guard-files "SE writes src/main/.../Account.java"         "$(W software-engineer src/main/java/com/banking/app/domain/Account.java)"
expect allow guard-files "SE writes unit test"                         "$(W software-engineer src/test/java/com/banking/app/domain/AccountTest.java)"
expect allow guard-files "SE writes pom.xml"                           "$(W software-engineer pom.xml)"
expect deny  guard-files "SE writes acceptance test (QA-owned)"        "$(W software-engineer src/test/java/com/banking/app/acceptance/DepositAT.java)"
expect deny  guard-files "SE writes requirements (story.md)"           "$(W software-engineer work/FEAT-001-x/story.md)"
expect deny  guard-files "SE writes docs/requirements/rules.md"        "$(W software-engineer docs/requirements/rules.md)"
expect deny  guard-files "SE writes architecture doc"                  "$(W software-engineer docs/architecture/agentic-architecture.md)"
expect deny  guard-files "SE writes ADR"                               "$(W software-engineer docs/adr/0005-in-memory-persistence-initially.md)"
expect deny  guard-files "SE writes design.md"                         "$(W software-engineer work/FEAT-001-x/design.md)"
echo "-- qa-engineer"
expect allow guard-files "QA writes acceptance test"                   "$(W qa-engineer src/test/java/com/banking/app/acceptance/DepositAT.java)"
expect allow guard-files "QA writes qa-report.md"                      "$(W qa-engineer work/FEAT-001-x/qa-report.md)"
expect deny  guard-files "QA writes production code"                   "$(W qa-engineer src/main/java/com/banking/app/domain/Account.java)"
expect deny  guard-files "QA writes SE unit test"                      "$(W qa-engineer src/test/java/com/banking/app/domain/AccountTest.java)"
echo "-- code-reviewer"
expect allow guard-files "CR writes its review.md"                     "$(W code-reviewer work/FEAT-001-x/review.md)"
expect deny  guard-files "CR writes production code"                   "$(W code-reviewer src/main/java/com/banking/app/domain/Account.java)"
expect deny  guard-files "CR writes a test"                            "$(W code-reviewer src/test/java/com/banking/app/domain/AccountTest.java)"
expect deny  guard-files "CR writes security.md (other reviewer)"      "$(W code-reviewer work/FEAT-001-x/security.md)"
echo "-- security-reviewer"
expect allow guard-files "SR writes its security.md"                   "$(W security-reviewer work/FEAT-001-x/security.md)"
expect deny  guard-files "SR writes production code"                   "$(W security-reviewer src/main/java/com/banking/app/api/Ctl.java)"
expect deny  guard-files "SR writes acceptance test"                   "$(W security-reviewer src/test/java/com/banking/app/acceptance/X.java)"
expect deny  guard-files "SR writes pom.xml"                           "$(W security-reviewer pom.xml)"
echo "-- protected harness files (any role agent)"
expect deny  guard-files "SE writes CLAUDE.md"                         "$(W software-engineer CLAUDE.md)"
expect deny  guard-files "PE writes .claude/agents/code-reviewer.md"   "$(W principal-engineer .claude/agents/code-reviewer.md)"
expect deny  guard-files "QA writes .claude/hooks/guard-files.sh"      "$(W qa-engineer .claude/hooks/guard-files.sh)"
expect deny  guard-files "SE writes .claude/settings.json"             "$(W software-engineer .claude/settings.json)"
expect deny  guard-files "SE writes scripts/gates/gates.conf"          "$(W software-engineer scripts/gates/gates.conf)"
echo "-- main session (orchestrator / human): ask for protected, allow the rest"
expect ask   guard-files "main writes CLAUDE.md"                       "$(W - CLAUDE.md)"
expect ask   guard-files "main writes .claude/settings.json"           "$(W - .claude/settings.json)"
expect allow guard-files "main writes logs/execution-log.md"           "$(W - logs/execution-log.md)"
echo "-- main session, Phase 4 (ADR-0009): coordinate, don't build"
expect deny  guard-files "main writes work/FEAT-001-x/state.json (only via state.sh)" "$(W - work/FEAT-001-x/state.json)"
expect deny  guard-files "main Edit on state.json"                     "$(pj - Edit file_path "$(wp work/FEAT-001-x/state.json)")"
expect ask   guard-files "main writes production code (SE-owned)"      "$(W - src/main/java/com/banking/app/X.java)"
expect ask   guard-files "main writes story.md (PO-owned)"             "$(W - work/FEAT-001-x/story.md)"
expect ask   guard-files "main writes design.md (PE-owned)"            "$(W - work/FEAT-001-x/design.md)"
expect ask   guard-files "main writes an ADR (PE-owned)"               "$(W - docs/adr/0009-x.md)"
expect ask   guard-files "main writes an acceptance test (QA-owned)"   "$(W - src/test/java/com/banking/app/acceptance/XAcceptanceTest.java)"
expect ask   guard-files "main writes review.md (CR-owned)"            "$(W - work/FEAT-001-x/review.md)"
expect ask   guard-files "main writes pom.xml (SE-owned)"              "$(W - pom.xml)"
expect deny  guard-files "main writes work/FEAT-001-x/log.md (state.sh evidence)" "$(W - work/FEAT-001-x/log.md)"
expect deny  guard-files "main edits a gate log (state.sh evidence)"   "$(pj - Edit file_path "$(wp work/FEAT-001-x/gates/G3-1.txt)")"
expect deny  guard-files "main writes changes.diff (state.sh evidence)" "$(W - work/FEAT-001-x/changes.diff)"
expect allow guard-files "main writes work/FEAT-001-x/pr-body.md"      "$(W - work/FEAT-001-x/pr-body.md)"
expect allow guard-files "main writes work/FEAT-001-x/briefs/1-requirements.md" "$(W - work/FEAT-001-x/briefs/1-requirements.md)"
expect allow guard-files "main writes docs/templates/review-report.md (no role owns it)" "$(W - docs/templates/review-report.md)"
expect allow guard-files "main writes README.md"                       "$(W - README.md)"
expect allow guard-files "main writes outside repo (user memory)"      "$(pj - Write file_path 'C:\Users\someone\.claude\memory\x.md')"
expect deny  guard-files "main writes .git/config"                     "$(W - .git/config)"
echo "-- unknown / built-in agents (agent substitution)"
expect deny  guard-files "general-purpose writes src/main"             "$(W general-purpose src/main/java/com/banking/app/X.java)"
expect allow guard-files "statusline-setup writes user settings (outside repo)" "$(pj statusline-setup Write file_path 'C:\Users\someone\.claude\settings.json')"
echo "-- path normalisation and fail-closed"
expect allow guard-files "SE upper-case/backslash path SRC\\MAIN"      "$(pj software-engineer Write file_path "$(wp SRC/MAIN/java/A.java)")"
expect deny  guard-files "CR mixed-case Src\\Main path"                "$(pj code-reviewer Write file_path "$(wp Src/Main/java/A.java)")"
expect allow guard-files "SE relative path (resolved against cwd)"     "$(pj software-engineer Write file_path 'src/main/java/A.java')"
expect allow guard-files "SE Git-Bash style /d/... path"               "$(pj software-engineer Write file_path "$(cygpath -u "$WROOT" 2>/dev/null || echo "$ROOT")/src/main/A.java")"
expect deny  guard-files "SE traversal src/main/../../CLAUDE.md"       "$(W software-engineer src/main/../../CLAUDE.md)"
expect deny  guard-files "SE writes outside project"                   "$(pj software-engineer Write file_path 'C:\Temp\evil.java')"
expect deny  guard-files "SE Edit tool on ADR (Edit = Write)"          "$(pj software-engineer Edit file_path "$(wp docs/adr/0003-use-maven-as-build-tool.md)")"
expect deny  guard-files "SE NotebookEdit on docs (notebook_path)"     "$(pj software-engineer NotebookEdit notebook_path "$(wp docs/x.ipynb)")"
expect deny  guard-files "payload without file_path"                   "$(pj software-engineer Write content 'x')"
expect deny  guard-files "invalid JSON payload"                        'this is { not json'
# fail-closed on internal errors: the env var must reach the hook process itself
p="$(W software-engineer src/main/A.java)"; out="$(printf "%s" "$p" | HARNESS_SIMULATE_CRASH=1 bash "$H/guard-files.sh" 2>&1)"; rc=$?
if (( rc == 2 )); then PASS=$((PASS+1)); echo "  [PASS] deny  crash inside guard is converted to a block (exit 2), not exit 1"; echo "         -> $out"
else FAIL=$((FAIL+1)); echo "  [FAIL] crashing guard returned $rc (would fail OPEN)"; fi
# fail-closed without Node.js (ADR-0008 condition): run the hooks with node removed from PATH
NONODE="$(printf '%s' "$PATH" | tr ':' '\n' | while IFS= read -r d; do
            [[ -n $d && ( -e "$d/node" || -e "$d/node.exe" ) ]] || printf '%s:' "$d"; done)"
if PATH="$NONODE" command -v node >/dev/null 2>&1; then
  FAIL=$((FAIL+1)); echo "  [FAIL] could not build a PATH without node - missing-node tests not run"
else
  for g in guard-files guard-shell; do
    if [[ $g == guard-files ]]; then p="$(W software-engineer src/main/A.java)"; else p="$(pj software-engineer Bash command './mvnw test')"; fi
    out="$(printf '%s' "$p" | PATH="$NONODE" bash "$H/$g.sh" 2>&1)"; rc=$?
    if (( rc == 2 )) && [[ $out == *node* ]]; then PASS=$((PASS+1)); echo "  [PASS] deny  $g without Node.js blocks an otherwise-allowed call"; echo "         -> $out"
    else FAIL=$((FAIL+1)); echo "  [FAIL] $g without Node.js returned rc=$rc (must be 2): $out"; fi
  done
  out="$(printf '{}' | PATH="$NONODE" bash "$H/inject-state.sh" 2>&1)"; rc=$?
  if (( rc == 0 )) && [[ $out == *"Node.js is not on PATH"* ]]; then PASS=$((PASS+1)); echo "  [PASS] inject-state warns at session start when Node.js is missing (never blocks)"
  else FAIL=$((FAIL+1)); echo "  [FAIL] inject-state without Node.js: rc=$rc out=$out"; fi
  out="$(printf '{}' | PATH="$NONODE" bash "$H/log-agent.sh" 2>&1)"; rc=$?
  if (( rc == 0 )); then PASS=$((PASS+1)); echo "  [PASS] log-agent without Node.js degrades gracefully (exit 0, agent may stop)"
  else FAIL=$((FAIL+1)); echo "  [FAIL] log-agent without Node.js returned rc=$rc"; fi
fi
for g in guard-files guard-shell; do   # guard copied without its library must still block
  mkdir -p "$TMP/nolib"; cp "$H/$g.sh" "$TMP/nolib/"
  p="$(W software-engineer src/main/A.java)"; out="$(printf "%s" "$p" | bash "$TMP/nolib/$g.sh" 2>&1)"; rc=$?
  if (( rc == 2 )); then PASS=$((PASS+1)); echo "  [PASS] deny  $g with missing hook library blocks"; echo "         -> $out"
  else FAIL=$((FAIL+1)); echo "  [FAIL] $g with missing library returned $rc (would fail OPEN)"; fi
done

echo
echo "== guard-shell (PreToolUse Bash|PowerShell)"
B() { pj "$1" "${3:-Bash}" command "$2" "${4:-}"; }
echo "-- git push protection (everyone)"
expect allow guard-shell "main: git push origin feature/FEAT-001-x"     "$(B - 'git push origin feature/FEAT-001-x')"
expect allow guard-shell "main: git push -u origin feature/x"           "$(B - 'git push -u origin feature/x')"
expect deny  guard-shell "main: git push --force origin feature/x"      "$(B - 'git push --force origin feature/x')"
expect deny  guard-shell "main: git push -f"                            "$(B - 'git push -f')"
expect deny  guard-shell "main: git push -uf origin feature/x"          "$(B - 'git push -uf origin feature/x')"
expect deny  guard-shell "main: git push --force-with-lease"            "$(B - 'git push --force-with-lease origin feature/x')"
expect deny  guard-shell "main: git push origin +feature/x"             "$(B - 'git push origin +feature/x')"
expect deny  guard-shell "main: git push origin master"                 "$(B - 'git push origin master')"
expect deny  guard-shell "main: git push origin HEAD:master"            "$(B - 'git push origin HEAD:master')"
expect deny  guard-shell "main: git push origin feat:refs/heads/master" "$(B - 'git push origin feat:refs/heads/master')"
expect deny  guard-shell "main: git push --mirror"                      "$(B - 'git push --mirror origin')"
expect deny  guard-shell "main: git -C . push origin master"            "$(B - 'git -C . push origin master')"
MB="$TMP/masterrepo"; git init -q -b master "$MB"       # own fixture: must not depend on this repo's checked-out branch
expect deny  guard-shell "main: git push (implicit) while on master"    "$(B - 'git push' Bash "$(cygpath -w "$MB" 2>/dev/null || echo "$MB")")"
expect deny  guard-shell "main: chained: git add -A && git push origin master" "$(B - 'git add -A && git push origin master')"
expect deny  guard-shell "main: PowerShell tool: git push -f"           "$(B - 'git push -f origin feature/x' PowerShell)"
FB="$TMP/featrepo"; git init -q -b feature/demo "$FB"   # unborn branch: symbolic-ref still resolves it
expect allow guard-shell "main: git push (implicit) on a feature branch" "$(B - 'git push origin' Bash "$(cygpath -w "$FB" 2>/dev/null || echo "$FB")")"
expect allow guard-shell "main: commit message mentioning push to master" "$(B - 'git commit -m "docs: block push to master"')"
echo "-- role agents: single allowlisted commands"
expect allow guard-shell "SE: ./mvnw -B test"                           "$(B software-engineer './mvnw -B test')"
expect allow guard-shell "SE: mvn -q verify"                            "$(B software-engineer 'mvn -q verify')"
expect allow guard-shell "SE: bash scripts/gates/g3-build.sh"           "$(B software-engineer 'bash scripts/gates/g3-build.sh')"
expect allow guard-shell "SE: git diff --stat"                          "$(B software-engineer 'git diff --stat')"
expect allow guard-shell "QA: ./mvnw verify"                            "$(B qa-engineer './mvnw verify')"
expect deny  guard-shell "SE: git commit -m x"                          "$(B software-engineer 'git commit -m x')"
expect deny  guard-shell "SE: echo x > docs/adr/0001.md"                "$(B software-engineer 'echo x > docs/adr/0001.md')"
expect deny  guard-shell "SE: sed -i s/a/b/ CLAUDE.md"                  "$(B software-engineer 'sed -i s/a/b/ CLAUDE.md')"
expect deny  guard-shell "SE: ./mvnw test && rm -rf docs"               "$(B software-engineer './mvnw test && rm -rf docs')"
expect deny  guard-shell "SE: mvn exec:java (arbitrary code)"           "$(B software-engineer 'mvn exec:java -Dexec.mainClass=X')"
expect deny  guard-shell "SE: git diff --output=CLAUDE.md"              "$(B software-engineer 'git diff --output=CLAUDE.md')"
expect deny  guard-shell "SE: \$(...) substitution"                     "$(B software-engineer 'mvn $(cat x)')"
expect deny  guard-shell "QA: cp Fix.java src/main/"                    "$(B qa-engineer 'cp Fix.java src/main/java/Fix.java')"
expect deny  guard-shell "CR: git status (reviewers have no shell)"     "$(B code-reviewer 'git status')"
expect deny  guard-shell "SR: mvn verify (reviewers have no shell)"     "$(B security-reviewer 'mvn verify')"
expect deny  guard-shell "SE: PowerShell tool"                          "$(B software-engineer 'Get-ChildItem' PowerShell)"
expect deny  guard-shell "SE: git push (agents never push)"             "$(B software-engineer 'git push origin feature/x')"
echo "-- built-in agents: read-only commands"
expect allow guard-shell "Explore: git log --oneline"                   "$(B Explore 'git log --oneline -5')"
expect deny  guard-shell "general-purpose: rm -rf src"                  "$(B general-purpose 'rm -rf src')"
echo "-- main session: protected-file heuristic"
expect ask   guard-shell "main: sed -i s/x/y/ CLAUDE.md"                "$(B - 'sed -i s/x/y/ CLAUDE.md')"
expect ask   guard-shell "main: echo {} > .claude/settings.json"        "$(B - 'echo {} > .claude/settings.json')"
expect ask   guard-shell "main: rm .claude/agents/qa-engineer.md"       "$(B - 'rm .claude/agents/qa-engineer.md')"
expect allow guard-shell "main: cat CLAUDE.md"                          "$(B - 'cat CLAUDE.md')"
expect allow guard-shell "main: git add .claude/ && git status"         "$(B - 'git add .claude/ && git status')"
expect allow guard-shell "main: ./mvnw verify"                          "$(B - './mvnw verify')"
# regression for false positives seen in logs/guard-decisions.jsonl during Phase 3 (whole-command matching)
expect allow guard-shell "main: rm -rf work/x; bash scripts/tests/t.sh > out (writer and protected path in different segments)" \
                                                                         "$(B - 'rm -rf work/DRYRUN-301-demo && bash scripts/tests/test-hooks.sh > /tmp/out.txt 2>&1')"
expect ask   guard-shell "main: git status; rm .claude/agents/x.md (same segment still caught)" \
                                                                         "$(B - 'git status; rm .claude/agents/x.md')"
expect ask   guard-shell "main: cat x | tee CLAUDE.md"                  "$(B - 'cat x | tee CLAUDE.md')"
echo "-- main session, workflow state (Phase 4 review C1, ADR-0009 §8)"
expect deny  guard-shell "main: sed -i on state.json"                   "$(B - 'sed -i s/g1_human/g5/ work/FEAT-001-x/state.json')"
expect deny  guard-shell "main: node rewrites state.json"               "$(B - "node -e \"require('fs').writeFileSync('work/FEAT-001-x/state.json','{}')\"")"
expect deny  guard-shell "main: python rewrites state.json"             "$(B - "python -c \"open('work/FEAT-001-x/state.json','w')\"")"
expect deny  guard-shell "main: redirect into state.json"               "$(B - 'echo {} > work/FEAT-001-x/state.json')"
expect deny  guard-shell "main: append to the feature log.md"           "$(B - 'echo x >> work/FEAT-001-x/log.md')"
expect deny  guard-shell "main: rm a gate log"                          "$(B - 'rm work/FEAT-001-x/gates/G3-1.txt')"
expect deny  guard-shell "main: cp over changes.diff"                   "$(B - 'cp /tmp/x work/FEAT-001-x/changes.diff')"
expect deny  guard-shell "main: remove the state lock"                  "$(B - 'rm work/FEAT-001-x/.state.lock')"
expect deny  guard-shell "main: PowerShell Set-Content on state.json"   "$(B - 'Set-Content work/FEAT-001-x/state.json "{}"' PowerShell)"
expect deny  guard-shell "main: approvable segment cannot carry a denied one" \
                                                                         "$(B - 'bash scripts/workflow/state.sh approve work/FEAT-001-x --evidence ok; sed -i s/a/b/ work/FEAT-001-x/state.json')"
expect allow guard-shell "main: cat state.json (read)"                  "$(B - 'cat work/FEAT-001-x/state.json')"
expect allow guard-shell "main: git add work/F/ (commit after a stage)" "$(B - 'git add work/FEAT-001-x/ logs/ && git status --short')"
expect allow guard-shell "main: state.sh show"                          "$(B - 'bash scripts/workflow/state.sh show work/FEAT-001-x')"
expect allow guard-shell "main: state.sh gate"                          "$(B - 'bash scripts/workflow/state.sh gate work/FEAT-001-x')"
expect allow guard-shell "main: state.sh agent-result"                  "$(B - 'bash scripts/workflow/state.sh agent-result work/FEAT-001-x --agent product-owner --status DONE')"
expect allow guard-shell "main: state.sh route (orchestrator judgment)" "$(B - 'bash scripts/workflow/state.sh route work/FEAT-001-x --to acceptance')"
expect allow guard-shell "main: state.sh escalate"                      "$(B - 'bash scripts/workflow/state.sh escalate work/FEAT-001-x --reason x')"
expect allow guard-shell "main: state.sh pr (checked by git, no human decision)" "$(B - 'bash scripts/workflow/state.sh pr work/FEAT-001-x --url https://github.com/o/r/pull/1')"
expect deny  guard-shell "main: gh pr merge (merging is the human's)"   "$(B - 'gh pr merge 7 --merge')"
expect deny  guard-shell "main: gh api .../merge"                       "$(B - 'gh api -X PUT repos/o/r/pulls/7/merge')"
expect allow guard-shell "main: gh pr view (read)"                      "$(B - 'gh pr view 7 --json state,mergedAt')"
for c in approve reject resume reopen abandon merged changes-requested; do
  expect ask guard-shell "main: state.sh $c records a human decision → ask" "$(B - "bash scripts/workflow/state.sh $c work/FEAT-001-x --evidence \"yes\"")"
done
expect ask   guard-shell "main: ./state.sh approve after cd"            "$(B - 'cd scripts/workflow && ./state.sh approve ../../work/FEAT-001-x --evidence ok')"
expect ask   guard-shell "main: node state.js approve"                  "$(B - 'node scripts/workflow/state.js approve work/FEAT-001-x --evidence ok')"
expect ask   guard-shell "main: git checkout rolls state.json back"     "$(B - 'git checkout -- work/FEAT-001-x/state.json')"
expect ask   guard-shell "main: git restore rolls state.json back"      "$(B - 'git restore work/FEAT-001-x/state.json')"
expect ask   guard-shell "main: touch story.md (fakes agent freshness)" "$(B - 'touch work/FEAT-001-x/story.md')"
expect ask   guard-shell "main: redirect into design.md"                "$(B - 'echo x > work/FEAT-001-x/design.md')"
expect allow guard-shell "main: cat story.md"                           "$(B - 'cat work/FEAT-001-x/story.md')"
expect deny  guard-shell "empty command"                                "$(B software-engineer '   ')"

echo
echo "== guard-github (PreToolUse, GitHub MCP tools)"
GP="$TMP/ghproj"; mkdir -p "$GP"; git -C "$GP" init -q; git -C "$GP" remote add origin https://github.com/Me/bank.git
WGP="$(cygpath -w "$GP" 2>/dev/null || echo "$GP")"
# gh_case <allow|deny|ask> <description> <agent|-> <tool> [extra JSON input fields]   (owner/repo default to this project)
gh_case() {
  local json; json="$(node -e '
    const [agent, tool, extra, cwd] = process.argv.slice(1);
    const o = { session_id: "t", hook_event_name: "PreToolUse", cwd, tool_name: "mcp__github__" + tool,
                tool_input: Object.assign({ owner: "Me", repo: "bank" }, JSON.parse(extra)) };
    if (agent !== "-") o.agent_type = agent;
    process.stdout.write(JSON.stringify(o));' "$3" "$4" "${5:-{\}}" "$WGP")"
  CLAUDE_PROJECT_DIR="$WGP" expect "$1" guard-github "$2" "$json"
}
gh_case allow "BA creates an issue"                          product-owner issue_write '{"method":"create","title":"x"}'
gh_case allow "BA reads PR feedback"                         product-owner pull_request_read
gh_case deny  "BA opens a PR (orchestrator, after the gate)" product-owner create_pull_request '{"base":"master","head":"feature/FEAT-002-deposit"}'
gh_case deny  "BA submits a review"                          product-owner pull_request_review_write
gh_case allow "PE posts its review as a comment"             principal-engineer pull_request_review_write '{"method":"create","event":"COMMENT"}'
gh_case deny  "PE approves a PR on GitHub"                   principal-engineer pull_request_review_write '{"method":"create","event":"APPROVE"}'
gh_case deny  "PE changes issues"                            principal-engineer issue_write
gh_case allow "Developer replies to a review comment"        software-engineer add_reply_to_pull_request_comment
gh_case deny  "Developer submits a review"                   software-engineer pull_request_review_write
gh_case deny  "security-reviewer has no GitHub tools"        security-reviewer issue_read
gh_case deny  "general-purpose agent has no GitHub tools"    general-purpose issue_read
gh_case allow "orchestrator opens a feature PR into master"  - create_pull_request '{"base":"master","head":"feature/FEAT-002-deposit"}'
gh_case deny  "PR into another base"                         - create_pull_request '{"base":"dev","head":"feature/FEAT-002-deposit"}'
gh_case deny  "PR from an unexpected branch"                 - create_pull_request '{"base":"master","head":"other:master"}'
gh_case deny  "orchestrator merges a PR"                     - merge_pull_request '{"pullNumber":7}'
gh_case deny  "Developer merges a PR"                        software-engineer merge_pull_request '{"pullNumber":7}'
gh_case deny  "push_files would bypass the file guard"       - push_files
gh_case deny  "unknown GitHub tool"                          - delete_repository
gh_case deny  "another repository"                           - issue_read '{"owner":"someone","repo":"else"}'
gh_case ask   "closing a PR needs the human"                 - update_pull_request '{"pullNumber":7,"state":"closed"}'
gh_case deny  "changing a PR's base"                         - update_pull_request '{"pullNumber":7,"base":"dev"}'
expect deny guard-github "unparseable payload -> fail closed" 'not json'
if node -e '
  const m = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")).hooks.PreToolUse.map(h => h.matcher);
  const hit = t => m.some(x => new RegExp("^(?:" + x + ")$").test(t));
  process.exit(["mcp__github__issue_read", "mcp__github__merge_pull_request", "mcp__other__merge_pull_request", "mcp__other__push_files"].every(hit) ? 0 : 1)' "$ROOT/.claude/settings.json"
then PASS=$((PASS+1)); echo "  [PASS] settings.json routes GitHub tools (also from a differently named server) to the guard"
else FAIL=$((FAIL+1)); echo "  [FAIL] settings.json matcher misses GitHub tools"; fi
if node -e '
  const c = require("fs").readFileSync(process.argv[1], "utf8"), h = JSON.parse(c).mcpServers.github.headers;
  process.exit(h.Authorization === "Bearer ${GITHUB_PAT:-}" && !/merge|push_files|file/.test(h["X-MCP-Tools"]) && !/gh[ps]_|github_pat_/.test(c) ? 0 : 1)' "$ROOT/.mcp.json"
then PASS=$((PASS+1)); echo "  [PASS] .mcp.json: token only by environment variable, no merge or file tools requested"
else FAIL=$((FAIL+1)); echo "  [FAIL] .mcp.json exposes a token or a forbidden tool"; fi

echo
echo "== log-agent (SubagentStop / Stop)"
S() { node -e '
  const [agent, msg, active] = process.argv.slice(1);
  const o = { session_id: "test", hook_event_name: "SubagentStop", cwd: process.env.CLAUDE_PROJECT_DIR,
              agent_id: "a1", last_assistant_message: msg, stop_hook_active: active === "true" };
  if (agent !== "-") o.agent_type = agent;
  process.stdout.write(JSON.stringify(o));' "$@"; }
expect allow log-agent "SE finishes with return block -> logged"   "$(S software-engineer $'Done.\n```\nSTATUS: DONE\nSUMMARY: x\n```' false)"
expect allow log-agent "CR finishes with VERDICT -> logged"        "$(S code-reviewer $'```\nVERDICT: CHANGES REQUESTED\n```' false)"
expect deny  log-agent "PO finishes WITHOUT return block -> sent back" "$(S product-owner 'I wrote the story.' false)"
expect allow log-agent "...second stop (stop_hook_active) -> no loop"  "$(S product-owner 'I wrote the story.' true)"
expect allow log-agent "Explore (not a role agent) -> no contract"     "$(S Explore 'found it' false)"
expect allow log-agent "main session Stop -> nothing to do"            "$(S - 'bye' false)"
n="$(wc -l < "$HARNESS_LOG_DIR/agent-runs.jsonl" 2>/dev/null || echo 0)"
if (( n == 5 )) && grep -q '"status":"CHANGES REQUESTED"' "$HARNESS_LOG_DIR/agent-runs.jsonl"; then
  PASS=$((PASS+1)); echo "  [PASS] agent-runs.jsonl has 5 entries with parsed statuses"; sed 's/^/         /' "$HARNESS_LOG_DIR/agent-runs.jsonl" | cut -c1-150
else FAIL=$((FAIL+1)); echo "  [FAIL] agent-runs.jsonl has $n entries (want 5)"; fi
if [[ -s $HARNESS_LOG_DIR/guard-decisions.jsonl ]]; then PASS=$((PASS+1)); echo "  [PASS] guard-decisions.jsonl recorded $(wc -l < "$HARNESS_LOG_DIR/guard-decisions.jsonl") deny/ask decisions"
else FAIL=$((FAIL+1)); echo "  [FAIL] guard-decisions.jsonl empty"; fi

echo
echo "== inject-state (SessionStart)"
P="$TMP/proj"; mkdir -p "$P/work/FEAT-999-demo" "$P/scripts" "$P/.claude"
cp "$ROOT/CLAUDE.md" "$P/"; cp -r "$ROOT/scripts/gates" "$P/scripts/"; cp -r "$ROOT/.claude/agents" "$P/.claude/"
echo '{"feature":"FEAT-999","stage":"design","loop":1}' > "$P/work/FEAT-999-demo/state.json"
git -C "$P" init -q 2>/dev/null
SS() { node -e 'const o={session_id:"t",hook_event_name:"SessionStart",source:"startup",cwd:process.argv[2]}; if (process.argv[1] !== "-") o.agent_type=process.argv[1]; process.stdout.write(JSON.stringify(o))' "$1" "$2"; }
out="$(SS - "$P" | CLAUDE_PROJECT_DIR="$P" bash "$H/inject-state.sh")"
if [[ $out == *"Harness context"* && $out == *"FEAT-999: stage=design, fix loop=1/3"* && $out == *"OK (6/6 valid)"* ]]; then
  PASS=$((PASS+1)); echo "  [PASS] main session gets phase, git, work items, agent health:"; printf '%s\n' "$out" | sed 's/^/         /'
else FAIL=$((FAIL+1)); echo "  [FAIL] unexpected output:"; printf '%s\n' "$out"; fi
sed -i '1s/^---$/****---/' "$P/.claude/agents/qa-engineer.md"
out="$(SS - "$P" | CLAUDE_PROJECT_DIR="$P" bash "$H/inject-state.sh")"
if [[ $out == *"PROBLEMS"*"qa-engineer"* ]]; then PASS=$((PASS+1)); echo "  [PASS] corrupted agent header is surfaced at session start:"; printf '%s\n' "$out" | grep -A2 PROBLEMS | sed 's/^/         /'
else FAIL=$((FAIL+1)); echo "  [FAIL] corrupted agent not reported"; printf '%s\n' "$out"; fi
out="$(SS software-engineer "$P" | CLAUDE_PROJECT_DIR="$P" bash "$H/inject-state.sh")"
if [[ -z $out ]]; then PASS=$((PASS+1)); echo "  [PASS] role-agent session gets no injection (context comes from its brief)"
else FAIL=$((FAIL+1)); echo "  [FAIL] role agent got injection"; fi
# Phase 4: v1 state files (status shown, finished items hidden) and the branch of a repo without commits (D9)
P2="$TMP/proj2"; mkdir -p "$P2/work/FEAT-001-a" "$P2/work/FEAT-002-b" "$P2/scripts" "$P2/.claude"
cp "$ROOT/CLAUDE.md" "$P2/"; cp -r "$ROOT/scripts/gates" "$P2/scripts/"; cp -r "$ROOT/.claude/agents" "$P2/.claude/"
echo '{"schema_version":1,"feature":"FEAT-001","stage":"g1_human","status":"waiting_human","loop":0}' > "$P2/work/FEAT-001-a/state.json"
echo '{"schema_version":1,"feature":"FEAT-002","stage":"done","status":"done","loop":0}' > "$P2/work/FEAT-002-b/state.json"
git -C "$P2" init -q -b master 2>/dev/null
out="$(SS - "$P2" | CLAUDE_PROJECT_DIR="$P2" bash "$H/inject-state.sh")"
if [[ $out == *"FEAT-001: stage=g1_human [waiting_human], fix loop=0/3"* && $out != *FEAT-002* && $out == *"branch master,"* ]]; then
  PASS=$((PASS+1)); echo "  [PASS] v1 state: status shown, finished items hidden, branch of an empty repo is 'master':"; printf '%s\n' "$out" | grep -E 'Git:|FEAT' | sed 's/^/         /'
else FAIL=$((FAIL+1)); echo "  [FAIL] v1 state / branch output unexpected:"; printf '%s\n' "$out"; fi
echo '{"schema_version":1,"feature":"FEAT-001","stage":"implementation","status":"active","loop":4,"active_loop":"G3","loop_grants":{"G3":1,"G4":0,"G5":0}}' > "$P2/work/FEAT-001-a/state.json"
out="$(SS - "$P2" | CLAUDE_PROJECT_DIR="$P2" bash "$H/inject-state.sh")"
if [[ $out == *"FEAT-001: stage=implementation [active], fix loop=4/4 (G3)"* ]]; then
  PASS=$((PASS+1)); echo "  [PASS] fix-loop cap includes loops granted by the human (4/4, not 4/3)"
else FAIL=$((FAIL+1)); echo "  [FAIL] granted loops not reflected:"; printf '%s\n' "$out" | grep FEAT; fi

echo
echo "== format-java (PostToolUse Write|Edit|MultiEdit)"
expect allow format-java "non-Java file -> no-op"                        "$(W software-engineer work/FEAT-001-x/implementation-notes.md)"
expect allow format-java "Java file but no Spotless configured -> skipped" "$(W software-engineer src/main/java/com/banking/app/A.java)"
echo "  (formatting with Spotless is demonstrated end-to-end by RUN_MAVEN=1 bash scripts/tests/test-gates.sh)"

echo
echo "RESULT: $PASS passed, $FAIL failed"
(( FAIL == 0 ))
