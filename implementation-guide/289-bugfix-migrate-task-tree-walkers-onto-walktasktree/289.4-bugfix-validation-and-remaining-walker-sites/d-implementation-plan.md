# validation and remaining walker sites - Implementation Plan
**Task**: 289.4 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.4-validation-and-remaining-walker-sites
- **Template Version**: 2.1
- **Review Anchor**: 6ff3ad0093573df4078dbe30059036bba95f1309
- **Reviewers launched**: security,robustness,improvements,misalignment,best-practice

## Goal
Implement validation and remaining walker sites following the approved design and requirements.

Ten commits: guards first, then one site per commit, each fail-first, then the guard
row and the close.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Refinement of the design
- **`report_label`, not `task_label`.** `CWF::TaskLayout` already has a private
  `_task_label` (`TaskLayout.pm:667`, "task N: " for a diagnostic). A public
  `task_label` beside it would be two functions one underscore apart doing different
  things. The moved function (c- S4) is named `report_label`. Nothing else changes.
- **`phase_files` lists once, before the layout is trusted** (refines c- S8, from the
  robustness review). `next_wf_file` calls `TaskLayout::resolve` before it lists, and
  on an unreadable directory `resolve` silently falls back (no record seen, version
  2.0), so the operator would read "not a phase of this task type" rather than
  "unreadable". So `phase_files($dir)` returns every `*.md` (through `list_md_files`,
  trapped) or `(undef, $reason)`, and each caller lists **first**, then filters by
  letter. In `next_wf_file`, the listing comes before `resolve`.
- **`resolve`'s silent fallback is recorded in BACKLOG**, not fixed here: it is a
  missing-versus-unreadable site outside the parent's 289.4 mapping.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskPath.pm`: export `resolve_task_root` (S1).
- `.cwf/lib/CWF/TaskLayout.pm`: `report_label` moved in from Workflow (S4);
  `compare`: the `-d` removed, `opendir` and per-name `lstat` branch on the errno
  (S5).
- `.cwf/lib/CWF/Validate/Workflow.pm`: one walk from the resolved root, two passes,
  the non-directory root, `%SCAN` from the walk (S1, S2); `_label` removed.
- `.cwf/lib/CWF/Validate/Consistency.pm`: on the walker, silent on unreadable,
  clamped violations, the pairing recorded in its header and POD (S3, S4).
- `.cwf/scripts/cwf-manage`: the Consistency trap and its synthetic violation removed
  (S3).
- `.cwf/lib/CWF/PhaseSetHistory.pm`: `:111` and `:167` (S5).
- `.cwf/scripts/migrations/record-phase-sets`: `:74` (S5).
- `.cwf/lib/CWF/TaskContextInference.pm`: the three `-d`s, `list_md_files` in
  `_infer_workflow_step`, the `lstat` mtime scan, the shared warning set, output
  clamps (S5, S6).
