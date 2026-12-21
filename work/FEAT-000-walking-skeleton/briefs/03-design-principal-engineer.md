TO:        principal-engineer
FEATURE:   FEAT-000 Walking skeleton
STAGE:     Design

INPUTS (read these):
  - work/FEAT-000-walking-skeleton/story.md          (approved at G1; BRs and ACs are fixed)
  - docs/templates/design.md
  - docs/architecture/phase-5-walking-skeleton.md   (your planning input: §4 packages, §5 contract, §7 tests, §8 deps, §10 risks)
  - docs/adr/README.md + ADR-0003 (Maven), ADR-0005 (in-memory persistence); others only if relevant
  - docs/conventions.md
  - .mvn/wrapper/maven-wrapper.properties           (wrapper already merged to master: Maven 3.10.3, checksum pinned)

TASK:
  Design the approved story. The human decided the technical questions of planning input §10 on 2026-12-21;
  their verbatim answer was "approved" to these recommendations:
    Q3: Actuator for health, health endpoint only, no details shown.
    Q5: Spring Boot 3.5.16 (last 3.5.x; OSS support ended 2026-06-30). Pin it, and record its end-of-life as an
        accepted risk in the design (no Boot 4, no new ADR for this) so the security review can see it was decided.
    Q6: Bean Validation now (spring-boot-starter-validation).
    Q9: one real-port test class for startup/health; MockMvc for the rest; a WebMvc slice for the unexpected-failure AC.
    §8 dependencies: approved in principle; give exact versions and a one-line justification for each. The human
        confirms them at G2. Nothing beyond §8 without saying so explicitly.
    R1-R5: accepted as described (coverage via tests, never exclusions; JaCoCo >= 0.8.14 for the JDK 25 runtime).
  The story now has AC-1..AC-14 and BR-1..BR-5 (incl. case-sensitive identifiers, BR-2/AC-14); map the design to them.

OUTPUTS (write exactly these):
  - work/FEAT-000-walking-skeleton/design.md  using docs/templates/design.md, Status "Awaiting approval (G2)",
    "Implements:" line naming the story
  - new ADRs only if truly needed, as docs/adr/NNNN-*.md Status Proposed, listed under "New ADRs" and in docs/adr/README.md

DEFINITION OF DONE:
  - every section filled ("None" where nothing applies); every AC traced to the design and test strategy
  - task breakdown of small test-first steps for the Software Engineer
  - every dependency listed with exact version and justification; accepted EOL risk for Spring Boot 3.5.16 recorded
  - no change to the story's BRs/ACs (report story problems instead)

CONSTRAINTS:
  - Write only within: work/FEAT-000-walking-skeleton/design.md, docs/adr/**, docs/architecture/**, docs/conventions.md
  - never set Accepted status yourself; no Phase 6 behaviour (money, balance, account creation)

RETURN:
  your standard return block (STATUS first; RISKS / STORY ISSUES if the story must change) · paths written
