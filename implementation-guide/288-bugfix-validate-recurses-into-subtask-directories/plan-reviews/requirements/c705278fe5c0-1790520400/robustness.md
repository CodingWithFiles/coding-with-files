<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: requirements   Task: 288
     Plan revision: c705278fe5c049f70f2ff1a48303127f20853d78   Run key: c705278fe5c0-1790520400
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- "Still listed as unchecked" is false for a listable-but-unsearchable parseable top-level dir: applied. AC4 now requires `off_set_scan()` output identical to the pre-fix output (FR4), not a specific unchecked state.
- A symlinked implementation-guide/ turns red: applied, with the author's choice flagged for owner review. FR6 has Workflow resolve the root link to its real path before walking. This keeps today's behaviour, with containment below the resolved root. AC12 now uses an unreadable or unsearchable root as its failure example, and asserts that a symlinked root validates cleanly.
- Top-level files checked twice: applied. FR1 says exactly once, the loop owns top-level files, and AC13 tests it.
- "two decisions" wording: applied.

Robustness review, requirements plan, Task 288, round 3. The plan is at `/home/matt/repo/coding-with-files/implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/b-requirements-plan.md`.

**What I checked.** I read the current plan, last round's robustness report and the worktree diff. The diff adds Scope Decision 3 (unreadable top-level directories are reported), widens FR3 and AC4 to the top level, and changes AC12's example to a symlinked `implementation-guide/`. I checked these against `.cwf/lib/CWF/Validate/Workflow.pm` (`validate`, lines 74-106) and `.cwf/lib/CWF/TaskLayout.pm` (`resolve`, `plan_file_of`, `compare`). I did not need the plan-source histories. They are last round's review reports, and I checked the substance against the current file.

**Last round's findings.** All four were applied, and the fixes hold in the current file:
- FR6 and AC12 stop walker errors from escaping `validate`.
- AC4 asserts the `WORKFLOW` category.
- FR5(a) says a rejected directory is not descended into.
- FR3 and NFR4 cover the placeholder and `clamp_task_path`.

The new top-level scope brings three problems.

1. **AC4's "`off_set_scan()` still lists them as unchecked" is false today for a listable-but-unsearchable top-level directory with a parseable name. So AC4 and FR4 cannot both hold.**
   - That directory passes the `opendir` at Workflow.pm:93, so line 93 does not mark it unchecked.
   - In `_collect_off_set`, `compare()` calls `resolve()`. `plan_file_of` uses `lstat`, which fails without search permission, so there is no carrier. The type then comes from the directory name, so `determined => 1`.
   - `compare()` itself reaches `opendir`/`readdir` successfully and returns `determined => 1` with every file listed as `absent`. Workflow.pm:140 therefore never adds the directory to `unchecked`.
   - Only the unreadable case and the unparseable-name cases are unchecked today. FR4 requires `off_set_scan()` output to stay identical, so an implementation cannot make AC4's sub-clause true without breaking FR4.
   - Fix: reword the AC4 clause to "`off_set_scan()` output for them is unchanged from before the fix", or name which cases are unchecked. Pin that behaviour in AC6.

2. **A symlinked `implementation-guide/` changes from validated to a red error. The plan does not record this change.**
   - Today `-d` and `opendir` (Workflow.pm:83-85) follow the link, and the tree is validated normally.
   - AC12 now uses that setup as its example of a walk start that fails, which produces a `WORKFLOW` violation and a non-zero exit.
   - FR4's unchanged top-level loop would still follow the link and check the top-level files. So such a project gets a permanently red `validate` while its files are still being checked.
   - FR6 also tolerates a symlinked top-level *task* directory as a known limit, yet treats a symlinked root as an error. That inconsistency is not explained.
   - Fix: either list the symlinked-root case under NFR4 as an intended tightening, with the reason, or give it FR6's tolerance. In either case, keep a start that genuinely fails (unreadable, or listable-but-unsearchable) as AC12's example.

3. **Nothing requires each top-level phase file to be checked exactly once.**
   - Scope Decision 3 says one walk from `implementation-guide/` reaches the top level. FR5(a) yields every admitted directory with its files, and the top-level directories are admitted.
   - FR4 keeps the existing top-level loop, which already calls `_check_file` on those files (Workflow.pm:97-100).
   - If both passes check the files, each top-level Status defect is reported twice. AC1 counts only subtask files, and AC7 runs on a green repository, so no AC would catch the duplicate.
   - Fix: say in FR1 (or in a new clause) which pass checks top-level phase files. Add an AC that a top-level phase file missing Status produces exactly one `WORKFLOW` violation.

Minor: the Scope Decision still opens with "two decisions" but now lists three.

Otherwise the plan is sound for robustness. As noted last round, the permission-based ACs (AC4, AC9, AC10) need the existing skip-when-running-as-root pattern.

```cwf-review
state: findings
summary: a "still listed as unchecked" criterion for listable-but-unsearchable top-level task dirs is false today and conflicts with keeping off-set output identical; a symlinked implementation-guide/ turns from validated into a permanently red error, not recorded as intended; nothing stops top-level phase files being Status-checked twice by the old loop and the new walk
```