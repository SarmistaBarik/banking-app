# ADR-0008: Node.js JSON helper for hook scripts

- **Status:** Accepted (2026-12-20, approved by the human with conditions; see below)
- **Date:** 2026-12-20
- **Deciders:** Human (project owner)
- **Relates to:** ADR-0004 (bash for hooks and gate scripts), which anticipated this: "If `jq` is unavailable, a tiny helper may be needed."

## Context

Claude Code passes hook input as JSON. The hooks are security guards: mis-parsing a path (escaped quotes,
backslashed Windows paths, Unicode) would be an enforcement hole. `jq` is not installed on the development
machine. Node.js and Python are; the Windows `python3` command may be a Microsoft Store stub.

## Decision

- Hooks stay in **bash** (ADR-0004). All policy logic is bash.
- JSON parsing and JSON log-line creation are delegated to one 30-line helper,
  `.claude/hooks/lib/hookjson.js`, run with **Node.js**.
- If `node` is missing, guards **fail closed** (deny), and logging/injection hooks degrade silently.
- **Gate scripts do not use the helper.** They parse only Markdown, CSV and XML with bash/awk/grep, so they run in a
  plain Maven CI image.

## Conditions of acceptance (human, 2026-12-20)

1. **Node.js is a harness prerequisite** for anyone running Claude Code in this repository (README, harness.md).
   The SessionStart hook warns when `node` is not on PATH.
2. **Fail closed without Node.js:** guards deny every guarded tool call (tested by running the guards with `node`
   removed from PATH). Logging and context-injection hooks degrade gracefully and never block.

## Consequences

- **+** Robust parsing for security decisions; the helper is isolated and swappable (`jq` would be a one-file change).
- **+** Only one backend, so it's fully exercised by the test suite. A jq/python fallback chain would include
  untested code paths.
- **−** Developers running Claude Code in this repo need Node.js on `PATH`.
- **−** Node startup adds about 0.2 s per hook call on Windows.

## Alternatives considered

- **`jq`:** the idiomatic bash JSON tool, but not installed locally (installing software on the user's machine wasn't approved).
- **`sed`/`grep` parsing:** no dependency, but fragile exactly where a guard must be exact.
- **Python:** available, but the `python3` Store-stub ambiguity on Windows makes it less reliable here.
