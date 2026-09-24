<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 282
     Review anchor: 00a1f556e1716147fa99c1174a82b9c917ed2405   Run key: 00a1f556e171-1790200543
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 dirname built by hand twice: applied — one `format_dirname` call in the new `settle_destination`, passed to `construct_destination`.
- 2 type regex only because of the check's position: applied — the destination check moved to `settle_destination`, run from `main` after `validate_task_type` and before any write; the extra regex and the two-branch message are gone.
- 3 aggregators read the reason string: applied — the shape you proposed (task-num → `resolve_num`, else `resolve_arg`).
- 4 repeated `@ARGV` scan: declined — see best-practice 2; `detect_version` taking `@ARGV` would still leave the two backends' copies.
- 5 third copy of the copy-live-.cwf fixture: declined for this task — the other two copies plant their own template trees around the copy, so a shared helper is not a mechanical lift; noted for the retrospective.
- 6 exit contract written three times: declined — `tools.md` is the helper contract doc and the preamble/skill are the procedures that act on it; each is where its reader looks.
- Asides: `task-workflow.d/create` usage line fixed; BACKLOG "Drop --destination from cwf-new-task SKILL example" retires at retrospective.

**Improvements review: Task 282, implementation-exec changeset**

I checked the production code diffs (TaskPath, VersionRouter, Validate::Config, cwf-manage, the template copier, both context-inheritance backends, both status aggregators, the trampolines, control, gate and hierarchy), the two new test files, and the doc and skill edits. I compared each against what already exists in `.cwf/lib`, `.cwf/scripts` and `t/lib`.

**Reuse that is already right:**
- `reason_class` replaces three per-caller regexes on the reason string.
- `obsolete_keys` follows the existing `CWF::Validate::Workflow::off_set_files` model and its `cwf-manage` log path.
- The copier now uses the existing `validate` and `format_branch`.
- Every backend now goes through `resolve_arg`.
- Deleting `Core.pm`, `template-copier-v2.0` and `t/templatecopier.t` removes parallel copies.

**Findings (advisory):**

1. **The copier builds the task directory name by hand twice.** `template-copier-v2.1:157` (`$want = "$params{task_num}-$params{task_type}-$slug"`, new) and `construct_destination` at `:248` both build it with string interpolation. `CWF::TaskPath::format_dirname` (`TaskPath.pm:727`) already does this, and `TaskPath.pm:500` calls it the module's single source of truth for that name; `task-workflow.d/delete:78` already uses it. The same diff imports `format_branch` from that module for the branch, so computing `$want` with `format_dirname` and passing it to `construct_destination` would leave one producer (R3).

2. **The new task-type regex exists only because of where the check sits.** The regex at `template-copier-v2.1:159` (`/\A[a-z][a-z0-9-]{0,31}\z/`) is the third copy in that file (`:287`, `:290`) and a fourth overall (`CWF/Backlog.pm:853`). It is there because the destination check runs in `parse_parameters`, before `validate_task_type` (`main`, `:815`). Moving the equality check into `main` just after `validate_task_type` keeps the refusal atomic, since nothing in between writes to disk. The type is then known to be well-formed, so the error message can always name the expected element and the two-branch message goes away (R3).

3. **The aggregators read the reason string directly, despite the new "one reader" rule.** `status-aggregator-v2.0:316` and `-v2.1:431` test `$err =~ /\Aambiguous\b/`. The same diff declares `reason_class` "the one reader" of the reason-token contract (`TaskPath.pm:607-611`), so this is a second reader. It also puts 15 identical lines in both files. A simpler shape needs no reason match: when `validate($task_id)` passes, use `resolve_num` (the pre-change path, and the listing filters by task-num anyway), and only call `resolve_arg` for other identifier forms (R2/R3).

4. **The same `@ARGV` scan repeats across four scripts.** `my ($id) = grep { !/\A-/ } @ARGV;` appears in both trampolines (`context-manager.d/inheritance`, `workflow-manager.d/status`), both context-inheritance backends and the `VersionRouter` POD. Letting `detect_version` take `@ARGV` and select the first non-dash argument itself would make each trampoline a single call. Minor.

5. **A test fixture now has its third copy.** `make_repo` in the new `t/template-copier-branch.t:30-40` copies the live `.cwf` tree and config and chmods it. That is now the third copy of the same fixture (`t/template-copier-symlink-refusal.t:60-71`, `t/template-copier-standing-requirements.t:59`), which meets the Rule of Three: lift it into `t/lib/CWFTest/Fixtures.pm`. The fork/exec run helpers are not flagged, because per-file run helpers are the pattern across 40-plus test files.

6. **The exit-code contract for `context-manager inheritance` is written out three times.** The three outcomes (0 map / 3 top-level / else failure) appear in `.cwf/docs/context/tools.md:619-623`, `workflow-preamble.md` Step 2 and `cwf-new-subtask/SKILL.md:231`. `tools.md` could link to the preamble instead of restating it (R2, drift risk).

**Asides (outside this lens):**
- `.cwf/scripts/command-helpers/task-workflow.d/create:5` still shows `--destination=PATH` in its usage line as if it were required; the sweep missed it.
- The BACKLOG entry "Drop --destination from cwf-new-task SKILL example" (`BACKLOG.md:1386`) is delivered by this change and can be retired at retrospective.
- Removing `--destination` from the copier entirely would be a scope change for the owner to decide: no production caller still uses it, but tests use it to write into temp directories.

```cwf-review
state: findings
summary: the copier builds the task directory name by hand twice where format_dirname exists and adds a type-shape regex only because its destination check runs before task-type validation; the status aggregators match 'ambiguous' on the reason string, bypassing reason_class; a third copy of the copy-live-.cwf test fixture should move into CWFTest::Fixtures
```