TO:        software-engineer (Developer)
FEATURE:   FEAT-002 Deposit
STAGE:     Fix (G5 loop 1/3)

INPUTS:    work/FEAT-002-deposit/security.md items S-13 and S-14 · work/FEAT-002-deposit/review.md item R-1 (same problem;
           the principal-engineer confirms both settings) · design.md §2, §5, §7 · existing DepositControllerWebTest and
           RequestLimitsConfigurationTest
TASK:      Fix exactly S-13 and S-14 (= R-1), test-first: a request body with anything but whitespace after the JSON object,
           or with a property sent twice, gives the existing generic 400 and credits nothing. Use the two Jackson settings the
           reviewers name; make sure they work together with the existing size-limit customizer.
           Tests through the web layer with the real application mapper: object + text; two objects; small object + 20 KB
           tail; duplicate amount; duplicate currency; and trailing whitespace still accepted. See the new tests fail first.
           Not yours, leave alone: R-2, R-3, S-15, S-16.
OUTPUTS:   src/main/** · src/test/** (not acceptance/) · work/FEAT-002-deposit/implementation-notes.md (FINDINGS RESOLVED:
           S-13, S-14, R-1)
DEFINITION OF DONE: ./mvnw -B -ntp verify green, all existing acceptance tests included; spotless:check clean; no new
           dependency
CONSTRAINTS: write only the paths above · never edit acceptance tests, story, design or ADRs · no git commits · the shell
           allows one command at a time without operators: ./mvnw -B -ntp <goals>; use Read, Grep and Glob for files
RETURN:    your standard return block (STATUS first; FINDINGS RESOLVED ids)
