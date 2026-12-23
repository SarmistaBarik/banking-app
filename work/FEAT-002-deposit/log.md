# FEAT-002 Deposit: feature log

Append-only. Written by `scripts/workflow/state.sh`; one line per transition.

- 2026-12-23T04:53:48.028Z · none → requirements · created (orchestrator) · normal: I want a Deposit REST API as one of the REST APIs in a Spring Boot microservice architecture. Language Java.
- 2026-12-23T05:16:20.720Z · requirements: product-owner returned DONE · Deposit story: 34 ACs; BR-18..23 added, BR-9 clarified; Q10-Q17 answered by the human over two question rounds; issue 8
- 2026-12-23T05:16:20.721Z · requirements → g1_check · agents_done (agent) · product-owner
- 2026-12-23T05:16:21.195Z · GitHub Issue #8 linked
- 2026-12-23T05:16:22.807Z · g1_check → g1_pr · gate_pass (gate) · G1 passed
- 2026-12-23T05:16:49.693Z · g1_pr → g1_human · pr_opened (orchestrator) · https://github.com/SarmistaBarik/banking-app/pull/9 at aaa6881
- 2026-12-23T05:23:36.404Z · g1_human → design · approved (human) · G1: PR https://github.com/SarmistaBarik/banking-app/pull/9 merged as 2f2a1df (verified in origin/master) · Merged
- 2026-12-23T05:27:47.047Z · design: principal-engineer returned DONE · POST /accounts/{id}/deposits with Idempotency-Key header; ADR-0013 Proposed; no new deps; 3 notes for the human at G2
- 2026-12-23T05:27:47.048Z · design → g2_check · agents_done (agent) · principal-engineer
- 2026-12-23T05:28:08.927Z · g2_check → g2_pr · gate_pass (gate) · G2 passed
- 2026-12-23T05:28:35.284Z · g2_pr → g2_human · pr_opened (orchestrator) · https://github.com/SarmistaBarik/banking-app/pull/10 at 3fef456
- 2026-12-23T05:32:46.069Z · g2_human → implementation · approved (human) · G2: PR https://github.com/SarmistaBarik/banking-app/pull/10 merged as bdda78d (verified in origin/master) · Merged
- 2026-12-23T05:54:41.535Z · implementation: software-engineer returned DONE · 4 guard block(s) · Deposit API built, 187 tests green; DI-1 (minor): JSON-number amounts over 1,000 characters are refused by Jackson's default limit, design says up to 8 KiB is always accepted
- 2026-12-23T05:54:41.536Z · implementation → implementation · escalated (orchestrator) · software-engineer reported DESIGN ISSUES at implementation - human decides (fix design → reopen G2)
- 2026-12-23T05:59:15.333Z · implementation → implementation · resumed (human) · DI-1: Accept it, continue (Recommended)
- 2026-12-23T05:59:43.291Z · implementation: software-engineer returned DONE · 1 guard block(s) · Deposit API built, 187 tests green; DI-1 accepted by the human, no open design issue
- 2026-12-23T05:59:43.292Z · implementation → g3 · agents_done (agent) · software-engineer
- 2026-12-23T06:00:22.958Z · g3 → acceptance · gate_pass (gate) · G3 passed
- 2026-12-23T06:08:54.488Z · acceptance: qa-engineer returned PASS · 1 guard block(s) · 34/34 ACs pass, 307 tests, line 98.9%; observation: trailing content after the JSON body is accepted (not decided by story/design); probe file ProbeTempTest.java deleted by the orchestrator at QA's request
- 2026-12-23T06:08:54.489Z · acceptance → g4 · agents_done (agent) · qa-engineer
- 2026-12-23T06:09:55.800Z · g4 → pr_open · gate_pass (gate) · G4 passed
- 2026-12-23T06:10:29.761Z · pr_open → review · pr_opened (orchestrator) · https://github.com/SarmistaBarik/banking-app/pull/11 at 35d1e8e
- 2026-12-23T06:12:13.868Z · review: security-reviewer returned CHANGES REQUESTED · 0 blocker, 1 major (S-13: content after the JSON body ignored, deposit credited), 3 minor (S-14 duplicate property, S-15 shared key space, S-16 no access control)
- 2026-12-23T06:12:26.326Z · review: principal-engineer returned APPROVE · 0 blocker, 0 major, 3 minor (R-1 = S-13/S-14, recommends fixing with two Jackson properties; R-2 edge test overlap; R-3 stale status line); posted on PR 11
- 2026-12-23T06:12:26.327Z · review → g5 · agents_done (agent) · principal-engineer + security-reviewer
- 2026-12-23T06:12:33.389Z · g5 → implementation · gate_fail (gate) · G5 fix loop 1/3: see work/FEAT-002-deposit/gates/G5-1.txt
- 2026-12-23T06:17:32.136Z · implementation: software-engineer returned DONE · 1 guard block(s) · S-13, S-14, R-1 fixed: trailing content and duplicate properties give 400; 314 tests green
- 2026-12-23T06:17:32.137Z · implementation → g3 · agents_done (agent) · software-engineer
- 2026-12-23T06:18:15.138Z · g3 → g4 · gate_pass (gate) · G3 passed
- 2026-12-23T06:19:14.513Z · g4 → pr_open · gate_pass (gate) · G4 passed
- 2026-12-23T06:19:23.318Z · pr_open → review · pr_updated (orchestrator) · https://github.com/SarmistaBarik/banking-app/pull/11 at 5484236
- 2026-12-23T06:21:46.131Z · review: security-reviewer returned APPROVE · S-13, S-14 resolved; 0 blocker, 0 major, 3 minor open (S-15, S-16, S-17 new: no boundary test at exactly 8,192 bytes with the new settings)
- 2026-12-23T06:21:57.548Z · review: principal-engineer returned APPROVE · R-1, S-13, S-14 resolved; 0 blocker, 0 major, 3 minor (R-2, R-3 open; R-4 new: QA report and PR text predate the fix); posted on PR 11
- 2026-12-23T06:21:57.549Z · review → g5 · agents_done (agent) · principal-engineer + security-reviewer
- 2026-12-23T06:21:59.270Z · g5 → g6_human · gate_pass (gate) · G5 passed
