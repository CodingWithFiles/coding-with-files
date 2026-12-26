# Finish parent plans first, then subtasks in turn - Testing Plan
**Task**: 344 (feature)

## Task Reference
- **Tracker ID**: internal-344
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/344-finish-parent-plans-first-then-subtasks-in-turn
- **Template Version**: 2.2

## Goal
Define test strategy and validation approach for Finish parent plans first, then subtasks in turn.

## Test Strategy
### Test Levels
- **Unit**: the record's reader, the gate's list and its messages, in `t/subtask-gate.t`
- **Integration**: `control` in `t/workflow-manager-control.t`; creation through the live script in
  `t/template-copier-stack.t`; the phase commit and the squash through their own scripts
- **System**: one run of a parent with two planned subtasks, from its plans to its exec
- **Regression**: the gate's answer for every task directory here, before and after; the full suite

The case that matters most is a gate, or a creation, that wrongly lets something through. Each "passes" case below has
a "refused" case that differs from it in one thing.

### Test Coverage Targets
- Every damaged form and every cause that c- D2 and D5 list has a case
- Every row of c- D4's table has a case
- No percentage target: the project measures none

## Test Cases
### The record and the gate (AC2, AC3, AC4)
- **TC-1**: absent, `none`, and a list
  - **Given**: a parent whose `d-` has no section; `none`; two items, one with an indented second line and a
    blank line between; and a parent with no `d-`
  - **Then**: absent, an empty list, two numbers in order, absent
- **TC-2**: each damaged form
  - **Given**: the shipped template's placeholder as created; an empty section; the section twice; `### Planned
    Subtasks`, `## planned subtask`, `## Planned-Subtasks`; free text; `none` beside an item; a number of
    another parent, a grandchild's number, one number twice; a control character; an unclosed fence above the
    heading, with and without later blocks that close it; the heading only in a closed fence; a symlink and a directory in place of `d-`
  - **Then**: each is refused with its own cause, and no part of the raw line is in the message
- **TC-3**: near misses that are not damage
  - **Given**: `## Subtasks`; an unclosed fence with no such heading after it
  - **Then**: absent
- **TC-4**: two planned subtasks
  - **Given**: neither exists; the first ended; the second unfinished; both ended
  - **Then**: held for 1.1 and 1.2; for 1.2; for 1.2; let in. The words say create or drop, or unfinished
- **TC-5**: a planned subtask with a local branch and not in the checkout
  - **Then**: held, told to end and merge it, and not offered the drop. A checkpoints branch alone counts too
- **TC-6**: the branches cannot be read
  - **Then**: held; "merge its branch if it has one, otherwise create it", with the failure named
- **TC-7**: the order of the list
  - **Given**: 1.1 with no branch, 1.2 on its own branch, an unplanned 1.3 unfinished
  - **Then**: 1.3, 1.2, 1.1; a damaged record comes before all
- **TC-8**: a parent that is a subtask itself: TC-4's first case for 1.1 with 1.1.1 planned
- **TC-9**: the phase commit for `f-` and the squash refuse a parent with a planned subtask not created
- **TC-10**: with only unfinished children in the checkout, the refusal is the present text, word for word
- **TC-11**: every task directory in this repository gives the same answer before and after

### The next step (AC5)
- **TC-12**: one case for each row of D4's table, with both lines compared whole
- **TC-13**: after the parent's last planning phase with `none`, and after `f-`, today's `Next phase:` line
- **TC-14**: after a subtask's last phase, always `ask-user`:
  - the next planned subtask; the parent's exec when none is left; an unplanned unfinished sibling first
  - an early subtask, with the parent in `c-` and the record unfilled: the parent's `c-`
  - a parent with no record and another unfinished subtask: today's line, unchanged
  - a parent whose phase set is not determined: fixed words, and no phase
- **TC-15**: after the squash of a subtask, `control` still answers (the retrospective runs it there)
- **TC-16**: the nine phase skills name both `Next phase:` and `Next subtask:` in one identical line

### Creation (AC4, AC6)
- **TC-17**: in order: a parent with closed planning and no other subtask, or an ended and merged one
  - **Then**: created, with no warning and no reason line
- **TC-18**: each cause alone, first without a reason and then with one
  - **Given**: `c-` open; `c-` Finished but not committed; an unfinished sibling in the checkout; a sibling only
    on its own branch; an ended sibling's branch checked out; the branches not readable; a parent whose phase
    set is not determined
  - **Then**: exit 5, nothing written, the cause and the option named, the reason file kept; then created, with a
    warning, and the reason in `a-` under `## Task Reference`
- **TC-19**: a phase that is Skipped or Cancelled counts as closed
- **TC-20**: a parent in `f-`: an unplanned subtask is created with no question, holds the parent while it is
  unfinished, and lets it go on once ended
- **TC-21**: a bad reason: a line break, an invisible character, a file outside the scratch directory
  - **Then**: exit 1, nothing written
- **TC-22**: a reason holding `{{taskNum}}` is written as it is; a reason for a subtask in order is not recorded, is
  said not to be needed, and its file is removed
- **TC-23**: with a reason to record, an `a-` template that is missing or has no `## Task Reference` stops the
  creation with nothing written
- **TC-24**: the stack refuses first (exit 4), from an unfinished sibling's branch, and asks for no reason
- **TC-25**: a top-level task is never asked

### A change of the record (AC7)
- **TC-26**: with the planning closed, by an edit of `d-` committed with `cwf-seal work <parent> f`
  - **Given**: one dropped; the only one dropped, leaving `none`; one added; one replaced
  - **Then**: the gate follows the record, the parent's planning still counts as closed, and the next planned
    subtask is created with no warning. The case is run before the first subtask and between two

### Guidance (AC1)
- **TC-27**: the listed search, with its command and result in g-: no mention goes against the order, and each
  file that suggests a subtask during the parent's planning links to the rule
- **TC-28**: a new task's `d-` holds the unfilled record, for each of the five task types

### Non-Functional Test Cases
- **Security**: TC-2 and TC-18 with a record line, a file name and a commit subject that read as instructions:
  none of that text is printed
- **Reliability**: TC-6, and a gate that dies inside `control`: the owner is asked, and nothing is named
- **Usability**: each refusal is read once by eye for plain words and one clear next act

## Test Environment
### Setup Requirements
- Fixture repositories in a temporary directory, with git isolated from the developer's settings
- One shared fixture that makes a parent whose planning is closed, by real commits and waiver seals in the
  fixture only; the four existing creation tests use it

### Automation
- `prove` with 16 jobs, the full suite in the background; the changed test files alone while working

## Validation Criteria
- [x] All test cases passing
- [x] The before-and-after comparison (TC-11) shows no difference
- [x] The full suite passes, and `cwf-manage validate` reports no violation

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All 28 cases pass. Five variants had no test until g- compared the plan with the tests.

## Lessons Learned
A case that lists several variants needs a test for each; write them as separate lines.
