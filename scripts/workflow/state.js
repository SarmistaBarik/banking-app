#!/usr/bin/env node
'use strict';
// Workflow state machine for the /feature orchestrator (ADR-0009; docs/architecture/orchestrator.md).
//
// The ONLY writer of work/<FEATURE>/state.json. The orchestrator (an LLM) *requests* transitions;
// this script refuses illegal ones. Deterministic guarantees:
//   - legal transitions only (table STAGES below); every state is schema-validated on read and write
//   - gate results come from running the gate scripts HERE, never from the orchestrator's say-so
//   - agent completions require the agent's output file to have been written during the stage
//   - human approvals (G1, G2) record a hash of the approved artifacts; a later change invalidates them
//   - fix loops are capped at 3 per gate (G3/G4/G5); a 4th failure escalates to the human; a human grant adds 1–3
//   - a gate that does not honour its contract (exit 0/1: crash, timeout, missing bash) escalates; no loop is used
//   - one command at a time per feature (lock file), so concurrent calls cannot lose an update
//   - every transition is appended to work/<F>/log.md and logs/execution-log.md
// What it CANNOT know is whether a human really gave a decision: commands that record one (approve, reject,
// resume, reopen, abandon, pr, merged, changes-requested) are put behind a permission prompt by hook H2
// (guard-shell.sh), and shell writes to state.json and its evidence are blocked there too (ADR-0009 §8).
// Invoked through scripts/workflow/state.sh. Exit: 0 applied, 1 refused, 2 usage error, 3 invalid state.
// No dependencies beyond Node.js (a harness prerequisite, ADR-0008). Paths are derived from this file's
// location only: there are deliberately no environment overrides (tests run a copy in a fixture repo).

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { spawnSync } = require('child_process');

const ROOT = path.resolve(__dirname, '..', '..');
const GATES_DIR = path.join(ROOT, 'scripts', 'gates');
const SCHEMA = JSON.parse(fs.readFileSync(path.join(__dirname, 'state.schema.json'), 'utf8'));
const MAX_LOOPS = 3;
const GATE_TIMEOUT_MS = 30 * 60 * 1000;   // a hung gate (e.g. Maven) is a harness problem: escalate, never wait forever
const LOCK_WAIT_MS = 15 * 1000;           // concurrent commands on one feature wait this long, then are refused

// ---- Transition table ------------------------------------------------------------------------------
const STAGES = {
  requirements:   { kind: 'agent', agents: ['product-owner'], next: 'g1_check' },
  g1_check:       { kind: 'check', gate: 'G1', script: 'g1-story.sh', withDir: true, pass: 'g1_human', fail: 'requirements' },
  g1_human:       { kind: 'human', gate: 'G1', approve: 'design', reject: 'requirements', doc: 'story.md' },
  design:         { kind: 'agent', agents: ['principal-engineer'], next: 'g2_check' },
  g2_check:       { kind: 'check', gate: 'G2', script: 'g2-design.sh', withDir: true, pass: 'g2_human', fail: 'design' },
  g2_human:       { kind: 'human', gate: 'G2', approve: 'implementation', reject: 'design', doc: 'design.md' },
  implementation: { kind: 'agent', agents: ['software-engineer'], next: 'g3' },
  g3:             { kind: 'check', gate: 'G3', script: 'g3-build.sh', withDir: false, capped: true, fixTo: ['implementation'] },
  acceptance:     { kind: 'agent', agents: ['qa-engineer'], next: 'g4' },
  g4:             { kind: 'check', gate: 'G4', script: 'g4-tests.sh', withDir: true, pass: 'review', capped: true, fixTo: ['implementation', 'acceptance'] },
  review:         { kind: 'agent', agents: ['code-reviewer', 'security-reviewer'], next: 'g5' },
  g5:             { kind: 'check', gate: 'G5', script: 'g5-review.sh', withDir: true, capped: true, fixTo: ['implementation'] },
  pr_open:        { kind: 'pr' },
  g6_human:       { kind: 'human', gate: 'G6' },
  done:           { kind: 'final' },
  abandoned:      { kind: 'final' },
};
const ORDER = Object.keys(STAGES);
const OUTPUT_OF = {
  'product-owner': 'story.md', 'principal-engineer': 'design.md', 'software-engineer': 'implementation-notes.md',
  'qa-engineer': 'qa-report.md', 'code-reviewer': 'review.md', 'security-reviewer': 'security.md',
};
const AGENT_STATUSES = {
  'product-owner': ['DONE', 'PARTIAL', 'BLOCKED'], 'principal-engineer': ['DONE', 'PARTIAL', 'BLOCKED'],
  'software-engineer': ['DONE', 'PARTIAL', 'BLOCKED'], 'qa-engineer': ['PASS', 'FAIL', 'BLOCKED'],
  'code-reviewer': ['APPROVE', 'CHANGES REQUESTED'], 'security-reviewer': ['APPROVE', 'CHANGES REQUESTED'],
};
const COMPLETED = ['DONE', 'PASS', 'FAIL', 'APPROVE', 'CHANGES REQUESTED'];
const COMMIT_ON = {
  G1: ['docs', 'requirements (G1 approved)'], G2: ['docs', 'design (G2 approved)'],
  G3: ['feat', 'implementation (G3 passed)'], G4: ['test', 'acceptance tests (G4 passed)'],
  G5: ['docs', 'reviews (G5 passed)'],
};

// ---- Errors and output -----------------------------------------------------------------------------
class Refused extends Error {}
class Usage extends Error {}
class Invalid extends Error {}
const out = [];
const say = (k, v) => out.push(`${k}: ${v}`);
const now = () => new Date().toISOString();

