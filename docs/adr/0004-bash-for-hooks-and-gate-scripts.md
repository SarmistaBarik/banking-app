# ADR-0004: Bash for hooks and gate scripts

- **Status:** Accepted
- **Date:** 2026-12-20
- **Deciders:** Human (project owner)

## Context

The harness needs scripts: Claude Code hooks (path guards, logging, state injection) and quality-gate
scripts (build, tests, coverage, review verdict). Development happens on Windows 11. CI and
PR/MR pipelines will most likely run on Linux.

## Decision

Write hooks and gate scripts in **bash**, executed via Git Bash on Windows.
Scripts live in `.claude/hooks/` and `scripts/gates/`, start with `#!/usr/bin/env bash`
and `set -euo pipefail`, and must run unchanged on Linux.

## Consequences

- **+** The same scripts run locally and in CI.
- **+** Bash is the de facto language of hook examples and of CI tooling.
- **−** Windows path quirks (`C:\` vs `/c/`), so scripts use relative paths from the repo root.
- **−** JSON handling in bash is awkward. If `jq` is unavailable, a tiny helper may be needed. Evaluate in Phase 3.

## Alternatives considered

- **PowerShell:** native on Windows, but less common on Linux CI runners.
- **Python / Node:** better JSON handling, but adds a runtime dependency not otherwise needed by a Java project.
