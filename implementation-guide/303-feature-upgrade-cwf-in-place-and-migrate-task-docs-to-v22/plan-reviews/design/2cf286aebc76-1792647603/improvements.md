<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 303
     Window start: 2cf286aebc767a6d4465a6a4e24f5e9c1a021476   Run key: 2cf286aebc76-1792647603
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Read in full: c-design-plan.md (the subject), a-task-plan.md and b-requirements-plan.md (both written), and the changeset `.out`. The changeset holds only b- and c- plan-file diffs, so there was no code for a changeset rubric to cover. I did not read the two `plan_source_history` artefacts because neither is needed for this lens. `#2` was not supplied (refused for its path shape), and nothing I assessed depended on it.

Checked against the codebase:
- `migrate-v2.1-to-v2.2` has `--exclude` (line 58).
- It reads only the committed tree at HEAD (`cat-file blob HEAD:…` and `ls-tree … HEAD`, lines 216 and 223). It does not read commit history.
- No v2.0-to-v2.1 converter ships. `migrate-v2.1-file-order` only swaps e/f, and `migrate-v1-to-v2.sh` is v1.0 to v2.0. So a scratch rename script for D3 is justified.
- The v2.0 file names are listed in `.cwf/lib/CWF/WorkflowFiles/V20.pm` (lines 36–43).

D2's single pass, D4 being built only if needed and on an existing owner-route helper, and D5's census being scratch-only are each already the smallest of the options I weighed. I have no findings on them.

**Finding 1 — D1 builds the fixture when real trees could be copied (R3).**
- **Where**: D1 "Fixture (FR2)", and "`build-fixture`" in Component Overview.
- **What is wrong**: the plan justifies the script by saying the trees should "carry the history and records a real install has". The migration does not read history; it reads only the tree at HEAD. The plan also hand-lays four of its five states anyway, so the script mostly adds a second way of writing the same files.
- **Simpler alternative**: copy one existing tree from this repository per FR2 state into the scratch repository and commit it once. D1 already does this for the v2.0 subtask (tree 1.1).
  - Finished v2.1 tree: plenty exist.
  - Judgement item: remove a `Template Version` line from a copy.
  - Between phases and part way through a phase: few real v2.1 trees are in these states (my status grep found one, 147), so edit the status line of a copy.
- **Trade-off**: copied trees are real content written by released tooling, so they match what installs actually hold. You lose a fixture built by v1.1.257's own commands. That has value only if v1.1.257 writes trees that differ from this repository's history, which nothing in the plan suggests. One open risk applies to both approaches: neither the plan nor I has checked that v1.1.257's validate accepts the fixture, and the plan's "if it does not, that is FR10" covers both.
- **Action**: replace `build-fixture` with a short copy list (state → source tree → edit). If you keep the script, give a reason that does not depend on git history.

**Outside my lens (for the reducer): the D3 rename map has a gap that would lose retrospectives.**
The v2.0 set includes `h-retrospective.md` (V20.pm line 43; for example, trees 10–16 have one), but D3's map has no `h-retrospective`→`j-retrospective` entry. If the script follows the map as written, every v2.0 retrospective keeps a name that `f-rollout`→`h-rollout` then collides with. Add the entry and rename `h-` before `f-`. Better still, take both name lists from `CWF::WorkflowFiles::V20` and the v2.1 set rather than typing the map by hand.

```cwf-review
state: findings
summary: the upgrade-test fixture script is unneeded because the migration reads only the committed tree, not history, so copying a few real task trees and editing two status lines covers every required state; separately, the v2.0 rename map omits h-retrospective, which collides with the rollout rename
```