// ---- Minimal JSON-Schema validator (the subset state.schema.json uses; no dependencies) --------------
function validate(v, s, p = '$', errs = []) {
  if (s.$ref) s = s.$ref.split('/').slice(1).reduce((o, k) => o[k], SCHEMA);
  if (s.oneOf) {
    const ok = s.oneOf.filter(alt => validate(v, alt, p, []).length === 0).length;
    if (ok !== 1) errs.push(`${p}: must match exactly one alternative`);
    return errs;
  }
  if (s.type) {
    const types = [].concat(s.type);
    const t = v === null ? 'null' : Array.isArray(v) ? 'array' : Number.isInteger(v) ? 'integer' : typeof v;
    if (!types.includes(t) && !(t === 'integer' && types.includes('number'))) { errs.push(`${p}: expected ${types.join('|')}, got ${t}`); return errs; }
  }
  if ('const' in s && v !== s.const) errs.push(`${p}: must be ${JSON.stringify(s.const)}`);
  if (s.enum && !s.enum.includes(v)) errs.push(`${p}: ${JSON.stringify(v)} not in ${JSON.stringify(s.enum)}`);
  if (typeof v === 'string') {
    if (s.pattern && !new RegExp(s.pattern).test(v)) errs.push(`${p}: does not match ${s.pattern}`);
    if (s.minLength && v.length < s.minLength) errs.push(`${p}: too short`);
  }
  if (typeof v === 'number' && 'minimum' in s && v < s.minimum) errs.push(`${p}: below ${s.minimum}`);
  if (Array.isArray(v) && s.items) v.forEach((x, i) => validate(x, s.items, `${p}[${i}]`, errs));
  if (v && typeof v === 'object' && !Array.isArray(v)) {
    for (const r of s.required || []) if (!(r in v)) errs.push(`${p}: missing ${r}`);
    for (const [k, x] of Object.entries(v)) {
      if (s.properties && s.properties[k]) validate(x, s.properties[k], `${p}.${k}`, errs);
      else if (s.additionalProperties === false) errs.push(`${p}: unexpected property ${k}`);
      else if (s.additionalProperties && typeof s.additionalProperties === 'object') validate(x, s.additionalProperties, `${p}.${k}`, errs);
    }
  }
  return errs;
}

// ---- Files, git, hashing ----------------------------------------------------------------------------
const rel = abs => path.relative(ROOT, abs).split(path.sep).join('/');
const sha = file => crypto.createHash('sha256').update(fs.readFileSync(file, 'utf8').replace(/\r/g, '')).digest('hex');
function git(...args) {
  const r = spawnSync('git', ['-C', ROOT, ...args], { encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 });
  return r.status === 0 ? r.stdout : null;
}
const currentBranch = () => (git('symbolic-ref', '--short', '-q', 'HEAD') || '').trim();

function resolveDir(arg) {
  if (!arg) throw new Usage('feature directory or ID required');
  let dir;
  if (/^(FEAT|DRYRUN)-\d{3}$/.test(arg)) {
    const work = path.join(ROOT, 'work');
    const hits = fs.existsSync(work) ? fs.readdirSync(work).filter(d => d.startsWith(arg + '-')) : [];
    if (hits.length !== 1) throw new Refused(`expected exactly one work/${arg}-* folder, found ${hits.length}`);
    dir = path.join(work, hits[0]);
  } else dir = path.resolve(ROOT, arg);
  const r = rel(dir);
  if (!/^work\/(FEAT|DRYRUN)-\d{3}-[a-z0-9-]+$/.test(r)) throw new Refused(`'${arg}' is not a feature folder under work/`);
  if (!fs.existsSync(path.join(dir, 'state.json'))) throw new Refused(`${r}/state.json not found`);
  return dir;
}

function load(dir) {
  let s;
  try { s = JSON.parse(fs.readFileSync(path.join(dir, 'state.json'), 'utf8')); }
  catch (e) { throw new Invalid(`${rel(dir)}/state.json is unreadable: ${e.message}`); }
  const errs = validate(s, SCHEMA);
  if (errs.length) throw new Invalid(`${rel(dir)}/state.json violates the schema:\n  ${errs.slice(0, 8).join('\n  ')}`);
  return s;
}

function save(dir, s) {
  s.updated = now();
  const errs = validate(s, SCHEMA);
  if (errs.length) throw new Invalid(`refusing to write an invalid state:\n  ${errs.join('\n  ')}`);
  const f = path.join(dir, 'state.json');
  const tmp = `${f}.${process.pid}.tmp`;   // per-process temp name: concurrent writers never share one
  fs.writeFileSync(tmp, JSON.stringify(s, null, 2) + '\n');
  fs.renameSync(tmp, f);   // atomic replace: a crash never leaves a half-written state
}

// One command at a time per feature: load → transition → save runs under an exclusive lock file, so two
// commands (e.g. both reviewers' agent-result calls) cannot read the same state and lose one update.
// A lock left by a crashed process is detected by its PID and removed.
const sleep = ms => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);
function pidAlive(pid) { try { process.kill(pid, 0); return true; } catch (e) { return e.code === 'EPERM'; } }
function lock(dir) {
  const f = path.join(dir, '.state.lock');
  const deadline = Date.now() + LOCK_WAIT_MS;
  for (;;) {
    try {
      const fd = fs.openSync(f, 'wx');
      fs.writeSync(fd, `${process.pid} ${now()}\n`);
      fs.closeSync(fd);
      return () => { try { fs.unlinkSync(f); } catch { /* already gone */ } };
    } catch (e) {
      if (e.code !== 'EEXIST') throw e;
      let holder = NaN, age = 0;
      try { holder = parseInt(fs.readFileSync(f, 'utf8').split(' ')[0], 10); age = Date.now() - fs.statSync(f).mtimeMs; } catch { continue; }
      const stale = Number.isInteger(holder) ? !pidAlive(holder) : age > 60 * 1000;
      if (stale) { try { fs.unlinkSync(f); } catch { /* another process removed it */ } continue; }
      if (Date.now() > deadline)
        throw new Refused(`another state.sh command (pid ${holder || '?'}) is still running on ${rel(dir)}. Run state.sh commands one at a time; retry when it has finished`);
      sleep(100);
    }
  }
}

