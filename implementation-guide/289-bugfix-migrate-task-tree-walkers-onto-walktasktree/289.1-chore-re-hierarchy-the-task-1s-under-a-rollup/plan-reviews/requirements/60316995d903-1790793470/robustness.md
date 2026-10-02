<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: requirements   Task: 289.1
     Plan revision: 60316995d90341d94e4c4e2812c524deaf721b76   Run key: 60316995d903-1790793470
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 AC5 too weak: applied — exact diff and count asserted.
- 2 no fallback for field edits: applied — FR2 fallback (same separate commit, listed in f-); header edits now planned anyway (owner).
- 3 AC3 covers 3 of 10 files: applied — all 10, recorded in g-.
- 4 AC1 depends on an unrecorded script: applied — rules stated in AC1; script source and output recorded in f-.
- 5 in-between state undescribed: applied — FR7; subtask stops at g- until the owner's refresh.
- 6 status listing untested: applied — AC4.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.1-chore-re-hierarchy-the-task-1s-under-a-rollup/b-requirements-plan.md` (requirements).

**What I checked:**
- The three source directories hold 10 tracked files and nothing untracked. No two of them share a blob, so rename pairing cannot cross over.
- The three commits cited in AC3 exist.
- Outside history, the only live file that references the old paths is `implementation-guide/phase-baseline.json`, which is what FR5 says.
- All the moved phase files are already Finished.
- The baseline never changes validate's exit status (`.cwf/scripts/cwf-manage:728-735`).
- How `update-phase-baseline` builds its output (`.cwf/lib/CWF/PhaseBaseline.pm:138-183`).

**Findings:**

1. **AC5 does not test what NFR4 and the parent AC9 promise.** `PhaseBaseline::update` does not rename the existing entries. It rebuilds the whole baseline from every warning live at run time (`compute` then `diff`, lines 163-167). That means the owner's refresh can quietly suppress warnings unrelated to the move, for example from the rollup, from a history check that now reads the moved tasks differently, or from other in-flight work on the branch. NFR4 says the refresh "only replaces which task paths… are keyed on", and the parent AC9 says it "hides the same warnings as before". AC5 only checks that no old path remains and nothing is stale. Fix: AC5 should require the refresh output to be exactly 5 `dropping:` lines and 5 `adding:` lines. Each pair should have the same kind and item and differ only by old path → new path. The baselined count in plain `validate` should also be the same before and after the move.

2. **FR2 has no plan for the case where the planning trial is wrong.** "Contents untouched" rests on a single scratch-clone trial. The parent FR9 allows field edits (such as `**Task**:`) where `validate` needs them. This plan rules them out but does not say what happens if `validate` is not OK at the move commit. Fix: state the fallback. That means making the parent's allowed field edits in a separate commit after the rename-only commit, listing them in f-, and applying AC2 to the rename commit only.

3. **AC3 checks less than FR3 requires.** FR3 covers every moved file (10 tracked files), and so does the parent AC9 ("each moved phase file"). AC3 checks only the three `a-plan.md` files. Fix: run `git log --follow` on all 10 files, state the count, and require each to reach the commit that first added it.

4. **AC1 depends on a scratch script that is not part of the plan.** `<scratch>/task-289/tree-check.pl` exists only in ephemeral scratch, and the plan never says what it checks. Whoever runs g-, or the owner later, cannot reproduce or review it, and "reports nothing" gives no evidence the check actually ran. Fix: state the check's rules in the AC (no sibling number duplicates, every number extends its parent's, across the whole tree). Also either record the script's content or command in f-, or name the committed check that does the same job once 289.2 lands.

5. **The state between the move and the refresh is not described.** Between the move commit and the owner's refresh, `validate` will print stale-baseline lines and the 5 warnings that are now unsuppressed. It still passes, because the baseline cannot change the exit status. The plan should say this output is expected, so no one mistakes it for a failure or edits `phase-baseline.json` by hand. It should also say that, until the owner has run the refresh, the subtask stops at g- and stays open.

6. **One part of the parent AC9 has no acceptance criterion here.** The parent requires `/cwf-status` to list `1-chore-rollup` with its three children, Finished. Here that exists only as NFR2 and no AC tests it. Fix: add it to AC4, and make AC4's "100%" explicitly cover the children as well as the rollup's own phases.

```cwf-review
state: findings
summary: the owner's baseline refresh rebuilds from every live warning, so it can suppress more than the five moved entries and the acceptance check would not notice; no fallback if validate needs field edits after all; history check covers 3 of the 10 moved files; tree check depends on an unrecorded scratch script
```