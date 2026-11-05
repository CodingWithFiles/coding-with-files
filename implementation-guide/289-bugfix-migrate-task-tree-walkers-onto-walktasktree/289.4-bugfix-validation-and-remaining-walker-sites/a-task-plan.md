# validation and remaining walker sites - Plan
**Task**: 289.4 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.4-validation-and-remaining-walker-sites
- **Baseline Commit**: 5e7508ae37b13b4ddb0a6eeb76f5b723091555c2
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
validation and remaining walker sites

**Why (intent):** `cwf-manage validate` is the gate an operator and a model trust to say
the tree is sound. The Task 288 audit, and the parent's audit record, found that
validation and a handful of other sites still walk the task tree by hand:
- `Validate::Workflow` lists the top level with its own `opendir` loop (`-d`/`-f`,
  which follow links) and resolves the root inline;
- `Validate::Consistency` recurses on its own and carries a second copy of the
  unreadable-directory wording, so one unreadable directory can be reported twice;
- Consistency's violations print `**Task**` values, file and directory names, the
  task path and the branch unclamped;
- `-d` pre-gates read "permission denied" as "missing" (`perl.md` forbids them);
- task inference prints the slug and phase step unclamped;
- the BACKLOG task-dir scan prints names raw and dies on an unreadable root;
- `cwf-checkpoint-commit` treats an unopenable task directory as "no phase files".

289.2 put the strict name rule, the broken-tree check (exit 65) and symlink exclusion
into the shared primitives. This subtask moves the last walkers onto them, gives
`validate` one unreadable report, and adds a guard so no new hand-rolled walker lands.

