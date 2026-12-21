TO:        software-engineer
FEATURE:   FEAT-001 Check balance
STAGE:     Fix (G4 loop 1/3)

INPUTS:    work/FEAT-001-balance/gates/G4-1.txt · work/FEAT-001-balance/qa-report.md (defect D-1) ·
           work/FEAT-001-balance/design.md (§5 error handling, §8 R-5) · src/
TASK:      Fix D-1 only: unknown actuator paths such as /actuator/health/liveness and /actuator/health/db must return
           404 application/problem+json with the fixed generic detail, as the design requires. Add a unit test; change
           nothing else. Failing test: ApplicationStartupAcceptanceTest#ac3_otherActuatorEndpointsDoNotExist.
OUTPUTS:   src/main/**, unit tests in src/test/** (not acceptance/) · append the fix to work/FEAT-001-balance/implementation-notes.md
DONE WHEN: ./mvnw -B -ntp verify green incl. all acceptance tests; spotless:check clean; no new dependency
CONSTRAINTS: write only the paths above · never edit acceptance tests, story, design · no git commits
RETURN:    your standard return block (STATUS first; DESIGN ISSUES if the design cannot be met)
