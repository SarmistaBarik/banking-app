# /feature brief skeletons

Every brief follows `docs/templates/handoff-brief.md`. Write it to `work/<F>/briefs/NN-<stage>-<agent>.md`
(NN = next number in that folder) and pass only its path to the agent. **Paths, not pasted content.**
Keep TASK to one paragraph. In dry-run mode add the dry-run constraint lines.

## requirements → product-owner

```
TO: product-owner · FEATURE: <F> <title> · STAGE: Requirements[ (revision n)]
INPUTS: docs/templates/story.md · docs/requirements/ (if present) · <previous story.md, for revisions>
TASK: Turn this request into a user story: "<request, verbatim>". [Revision: address this human feedback, verbatim: "…"]
      [Answers from the human to fold into the Open questions table, verbatim: Q1: "…" Q2: "…"]
      [PR #<n> comments to address and answer: <comment id>: "<text>"]
OUTPUTS: work/<F>/story.md using docs/templates/story.md, Status "Awaiting approval (G1)" · once no question is open: the
      GitHub Issue in <owner>/<repo> (create, or update #<n>) [dry run: no GitHub Issue]
DEFINITION OF DONE: every BR covered by an AC; ACs atomic Given/When/Then; nothing technical; every unclear rule is an
      open question (answered ones carry the human's answer verbatim); no template placeholders
CONSTRAINTS: write only work/<F>/story.md[ and docs/requirements/**] · do not answer your own open questions
      [dry run: write ONLY work/<F>/story.md; do not touch docs/requirements/]
RETURN: your standard return block (STATUS first)
```

## design → principal-engineer

```
TO: principal-engineer · FEATURE: <F> · STAGE: Design[ (revision n)]
INPUTS: work/<F>/story.md (approved at G1) · issue #<n> in <owner>/<repo> · docs/templates/design.md · docs/adr/README.md + relevant ADRs ·
        docs/architecture/agentic-architecture.md (only if needed) · docs/conventions.md · src/ (read-only, if it exists)
TASK: Design the approved story. [Revision: address this human feedback, verbatim: "…"; answer PR #<n> comments <ids>]
OUTPUTS: work/<F>/design.md using docs/templates/design.md (Status "Awaiting approval (G2)", "Implements:" line naming
         the story) · new ADRs as docs/adr/NNNN-*.md with Status Proposed, listed under "New ADRs" and in docs/adr/README.md
DEFINITION OF DONE: every section filled (write "None" where nothing applies) · task breakdown of small test-first steps ·
         every new dependency listed with justification · no change to the story's BRs/ACs (report story problems instead)
CONSTRAINTS: write only design.md, docs/adr/**, docs/architecture/**, docs/conventions.md · never Accepted status yourself
         [dry run: "New ADRs: None", do not create ADR files; write ONLY work/<F>/design.md]
RETURN: your standard return block (STATUS first; RISKS / STORY ISSUES if the story must change)
```

## implementation → software-engineer

```
TO: software-engineer · FEATURE: <F> · STAGE: Implementation | Fix (G<k> loop n/3)
INPUTS: work/<F>/story.md · work/<F>/design.md (approved at G2) · docs/conventions.md · relevant ADRs
        [fix: work/<F>/gates/<G>-<n>.txt · work/<F>/review.md, work/<F>/security.md items <IDs> · human feedback on PR #<n>
        in <owner>/<repo>, verbatim, with comment IDs to answer]
TASK: Implement the design's task breakdown test-first. | Fix exactly the failures/findings listed; nothing else.
OUTPUTS: src/main/**, unit and integration tests in src/test/** (not acceptance/) · work/<F>/implementation-notes.md (what was built,
         deviations, FINDINGS RESOLVED ids)
DEFINITION OF DONE: ./mvnw verify green locally (or "not available yet") · no undesigned dependency · money is BigDecimal
CONSTRAINTS: write only the paths above · never edit acceptance tests, story, design or ADRs · no git commits
RETURN: your standard return block (STATUS first; DESIGN ISSUES if the design is wrong)
```

## acceptance → qa-engineer

```
TO: qa-engineer · FEATURE: <F> · STAGE: Acceptance tests | Fix (G4 loop n/3)
INPUTS: work/<F>/story.md (ACs are the source of truth) · work/<F>/design.md · src/ · docs/templates/qa-report.md
        [fix: work/<F>/gates/G4-<n>.txt]
TASK: Write acceptance tests tracing 1:1 to every AC (@DisplayName("FEAT-NNN AC-n: …"), classes named *AcceptanceTest), run them,
      explore edge cases, write the QA report. | Fix the listed G4 failures.
OUTPUTS: src/test/**/acceptance/** · work/<F>/qa-report.md using the template
DEFINITION OF DONE: every AC has a passing test or a reported defect · Result is PASS only after a real run
CONSTRAINTS: never modify src/main/** or unit tests
RETURN: your standard return block (STATUS PASS | FAIL | BLOCKED first)
```

## review → principal-engineer and security-reviewer (one message, two Agent calls)

```
TO: principal-engineer | security-reviewer · FEATURE: <F> · STAGE: Code review | Security review (fix loop n/3, 0 = initial)
INPUTS: work/<F>/changes.diff · work/<F>/story.md · work/<F>/design.md · docs/conventions.md · relevant ADRs ·
        work/<F>/qa-report.md [re-review: previous work/<F>/review.md | security.md]
TASK: Review the change in changes.diff against story, design, ADRs and conventions [security: input validation, money
      precision, concurrency, information disclosure, dependencies]. Re-review: verify each previous finding.
OUTPUTS: work/<F>/review.md | work/<F>/security.md using docs/templates/review-report.md ("Fix loop: n / 3")
         [principal-engineer: also post the verdict and findings as a COMMENT review on PR #<n> in <owner>/<repo>]
DEFINITION OF DONE: verdict set; any blocker/major ⇒ CHANGES REQUESTED
CONSTRAINTS: write only your own report; never edit code, design or ADRs
RETURN: your standard return block (VERDICT first)
```
