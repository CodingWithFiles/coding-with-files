# Check fresh installs and updates before release - Testing Plan
**Task**: 351 (discovery)

## Task Reference
- **Tracker ID**: internal-351
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/351-check-fresh-installs-and-updates-before-release
- **Template Version**: 2.2

## Goal
Show that the record in `f-` is true: the checks can fail, each fault can be seen again from its record alone, and nothing outside the trials was touched.

## Test Strategy
### Test Levels
- **Checks on the checks**: planted faults and empty lists, before the first trial
- **The trials themselves**: run in `f-`; they are the evidence, not a test of it
- **Reproduction**: each fault again, in a new box, from the record in `f-` and nothing else
- **Around the trials**: the real home, this repository, and private details

### Test Coverage Targets
- Every comparison used in `f-` is shown to fail once and to refuse an empty list
- Every fault in `f-` is reproduced, or marked as seen once
- Every acceptance criterion of `b-` has a test case below

## Test Cases
### Functional Test Cases
- **TC-1**: the comparisons report planted faults
  - **Given**: a copy of an installed project, on which all comparisons pass
  - **When**: each difference in d- step 2 is planted, one at a time, and each list is emptied
  - **Then**: every one is reported by name, and every empty list is refused
- **TC-2**: the four installs are judged (AC1)
  - **Given**: `f-`'s tables
  - **When**: they are read against the parts of "working" in `b-`
  - **Then**: each install has a verdict for each part, with the output it rests on
- **TC-3**: the two updates are judged (AC2, AC3)
  - **Given**: `f-`'s tables
  - **When**: they are read against `b-`'s FR2 and FR3
  - **Then**: each has a verdict for each part, and every difference in the user's work is explained
- **TC-4**: the migration is judged (AC4)
  - **Given**: `from-307` after the update
  - **When**: the report, the judgement and `--write` have run
  - **Then**: the report names both tasks as v2.1, the changes equal the migration's own record, and task 2 goes on to an opened round
- **TC-5**: the faults are reproducible (AC5)
  - **Given**: a new box that has run no trial
  - **When**: only the commands written in the fault's record are run
  - **Then**: the same result is seen. Each record also says whether it should block the release, and names its backlog entry

### Non-Functional Test Cases
- **TC-6**: the real home is out of reach (AC6)
  - **Given**: the list of names, sizes and times taken before the first trial
  - **When**: it is taken again after the last box of `g-`
  - **Then**: nothing differs that a trial could have written, and this repository differs only by the task's own files
- **TC-7**: no private detail is kept (AC7)
  - **Given**: the task's files and `BACKLOG.md`'s new entries
  - **When**: they are searched for the details NFR4 lists, and the privacy scanner runs on them
  - **Then**: none is found
- **TC-8**: nothing that ships changed
  - **Given**: the branch
  - **When**: it is compared with `main`
  - **Then**: only the task's files and `BACKLOG.md` differ, `validate` is OK and the test suite passes

## Test Environment
### Setup Requirements
- The launcher and source copy of `f-`, with new boxes

### Automation
- The trial scripts, from scratch. None is committed

## Validation Criteria
- [ ] TC-1 to TC-8 pass, or a failure is recorded with what it means for the answer
- [ ] A fault that cannot be reproduced is marked so, and does not alone decide the answer

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All eight cases pass.

## Lessons Learned
Reproducing from the record alone found a step the record had left out.