const oneLine = t => String(t).replace(/\r?\n/g, ' ').replace(/\|/g, '\\|').slice(0, 300);
function appendFeatureLog(dir, s, text) {
  const f = path.join(dir, 'log.md');
  if (!fs.existsSync(f)) fs.writeFileSync(f, `# ${s.feature} ${s.title}: feature log\n\nAppend-only. Written by \`scripts/workflow/state.sh\`; one line per transition.\n\n`);
  fs.appendFileSync(f, `- ${now()} · ${text.replace(/\r?\n/g, ' ')}\n`);
}
function appendExecLog(s, actor, action, outcome) {
  const f = path.join(ROOT, 'logs', 'execution-log.md');
  // Dry runs leave no trace in tracked files (the tree must stay clean); their log.md lives in gitignored work/DRYRUN-*/.
  if (s.mode === 'dry-run' || !fs.existsSync(f)) return;
  const cur = fs.readFileSync(f, 'utf8');
  const sep = cur.endsWith('\n') ? '' : '\n';
  fs.appendFileSync(f, `${sep}| ${now().slice(0, 10)} | ${s.feature} | ${oneLine(actor)} | ${oneLine(action)} | ${oneLine(outcome)} |\n`);
}

function countGuardBlocks(agent, since) {
  const f = path.join(ROOT, 'logs', 'guard-decisions.jsonl');
  if (!fs.existsSync(f)) return 0;
  const from = since.slice(0, 19) + 'Z';
  let n = 0;
  for (const line of fs.readFileSync(f, 'utf8').split('\n')) {
    try { const e = JSON.parse(line); if (e.agent === agent && e.decision === 'deny' && e.ts >= from) n++; } catch { /* skip */ }
  }
  return n;
}

function setStatusLine(file, text) {
  if (!fs.existsSync(file)) return false;
  const c = fs.readFileSync(file, 'utf8');
  const re = /^- \*\*Status:\*\*.*$/m;
  if (!re.test(c)) return false;
  fs.writeFileSync(file, c.replace(re, `- **Status:** ${text}`));
  return true;
}

// ---- State helpers ----------------------------------------------------------------------------------
function statusFor(stage) {
  const k = STAGES[stage].kind;
  if (k === 'human' || k === 'pr') return 'waiting_human';
  if (stage === 'done') return 'done';
  if (stage === 'abandoned') return 'abandoned';
  return 'active';
}

function record(dir, s, from, to, event, actor, detail) {
  s.history.push({ at: now(), from, to, event, actor, ...(detail ? { detail: String(detail).slice(0, 500) } : {}) });
  appendFeatureLog(dir, s, `${from} → ${to} · ${event} (${actor})${detail ? ' · ' + detail : ''}`);
  const actorName = { orchestrator: 'Orchestrator', human: '**Human**', gate: 'Gate', agent: 'Agent' }[actor];
  appendExecLog(s, actorName, `${event}: ${from} → ${to}`, detail || '—');
}

function enter(dir, s, to, event, actor, detail) {
  const from = s.stage;
  s.stage = to;
  s.status = statusFor(to);
  s.stage_entered = now();
  s.loop = s.active_loop ? s.loops[s.active_loop] : 0;
  record(dir, s, from, to, event, actor, detail);
  if (to === 'review') writeReviewDiff(dir, s);
}

function escalate(dir, s, reason, actor = 'orchestrator') {
  s.status = 'escalated';
  s.escalations.push({ at: now(), stage: s.stage, reason, human_decision: null });
  record(dir, s, s.stage, s.stage, 'escalated', actor, reason);
  say('ESCALATED', reason);
  say('COMMIT', s.mode === 'dry-run' ? 'none (dry-run)' : `chore(${s.feature}): escalation at ${s.stage}`);
}

// The review diff is taken from the WORKING TREE, not from commits: state.sh prints COMMIT only after the
// transition, so when review is entered the latest stage's work (e.g. QA's acceptance tests after G4) is not
// committed yet. Diff = merge-base(base, HEAD) → working tree, plus the full content of untracked files.
// Workflow bookkeeping (this feature's folder, logs/) is left out: reviewers read story/design by path.
function writeReviewDiff(dir, s) {
  const excl = [`:(exclude)${rel(dir)}`, ':(exclude)logs'];
  const head = (git('rev-parse', 'HEAD') || 'unknown').trim();
  const mb = (git('merge-base', s.base, 'HEAD') || '').trim();
  let diff = mb ? git('diff', mb, '--', '.', ...excl) : null;
  if (diff !== null) {
    const untracked = (git('ls-files', '--others', '--exclude-standard', '--', '.', ...excl) || '').split('\n').filter(Boolean);
    for (const f of untracked) {
      const r = spawnSync('git', ['-C', ROOT, 'diff', '--no-index', '--', '/dev/null', f], { encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 });
      diff += r.status === 0 || r.status === 1 ? r.stdout : `# untracked file ${f} could not be diffed - reviewers must report this\n`;
    }
  }
  if (diff === null) diff = '# git diff failed - reviewers must report this as a blocker\n';
  const range = `${s.base} (merge-base ${mb.slice(0, 7) || '?'}) → working tree at ${head.slice(0, 7)}, uncommitted and untracked files included`;
  fs.writeFileSync(path.join(dir, 'changes.diff'), `# ${s.feature} changes for review: ${range} (written by state.sh)\n${diff}`);
  say('DIFF', `${rel(dir)}/changes.diff (${range})`);
}

const beyond = (s, stage) => ORDER.indexOf(s.stage) > ORDER.indexOf(stage) && !['abandoned'].includes(s.stage);

