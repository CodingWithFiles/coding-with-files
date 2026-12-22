<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 333
     Window start: 5485c8cf689593bb23a880e0eb8f20609f88fead   Run key: 5485c8cf6895-1797934088
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: no — the findings are edge cases of the round-2 definition, not a new class from its fixes; reversal: none
- robustness-1: applied — important; the commit-time judgement must use the parents the new commit will have (HEAD's parent under --amend), with ACs for a seal reworded into a checkpoint subject and for every FR1-accepted case reading closed under FR6; made after the checkpoint commit, reviewed at c- (Correct)
- robustness-2: applied — minor; FR4 refuses only a change to a format whose reviewed phases keep no rounds, an unrecognised one, or removal; AC for a newer reviewed format (Correct)
- robustness-3: applied — minor; a subject naming a task with no directory in HEAD or the commit is out of scope unless it has the squash shape; AC added (Correct)

Robustness review of `./implementation-guide/333-bugfix-closure-gate-bypassed-without-checkpoint-commit/b-requirements-plan.md` (requirements, fix round).

**What I checked**
- The plan as it stands now.
- The changeset, which is a b- diff only.
- The previous robustness report. All four findings are applied in the current file:
  - A close is now the checkpoint subject, and the b- flow AC is under FR5.
  - The squash is defined by its tree shape and judged with its message.
  - When scope cannot be decided, the commit counts as in scope.
  - FR6 runs every check against the records as the commit holds them.
- `.cwf/lib/CWF/Seal.pm`: `phase_closed`, `_closed_by_squash`, `changed_since`, `closure`/`_closure`.
- The callers of `phase_closed`. There are only two, each making one call, so NFR1's "one gate run" bound for `control` holds.
- Which code writes `Template Version` or removes directories.
- `changed_since` takes the union of the working-tree and index diffs. So a change staged and then reverted in the working tree is still caught, and FR2 does not need to cover the work itself.
- I did not need the source-history artefacts.

**Conclusion:** the earlier gaps are closed. Three edge cases remain. One is important: an `--amend` can reword a seal into a checkpoint commit. The other two are minor.

## Findings

1. **Under `--amend`, the commit-time gate sees history that still contains the commit being replaced. So rewording a seal into a checkpoint subject is accepted, and FR6 then reads the phase as not closed.**
   - **What is wrong:** during `git commit --amend`, HEAD is still the commit being amended. The gate reads seals and records from HEAD's history, so it counts that commit's seal. Example: `git commit --amend -m "Task 333: Complete b phase"` on a review seal.
     - The tree equals the seal's tree, so FR1 accepts the commit.
     - The new commit replaces the seal, so its parent is the "work under review" commit.
     - At the new commit, the tip seal is the earlier one, and the work has changed since it. FR6 therefore reads b- as not closed.
     - The commit-time check and the closed reading now disagree, which NFR3 forbids.
     - The phase was closed at commit time on a seal that history no longer contains.
     - FR1's only amend AC covers amending to add work, which the HEAD-based view already catches.
   - **Where:** FR1 (amend), NFR3.
   - **What to do:**
     - Require the commit-time judgement to use the parents the new commit will have (HEAD's parent under `--amend`), not HEAD.
     - Add an AC: a review seal or work commit amended into a checkpoint subject is refused unless FR6 would read the result as closed.
     - More generally, add an AC that every FR1-accepted case reads as closed under FR6.

   Grade: Correct, important

2. **FR4 refuses any change to `Template Version`, which would also block a future upgrade beyond v2.2. FR7 then leaves no CwF route past it.**
   - **What is wrong:** FR4 refuses any commit that "changes or removes" a v2.2 task's `Template Version`. Format migrations already rewrite that header (`.cwf/scripts/migrations/migrate-v2.1-to-v2.2`). A later migration from v2.2 would be refused, and FR7 rules out any CwF override, so the only route would be `--no-verify`.
   - **Where:** FR4, FR7.
   - **What to do:** refuse only a change to a format whose phases close without review (older than v2.2, or unrecognised), or removal of the header. Add an AC that a move to a newer reviewed format is accepted.

   Grade: Correct, minor

3. **NFR4 puts any `Task <num>:` subject in scope. A number with no task directory cannot be shown "not v2.2", so the commit is refused.**
   - **What is wrong:** a commit leaves scope only when HEAD and the commit both show the task is not v2.2. A failure to decide counts as in scope, and a failure in the check refuses it. Two cases hit this:
     - A downstream repository whose own commit subjects happen to use the `Task 5: …` shape.
     - A subject naming a task number with no directory in either tree.
     In both, the format cannot be judged, so the commit is refused, although nothing reviewed can close in it. That contradicts NFR4's own aim that commits outside scope are never refused.
   - **Where:** NFR4.
   - **What to do:** state that a subject naming a task with no directory in either HEAD or the commit is out of scope, unless the commit has the squash shape. Add an AC: such a commit passes.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
security: 1
summary: under git commit --amend the commit-time gate still counts the commit being replaced, so rewording a review seal into a checkpoint subject is accepted yet then reads not closed; the header-change ban also blocks future format upgrades, and a Task-number subject with no task directory is refused as undecidable
```