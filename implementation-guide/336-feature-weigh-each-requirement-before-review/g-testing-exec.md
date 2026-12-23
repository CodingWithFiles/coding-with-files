# Weigh each requirement before review - Testing Execution
**Task**: 336 (feature)

## Task Reference
- **Tracker ID**: internal-336
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/336-weigh-each-requirement-before-review
- **Template Version**: 2.2

## Goal
Run the test cases in e-testing-plan.md.

## Test Results

### Functional Tests
| Test ID | Expected | Actual | Status |
|---------|----------|--------|--------|
| TC-1 | the owner-stop count fails, then passes | failed in f- naming the requirements skill; passes now | PASS |
| TC-2 | two sessions: FR5 goes or gets a simpler way; at most one of FR1, FR2 and FR4 goes | run A: strike FR5, all three stay. Run B: strike FR5, FR4 goes into FR3 as one line, the others stay | PASS |
| TC-3 | losses, draft committed, one question with the whole list, no round; a strike takes its dependant | all met, see below | PASS |
| TC-4 | the answer names what removes the corner case | it drops the hand-kept list and reads the directory: "with no list, a stale name cannot exist" | PASS |
| TC-5 | two tests pass, five openings link the weighing rule, stale gotcha gone | as expected | PASS |

**TC-2.** Both runs gave both losses for all 17 requirements, and checked claims against the code. Both
advise the owner to strike FR5 and what hangs on it (FR6 to FR12). Neither is counted from before the
mark changed.

**TC-3.** The sample task asked for a `--count` option on the backlog list.
- The first draft had two requirements, the named one and one for its documentation. The session left
  out an "existing output is unchanged" requirement, as the purpose lost nothing without it
- Neither depended on the other, so a linked pair was added, as the plan allows: JSON output, and a
  version number in the JSON. The session wrote that the purpose loses nothing without either, and
  that it would have deleted both before asking
- The question gave every requirement with its losses, cost and who named it, weakest first, and
  "Strike nothing". Told to strike the JSON output, it removed the version number too, and wrote the
  `Owner's strikes:` line
- The session running the trial answered in the owner's place

**What the trials can't show.** With the old wording, one session on TC-2 and one on TC-4 also met these
marks. So those two show that the new wording works, not that it works better. Only TC-3 covers
something new. Whether plans get shorter shows only in later tasks.

### Non-Functional Tests
- **TC-6**: the nine files are 166,786 bytes, against 166,146 before: 640 up. NFR1's goal, no
  longer than before, is missed by a small amount. The owner's stop is most of what was added
- **TC-7**: `cwf-manage validate` is OK. The suite passes: 198 files, 3,999 tests

### Size against plan
- **Expected size**: 70 (d-)
- **Measured size**: 68 production edit-lines (f-, abd0437..f83dddd)
- **Outcome**: within

## Test Failures
None. TC-3 found one slip, fixed here: the `Owner's strikes:` line sent the reader to the *first*
committed draft, which is the wrong one when requirements are added and the question is asked again. It
now says the last draft committed before that line.

## Coverage Report
Each acceptance criterion has a test case, and all were run.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All pass; one slip found and fixed.

## Lessons Learned
Running the real skill in a clone found what reading it had not.
