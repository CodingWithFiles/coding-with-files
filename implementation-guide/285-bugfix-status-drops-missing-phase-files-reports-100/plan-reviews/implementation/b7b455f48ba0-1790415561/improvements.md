<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 285
     Plan revision: b7b455f48ba05b6a25d33a2b586380c0fd869ad9   Run key: b7b455f48ba0-1790415561
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 new copier test file: applied — extend `t/template-copier-symlink-refusal.t` (Step 9).
- 2 fixture must write Template Version: applied — `add_phase_set_record($dir, $version, @names)` writes both.

**Improvements review: implementation plan, Task 285, round 2**

**What I read.**
- Prior plan files: `a-task-plan.md` (Goal and Success Criteria, lines 12–59), `b-requirements-plan.md` (Goal through Acceptance Criteria, lines 12–366) and `c-design-plan.md` in full. I read a- and b- in part, and chose those sections using the heading map from `cwf-markdown-reader sections`.
- The prior-round report for this plan file (run key `5e7206b3bdb4-1790372795`). Its marker names the improvements lens. Its three findings are all applied in the current file:
  - `list_v21` now walks `layout->{files}` (Step 7).
  - TC-11 and TC-10 are handled in Step 6.
  - `statusaggregator.t` is listed under "Deliberately not changed".
- The design-phase report. Its marker also names the improvements lens. Both of its findings carried through:
  - The backfill records `compare()->{present}` (Step 11).
  - There is no `source` key.
- The worktree change record. It is the round-2 rewrite for the owner's scope widening, so I reviewed the current file directly. I did not read the committed-change artefact or the eight source-history artefacts: no finding here depends on file history.
- Of 25 cited sources, 17 were not supplied because of the path cap. I read the ones I needed from the tree myself.

**Code checked.**
- `TaskState.pm`: `_task_reference_set` (2914) and `_task_reference_locate` (3013, with its five call sites plus the one in `t/fence-converged-sites.t`). `$REF_SECTION_RE` is an alias of `WorkflowFiles::$TASK_REFERENCE_RE`, so moving the locator needs nothing new.
- `WorkflowFiles.pm`: `template_version` (511).
- `TaskLayout.pm`: `phase_names_union` (108), `resolve`, `compare`, `_carp_once`.
- `security-review-changeset`: `later_or_current_wf_files` (1029).
- `template-copier-v2.1`: `main` (845) and `compute_variables` (522).
- Tests: `t/lib/CWFTest/Fixtures.pm` `create_task_dir` (231), `t/template-copier-symlink-refusal.t`, `t/template-copier-baseline-default.t`.

**Premise.** The owner settled the scope: record at creation, backfill, and a one-off tool that is then deleted. Every production piece sits in the smallest home available:
- one reader beside `template_version`;
- the one locator moved, not copied;
- the record applied only in `resolve`;
- one integer appended after the existing early returns;
- the Step 8 sub gets simpler, not bigger;
- the backfill reuses `_task_reference_set` and `compare()`.

I have no premise finding.

1. **`t/template-copier-phase-set.t` should not be a new file. Extend `t/template-copier-symlink-refusal.t` instead (R3, minor).**
   - **Where:** Supporting Changes and Step 9, third bullet.
   - **What is wrong:** both FR8 cases need a synthetic repo with a live `.cwf` copy (so the edited pool template is used), task creation for a chosen type, and one refused template.
     - `t/template-copier-symlink-refusal.t` already has all of that, in file-local subs: `make_repo` (60), `create_task($repo, type => …)` (107) and `plant_entry` (133).
     - TC-1 (184–199) already creates a `feature` task with `c-` refused and asserts `c-` is not copied.
     - A new file would have to copy about 110 lines of those subs. `run_helper` is already copied across the six `template-copier-*.t` files, so this would add another copy.
   - **Do instead:**
     - Add one assertion to TC-1: the `Phase Set` line omits `c-design-plan.md` and equals the directory's phase files.
     - Add one subtest that loops `create_task` over the supported types and asserts that the record equals the directory's phase files and that `resolve` returns it.
   - **Trade-off:** the file's stated theme widens from "refusal" to "refusal, and what creation records". Its header comment needs one line saying so. That costs less than a fourth copy of the fixture subs, and less than a new file that must stay in step with them.

2. **`add_phase_set_record` must also write `**Template Version**`, or every recorded fixture is malformed (completeness).**
   - **Where:** Supporting Changes, the `t/lib/CWFTest/Fixtures.pm` bullet.
   - **What is wrong:** `create_task_dir` writes a Task Reference with only `Task ID` and `Branch` (Fixtures.pm 248–250), with no `**Template Version**`. c- D2's well-formed rule requires the carrying file's header version to equal the record's version, and Step 4 implements that ("header version equal"). A helper that writes only the `Phase Set` line would therefore produce a malformed record in every test. Those tests would fall back to the default and go green or red for the wrong reason.
   - **Do instead:** state in the bullet that the helper writes both lines, as `- **Template Version**: 2.1` and then `- **Phase Set**: …`. Alternatively, it can take the version as an argument, so that a version-disagreement malformed case (b- FR11 AC) is one call.
   - **Trade-off:** none. It is one extra line in a helper the plan already adds.

I also weighed two alternatives, and neither beats the plan:
- **Setting `$variables{phaseSet}` in `main` after `compute_variables`, instead of changing that sub's signature.** It is one line either way, and keeping every template variable in `compute_variables` is the existing pattern.
- **Dropping the backfill's separate "non-regular plan file" skip, since the reader already returns `malformed` for it.** FR12 requires that case to be reported under its own reason, and the reader cannot tell it apart, so the skip stays.

The rest of the plan is already the smaller option.

```cwf-review
state: findings
summary: the new template-copier phase-set test file would copy about 110 lines of fixture code that the existing symlink-refusal test already holds, including a refused-template case, so extend that file instead; the shared fixture that writes the phase-set record must also write the Template Version line, or every recorded fixture fails the version-agreement rule and is malformed
```