function checkApprovals(dir, s) {
  for (const [g, hs] of [['G1', 'g1_human'], ['G2', 'g2_human']]) {
    if (!beyond(s, hs)) continue;
    const a = s.gates[g].approval;
    if (!a) throw new Refused(`integrity: stage ${s.stage} is past ${g} but no human approval is recorded`);
    for (const [f, h] of Object.entries(a.artifacts)) {
      const abs = path.join(ROOT, f);
      if (!fs.existsSync(abs) || sha(abs) !== h)
        throw new Refused(`human approval ${g} is invalidated: ${f} changed after it was approved. Ask the human, then: ` +
          `state.sh reopen ${rel(dir)} --gate ${g} --evidence "<human decision>"`);
    }
  }
}

function checkBranch(s) {
  if (s.mode !== 'normal') return;
  const b = currentBranch();
  if (b !== s.branch) throw new Refused(`on branch '${b || '(detached)'}', but ${s.feature} lives on '${s.branch}'. Switch first: git switch ${s.branch}`);
}

function requireStatus(s, ...st) {
  if (!st.includes(s.status)) throw new Refused(`${s.feature} is '${s.status}' at stage '${s.stage}'; this command needs status ${st.join(' or ')}`);
}

// Withdrawing an approval also withdraws what approve() recorded in the files: the artifact's Status line, and
// (G2) the ADRs that THIS feature's approval accepted go back to Proposed, so a revised design can still change them.
function clearApproval(dir, s, g) {
  const a = s.gates[g].approval;
  s.gates[g].approval = null;
  s.gates[g].result = 'pending';
  if (!a) return;
  const doc = g === 'G1' ? 'story.md' : 'design.md';
  setStatusLine(path.join(dir, doc), `Changes requested (${g} reopened, ${now().slice(0, 10)})`);
  if (g !== 'G2') return;
  const index = path.join(ROOT, 'docs', 'adr', 'README.md');
  for (const f of Object.keys(a.artifacts).filter(x => /^docs\/adr\/\d{4}-/.test(x))) {
    const abs = path.join(ROOT, f);
    if (!fs.existsSync(abs)) continue;
    if (!new RegExp(`^- \\*\\*Status:\\*\\*\\s*Accepted \\(.*approved by the human at G2 of ${s.feature}\\)`, 'm').test(fs.readFileSync(abs, 'utf8'))) continue;
    setStatusLine(abs, 'Proposed');
    const id = f.slice('docs/adr/'.length, 'docs/adr/'.length + 4);
    if (fs.existsSync(index)) {
      const re = new RegExp(`^(\\| \\[${id}\\][^\\n]*\\|)\\s*Accepted\\s*\\|\\s*$`, 'm');
      fs.writeFileSync(index, fs.readFileSync(index, 'utf8').replace(re, '$1 Proposed |'));
    }
    say('ADR', `ADR-${id} → back to Proposed (G2 approval withdrawn)`);
  }
}

function recomputeActiveLoop(s) {
  const open = ['G5', 'G4', 'G3'].find(g => s.gates[g].result === 'fail');
  s.active_loop = open || null;
  s.loop = s.active_loop ? s.loops[s.active_loop] : 0;
}

function sendBack(dir, s, g, to, detail) {
  s.loops[g]++;
  s.active_loop = g;
  enter(dir, s, to, 'gate_fail', 'gate', `${g} fix loop ${s.loops[g]}/${MAX_LOOPS + s.loop_grants[g]}: ${detail}`);
}

