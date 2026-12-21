TO:        software-engineer
FEATURE:   FEAT-000 Walking skeleton
STAGE:     Implementation

INPUTS (read these):
  - work/FEAT-000-walking-skeleton/story.md      (approved at G1)
  - work/FEAT-000-walking-skeleton/design.md     (approved at G2; §9 task breakdown is your plan)
  - docs/conventions.md
  - docs/adr/0003-*.md (Maven), docs/adr/0005-*.md (in-memory persistence)
  - mvnw, .mvn/wrapper/maven-wrapper.properties  (already on master: Maven 3.10.3; read-only for you)

TASK:
  Implement the design's task breakdown test-first: create pom.xml with exactly the dependency and plugin versions the
  design lists (approved by the human at G2), the production code under src/main/** and unit tests under src/test/**.
  Acceptance tests (src/test/**/acceptance/**) belong to the QA Engineer: do not write them.

OUTPUTS (write exactly these):
  - pom.xml
  - src/main/** and unit tests in src/test/** (not acceptance/)
  - work/FEAT-000-walking-skeleton/implementation-notes.md (what was built, deviations, any DESIGN ISSUES)

DEFINITION OF DONE:
  - bash mvnw -B -ntp verify green locally and bash mvnw -B -ntp spotless:check clean
  - no dependency or version beyond the approved design; no JaCoCo exclusions or thresholds in pom.xml
  - no Phase 6 behaviour (balance, money, account creation)

CONSTRAINTS:
  - Write only within: pom.xml, src/main/**, src/test/** (not acceptance/), work/FEAT-000-walking-skeleton/implementation-notes.md
  - never edit acceptance tests, story, design, ADRs, mvnw or .mvn/**; never run mvn wrapper:wrapper; no git commits
  - if a pinned version fails to resolve or run on JDK 25, stop and report it as a DESIGN ISSUE (no silent bump)

RETURN:
  your standard return block (STATUS first; DESIGN ISSUES if the design is wrong) · paths written