**Explicit request:** the parent's step 4, `/cwf-new-subtask 289 289.4 bugfix
"validation and remaining walker sites"`. The parent's scope for 289.4 is fixed in its
own plans:
- **Sites** (parent `b-` subtask mapping): Consistency `_build_node` and its
  violations; Workflow's top-level loop; the shared unreadable violation; the `-d`
  pre-gates (`PhaseSetHistory.pm`, `TaskLayout.pm`, `TaskContextInference.pm`,
  `record-phase-sets`); `TaskContextInference`'s unclamped output; `Backlog.pm`'s
  task-dir scan; `cwf-checkpoint-commit`'s phase-file listing.
- **FRs**: FR1, FR3, FR5–FR8, FR10.
- **Design**: parent `c-` D10 (one unreadable reporter, Workflow; Consistency on the
  walker and skipping unreadable subtrees), D11 (one `-d` rule per site), D12 (a
  call-shaped `PerlConventions` guard row, with a `perl.md` note).
- **Its column of the parent's AC ownership table**: AC1 (`validate`), AC5 (`validate`
  violation plus exit 1), AC6 (`validate`, inference, BACKLOG scan), AC7 (the D11
  sites), AC8 (`validate` exactly once), AC12 (call-shaped row). AC3's `validate` case
  is re-run as a guard. AC10 and AC11 at this tip.

## Success Criteria
- [ ] One `validate` run over an unreadable (`000`) or unsearchable (`r--`) subtask
      reports it exactly once, in one wording, and exits 1.
- [ ] `validate` never reads a symlinked phase file or follows a symlinked directory.
- [ ] A directory name, file name, `**Task**` value, task path, branch, slug or phase
      step carrying an ESC byte reaches no output of `validate`, task inference or the
      BACKLOG scan intact.
- [ ] Each named existence check is gone or, under a `000` ancestor, says "unreadable"
      rather than "missing", with its reason at the site.
- [ ] A checkpoint commit on a task directory it cannot read fails, naming the
      directory, instead of reporting zero phase files.
- [ ] New code under `.cwf/` that walks the task tree by hand fails a check run by
      `prove -r t/`.
- [ ] Valid trees are unchanged: parent AC10 (byte-identical status and
      `validate --verbose` against 289.1's `.cwf/`) and AC11 recorded at this tip;
      `prove -r t/` and `cwf-manage validate` green.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.2 h · c Design: 0.2 h · d Implementation plan: 0.2 h
- e Testing plan: 0.2 h · f Implementation: 1.5 h · g Testing: 0.3 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.1 h · **Total**: 2.8 h

Sized against 289.3 (2.3 h estimated, 1.4 h measured): the design is already decided
(D10–D12), but there are seven sites rather than three.

**Complexity**: Medium. `validate` output must stay byte-identical on valid trees
(FR10), and the sites are many but each is small.
**Dependencies**:
- the 289.3 tip (`5e7508ae`): `walk_task_tree`, `read_task_level`, `check_task_level`,
  `find_base_dir`, `enumerate_tasks` with `on_unreadable`, `rethrow_if_broken`,
  `skipped_subtree_text`;
- `CWF::TaskLayout`'s `clamp_name`, `clamp_task_path` and `clamp_status_value`.

## Major Milestones
1. **Guards first**: `validate --verbose` literals and the current behaviour of each
   site captured green on the unchanged code.
2. **Validation on the walker**: Workflow's top-level loop gone; Consistency on the
   walker; one unreadable report; clamped violations.
3. **Remaining sites**: the `-d` pre-gates, inference clamps, the BACKLOG scan,
   `cwf-checkpoint-commit`.
4. **Guard row**: the D12 check and its `perl.md` note.
5. **Close**: AC10/AC11 at this tip; full suite and `validate` green.

## Risk Assessment
### High Priority Risks
- **`validate`'s output changes on a valid tree** (ordering, the depth-1 off-set and
  unrecorded counts, the admitted set of directories).
  - **Mitigation**: capture `validate --verbose` literals on fixture trees before any
    change, and run parent AC10 at this tip.
- **Consistency loses a check it used to make.** Moving it onto the walker changes
  which directories it sees (strict names only, no links, unreadable skipped).
  - **Mitigation**: its existing tests stay green unchanged; any changed expectation
    is recorded as a deviation with its reason.

### Medium Priority Risks
- **The guard row flags legitimate one-level listings.**
  - **Mitigation**: survey every caller before writing the row; each exception is
    listed with its reason at the site, in the `@GRANDFATHERED` idiom.
- **A `-d` removal changes a fail-closed decision into a crash or a fail-open.**
  - **Mitigation**: D11's rule: keep the gate where it guards a fail-closed decision,
    and tell EACCES from ENOENT there.

## Dependencies
- 289.3 merged back into the parent branch (it is, at `5e7508ae`).

## Constraints
- Core Perl only; POSIX; `use utf8;` in every Perl file.
- Hash manifest refreshed in-diff for every tracked file changed.
- The walker never follows symlinks and stays read-only; its contract is not changed
  here (decided in the parent).
- Clamping reuses `clamp_name`, `clamp_task_path` and `clamp_status_value`;
  diagnostics use the existing `diag_path` rendering. No third policy.
- The parent branch takes no commits while 289.4 is open; the merge back is ff-only.

## Open Decisions
- Which directories does `validate` check after the move: everything starting with a
  digit (today's `select`), or the strict D1 rule only? FR10 requires valid trees to
  be byte-identical, and D10 says both validators select the D1 rule.
- Where do Workflow's per-top-level-task reports (off-set files, unrecorded count,
  malformed headers, `%SCAN`) take their input from once the loop is gone: depth-1
  walker nodes, or something else? Does `%SCAN{unchecked}` still mean what
  `cwf-manage` expects?
- Does Consistency, which today stops the whole run on an unreadable root, now skip
  it silently and leave the report to Workflow (D10 says so)? What does it do when
  Workflow is not run?
- Which clamp applies to each Consistency field (`**Task**` value, file, directory
  name, `path`, `branch`), and is `path` (an absolute path today) shortened to the
  task path?
- For each `-d` pre-gate: removed, or kept with EACCES/ENOENT told apart? The sites
  are `PhaseSetHistory.pm` (`$base`, `$git_root`), `TaskLayout::compare`,
  `TaskContextInference` (three), `record-phase-sets`. Is `cwf-checkpoint-commit`'s
  `-d` on `plan-reviews/`/`changeset-reviews/` in scope?
- Which inference fields are clamped (singular `task_slug`, `workflow_step`, the
  plural lists, the verbose breakdown), and with which marker?
- What does the BACKLOG scan do on an unreadable root or a name that fails the clamp:
  a distinct error, or a withheld name in the "multiple directories" message?
- What exit and message does `cwf-checkpoint-commit` give when it cannot read the
  task directory?
- D12's allowlist names `SubtaskGate.pm` and `task-workflow.d/delete`, but at this tip
  neither calls `list_task_dirs` or `read_task_level`. Does the row ship with an empty
  allowlist, and which call shapes does it match?

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes: validation, the `-d` gates, output
      clamps, the guard row.
- [ ] **Risk**: high-risk parts to isolate? No: each site is small, and `validate`'s
      byte-identity is guarded by captured literals.
- [ ] **Independence**: separable parts? Partly, but they share one fixture set and
      one AC10 run.

One signal. No further decomposition: the parent already split by walker family, and
this is the last family.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met; 1.1 active hours against 2.8 estimated (see j-).

## Lessons Learned
With the design inherited and settled, sizing by the number of sites overestimated the
work; each site was small.