- `.cwf/lib/CWF/Backlog.pm`: `resolve_task_title_from_dir` through `resolve_num` and
  `is_supported_type`; the refusal names the directory clamped (S7).
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit`: `phase_files` through
  `list_md_files`, both callers, `phase_files_problem` through `diag_path` (S8).
- `.cwf/lib/CWF/Validate/PerlConventions.pm`: row 8; row 6's `expected` and fix text;
  the header's rule map (S9).

### Supporting Changes
- `docs/conventions/perl.md`: `:56`, `:70-77`, `:83-84`, and the row-8 note (S9).
- Comments naming deleted code: `backlog-manager:507` (`_scan_task_dirs`),
  `template-copier-v2.1:323` and `t/backlog-manager.t:723` (`_load_supported_types`),
  `t/checkpoint-anchor.t:1457-1471` (`phase_files`' `opendir`).
- `t/taskpath.t:1221-1232`: 289.2's error-propagation guards that call
  `Consistency::_collect_nodes` and `Workflow::_walk_subtasks` directly (Steps 3, 4).
- `t/lib/CWFTest/StatusTree.pm`: its `build_valid`/`mk_task` build the fixture trees
  (Step 1); no second builder.
- `t/lib/CWFTest/Fixtures.pm`: `repo_with` and `validate_repo` move in from
  `t/broken-tree-entry-points.t` (Step 1), which then imports them.
- `.cwf/security/script-hashes.json`: `sha256` refreshed in the same commit as each
  tracked file it changes. Lib `.pm` files have no `permissions` key; a script's
  recorded mode is restored after editing.
- Tests: `t/validate-workflow.t`, `t/validate-consistency.t`,
  `t/validate-walker.t` (new: AC1 end to end, AC11 literals), `t/taskpath.t`,
  `t/tasklayout.t`, `t/phase-set-history.t`, `t/record-phase-sets.t`,
  `t/taskcontextinference.t`, `t/backlog-bootstrap-changelog.t`,
  `t/checkpoint-commit-staging.t`, `t/validate-perl-conventions.t`;
  `t/data/validate-walker/golden.json` (new).

- **Deletes**: _scan_task_dirs, _load_supported_types, _collect_nodes

## Implementation Steps
Every fail-first case is run red on the unchanged code, and the red is recorded in f-
with its reason. Permission cases skip unless `permissions_enforced()` and restore
modes with `mode_guard`. Each step ends with `prove -r t/` green, `cwf-manage
validate` OK, and one commit.

### Step 1: Guards, green on the unchanged code (commit 1)
- [ ] Move `repo_with` and `validate_repo` from `t/broken-tree-entry-points.t` into
      `CWFTest::Fixtures`; that file imports them, unchanged otherwise.
- [ ] `t/validate-walker.t`, **AC11 (FR11)** literals:
  - fixture trees built with `CWFTest::StatusTree::build_valid` and `mk_task` (v2.1):
    `valid` (tasks `1`, `2`, `10`, a subtask `2.1` and `2.1.1`, configured Status
    values), plus `valid` with each of: a `9x-junk/9x.1-y` digit-led non-task directory
    (TC-V3's shape); a missing `## Status` at depth 1 and depth 2; an invalid Status;
    an off-set phase file; an unrecorded phase set;
  - for each tree, two layers:
    - the library layer: the violation lists of `Consistency::validate` and
      `Workflow::validate`, `off_set_files`, `off_set_scan`, `unrecorded_count` and
      `malformed_type_headers`, serialised canonically;
    - the command layer: `cwf-manage validate --verbose` stdout, stderr and exit code
      in a temp repo from `validate_repo`, because Step 4 edits `cwf-manage`'s own
      rendering path;
  - the temp path is substituted in both;
  - captured **once** from the unchanged code into
    `t/data/validate-walker/golden.json` by a scratch script, never re-captured. A
    later change to a literal is a deviation recorded in f-.
  - **Not in the literals**: a tree carrying a Consistency violation. Its `file` and
    `fix` change by design (c- S4); Step 4 asserts the new form.
- [ ] `t/taskcontextinference.t`, **AC11**: `format_output` literals (plain and
      verbose) for a conclusive and an inconclusive context with safe values.
- [ ] **AC4 (FR4)**: `t/broken-tree-entry-points.t`'s tampered-hash `validate` case
      already exists (289.2). It is named in g- and re-run each step.
- [ ] **AC3 (FR3)**: TC-V3 and TC-V4 already exist; they run unchanged throughout.
- [ ] Commit.

### Step 2: `resolve_task_root` and `report_label` (commit 2)
- [ ] Red: `t/taskpath.t` imports `resolve_task_root` (fails at the import); cases:
      absent → `undef`; a file → `undef`; a symlinked root → the real path; a dangling
      link → prefixed croak; a `000` ancestor → prefixed croak.
- [ ] Red: `t/tasklayout.t` imports `report_label`; cases: a clean task path, a path
      with a file, a withheld segment carrying the parsed numbers, a withheld file.
- [ ] Export `resolve_task_root` (the existing `_resolve_root`, renamed callers kept);
      move `_label` to `CWF::TaskLayout::report_label`; Workflow calls it. Hash refresh
      `TaskPath.pm`, `TaskLayout.pm`, `Workflow.pm`. Step 1's literals unchanged.

### Step 3: `Validate::Workflow` on one walk (commit 3)
- [ ] Red, `t/validate-workflow.t`:
  - **AC2 (FR2)**: a top-level `a-task-plan.md` symlinked to a file with an invalid
    Status: no `**Status**` violation for it. (The subtask case is a guard.)
- [ ] Guards, green before and after:
  - a task root that is a file, and a root symlinked to a file: one `**Readable**`
    violation for the root;
  - a `000` and an `r--` root: one violation, `off_set_scan->{listed}` is 0;
  - an unreadable depth-1 directory appears in `off_set_scan->{dirs}` and
    `{unchecked}`.
- [ ] `t/taskpath.t:1231`'s Workflow propagation guard is re-pointed at the new walk
      (an injected non-prefixed error still propagates). Recorded in f-.
- [ ] Delete the loop; one walk, two passes (c- S2); the trap kept; the root via
      `resolve_task_root` plus the `lstat` (S1). Hash refresh. Literals unchanged.

