# Stop the test suite leaving temp files - Requirements
**Task**: 346 (bugfix)

## Task Reference
- **Tracker ID**: internal-346
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/346-stop-the-test-suite-leaving-temp-files
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Stop the test suite leaving temp files.

## Standing Requirements
<!-- These come first, in every task, and outrank this task's own requirements.
     Don't reword, reorder or delete them; your own go below, from FR1. A task
     may state different weighting factors, with a reason, in its own
     requirements; it does not edit this block.
     They belong to the project. To change them everywhere, edit
     .cwf/docs/conventions/standing-requirements.md, which also says how to
     apply them (existing code, goal ownership, security). Changing them here
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not steps to carry out. -->
Four objectives, in order. Each is roughly 3–30× less important than the one
before; the factors cannot be measured, so treat them as fudge factors and salt
to taste. A decision says which objectives it trades against which, and roughly
by how much.
**Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
**Correct** — Does it work and give the right result? Security is part of this.
**Simple** — Is it simple to understand, and simple to use?
**Efficient** — Least code, least maintenance, least run time.

## Trade-offs
`Correct` over `Efficient`, by the usual 3–30×: a test process deletes only what it can show is its own,
even if that leaves a killed run's files behind. No task-specific weighting.

Owner's strikes: not asked, all named

## Functional Requirements
The **temp area** is the directory `$TMPDIR` names (`/tmp` when unset) and CwF's scratch base,
`/tmp/claude-<euid>`, without the checkout's own scratch directory in there.

### Core Features
- **FR1**: When a test file under `t/` ends by itself, passing or failing, the temp area holds nothing
  that the test file, or a program it ran, made there. What cannot be removed is named, and the test file
  fails. Nothing else in the temp area is removed or changed, the two directories themselves included.
  - *Dropped — purpose*: everything; each run goes on adding about 520 entries, on many systems to memory.
    *Task*: the whole request.

## Constraints
- Cleaning up after a test process that a signal ends is not required.
- No test cleans the checkout's own scratch directory: it holds live review records. Keeping
  tests from writing there is the open backlog task "Test isolation guard: a test must not be able to write
  into the live scratch dir".
- The log that review hooks share, `changeset-review-capture.log` in the scratch base, is an exception too:
  tests of those hooks add lines to it, and it is not theirs to delete. That is the open backlog task "Hook
  tests append throwaway-repo diagnostics to the real scratch-base log".
- Hand-written removal of scratch directories, in `Fixtures.pm` and in single tests, goes where this change
  makes it redundant. `File::Temp`'s `CLEANUP => 1` stays, and so does code that restores the working
  directory.
- `CWF::Common`'s scratch base stays independent of `$TMPDIR` (`tmp-paths.md`, "Sandbox alignment"), so
  shipped code does not change.
- What earlier runs left is not this task's to delete: the owner decides that.
- Core Perl modules only.

## Decomposition Check
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no
- [ ] **Risk**: no
- [ ] **Independence**: no

## Acceptance Criteria
- [ ] AC1: after a full run of the suite, where `/tmp` is writable, with `TMPDIR` set to a new, empty
  directory, that directory is
  empty and the scratch base holds no directory named after it. Any other new entry in `/tmp` or directly in
  the scratch base is traced to the program that made it; one that cannot be traced fails this criterion
- [ ] AC2: a test file that makes files in both parts of the temp area and does not remove them leaves
  none, whether it passes or fails
- [ ] AC3: an entry the test process did not make, with a name close to its own, is still there afterwards
- [ ] AC4: a test file whose leftovers cannot be removed fails and names them
- [ ] AC5: the same test files run and pass as before

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every requirement is met; g- has the evidence.

## Lessons Learned
Review asked what happens when the clean-up itself fails. That became the rule that a leftover fails the file.
