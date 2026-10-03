<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: requirements   Task: 291
     Plan revision: 55c5b4b9f188c840486a40c508dd5f49abeb917f   Run key: 55c5b4b9f188-1790982302
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 phase-named symlink: applied. It is unlinked (harmless), and the symlink example and AC case use non-phase names.
- 2 missing phase set untested: applied. AC2 has an undeterminable-layout case with the remove-by-hand message, and TaskLayout::resolve covers v2.0.
- 3 FR8 open-ended set: applied by dropping the extension, so there is nothing to test.
- 4 stop rule fires at first edit: applied. The net is checked per step, the −80 check applies after the delete step lands, and the target is advisory.
- 5 git-invisible partial: applied. The FR6 message names hand removal, and the AC2 partial case uses an empty subdirectory.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/291-chore-simplify-walker-and-delete/b-requirements-plan.md` (requirements, round 2).

I checked the plan against `.cwf/scripts/command-helpers/task-workflow.d/delete` (checks 8–10 and steps A–E), `CWF::WorkflowFiles::recorded_phase_set` (`.cwf/lib/CWF/WorkflowFiles.pm:684–760`), and this task's own `git status --porcelain --ignored -uall`.

Last round's eight findings:
- 1–6 and 8 are fixed in the current text. FR5 is now scoped to "tracked at HEAD", FR6 says no re-check is run, FR7 says what a rerun does, FR2 and FR3 keep `on_unreadable`, FR9 can now be decided, and NFR5 is narrowed.
- 7 no longer applies, because the gate deliverable has been removed.

New findings:

1. **FR4/AC2: git cannot tell an untracked symlink from a regular file.** FR4 lists "an untracked symlink" among the refusals. But porcelain `??` reports a symlink named like a phase file (for example `b-requirements-plan.md`) exactly as it reports a regular file. FR4's rule ("allowed = untracked phase-set names") would therefore allow it, and the example contradicts the rule. Removing it is harmless, because unlink removes only the link, so NFR4 still holds. Fix: either say a phase-named symlink is unlinked, and limit the symlink example and its AC2 case to a name outside the phase set; or require an lstat check. The lstat check is the added guard the Constraints section says to reject.

2. **FR4: a missing or malformed phase set has no AC case.** The phase set is read from `a-task-plan.md` in the task directory, and in a task with no commits that file is itself untracked. If the file is absent, malformed or from before Task 285, "no name is allowed", so the task can only be deleted by hand. That is a sound fail-closed rule, but nothing tests it. NFR2 also needs the refusal to say what to do next, which here is to remove the files by hand. Fix: add an AC2 case where the phase set is absent or malformed and delete refuses with that message. Also state which file is read for a v2.0 task (`a-plan.md`).

3. **FR8's "every variable that redirects what git status reads" has no fixed edge and no test.** As written it covers an open-ended set (`GIT_INDEX_FILE`, `GIT_OBJECT_DIRECTORY`, `GIT_CONFIG*`, …). Fix: define the set as what `git rev-parse --local-env-vars` reports. Git keeps that list itself, so it adds no maintained list of its own. Add an AC2 case, for example `GIT_INDEX_FILE` set refuses before any change.

4. **NFR3's stop rule fires at the first edit.** "If the running net goes above −80, implementation stops." The net starts at 0, which is above −80, so read literally this stops implementation before it starts. Fix: name when the net is checked, for example after each deliverable lands or at the end of f-implementation-exec. AC4 also only checks "below zero", so state whether −80 is a target (advisory) or a gate.

5. **Small point, FR7/AC2.** An empty subdirectory or a special file stays invisible to git on every rerun. FR4 therefore passes and FR6 exits 2 each time until the owner removes it by hand. That fits "completes once the cause is removed", but the FR6 message should name the hand removal as the next step (NFR2). One AC2 partial-failure case should use this git-invisible shape, not only a failing unlink.

The rest is sound: checks 1–10 still run before FR4, FR6 has a defined order with exit 2 on any leftover, the no-commit and HEAD-on-main shapes are covered in AC2, and the walker's `include` handles a non-pattern value and an unknown option.

```cwf-review
state: findings
summary: git status cannot tell a phase-named untracked symlink from a file, so the symlink refusal contradicts the allow rule; a missing phase set and the widened git-env refusal have no tests or fixed set; the running-SLOC stop rule fires from the first edit
```