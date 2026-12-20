#!/usr/bin/env node
// Minimal JSON helper for the bash hooks (ADR-0008). Parsing only; all policy lives in bash.
//
//   hookjson.js get <key.path>...   reads JSON on stdin, prints each value followed by \x1e
//                                   (missing -> empty; objects -> compact JSON). Exit 3 on bad JSON.
//   hookjson.js obj k=v ...         prints one JSON object line (used for .jsonl logs)
'use strict';
const [cmd, ...args] = process.argv.slice(2);
const SEP = '\x1e';

if (cmd === 'obj') {
  const o = {};
  for (const a of args) { const i = a.indexOf('='); if (i > 0) o[a.slice(0, i)] = a.slice(i + 1); }
  process.stdout.write(JSON.stringify(o) + '\n');
  process.exit(0);
}

if (cmd !== 'get') process.exit(4);

let input = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', d => { input += d; });
process.stdin.on('end', () => {
  let doc;
  try { doc = JSON.parse(input); } catch { process.exit(3); }
  if (doc === null || typeof doc !== 'object') process.exit(3);
  let out = '';
  for (const key of args) {
    let v = key.split('.').reduce((o, p) => (o !== null && typeof o === 'object') ? o[p] : undefined, doc);
    if (v === undefined || v === null) v = '';
    else if (typeof v === 'object') v = JSON.stringify(v);
    out += String(v) + SEP;
  }
  process.stdout.write(out);
});
