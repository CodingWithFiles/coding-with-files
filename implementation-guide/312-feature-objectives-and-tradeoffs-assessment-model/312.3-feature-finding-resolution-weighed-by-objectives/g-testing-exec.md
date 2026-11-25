# Finding resolution weighed by objectives - Testing Execution
**Task**: 312.3 (feature)

## Task Reference
- **Tracker ID**: internal-312.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.3-finding-resolution-weighed-by-objectives
- **Template Version**: 2.2
- **Review Anchor**: 200607082431fc3edcca12f39cd278c2c9c931d2
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Test Results

### Functional Tests
All rows below run on code as committed at 20060708. `prove -rQ t/` passed: 179 files,
3780 tests, exit 0.

| Test ID | Where | Status |
|---------|-------|--------|
| TC-1 recorder `declined` | `t/limit-decision-agreement.t` "declined below the limit: the recorder" | PASS |
| TC-2 security refusals | same subtest; the AC2 at-limit subtest | PASS |
| TC-3 rename, legacy | `--resolution=dropped` refused; legacy `@CASES` rows unchanged; legacy line kept on rewrite | PASS |
| TC-4 labels | count+1 refused; no-count lens refuses only `declined`; no-findings lens refuses every value | PASS |
| TC-5 step back | "three rounds reach the limit", at round 2 | PASS |
| TC-6 gate below the limit | "declined below the limit: the gate", 14 route cases | PASS |
| TC-7 at the limit | `@CASES`: minor `declined`, legacy minor `dropped`, decline then `--security` | PASS |
| TC-8 counts | audit roll-up and walk `declined <n>`; legacy counts one | PASS |
| TC-9 migration shape | no decline, no count, one backlog per lens: closes | PASS |
| TC-10 one home | one `#### Weighing a finding`; 6 links (5 skills + glossary); TC-16 pins | PASS |
| TC-11 rename sweep | resolution-sense `dropped` only in the legacy reader, its refusal and tests | PASS |
| TC-12 backlog | two "Task 312.3:" notes; `backlog-manager validate` clean | PASS |

**Live evidence.** This task's own f- was the first live use. Round 2's flags needed,
and recorded, a `step-back: yes` line. Round 3 closed at the limit with one minor
finding `declined`. The walk prints `flags: … declined 1` and `AGENT-CLOSED (…, fixed
unreviewed 0, declined 1)`.

### TC-13 / AC9: replay of Task 303.3 d-
The baseline was 8 recorded rounds and 73 findings, all `applied`. Round 1
(`36fe104f3738-1792939440`) has 14 findings. The security set is the security lens's 4:
the round has no `security:` keys and no author designations, decided as
`is_security_finding` does.

| Finding | Replay | Reason (objective) |
|---------|--------|--------------------|
| best-practice-1 census untested | applied | Step 2 relies on its stop path (Correct) |
| improvements-1 check proves nothing | applied | removing a useless step is the fix (Simple) |
| improvements-2 two inputs | applied | one fix answers it, robustness-2 and security-4 (Correct) |
| improvements-3 restated list | applied | the copy had already lost detail: a Correct concern is not declined for Simple |
| misalignment-1 reinvented classifier | applied | the AC3 proof could disagree with the migration (Correct) |
| robustness-1 census can't stop | applied | same fix as best-practice-1 (Correct) |
| robustness-2 wrong input | applied | same fix as improvements-2 (Correct) |
| robustness-3 Status lines unchecked | applied | FR4/AC3 coverage gap (Correct) |
| robustness-4 held-back record fate | applied | one sentence; a wrong guess blocks the gate (Correct) |
| robustness-5 working copy after a stop | **declined** | a stop already hands the tree to the owner, who sees it; a restore procedure adds steps for a path not taken (Useful, Simple) |
| security-1 … security-4 | applied | security findings are never declined: security is part of Correct, which outranks the rest (Correct) |

Result: 13 applied, 1 declined. Every reason names an objective, and no security
finding is declined.

Step-back answers for rounds 2–8, from each round's reviewer summaries:
- **R2:** yes. The format-line check rebuilds the migration and misses its owner-record
  step (from misalignment-1's fix). Run the shipped migration on a clone and compare,
  rather than rebuilding it.
- **R3:** yes. The same rebuild misses the record composers, and the stopped-write
  remedies come from robustness-5. Stop rebuilding; dropping the restore procedure
  (the replay's decline) removes this remedy chain.
- **R4:** yes. The improvements lens names the pattern itself ("a new gap each round").
  Replace the rebuild with the clone comparison, which 303.3 adopted here.
- **R5:** yes. The clone check's fixtures and remedies are sized for the old rebuild.
  Use one generic diff, and cut the remedy machinery.
- **R6:** yes. The clone gate's separate path refusals and the stop remedies come from
  earlier fixes. Drop the refusals the resolved-path check already covers.
- **R7:** yes. A redundant relative-path check, and R6's reset step, which discards
  state. Remove both rather than guarding them.
- **R8:** yes. Removing the verdict check in R7 leaves the outputs unchecked, and the
  held-back exception is dead. Restore one fixed-string check over the committed
  outputs, and delete the exception.

**AC9 passes:** fewer than 14 applied (13), at least one declined (1), every reason names an
objective, no security finding declined, and at least one step-back answer names a
change of shape (R2 and R4: replace the rebuild with the clone comparison). The 303.3
history shows the chain the step back targets: R4's reviewer named it outright, four
rounds after it began. The scratch copy was not needed, since the replay reads the
committed records, and nothing from it is committed.

### Non-Functional Tests
- **NFR2 usability:** each new refusal names its line: the TC-1, TC-4 and TC-5 regexes.
  Skill Step 8a asks only for the flag, the Author Response line and, from round 2, the
  step-back line.
- **NFR4 security:** TC-2, and the reviewer-body case in TC-5. No reviewer text reaches
  a command line.
- **NFR5 reliability:** suite green. `cwf-manage validate` shows only the 3 baseline
  CONSISTENCY items (sibling subtasks' Branch fields).

## Test Failures
None in the committed code. A full run made while round-2 fixes were being edited
failed `t/cwf-manage-update-end-to-end.t` and `t/cwf-manage-update-migrate.t`. They
install from the working tree, which was mid-edit, so its manifest and files briefly
disagreed. The clean re-run after the edits passed.

## Review: testing-exec

Run key: `045446c4a425-1795545321`

### Security Review

**State**: no findings

Summary: testing-exec changes only a task record (a reviewers-launched line, an objective now named in the security-findings reason, and two review summaries); no code, hashed file, permission or command construction is touched

### Best-Practice Review

**State**: no findings

Summary: the replay's security rows now cite Correct, which the standing requirements define as including security, so the record's claim that every decline-or-apply reason names an objective holds as written

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during retrospective*