### Step 4: `Validate::Consistency` on the walker; `cwf-manage`'s trap (commit 4)
- [ ] Red:
  - **AC1 (FR1)**, `t/validate-walker.t`, end to end through `cwf-manage validate` in
    a temp repo from `validate_repo`: a `000` and an `r--` subtask, top-level task and
    root: exactly one `**Readable**` violation for it, exit 1. A directory named with
    an ESC byte: one violation, withheld, no 0x1B. An unreadable directory under
    `8x-junk/`: exactly one.
  - **AC2 (FR2), Consistency's half**: a top-level `a-task-plan.md` symlinked to a
    file whose `**Task**` does not match: no Consistency violation for it.
  - **AC5 (FR5)**, `t/validate-consistency.t`: ESC in a `**Task**` value, a
    `**Branch**` value (with a current branch, so the branch pass fires) and a
    directory slug: no 0x1B in any field; `file` and `fix` carry no absolute path; the
    `**Task**` violation's `file` is `report_label`'s form.
  - **Pairing**: an unreadable root through `cwf-manage validate`: exit 1, and the one
    violation is WORKFLOW's.
- [ ] Rewrite `t/validate-consistency.t` TC-20/21, which assert the old behaviour
      (Consistency's own violation, a fatal root): Consistency returns no `**Readable**`
      violation and does not croak. b- AC3 names this exemption (FR1).
- [ ] `t/taskpath.t:1221-1224` (the per-task trap calling `_collect_nodes`) is
      deleted: on the walker the rethrow is `_descend`'s, which `:1205-1210` already
      pins. `:1226-1227` (the top-level trap) is re-pointed at Consistency's single
      walk call. Recorded in f-.
- [ ] Implement (S3, S4); delete `cwf-manage:706-729`'s trap. Hash refresh
      `Consistency.pm`, `cwf-manage` (mode restored). Literals unchanged.

### Step 5: The `-d` pre-gates (commit 5)
- [ ] Red, **AC8 (FR8)**, each under a `000` ancestor and an `r--` ancestor:
  - `PhaseSetHistory::check` with `base` under the ancestor: `tree-unreadable`, not
    `no-task-base` (`t/phase-set-history.t`); `$git_root` under it: `tree-unreadable`;
  - `TaskLayout::compare`: the "cannot read" carp, not "missing"; and an `r--` task
    directory itself: `determined => 0` with the "cannot read" carp, not every file
    `absent` (`t/tasklayout.t`). The fixture is a `feature` task: `compare` calls
    `resolve` first, which on an unreadable directory falls back to the v2.0 set, so a
    type without one would stop at "undeterminable" before the branch under test;
  - `record-phase-sets --base-dir=<under the ancestor>`: exit 3, "cannot read the task
    root", no raw control byte (`t/record-phase-sets.t`).
- [ ] Guards: an absent base → `no-task-base`; an absent `--base-dir` → today's
      message and exit 1; a `$git_root` that is a file, and one under a file
      (ENOTDIR) → `git-unavailable`, not `tree-unreadable`.
- [ ] Implement (S5). Hash refresh `PhaseSetHistory.pm`, `TaskLayout.pm`,
      `record-phase-sets` (mode restored).

### Step 6: Task inference (commit 6)
- [ ] Red, `t/taskcontextinference.t`:
  - **AC6 (FR6)**: `format_output` with a slug and a step carrying an ESC byte,
    conclusive and inconclusive, plain and verbose: no 0x1B, `(withheld)` instead;
  - **AC2 (FR2)**: a task directory holding a symlink whose target's mtime is newest:
    `_get_dir_max_mtime` returns the newest regular file's mtime;
  - **AC8**: `_get_dir_max_mtime` and `_infer_workflow_step` on a `000` directory and
    on an `r--` directory: the no-answer value plus one warning naming the directory,
    and only one across both functions. The same for a `000` directory whose name
    carries an ESC byte: no 0x1B in the warning.
- [ ] Implement (S5, S6). Hash refresh `TaskContextInference.pm`. Step 1's
      `format_output` literals unchanged.

### Step 7: The BACKLOG title lookup (commit 7)
- [ ] Red, `t/backlog-bootstrap-changelog.t`, **AC7 (FR7)**:
  - an unreadable `implementation-guide/`: dies "cannot read the task tree", no raw
    control byte, BACKLOG and CHANGELOG unchanged;
  - one matching directory whose slug carries an ESC byte: the refusal has no 0x1B and
    names the directory as `(withheld)`.
- [ ] Rewrite TC-AC5c (three `1-…` siblings, one with an ESC byte in its slug): it is
      now a broken tree, so the run exits 65 with the banner, no 0x1B on stderr, and
      changes nothing. Recorded in f- (S7).
- [ ] Implement (S7); delete `_scan_task_dirs` and `_load_supported_types`; fix the
      three comments that name them. Hash refresh `Backlog.pm`, `template-copier-v2.1`
      (mode restored), `backlog-manager` (mode restored).

### Step 8: `cwf-checkpoint-commit` (commit 8)
- [ ] Red, `t/checkpoint-commit-staging.t`, **AC9 (FR9)**:
  - task-id by number, phase `a` (ungated), task directory `000`: exit non-zero,
    "cannot read task directory", `HEAD` and the index unchanged. Recorded red on the
    unchanged code (today: "found 0", exit 1 — the red is the message, and the test
    asserts the message);
  - the same with `r--` on the task directory, and with a `000` directory whose name
    carries an ESC byte (no 0x1B);
  - the post-commit case, made **really** unreadable: a git `post-commit` hook in the
    temp repo chmods the task directory `000`, so `next_wf_file` meets it after the
    commit with `resolve`'s fallback in play: "cannot read task directory …; no
    anchor recorded", not "not a phase of this task type"; the commit stands;
  - a slug carrying an ESC byte with two `a-` files: the "expected 1 wf file" message
    has no 0x1B;
  - a symlinked `a-task-plan.md`: "found 0", nothing written through the link.
- [ ] Implement (S8 as refined above: list first, then filter by letter; in
      `next_wf_file`, list before `resolve`). Update the `t/checkpoint-anchor.t`
      comment. Hash refresh
      (mode restored).

### Step 9: The walker guard (commit 9)
- [ ] Red, `t/validate-perl-conventions.t`, **AC10 (FR10)**: fixtures calling
      `list_task_dirs(` and `read_task_level(` from a module outside `TaskPath.pm`
      fire row 8; the same calls in a fixture `TaskPath.pm` do not; a comment and an
      export entry do not; an `opendir` walker does not (a recorded residual);
      `PerlConventions.pm` itself does not fire.
- [ ] Guard: the row passes on this repository (`cwf-manage validate` OK).
- [ ] Implement row 8 and row 6's text; amend `perl.md`. Hash refresh
      `PerlConventions.pm`.

### Step 10: Close
- [ ] `grep -rn "_scan_task_dirs\|_load_supported_types\|_collect_nodes" .cwf t`: no
      hits outside historical text.
- [ ] Parent AC10/AC11 at this tip: `<scratch>/task-289.4/ac10.pl`, 289.3's script
      with the paths changed. It clones this tip, clamps the clone with
      `fix-security`, runs status (text, JSON) and `validate --verbose` under this
      `.cwf/` and 289.1's (`c4c8dea5`), checks exits and non-empty output first, and
      takes three-run medians.
- [ ] `prove -r t/` green; `cwf-manage validate` OK.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation

Plan revision reviewed: `422fbc2697e7d8f7cf67fa45db27af035ee61469`
Run key: `422fbc2697e7-1790867239`

### Security Review

**State**: no findings

Summary: implementation plan adds no exec, env or shell surface; symlink write-through, unreadable-as-empty and escape-byte output are each closed with a fail-first test; only gap is no ESC-name test on two new stderr warnings that already render through diag_path

### Best-Practice Review

**State**: no findings

Summary: plan is consistent with the Perl best-practice sources: each step fails a test first, exports only on request, reports library errors with croak/carp, deletes dead private subs, and the new lint row is tested both ways

### Improvements Review

**State**: findings

Summary: the new end-to-end validate test copies another test file's temp-repo builder instead of adding its cases there or sharing the helper; the plan omits the existing rethrow tests that call the consistency and workflow walk functions it deletes, which will go red and should mostly be deleted rather than ported

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/plan-reviews/implementation/422fbc2697e7-1790867239/improvements.md`

### Robustness Review

**State**: findings

Summary: checkpoint-commit's post-commit unreadable test fakes the listing, but on a real unreadable directory the layout resolver first silently picks the wrong phase set and reports "not a phase" instead of "unreadable"; the Consistency half of the symlinked-phase-file criterion is untested; the byte-identity guard captures library return values, not the validate output whose rendering this task edits

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/plan-reviews/implementation/422fbc2697e7-1790867239/robustness.md`

### Misalignment Review

**State**: findings

Summary: the validator golden-fixture tree re-specifies the valid tree 289.3's CWFTest::StatusTree already builds without naming it for reuse; 289.2's direct test guards on Consistency's _collect_nodes and Workflow's _walk_subtasks, and a test comment naming the deleted config type loader, are not in the edit list, so the suite and the close grep go red

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/plan-reviews/implementation/422fbc2697e7-1790867239/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All ten steps executed (nine commits plus one of review fixes); deviations are in f-.

## Lessons Learned
Guards captured before each step meant no step needed rework.
