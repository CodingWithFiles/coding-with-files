# End a phase when a round's fixes are all minor - Testing Plan
**Task**: 338 (feature)

## Task Reference
- **Tracker ID**: internal-338
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/338-end-a-phase-when-a-rounds-fixes-are-all-minor
- **Template Version**: 2.2

## Goal
Show that a round of minor fixes closes its phase, that nothing else newly does, and that everyone who asks gets the same
answer.

## Test Strategy
### Test Levels
- **Unit Tests**: the grade reader, the author's weight, and the lines `control` prints, each as a table
- **Integration Tests**: `limit_decision` on real round records, flags and kept reports in a scratch repository, and the
  closing commit, `control`, the status walk and the reviewers' note on the same records
- **Replay**: every kept round of this repository's v2.2 tasks through the decision, before and after the change
- **Regression**: the full suite and `cwf-manage validate`

### Test Coverage Targets
- Every kind of round named in AC1 to AC5 has a test. No percentage is set
- Each new assertion is seen to fail on the code before the change, or f- says why it cannot

## Test Cases
### Functional Test Cases
- **TC-1** (AC3): the grade of one finding
  - **Given**: a report whose findings end with, in turn: `Grade: Correct, minor`; the same with `important`; `- Grade:`;
    `**Grade:**`; a grade at the end of a paragraph; no grade; `Grade: Correct, moderate`; two grades; a grade inside a
    code block; a grade in the next finding only
  - **When**: `grade_holds_open` reads it
  - **Then**: undef for minor, for none, for the one in a code block and for the one in the next finding; `is important`
    or `has a grade that cannot be read` for the rest
- **TC-2** (AC3): the author's weight
  - **Given**: reasons starting `important`, `Important;`, `minor`, `minority`, `fixed`, and an empty one
  - **When**: `judged_weight` reads each
  - **Then**: important, important, minor, and undef for the others. The flag helper still warns for those
- **TC-3** (AC1): a first round closes its phase
  - **Given**: in each of b-, c-, d- and f-, one round with every finding flagged and at least one applied, all minor or
    with no weight. Then the same with an important finding declined, and with one in the backlog
  - **When**: `limit_decision` and the closing commit are asked
  - **Then**: `agent-close`, and the commit is accepted
- **TC-4** (AC2, AC3): a round that does not close it
  - **Given**: the round of TC-3 with one change at a time: a grade of important; an author's weight of important; an
    unreadable grade; a report changed after the round; a report that is missing; one that is not valid UTF-8; an applied
    security finding by lens, by the reviewer's mark and by the author's; a raised finding; a finding with no flag; a
    reviewer with no verdict; a count that cannot be read
  - **When**: `limit_decision` is asked
  - **Then**: `not-at-limit` each time, with a one-line reason that names the finding or the reviewer
- **TC-5** (AC2): the phases it does not touch
  - **Given**: the round of TC-3 in g-, and any j- round
  - **When**: `limit_decision` is asked below the limit
  - **Then**: `not-at-limit` with no reason
- **TC-6** (AC2): the round limit is as before
  - **Given**: a third round whose applied finding is graded important
  - **When**: `limit_decision` is asked
  - **Then**: `agent-close`, as today
- **TC-7** (AC5): no reason where today's rule decides
  - **Given**: a round whose flags are all `backlog` or `declined`, and one where a reviewer has one `backlog` flag and
    one finding with none
  - **When**: `limit_decision` is asked and a Finished phase is described to the next reviewers
  - **Then**: `not-at-limit` with no reason, and no note
- **TC-8** (AC1, AC5): what `control` says
  - **Given**: one round of each kind: may close, needs another round, still to flag, goes to the owner
  - **When**: `workflow-manager control`, the status walk and the closing commit are asked
  - **Then**: they agree. `control` says to commit and then fix; or to fix and then run Step 8 again, with the reason; or
    to flag the rest; or it asks the owner
- **TC-9** (AC5): a fix made too early
  - **Given**: the round of TC-3 with the phase file changed after the round
  - **When**: the closing commit is made
  - **Then**: it is refused, and the refusal names another round
- **TC-10** (AC4): what the next reviewers are told
  - **Given**: a phase closed by TC-3; the same phase after its flags record is deleted; the same after its report is
    changed
  - **When**: `security-review-changeset` opens the next phase's round
  - **Then**: `note agent-closed <phase> <run-dir> none`, with the legend that sends reviewers to the applied findings;
    `undetermined` for the other two
- **TC-11** (AC6): the replay
  - **Given**: every kept round of every v2.2 task
  - **When**: the decision is asked before and after the change
  - **Then**: at the limit no answer differs. Below it, every new `agent-close` fits the rule when read by hand, and the
    number is compared with the 57 of b-. Every closed phase whose last round now carries a reason is read
- **TC-12** (AC7): the documents
  - **Given**: the shipped documents and the skills
  - **When**: they are searched for "round limit", "fix round", "next round reviews" and "grade", and each hit is read
  - **Then**: none contradicts the glossary's "agent close"

### Non-Functional Test Cases
- **Security**: TC-4's security rows, and a report body that quotes an Author Response line or a grade in a code block
  cannot change the answer
- **Performance**: the replay and the status walk take about as long as before

## Test Environment
### Setup Requirements
- The scratch repositories that the listed test files already build; no new fixture library
- The replay is a scratch script and is not shipped

### Automation
- `prove -rQ -j16 t/`; core Perl modules only

## Validation Criteria
- [x] TC-1 to TC-12 pass
- [x] The full suite and `cwf-manage validate` pass


## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All twelve test cases pass. See g-testing-exec.md.

## Lessons Learned
Say in the test case when it must go through the real commit.
