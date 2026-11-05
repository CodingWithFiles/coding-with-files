<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 303.4
     Window start: a198fe63c830319b38ecbd58864dd9faa7eeeede   Run key: a198fe63c830-1793034335
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — FR4 cites parent FR8/FR9 as written, waiver and its limits included
- robustness-2: applied — FR4 allows a review actually run here, recorded as a new round dated when it ran; it never reads as the historical round
- robustness-3: applied — FR1's list is fixed at `a198fe63` and FR1 also covers every other task directory; decisions live outside the generated file; AC2 checks commit order
- robustness-4: applied — AC1 requires validate at every commit, recorded per commit in f-
- robustness-5: applied — NFR5 says a step is undone by reverting its commits newest first; parent NFR5's re-run recovery applies by citation

**Robustness review: 303.4 b-requirements-plan.md**

I read the plan, parent 303's b- (FR6–FR12, NFR5, AC2–AC4), `open-task-dirs.md`, the changeset, and how `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` handles `reason:` lines. FR3's record location holds up: reasons are carried per item ID and kept for items that are no longer found. I found five problems.

1. **The abandoned-task waiver is ruled out by FR4 (FR4, AC3).** Parent FR8 lets an owner waiver be added to a `Cancelled` phase when the closure gate or validate refuses it. Parent FR9 lists "any waiver" as a format line. 303.4 FR4 lists the format lines, and its exception names only "`Cancelled` with parent FR8's note". AC3 does the same. So under this plan the waiver line fails AC3, and the route the parent approved for abandoned tasks is blocked.
   FR4 also drops parent FR8's limits on any gate change: the waiver is accepted only for a `Cancelled` phase, it clears only the evidence-free refusal, and there are negative tests for `Finished`, open and halted phases. NFR3's general "carries tests" does not cover these.
   Fix: add "and any owner waiver FR8 allows" to FR4's format-line list and to AC3's exception. State that any gate change follows parent FR8's limits and negative tests.

2. **FR4 forbids the only route for `round-end-unusable` (FR4, Constraints).** The Constraints say this class (138 items) can be cleared only by re-running the review step. FR4 says no phase may read "more reviewed … than before", and a real re-review does exactly that. So this class has no allowed route except an exception, which changes parent 303's success criteria. That is a silent narrowing of the options.
   Fix: say in FR4 whether a review actually run in this subtask is allowed, and if so how it is recorded: dated now, against the tree it actually reviewed, and never presented as the historical round. Otherwise state plainly that re-review is excluded, so the owner's FR2 decision for this class is made knowing that.

3. **`open-task-dirs.md` is both generated output and the decision record (FR1, FR2, AC1, AC2).** `format-census.pl` generates the file. FR2 and AC2 then use it to hold the owner's decisions and the abandoned-task list. The a- plan re-runs the census before each class, so a regeneration can wipe the recorded decisions. It also shrinks the list FR1 uses as its scope as directories migrate.
   AC1 also checks "every task directory", which is wider than FR1's "every directory listed".
   Fix:
   - Fix FR1's scope to the list as committed at `a198fe63`, or to every task directory, matching AC1.
   - Require that the recorded decisions survive a census re-run, either in their own section the generator keeps or in a separate file.
   - Have AC2 check this against commit order, not just the current contents of the file.

4. **No AC checks validate after every commit (NFR5, AC1).** NFR5 requires `cwf-manage validate` to pass after every commit. AC1 only checks the end state. Parent AC2 said "at every commit this task makes", and that wording was dropped here.
   Fix: add "at every commit this subtask makes" to AC1, and name the evidence, e.g. a per-commit validate log in f-/g-.

5. **NFR5's undo and recovery wording is wrong for paired commits (NFR5).** "Each commit can be undone by reverting it" is false for a judgement + mechanical pair. Reverting the judgement commit alone changes phase files after the migration record was written, and validate then rejects the record. The plan's own Constraints state that rule.
   Parent NFR5's "an interrupted run is recovered by re-running it, with no hand repair" was also dropped. An interrupted `--write` therefore has no stated recovery.
   Fix: say "each step (a judgement + mechanical pair, or a single hand commit) is undone by reverting its commits, newest first". Restore the re-run recovery requirement.

```cwf-review
state: findings
summary: the abandoned-task owner waiver is not an allowed format line; the no-more-reviewed rule blocks re-review, the only route for round-end-unusable; the census can overwrite the owner-decision record; per-commit validate has no acceptance check; revert and interrupted-run recovery are wrong for paired commits
```