function adrFiles(dir) {
  const design = fs.readFileSync(path.join(dir, 'design.md'), 'utf8');
  const sec = design.split(/^## /m).find(x => /^(\d+\.\s*)?New ADRs/i.test(x)) || '';
  // An ADR is part of this design only when a line of the section STARTS with its ID (template:
  // "ADR-NNNN <title> (attached, status Proposed)", optionally as a list item, table row, link or bold).
  // A mention inside a sentence ("None (follows ADR-0005)", "see ADR-0011 for context") is not a declaration.
  const declared = /^\s*(?:[-*+]\s+|\d+\.\s+|\|\s*)?(?:\*\*|\[)?ADR-(\d{4})\b/;
  const ids = [...new Set(sec.split('\n').map(l => declared.exec(l)).filter(Boolean).map(m => m[1]))];
  const adrDir = path.join(ROOT, 'docs', 'adr');
  // Only ADRs still Proposed are part of this approval. An already-accepted ADR merely mentioned there
  // ("None (follows ADR-0005)") is neither flipped nor hashed, so superseding it later can't invalidate this feature.
  return ids.map(id => {
    const f = (fs.existsSync(adrDir) ? fs.readdirSync(adrDir) : []).find(n => n.startsWith(id + '-'));
    if (!f) throw new Refused(`design.md lists ADR-${id} under New ADRs, but docs/adr/${id}-*.md does not exist`);
    return { id, file: path.join(adrDir, f) };
  }).filter(x => /^- \*\*Status:\*\*\s*Proposed/m.test(fs.readFileSync(x.file, 'utf8')));
}

// ---- Commands ---------------------------------------------------------------------------------------
function nextHint(s, dir) {
  const d = rel(dir);
  const st = STAGES[s.stage];
  if (s.status === 'escalated') return `escalated (${s.escalations.at(-1).reason}). Ask the human, then: state.sh resume ${d} --to <stage> --evidence "<decision>" [--grant G3=1] | reopen | abandon`;
  if (s.status === 'fix_required') return `${st.gate} failed (see ${d}/gates/). Decide the owner from the gate output, asking the human if unclear: state.sh route ${d} --to ${st.fixTo.join('|')}`;
  switch (st.kind) {
    case 'agent': {
      const todo = st.agents.filter(a => !completedSince(s, a));
      return `delegate to ${todo.join(' + ')} (handoff brief), then per agent: state.sh agent-result ${d} --agent <name> --status <STATUS from its return block>`;
    }
    case 'check': return `run the gate: state.sh gate ${d}`;
    case 'human': return st.gate === 'G6'
      ? `wait for the human to review and merge the PR; verify, then: state.sh merged ${d} --evidence "..." | changes-requested ${d} --evidence "..."`
      : `present a short summary + paths to the human and ask explicitly; then: state.sh approve|reject ${d} --evidence "<verbatim answer>"`;
    case 'pr': return `ask the human to approve pushing ${s.branch} and opening the PR; then: state.sh pr ${d} --url <PR url> --evidence "<verbatim approval>"`;
    default: return 'nothing to do';
  }
}

function completedSince(s, agent) {
  return s.runs.some(r => r.agent === agent && r.stage === s.stage && r.at >= s.stage_entered && COMPLETED.includes(r.status));
}

const commands = {
  'next-id'() {
    let max = 0;
    const work = path.join(ROOT, 'work');
    for (const d of fs.existsSync(work) ? fs.readdirSync(work) : []) { const m = /^FEAT-(\d{3})-/.exec(d); if (m) max = Math.max(max, +m[1]); }
    for (const b of (git('branch', '-a', '--format=%(refname:short)') || '').split('\n')) { const m = /feature\/FEAT-(\d{3})-/.exec(b); if (m) max = Math.max(max, +m[1]); }
    say('NEXT_ID', `FEAT-${String(max + 1).padStart(3, '0')}`);
  },

  create(a) {
    const { id, slug, title, request } = a;
    if (!id || !slug || !title || !request) throw new Usage('create --id FEAT-NNN|DRYRUN-NNN --slug x --title "..." --request "..." [--base master]');
    if (!/^(FEAT|DRYRUN)-\d{3}$/.test(id)) throw new Usage(`bad id '${id}'`);
    if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(slug) || slug.length > 40) throw new Usage(`bad slug '${slug}' (lower-case words joined by '-')`);
    const work = path.join(ROOT, 'work');
    if (fs.existsSync(work) && fs.readdirSync(work).some(d => d.startsWith(id + '-'))) throw new Refused(`${id} already exists under work/`);
    const mode = id.startsWith('DRYRUN') ? 'dry-run' : 'normal';
    const branch = mode === 'normal' ? `feature/${id}-${slug}` : null;
    if (mode === 'normal' && currentBranch() !== branch) throw new Refused(`create the feature branch first: git switch -c ${branch} ${a.base || 'master'}`);
    const gate = kind => ({ kind, result: 'pending', checks: [], approval: null });
    const t = now();
    const s = {
      schema_version: 1, feature: id, slug, title, mode, stage: 'requirements', status: 'active', loop: 0, active_loop: null,
      loops: { G3: 0, G4: 0, G5: 0 }, loop_grants: { G3: 0, G4: 0, G5: 0 }, branch, base: a.base || 'master',
      request, created: t, updated: t, stage_entered: t, runs: [],
      gates: { G1: gate('human'), G2: gate('human'), G3: gate('auto'), G4: gate('auto'), G5: gate('auto'), G6: gate('human') },
      pr: { url: null, number: null, state: null }, escalations: [], history: [],
    };
    const dir = path.join(work, `${id}-${slug}`);
    fs.mkdirSync(dir, { recursive: true });
    record(dir, s, 'none', 'requirements', 'created', 'orchestrator', `${mode}: ${request}`);
    save(dir, s);
    say('CREATED', rel(dir));
  },

  show(a) {
    const dir = resolveDir(a._[0]);
    const s = load(dir);
    if (a.json) { out.push(JSON.stringify(s, null, 2)); return; }
    say('FEATURE', `${s.feature} ${s.title} (${s.mode}${s.branch ? ', ' + s.branch : ''})`);
    say('STAGE', `${s.stage} [${s.status}]`);
    say('LOOPS', `G3 ${s.loops.G3}/${MAX_LOOPS + s.loop_grants.G3} · G4 ${s.loops.G4}/${MAX_LOOPS + s.loop_grants.G4} · G5 ${s.loops.G5}/${MAX_LOOPS + s.loop_grants.G5}${s.active_loop ? ' · active ' + s.active_loop : ''}`);
    say('GATES', Object.entries(s.gates).map(([g, x]) => `${g}=${x.result}${x.approval ? '(approved)' : ''}`).join(' '));
    try { checkApprovals(dir, s); } catch (e) { say('WARNING', e.message); }
    say('NEXT', nextHint(s, dir));
  },

  validate(a) { const dir = resolveDir(a._[0]); load(dir); say('VALID', `${rel(dir)}/state.json`); },

  list() {
    const work = path.join(ROOT, 'work');
    for (const d of fs.existsSync(work) ? fs.readdirSync(work) : []) {
      const f = path.join(work, d, 'state.json');
      if (!fs.existsSync(f)) continue;
      try { const s = load(path.join(work, d)); say('ITEM', `${s.feature} ${s.stage} [${s.status}] ${s.title}`); }
      catch (e) { say('ITEM', `${d} INVALID (${e.message.split('\n')[0]})`); }
    }
  },

  'agent-result'(a, dir, s) {
    requireStatus(s, 'active');
    const st = STAGES[s.stage];
    if (st.kind !== 'agent') throw new Refused(`stage ${s.stage} is not an agent stage`);
    const agent = a.agent, status = (a.status || '').toUpperCase();
    if (!st.agents.includes(agent)) throw new Refused(`stage ${s.stage} is owned by ${st.agents.join(' + ')}, not '${agent}'. Never substitute agents.`);
    if (![...AGENT_STATUSES[agent], 'MISSING_RETURN_BLOCK'].includes(status))
      throw new Usage(`--status for ${agent} must be one of ${AGENT_STATUSES[agent].join(', ')}, MISSING_RETURN_BLOCK`);
    if (a['story-issue'] && agent !== 'principal-engineer') throw new Usage('--story-issue is only for the principal-engineer');
    if (a['design-issue'] && agent !== 'software-engineer') throw new Usage('--design-issue is only for the software-engineer');
    const output = path.join(dir, OUTPUT_OF[agent]);
    if (COMPLETED.includes(status) && !a['story-issue']) {
      if (!fs.existsSync(output) || fs.statSync(output).mtimeMs < Date.parse(s.stage_entered))
        throw new Refused(`${agent} reported ${status}, but ${rel(output)} was not written during this stage. Re-brief the agent or escalate.`);
    }
    const blocks = countGuardBlocks(agent, s.stage_entered);
    const run = { stage: s.stage, agent, status, at: now(), guard_blocks: blocks };
    if (a.summary) run.summary = String(a.summary).slice(0, 500);
    if (a.brief) run.brief = String(a.brief);
    const priorPartial = s.runs.some(r => r.agent === agent && r.stage === s.stage && r.at >= s.stage_entered && r.status === 'PARTIAL');
    s.runs.push(run);
    say('RUN', `${agent} ${status} (guard blocks during stage: ${blocks})`);
    appendFeatureLog(dir, s, `${s.stage}: ${agent} returned ${status}${blocks ? ` · ${blocks} guard block(s)` : ''}${a.summary ? ' · ' + a.summary : ''}`);
    if (status === 'BLOCKED' || status === 'MISSING_RETURN_BLOCK') return escalate(dir, s, `${agent} returned ${status} at ${s.stage}`);
    if (status === 'PARTIAL') {
      if (priorPartial) return escalate(dir, s, `${agent} returned PARTIAL twice at ${s.stage}`);
      say('NEXT', `re-brief ${agent} once with what is missing (a second PARTIAL escalates)`);
      return;
    }
    if (a['design-issue']) return escalate(dir, s, `software-engineer reported DESIGN ISSUES at ${s.stage} - human decides (fix design → reopen G2)`);
    if (a['story-issue']) {
      clearApproval(dir, s, 'G2'); clearApproval(dir, s, 'G1');
      setStatusLine(path.join(dir, 'story.md'), 'Changes requested (story issue raised at design)');
      return enter(dir, s, 'requirements', 'story_issue', 'agent', a.summary || 'principal-engineer reported a story issue; G1 approval withdrawn');
    }
    if (st.agents.every(x => completedSince(s, x))) enter(dir, s, st.next, 'agents_done', 'agent', st.agents.join(' + '));
    else say('WAITING', `still needed in ${s.stage}: ${st.agents.filter(x => !completedSince(s, x)).join(', ')}`);
  },

  gate(a, dir, s) {
    requireStatus(s, 'active');
    const st = STAGES[s.stage];
    if (st.kind !== 'check') throw new Refused(`stage ${s.stage} has no gate to run`);
    const g = st.gate, gs = s.gates[g];
    const script = path.join(GATES_DIR, st.script);
    if (!fs.existsSync(script)) throw new Refused(`gate script missing: ${rel(script)}`);
    const args = st.withDir ? [rel(dir)] : [];
    const r = spawnSync('bash', [script, ...args], { cwd: ROOT, encoding: 'utf8', maxBuffer: 64 * 1024 * 1024, timeout: GATE_TIMEOUT_MS, killSignal: 'SIGKILL' });
    // Gate contract: exit 0 = PASS, exit 1 = FAIL. Anything else (crash, syntax error, command not found, killed,
    // timed out, bash missing) is a HARNESS failure: no agent can fix it, so it must not consume a fix loop.
    let harness = null;
    if (r.error) harness = r.error.code === 'ETIMEDOUT' ? `timed out after ${GATE_TIMEOUT_MS / 60000} min` : `could not run (${r.error.code || r.error.message})`;
    else if (r.signal) harness = `killed by ${r.signal}`;
    else if (r.status !== 0 && r.status !== 1) harness = `exited ${r.status}, outside the gate contract (0 = PASS, 1 = FAIL)`;
    const exit = Number.isInteger(r.status) ? r.status : -1;
    const text = `${r.stdout || ''}${r.stderr || ''}${harness ? `\n[harness] gate ${harness}\n` : ''}`;
    const n = gs.checks.length + 1;
    const gdir = path.join(dir, 'gates');
    fs.mkdirSync(gdir, { recursive: true });
    const logFile = path.join(gdir, `${g}-${n}.txt`);
    fs.writeFileSync(logFile, `$ bash ${rel(script)} ${args.join(' ')}\n${text}\nexit ${exit}\n`);
    gs.checks.push({ at: now(), script: st.script, exit, output: text.split('\n').filter(Boolean).slice(-15).join('\n') });
    say('GATE', `${g} ${harness ? 'NOT EVALUABLE' : exit === 0 ? 'PASS' : 'FAIL'} (exit ${exit}) · output: ${rel(logFile)}`);
    process.stderr.write(text.split('\n').filter(l => /\[FAIL\]|GATE|\[harness\]/.test(l)).join('\n') + '\n');
    if (harness) {
      gs.result = 'not_evaluable';
      return escalate(dir, s, `${g} not evaluable: gate script ${harness} - a harness problem, not the agent's; see ${rel(logFile)}`, 'gate');
    }
    if (exit !== 0 && /not evaluable/i.test(text)) {
      gs.result = 'not_evaluable';
      return escalate(dir, s, `${g} not evaluable (${(text.match(/\[FAIL\][^\n]*/) || [''])[0].trim()}) - an agent cannot fix this`, 'gate');
    }
    if (exit === 0) {
      const wasLoop = s.active_loop;   // for the commit subject: a re-check inside a fix loop is named as such
      if (st.capped) { gs.result = 'pass'; recomputeActiveLoop(s); }
      let to = st.pass;
      if (g === 'G3') to = s.runs.some(x => x.agent === 'qa-engineer') ? 'g4' : 'acceptance';
      if (g === 'G5') to = s.mode === 'dry-run' ? 'done' : 'pr_open';
      enter(dir, s, to, 'gate_pass', 'gate', `${g} passed`);
      const subject = wasLoop ? COMMIT_ON[g][1].replace(/\)$/, `, ${wasLoop} fix loop ${s.loops[wasLoop]})`) : COMMIT_ON[g][1];
      if (COMMIT_ON[g] && st.capped) say('COMMIT', s.mode === 'dry-run' ? 'none (dry-run)' : `${COMMIT_ON[g][0]}(${s.feature}): ${subject}`);
      return;
    }
    gs.result = 'fail';
    if (!st.capped) return enter(dir, s, st.fail, 'gate_fail', 'gate', `${g} pre-check failed - see ${rel(logFile)}`);
    if (s.loops[g] >= MAX_LOOPS + s.loop_grants[g]) return escalate(dir, s, `${g} failed again after ${s.loops[g]} fix loop(s) (cap ${MAX_LOOPS + s.loop_grants[g]}); last output ${rel(logFile)}`, 'gate');
    if (st.fixTo.length === 1) return sendBack(dir, s, g, st.fixTo[0], `see ${rel(logFile)}`);
    s.status = 'fix_required';
    record(dir, s, s.stage, s.stage, 'gate_fail', 'gate', `${g} failed - owner to be decided (${st.fixTo.join(' or ')}); see ${rel(logFile)}`);
  },

  route(a, dir, s) {
    requireStatus(s, 'fix_required');
    const st = STAGES[s.stage];
    if (!st.fixTo.includes(a.to)) throw new Usage(`--to must be one of ${st.fixTo.join(', ')}`);
    sendBack(dir, s, st.gate, a.to, a.reason || 'routed by orchestrator');
  },

  approve(a, dir, s) {
    requireStatus(s, 'waiting_human');
    const st = STAGES[s.stage];
    if (st.kind !== 'human' || st.gate === 'G6') throw new Refused(`approve applies to G1/G2 only (stage ${s.stage})`);
    if (!a.evidence || !a.evidence.trim()) throw new Usage('--evidence "<the human\'s verbatim answer>" is required');
    const g = st.gate, date = now().slice(0, 10);
    const docFile = path.join(dir, st.doc);
    if (!fs.existsSync(docFile)) throw new Refused(`${rel(docFile)} missing`);
    const adrs = g === 'G2' ? adrFiles(dir) : [];
    if (!setStatusLine(docFile, `Approved (${g}, ${date}, by the human)`)) say('WARNING', `${rel(docFile)} has no '- **Status:**' line to update`);
    const index = path.join(ROOT, 'docs', 'adr', 'README.md');
    for (const x of adrs) {
      const c = fs.readFileSync(x.file, 'utf8');
      if (s.mode === 'dry-run') { say('ADR', `ADR-${x.id} stays Proposed (dry run: tracked files are never changed)`); continue; }
      if (/^- \*\*Status:\*\*\s*Proposed/m.test(c)) {
        setStatusLine(x.file, `Accepted (${date}, approved by the human at G2 of ${s.feature})`);
        if (fs.existsSync(index)) {
          const re = new RegExp(`^(\\| \\[${x.id}\\][^\\n]*\\|)\\s*Proposed[^|\\n]*\\|\\s*$`, 'm');
          fs.writeFileSync(index, fs.readFileSync(index, 'utf8').replace(re, '$1 Accepted |'));
        }
        say('ADR', `ADR-${x.id} → Accepted`);
      }
    }
    const artifacts = { [rel(docFile)]: sha(docFile) };
    for (const x of adrs) artifacts[rel(x.file)] = sha(x.file);
    s.gates[g].approval = { decision: 'approved', at: now(), by: 'human', evidence: a.evidence, artifacts };
    s.gates[g].result = 'pass';
    enter(dir, s, st.approve, 'approved', 'human', `${g}: ${a.evidence}`);
    say('COMMIT', s.mode === 'dry-run' ? 'none (dry-run)' : `${COMMIT_ON[g][0]}(${s.feature}): ${COMMIT_ON[g][1]}`);
  },

  reject(a, dir, s) {
    requireStatus(s, 'waiting_human');
    const st = STAGES[s.stage];
    if (st.kind !== 'human' || st.gate === 'G6') throw new Refused(`reject applies to G1/G2 only (stage ${s.stage}); for the PR use changes-requested`);
    if (!a.evidence || !a.evidence.trim()) throw new Usage('--evidence "<the human\'s feedback, verbatim>" is required');
    s.gates[st.gate].result = 'fail';
    setStatusLine(path.join(dir, st.doc), `Changes requested (${st.gate}, ${now().slice(0, 10)})`);
    enter(dir, s, st.reject, 'rejected', 'human', `${st.gate}: ${a.evidence}`);
  },

  reopen(a, dir, s) {
    if (['done', 'abandoned'].includes(s.status)) throw new Refused(`${s.feature} is ${s.status}`);
    const g = a.gate;
    if (!['G1', 'G2'].includes(g)) throw new Usage('--gate G1|G2');
    if (!a.evidence) throw new Usage('--evidence "<human decision>" is required');
    if (!beyond(s, g === 'G1' ? 'g1_human' : 'g2_human')) throw new Refused(`${g} is not passed yet; nothing to reopen`);
    clearApproval(dir, s, 'G2'); if (g === 'G1') clearApproval(dir, s, 'G1');
    if (s.status === 'escalated') s.escalations.at(-1).human_decision = `reopen ${g}: ${a.evidence}`;
    enter(dir, s, g === 'G1' ? 'requirements' : 'design', 'reopened', 'human', `${g}: ${a.evidence}`);
  },

  escalate(a, dir, s) {
    if (['done', 'abandoned', 'escalated'].includes(s.status)) throw new Refused(`${s.feature} is already ${s.status}`);
    if (!a.reason) throw new Usage('--reason "..." is required');
    escalate(dir, s, a.reason);
  },

  resume(a, dir, s) {
    requireStatus(s, 'escalated');
    if (!a.evidence) throw new Usage('--evidence "<human decision>" is required');
    const to = a.to || s.stage;
    if (!STAGES[to] || ORDER.indexOf(to) > ORDER.indexOf(s.stage) || STAGES[to].kind === 'final')
      throw new Refused(`--to must be the current stage or an earlier one (never skip forward past a gate); got '${to}'`);
    if (a.grant) for (const kv of String(a.grant).split(',')) {
      const m = /^(G[345])=(\d+)$/.exec(kv.trim());
      if (!m) throw new Usage(`--grant G3=1[,G5=1]: bad '${kv}'`);
      if (+m[2] < 1 || +m[2] > MAX_LOOPS) throw new Usage(`--grant ${m[1]}=${m[2]}: grant 1 to ${MAX_LOOPS} extra loops per human decision`);
      s.loop_grants[m[1]] += +m[2];
    }
    if (ORDER.indexOf(to) <= ORDER.indexOf('g1_human')) { clearApproval(dir, s, 'G2'); clearApproval(dir, s, 'G1'); }
    else if (ORDER.indexOf(to) <= ORDER.indexOf('g2_human')) clearApproval(dir, s, 'G2');
    s.escalations.at(-1).human_decision = `${a.evidence}${a.grant ? ` (granted ${a.grant})` : ''}`;
    enter(dir, s, to, 'resumed', 'human', a.evidence + (a.grant ? ` · granted ${a.grant}` : ''));
  },

  abandon(a, dir, s) {
    if (['done', 'abandoned'].includes(s.status)) throw new Refused(`${s.feature} is already ${s.status}`);
    if (!a.evidence) throw new Usage('--evidence "<human decision>" is required');
    enter(dir, s, 'abandoned', 'abandoned', 'human', a.evidence);
  },

  pr(a, dir, s) {
    requireStatus(s, 'waiting_human');
    if (s.stage !== 'pr_open') throw new Refused(`no PR expected at stage ${s.stage}`);
    if (!a.evidence) throw new Usage('--evidence "<human approval to push and open the PR>" is required');
    if (!/^https:\/\/\S+$/.test(a.url || '')) throw new Usage('--url https://... is required');
    s.pr = { url: a.url, number: a.number ? parseInt(a.number, 10) : null, state: 'open' };
    enter(dir, s, 'g6_human', 'pr_opened', 'human', `${a.url} · ${a.evidence}`);
  },

  merged(a, dir, s) {
    requireStatus(s, 'waiting_human');
    if (s.stage !== 'g6_human') throw new Refused(`not at G6 (stage ${s.stage})`);
    if (!a.evidence) throw new Usage('--evidence "<how the merge was verified>" is required');
    s.pr.state = 'merged';
    s.gates.G6.result = 'pass';
    s.gates.G6.approval = { decision: 'approved', at: now(), by: 'human', evidence: a.evidence, artifacts: {} };
    enter(dir, s, 'done', 'merged', 'human', a.evidence);
  },

  'changes-requested'(a, dir, s) {
    requireStatus(s, 'waiting_human');
    if (s.stage !== 'g6_human') throw new Refused(`not at G6 (stage ${s.stage})`);
    if (!a.evidence) throw new Usage('--evidence "<the PR feedback>" is required');
    for (const g of ['G3', 'G4', 'G5']) s.gates[g].result = 'pending';
    enter(dir, s, 'implementation', 'pr_changes_requested', 'human', a.evidence);
  },
};

