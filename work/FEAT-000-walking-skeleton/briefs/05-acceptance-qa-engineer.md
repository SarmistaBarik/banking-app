TO:        qa-engineer
FEATURE:   FEAT-000 Walking skeleton
STAGE:     Acceptance tests

INPUTS:    work/FEAT-000-walking-skeleton/story.md (ACs are the source of truth) · work/FEAT-000-walking-skeleton/design.md
           (§8 test strategy) · work/FEAT-000-walking-skeleton/implementation-notes.md · src/ · docs/templates/qa-report.md
TASK:      Write acceptance tests tracing 1:1 to AC-1..AC-14 (@DisplayName("AC-n: …"), classes *AcceptanceTest), run them,
           explore edge cases, write the QA report. The SE flagged real-HTTP behaviour as untested so far: 400 via
           @Pattern, actuator 404 bodies, the 405 Allow header.
OUTPUTS:   src/test/**/acceptance/** · work/FEAT-000-walking-skeleton/qa-report.md (template; defects only, keep it short)
DONE WHEN: every AC has a passing test; ./mvnw -B -ntp verify green; report STATUS PASS or FAIL with defect IDs
CONSTRAINTS: write only the paths above · never modify src/main/** or unit tests · no git commits
RETURN:    your standard return block (STATUS first) · paths written
