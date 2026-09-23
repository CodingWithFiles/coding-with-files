<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 280
     Plan revision: c1dfc529fd16ab781435e9dbec9b6fc2c97e09a4   Run key: c1dfc529fd16-1790107204
     Over cap: n/a
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 Fourth inline Baseline Commit regex: applied, with the misalignment reviewer's variant — `TaskState::baseline_get` built on `find_field_line` (your suggested reader) so the key has one definition; migrating the three existing callers recorded as a BACKLOG entry.
- 2 Reuse shared fixtures: applied — `CWFTest::Fixtures::create_git_repo`/`create_task_dir`.
- 3 templatecopier.t entry / manual grep: applied — conditional entry dropped; one repeatable assertion in an existing pool-copying test, file fixed in e-.

**Improvements review: Task 280, `d-implementation-plan.md` (implementation)**

**What I read**
- The plan and all three prior files (`a-task-plan.md`, `b-requirements-plan.md`, `c-design-plan.md`), each in full.
- The previous lens review (`plan-reviews/design/60be634d5714-1790106519/improvements.md`), in full. Its marker names the improvements reviewer, so I used it.
  - It made four findings: the interval-subtraction routine was surplus, the report duplicated phase states as flags, one count was never printed, and the retrospective stated the total twice.
  - All four were applied, and this plan still reflects them: it has only merge, clip and total-length interval functions, no flags, `unknown_stems` is on the diagnostics line, and the Duration line points to the table. I am not raising any of them again.
- This is the first round on this file, and `plan_change_worktree` was not supplied because the file is untracked.
- 6 of the 8 source-history artefacts were supplied. I did not read them, because none of my findings depends on history.

**What I checked in the codebase**
- `TaskLayout::index_of`, `resolve` and `clamp_name`, and `WorkflowFiles::phase_letter_of` all exist, so the stem-to-phase reuse holds.
- No test in `t/*.t` pins `Original Estimate`, `Time and Effort` or `X days`, and no code under `.cwf/lib` or `.cwf/scripts` reads the Effort or Duration fields.
- `t/lib/CWFTest/Fixtures.pm` provides `create_git_repo`, `create_task_dir` and `create_config`.
- `**Baseline Commit**` is already parsed by three separate inline regexes: `task-workflow.d/delete:196`, `security-review-changeset:1558` and `alignment-resolve:636`. `TaskState.pm:610-612` records this as a known defect.
- `MarkdownParser::find_field_line` together with `$CWF::WorkflowFiles::TASK_REFERENCE_RE` is the existing section-scoped field reader that `anchor_get` is built on.

**Premise**
- The split into a library plus a thin helper, and the file set, follow the design that has already been reviewed. No step should be removed outright.

**Findings**

1. **Step 6 would add a fourth inline `Baseline Commit` parser (R3). Location: Step 6, "baseline from the a-plan's `**Baseline Commit**`".**
   - The plan names no reader, so the natural way to write it is a fourth copy of the regex that `TaskState.pm:610-612` already calls a defect.
   - **Action:** name `CWF::MarkdownParser::find_field_line($a_plan, $CWF::WorkflowFiles::TASK_REFERENCE_RE, qr/^- \*\*Baseline Commit\*\*:\s*([0-9a-f]{40})\s*$/)`. It is fence-aware and section-scoped, and needs no new code or hash refresh.
   - Rejected alternative: add a `baseline_get` to `TaskState` and move the other three readers onto it. That is the better cleanup, but it widens scope into three unrelated helpers.

2. **Step 6 tests should reuse the shared fixtures (R3). Location: Step 6, "fixture git repo with a task directory".**
   - `CWFTest::Fixtures::create_git_repo` and `create_task_dir` already build a local-config repo and a v2.1 task directory, and about ten test files use them.
   - **Action:** build on those, and add only what they lack: checkpoint commits with `GIT_AUTHOR_DATE` set, and an a-plan `Baseline Commit` line.
   - Trade-off: none. A hand-rolled repo setup is more code and would drift from the shared helper.

3. **The `t/templatecopier.t` entry, and its "extend if it pins changed text" check, has nothing to act on. Location: Supporting Changes, and Step 7.**
   - Grep shows that no test pins the estimate or Time and Effort text.
   - The entry also says "check in S5", but templates are Step 7.
   - The manual grep of a throwaway task for `days` would also leave the FR1/FR2 acceptance criteria unrepeatable.
   - **Action:**
     - Drop the conditional entry.
     - Replace the manual grep with one assertion in an existing template-copier test that already copies the real pool into a tempdir (the pattern in `t/template-copier-standing-requirements.t`). The assertion checks that the new `a-` and `j-` files contain no `days` effort or duration prompt and do contain the hours block.
     - Leave where that test is specified to `e-`.

Otherwise the plan is proportionate for this lens.

```cwf-review
state: findings
summary: the helper would add a fourth hand-written Baseline Commit regex where the existing section-scoped field reader already serves; helper tests should reuse the shared fixture repo and task-dir builders; the template-copier test entry has nothing to extend and a manual grep stands in for a repeatable acceptance test
```