const READ_ONLY = ['next-id', 'create', 'show', 'validate', 'list'];   // create handles its own checks
const NO_APPROVAL_CHECK = ['reopen', 'escalate', 'abandon'];

function parseArgs(argv) {
  const a = { _: [] };
  for (let i = 0; i < argv.length; i++) {
    const t = argv[i];
    if (t.startsWith('--')) {
      const k = t.slice(2);
      if (['json', 'story-issue', 'design-issue'].includes(k)) a[k] = true;
      else { if (i + 1 >= argv.length) throw new Usage(`--${k} needs a value`); a[k] = argv[++i]; }
    } else a._.push(t);
  }
  return a;
}

function main() {
  const [cmd, ...rest] = process.argv.slice(2);
  let unlock = () => {};
  let code = 0;
  try {
    if (!cmd || !commands[cmd]) throw new Usage(`commands: ${Object.keys(commands).join(', ')}`);
    const a = parseArgs(rest);
    if (READ_ONLY.includes(cmd)) commands[cmd](a);
    else {
      const dir = resolveDir(a._[0]);
      unlock = lock(dir);   // held from load to save: no lost updates
      const s = load(dir);
      if (['done', 'abandoned'].includes(s.status)) throw new Refused(`${s.feature} is ${s.status}; no further transitions`);
      checkBranch(s);
      if (!NO_APPROVAL_CHECK.includes(cmd)) checkApprovals(dir, s);
      commands[cmd](a, dir, s);
      save(dir, s);
      if (!out.some(l => l.startsWith('NEXT:'))) say('NEXT', nextHint(s, dir));
      say('STAGE', `${s.stage} [${s.status}]${s.active_loop ? ` · fix loop ${s.loop}/${MAX_LOOPS + s.loop_grants[s.active_loop]} (${s.active_loop})` : ''}`);
    }
    process.stdout.write(out.join('\n') + '\n');
  } catch (e) {
    if (out.length) process.stdout.write(out.join('\n') + '\n');
    const [label, c] = e instanceof Refused ? ['REFUSED', 1] : e instanceof Usage ? ['USAGE', 2] : e instanceof Invalid ? ['INVALID STATE', 3] : ['INTERNAL ERROR', 3];
    process.stderr.write(`${label}: ${e.message}\n`);
    code = c;
  } finally {
    unlock();   // process.exit() would skip a finally block, so exit only after releasing the lock
  }
  process.exit(code);
}

main();
