#!/usr/bin/env bash
# Shared helpers for gate scripts. Sourced. Pure bash/awk: gates must run in CI images without node/jq.
GATE_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=gates.conf
source "$GATE_ROOT/scripts/gates/gates.conf"
FAILS=0
ok()   { echo "  [PASS] $*"; }
fail() { echo "  [FAIL] $*"; FAILS=$((FAILS+1)); }
info() { echo "  [INFO] $*"; }
finish() {
  if (( FAILS == 0 )); then echo "GATE $1: PASS"; exit 0
  else echo "GATE $1: FAIL ($FAILS check(s) failed)"; exit 1; fi
}
# Abort immediately (fail closed) when the gate cannot even be evaluated.
abort() { echo "  [FAIL] $2"; echo "GATE $1: FAIL (not evaluable - failing closed)"; exit 1; }

mvn_cmd() { # prints the Maven launcher for project dir $1
  if [[ -f $1/mvnw ]]; then echo "bash $1/mvnw"
  elif command -v mvn >/dev/null 2>&1; then echo "mvn"
  else return 1; fi
}

run_mvn() { # gate project goals...   (prints tail of output on failure)
  local gate=$1 proj=$2; shift 2
  local mvn out; mvn="$(mvn_cmd "$proj")" || abort "$gate" "Maven not found (no ./mvnw, no mvn on PATH)"
  if out="$(cd "$proj" && $mvn -B -ntp "$@" 2>&1)"; then ok "mvn $* succeeded"; return 0; fi
  fail "mvn $* failed:"; printf '%s\n' "$out" | grep -E 'ERROR|FAIL|Tests run:' | head -25 | sed 's/^/         /'
  return 1
}

strip_cr() { tr -d '\r'; }
