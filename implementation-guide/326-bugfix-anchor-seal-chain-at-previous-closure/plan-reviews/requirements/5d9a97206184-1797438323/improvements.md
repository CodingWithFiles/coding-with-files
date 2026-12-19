<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 326
     Window start: 5d9a97206184e194f48ab0f2c47c028663f25cc2   Run key: 5d9a97206184-1797438323
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: declined — important; the owner chose the previous squash commit as the start on 2026-12-16 so that trunk commits between it and the task are reviewed rather than refused; the silent-widening risk is removed instead by FR4 refusing rather than skipping (Useful)
- improvements-2: applied — important; FR12 makes the confirmation the existing owner waiver route, so no new command or record type (Simple)
- improvements-3: declined — minor; folding every non-fast-forward style into the refusal narrows the owner's reading of "all our actual and potential users"; FR13 instead has the design state the rule per style, which may be FR6-or-refuse for some (Useful)
- improvements-4: applied — minor; Constraints name `checkpoints-branch-manager verify` as FR10's entry point (Simple)

## Improvements review: Task 326 requirements plan

**What I read.** I read the plan in full and `a-task-plan.md` (written) in full. I read `.cwf/lib/CWF/Seal.pm` (`task_context`, `records`, `tip_of`, `parse`, `closure`, `bookkeeping_offenders`), `checkpoints-branch-manager` `verify_checkpoints_branch`, and the baseline and merge-base fallbacks in `security-review-changeset` (`_baseline_of`, around line 2607). I also checked the commit graph: 326's first commit `ceb641b5` sits directly on the Task 325 squash `5d9a9720`, which is also the recorded Baseline Commit.

I looked at the changeset's file list. It holds only this task's a–e plan files, with no code, so no code rubric applied. I did not open the history artefact for `phases.md`, because the plan cites it only for status values, which have no bearing on this lens. This is the first round, so I had no prior-round inputs.

**Premise.** The plan should be built. The defect is real: `task_context` reads the Baseline Commit from the working tree, and `tip_of` walks back to it. A smaller fix that only stops edits to the line was weighed in the a-plan and turned down because it "keeps a recorded root that can still be wrong at creation". The findings below cut how much is built, not whether it is built.

## Findings

1. **FR2 searches back through history for a start when checking one commit would do**
   FR2 makes the start "the newest verified closure reachable from the task's first commit". That is a backward search. A simpler rule: the start is the parent of the task's first commit (the commit that added `a-task-plan.md`). That commit must pass FR4; if it does not, FR7 applies. In this repository the parent is the previous closure (`ceb641b5`'s parent is `5d9a9720`), and every commit belongs to a task. So the result is the same, and tasks already in flight keep their recorded line automatically, which is the plan's own constraint.
   - What it saves: no walk back past commits that fail FR4. Such a walk silently widens the first range to cover a whole earlier task. Without it, NFR1's timing risk mostly goes too.
   - What it costs: a non-task commit placed on the trunk between the closure and the new task gets refused and routed to FR7 instead of being absorbed into the range. Under CwF's one-task-per-change rule that is the outcome we want.
   - Fix: reword FR2 as the parent check, and drop or relax NFR1 once nothing scans history.
   Grade: Simple, important

2. **FR7's owner confirmation can reuse the existing waiver seal**
   FR7 asks for a confirmation "recorded in history", and NFR2 allows it as the one new owner command. A waiver seal already does this. `cwf-seal waive` writes an owner-run commit with no file changes and with `CwF-Start`/`CwF-End` trailers (`Seal.pm` `parse`, `waive_line`), and it is signed under `required`.
   - Fix: write FR7 so that, when no start can be verified, the first seal's start is the repository's root commit (or a commit the owner names), and the owner clears that first range with the existing waiver. The waiver is the confirmation. That removes the new command from NFR2 and the new record type from the design.
   - Trade-off: the waiver covers a range with a large diff. Nobody reads a waived diff, so that costs nothing in practice.
   Grade: Simple, important

3. **FR8 can be covered by FR4 and FR7 rather than a rule per merge style**
   FR8 asks for "a stated rule" for each of fast-forward, host squash-and-merge and merge-commit trunks, and AC7 asks for a fixture for each. But FR4 is already strict (same content, parent equals start, chain closes), and FR7 already catches every failure. A closure in any other style either passes FR4 or gets FR7's route. No style-specific rule is needed.
   - Fix: write FR8 as "FR4 applies unchanged to every merge style; anything it refuses goes to FR7". Cut AC7 to one fast-forward fixture that verifies and one non-fast-forward fixture that refuses.
   - Trade-off: adopters whose trunk uses merge commits or host squashes get an owner waiver for every task instead of automatic verification. That is acceptable for CwF's single-developer, linear-history scope.
   - This narrows how the a-plan read "all our actual and potential users", which is owner-owned. Raise it with the owner as a decision; do not make the change silently.
   Grade: Simple, minor

4. **FR6 should name `checkpoints-branch-manager verify` as its home**
   FR6 adds an owner query ("is this task's closure verified"). NFR2 says there is no new owner command apart from FR7's. These two only agree if FR6 lives in an existing command. The a-plan already says "`verify` becomes a real check", and today `verify_checkpoints_branch` only runs `git log` on the branch.
   - Fix: state in FR6 that it extends `checkpoints-branch-manager verify` to take an optional task number, so the requirements do not leave the design room to add a separate command.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 4
summary: Smaller requirements available: check only the first commit's parent instead of searching history for a closure, reuse the existing owner waiver as the confirmation, fold merge-style rules into closure-check-or-refuse, extend the existing verify command
```