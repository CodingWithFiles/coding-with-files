# Check fresh installs and updates before release - Implementation Plan
**Task**: 351 (discovery)

## Task Reference
- **Tracker ID**: internal-351
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/351-check-fresh-installs-and-updates-before-release
- **Template Version**: 2.2

## Goal
Run the six trials of the design and turn what they show into a record, backlog entries and an answer.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: Efficient for Correct, about 3×: real older releases and a full path to an opened review, instead of a look at exit statuses.
- **Expected size**: no shipped lines. Phase files and backlog entries only; about 500 lines of throwaway scripts, not committed
- **Existing code (from a-)**: see c-

## Planned Subtasks
none

## Workflow
Prepare → prove the checks can fail → run → record → answer

## Files to Modify
### Primary Changes
- `f-implementation-exec.md` - the trial tables, the verdicts, the faults and the answer

### Supporting Changes
- `BACKLOG.md` - an entry for each fault worth fixing that has none, through `backlog-manager`

Scratch only, never committed: the launcher, the source copy, the trial scripts and their output.

## Implementation Steps
### Step 1: The box and the source
- [ ] Clone `main` with its tags into scratch, check that its tip is `321aaf4e`, and add the local tag `v2.0.350`
- [ ] The launcher holds c- D1 only. It takes its command as an argument list, accepts plain trial names, and refuses a shell unless the kernel setting is right
- [ ] Record the start-up check from inside a box: user, host, `/home`, mounts, network, `git`, `perl`, a git hook, `/dev/null`
- [ ] List names, sizes and times of the real home's files that AC6 names, for the comparison at the end. That list stays in scratch

### Step 2: The checks, each shown to fail first
- [ ] Laid-down files, by git object id with the `CWF_PAIRS` mapping
- [ ] Hooks and rules: the expected list is read from the release's own files. A hook's event and matcher come from its header, with these exceptions, each checked against the skill or document that describes it: a hook that has no event header runs on `Stop`; a hook that a setting turns on is expected only when it is on; the rules-inject entry. The permission rules: one for `cwf-manage`, one for each helper and one for each registered hook, the five fixed read-only commands, and the fixed deny rules. The exceptions are written out by hand, each checked against the script's own header or the document that says who runs it. The other helpers are then searched once for one that is the owner's and not on the list:
  - no rule at all for the helpers and the one hook that are the owner's, or that only git or CwF runs. A rule that covers one of them is reported as a fault
  - `cwf-seal` has a rule for `work` only, because `waive` is the owner's, and `cwf-record-code-review-disposition` has one for each of its three allowed routes
  - a subcommand file (`*.d/`) has none, because its parent's rule covers it
- [ ] The user's work: for each comparison, one record before and one after, both on the same branch. On `main`, task 2's files are read from its branch by git object. The record holds the task files with git's mode, the user's settings entries, the tool-check settings, the hook and whether it fires, the user's `CLAUDE.md` text, and the task stack
- [ ] The migration's changes against its own record
- [ ] For each: a copy with a planted difference is reported, and an empty list is refused. Planted: an edited file, a missing file, a wrong link; a shipped hook under another event, and one with another matcher; a removed deny rule, and a permission for an owner-only helper; one change to each kind of the user's work, the hook that does not fire among them; a change missing from the migration's record

### Step 3: The four installs, at the same time
- [ ] The project (c- D3), the install, `INSTALL.md`'s Post-Install Setup and Verification, then the checks
- [ ] The user's own settings entries and `CLAUDE.md` text are compared with the original project's, here and after each older release's install. Before an update, whatever the older release removed is put back, so that the update is tried on it too
- [ ] Task 1 by `/cwf-new-task`'s commands: `a-` written and committed, `b-` written, then the commands of the review up to the opened round
- [ ] Expected: the start is refused. Keep the message. In `script-tree` a copy is taken for the owner (step 6)

### Step 4: Prepare the update trials
- [ ] `from-328`, in this order:
  1. Install `v2.0.328`, its init, tool-check on. The user's removed settings put back, committed on `main`. Task 1 with every phase file reading Finished, committed as work, then its review's start is refused
  2. The owner's first sitting (step 6)
  3. Every phase of task 1 closes, and the squash is accepted, with its checkpoints branch. If a phase still refuses, stop and ask the owner
  4. The control: in a throwaway copy, a new task under `v2.0.328` opens its round with no confirmation. If it is refused, find the cause and prepare the project again from the copy, or ask the owner, before any update
  5. Task 2 open on its branch from `main`
- [ ] `from-307`: install `v1.1.257` by file copy, its init, tool-check on. Task 1 finished, squashed, with its checkpoints branch. Task 2 open on its branch, `b-` begun. Then `cwf-manage update v1.1.307` on `main`, committed. The user's removed settings put back, committed on `main`. Then `main` merged into task 2's branch
- [ ] In both, last of all: a record on task 2's branch and one on `main`

### Step 5: The updates
- [ ] *In the middle of a task*: in a copy with task 2 checked out, run the update, compare the user's work, then discard the copy
- [ ] *Between tasks*, on `main`: upgrade steps 1, 2, 3, 5 and 6 as written, then the checks and the comparison
- [ ] Merge `main` into task 2's branch; `fix-security`
- [ ] Task 3 from `main`, as in step 3's second item. In `from-328` its round must open with no confirmation
- [ ] `from-307` only, on task 2's branch: the migration's report, which must list tasks 1 and 2 as v2.1. Then the judgement: finish `b-` and fill the reasons, and commit them. Then `--write`, the mechanical commit, `validate`, and task 2's next phase up to its opened round

### Step 6: The owner's commands
Four at most, in two sittings. Each is one short line that opens the trial's box, shows CwF's message and waits.
- [ ] First, within step 4: `script-tree`, and `from-328` before its update
- [ ] Second, after step 5: `from-307`, for task 3 and, if it is refused too, task 2
- [ ] Copy the trial's folders before and after each. Then check that the round opens

### Step 7: Record and answer
- [ ] One table per trial in `f-`, a verdict for each part of "working", and each trial judged clean or not
- [ ] Each fault: its commands, whom it affects, whether it should block the release, and its backlog entry, matched by title or new
- [ ] The answer to the owner's question, and the "not tried" list
- [ ] Search what is kept, `BACKLOG.md` included, for the private details that NFR4 lists. The real home's list is compared in `g-`, after its last box

**If a step fails for a reason of the trial's own** (a wrong script, a wrong order), it is corrected and run again from a copy, and the record says so. It is never counted as a fault of CwF.

## Code Changes
None: nothing that ships changes.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished. Work is deferred only with the owner's approval; "not reached, because of" a fault is a result, not a deferral.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All seven steps done; deviations are in `f-`.

## Lessons Learned
Plant the differences before the first trial. Two sets came after it.
