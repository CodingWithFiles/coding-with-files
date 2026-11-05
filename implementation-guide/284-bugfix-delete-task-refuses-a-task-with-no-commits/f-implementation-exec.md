# delete-task refuses a task with no commits - Implementation Execution
**Task**: 284 (bugfix)

## Task Reference
- **Tracker ID**: internal-284
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/284-delete-task-refuses-a-task-with-no-commits
- **Template Version**: 2.2
- **Review Anchor**: 334d66dbcbc331f463fcd8e81c7b77de19770027
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute `d-implementation-plan.md` Steps 1–5 for
`.cwf/scripts/command-helpers/task-workflow.d/delete`.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Red first (AC2)
- **Planned**: write `t/task-workflow-delete-merged.t`, run it against the unmodified
  helper.
- **Actual**: all thirteen cases (TC-1–TC-13) written up front. Against the
  unmodified helper: TC-1 and TC-2 fail with the reported bug — `task already merged
  to main (squash commit <base sha>)` for a task with no commits. TC-3, TC-4 fail on
  the old wording; TC-8, TC-9, TC-10, TC-11, TC-13 fail on the old ancestry test or
  unchecked reads (TC-10/TC-11: the tag is resolved in place of the branch, so the
  old helper refused them for the wrong reason). TC-5, TC-6, TC-7, TC-12 pass
  already. Captured to scratch `task-284/red.out`.
- **Deviations**: none.

### Step 2: One checked repository top
- **Actual**: `git_failed($what, $code, $detail)` added; Check 7's unchecked backtick
  replaced by one `capture_git` `rev-parse --show-toplevel` (stderr inherited),
  realpath'd into `$top_rp`, refusing on failure; Check 7 compares against it.
- **Deviations**: none.

### Step 3: Check 8
- **Actual**: as planned — hoisted out of the branch gate; realpath containment under
  `$top_rp`; `--literal-pathspecs rev-list --reverse refs/heads/main -- <rel>` run from
  the top; three-way outcome; ancestry test and its "could not be resolved" message
  removed.
- **Deviations**: the first-line check is a match on the output
  (`/\A([0-9a-f]{64}|[0-9a-f]{40})\n/`) rather than `split /\n/` then a match:
  `cwf-manage validate`'s line-model convention flags a bare-newline split, and only
  the first line is wanted.

### Step 4: Check 9
- **Actual**: the `open '-|'` pipe replaced by `capture_git` on
  `$baseline_sha..refs/heads/$task_branch`, refusing on a non-zero exit.
- **Deviations**: added `utf8::decode($blob)`. `capture_git` returns raw bytes; the old
  pipe was decoded by the `PERL5OPT=-CDSLA` default layer, and the subjects are echoed
  in the refusal, so without it a non-ASCII subject would print double-encoded.

### Step 5: Green and hashes
- **Actual**: TC-1–TC-13 pass (TC-9 hits Check 9's own refusal, not an earlier one).
  `t/task-workflow-delete-stack.t` and `t/taskstack-hook.t` pass unedited. `prove -r
  t/`: Files=132, Tests=2711, PASS. Pre-refresh verification: the recorded sha256
  (`099da0ed…`) equals the helper at HEAD, so this task's edit is the only drift;
  entry refreshed to `3b1ba313…`, mode restored to 0500; `cwf-manage validate` OK.
- **Deviations**: an intermediate full run failed three `cwf-manage` tests
  (`fix-security`, `update-end-to-end`, `update-migrate`). They run `validate` over a
  copy of the tree, and it was failing on the line-model violation above; green once
  that was fixed.

### Changeset review, round 1 (run key `334d66dbcbc3-1790357760`) — fixes applied
Reports: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/changeset-reviews/implementation-exec/334d66dbcbc3-1790357760/`
(security, best-practice, improvements, misalignment: findings; robustness: no
findings). Each report's Author Response records the disposition. What changed:
- **Check 8's path is now git's, not ours** (security: reproduced fail-open with
  `GIT_DIR` exported and cwd in a subdirectory; improvements + security: every
  delete from a linked worktree refused). git runs from inside the task directory
  and must report our `--git-common-dir` and a `--show-prefix` ending in the task's
  path under the task tree; `rev-list` then runs there with pathspec `.`. `$top_rp`
  now serves Check 7 only. Deviation from [Pathspec and ref](c-design-plan.md#pathspec-and-ref)
  (repo-relative path from realpaths): that derivation was the defect.
- **Trunk from `versioning.main_branch`** (misalignment; robustness advisory): the
  owner chose this key. Absent `cwf-project.json` → `main`; present but unreadable →
  refuse; the name is `check-ref-format`-validated and queried as `refs/heads/<name>`.
  Messages name the trunk. Deviation from [Constraints](c-design-plan.md#constraints) ("`main` stays
  the trunk name").
- `Encode::decode('UTF-8', …)` in place of `utf8::decode` (misalignment,
  best-practice).
- TC-9 asserts the branch survives (via the ref file); TC-13's expected message
  follows the new check; TC-14 (`GIT_DIR`), TC-15 (linked worktree), TC-16
  (configured trunk) added.
- Declined: the test's one-line `git` helper (best-practice 3) — verbatim from
  `t/task-workflow-delete-stack.t`.
- Re-verified: 16 cases pass; `prove -r t/` Files=132, Tests=2714, PASS; hash
  refreshed to `d86d12eb…`, mode 0500, `cwf-manage validate` OK.

### Changeset review, round 2 (run key `334d66dbcbc3-1790358533`) — fixes applied
Reports: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/changeset-reviews/implementation-exec/334d66dbcbc3-1790358533/`
(all five: findings).
Round 1's Check 8 asked git where the task directory is and trusted the answer;
round 2 showed a redirected git answers consistently wrong (security: reproduced a
merged task deleted under `GIT_DIR` + `GIT_WORK_TREE`; robustness: the suffix-only
prefix match passes `GIT_WORK_TREE` at the task tree or above the top). Third miss
on the same idea, so the approach changed rather than the patch:
- **Check 8 no longer asks git where it is.** `GIT_DIR`, `GIT_WORK_TREE` or
  `GIT_COMMON_DIR` in the environment refuses. The query names its repository and
  worktree explicitly — `--git-dir=<common dir>` `--work-tree=<its main tree>`,
  which also overrides `core.worktree` — and the task directory's realpath must sit
  under that main tree (where `find_base_dir` finds the task tree, from a linked
  worktree too).
- **Trunk name via one accessor**, `CWF::Versioning::main_branch($cfg)`, now used
  by `tag_at` and delete (misalignment). The config is read directly
  (`project_config`), not through `read_config`, which demands
  `versioning.major_minor` and so refused every delete on a spec-valid config
  without a `versioning` block (improvements). Absent file → `{}`; unreadable or
  not JSON → refuse.
- The invalid-trunk refusal names the value; a failure to run `check-ref-format`
  is reported as such, not as an invalid name (best-practice, robustness).
- TC-15 asserts the zero-commit delete from a linked worktree succeeds (exit 0,
  directory and branch gone), not merely that one message is absent
  (best-practice). TC-14 now expects the environment refusal; TC-17
  (`GIT_WORK_TREE`, both placements, stack planted at the redirected top so Check
  10 cannot mask it) and TC-18 (`core.worktree`: the merged task is still found)
  added.
- `§` citations in this file and `e-testing-plan.md` converted to links
  (misalignment).
- Recorded, not folded in: the two config keys that name the trunk
  (`versioning.main_branch` vs `security-review-changeset`'s `trunk`) — BACKLOG
  entry "Two config keys name the trunk branch: versioning.main_branch and trunk";
  choosing the key is the owner's.
- Declined: TC-9's ref-file check depends on the files ref backend (robustness,
  advisory) — accepted, and commented, since `show-ref` cannot see a ref whose
  object the case removes.
- Re-verified: 18 cases pass; `prove -r t/` Files=132, Tests=2716, PASS;
  `task-workflow.d/delete` → `21347245…` and `CWF/Versioning.pm` → `8ef727b1…`
  (both recorded hashes matched HEAD before the edit), `cwf-manage validate` OK.

### Changeset review, round 3 (run key `334d66dbcbc3-1790359067`) — fixes applied
Reports: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/changeset-reviews/implementation-exec/334d66dbcbc3-1790359067/`
(all five: findings). Security reproduced a third mapping fail-open (`core.worktree`
below the repository, set before the merge); robustness found every delete refused
when the common dir is not named `.git`. The two pulled opposite ways on
`core.worktree`, so the owner chose to close the class instead:
- **Positive control.** Before "no commits" is believed, git must see the task tree
  on the trunk at the computed path (`cat-file -t refs/heads/<trunk>:<tree>` is
  `tree`); anything else refuses as "cannot tell". `/cwf-init` commits the task tree,
  so an initialised project passes. TC-19 (the reported layout) and TC-20 (tree never
  committed) refuse.
- Main tree: parent of a `.git` common dir, else git's `--show-toplevel` (submodule,
  separate git dir); TC-22. The environment refusal moved before the first git call.
  `--no-replace-objects` added. A missing trunk branch is named, with
  `versioning.main_branch`.
- Config: `CWF::Versioning::config_path($main_rp)`; parse errors carry the parser's
  message; a non-object, a non-object `versioning`, a non-string `main_branch` and an
  invalid name each refuse with their own cause (`main_branch` now dies on a bad
  shape); TC-21. `GIT_COMMON_DIR` tested (TC-17).
- **Deviation from AC3**: `t/task-workflow-delete-stack.t`'s fixture now commits the
  task tree to main in its base commit (one line), since it modelled a repository
  `/cwf-init` never produces and the positive control refuses it. Its assertions are
  unchanged.
- Found in passing, recorded in BACKLOG: Check 7 mistakes a separate git dir for a
  worktree holding the task branch (predates this task; TC-22 checks out main first).
- Declined: `load_config` reuse (it falls through to other candidates on a bad file —
  fail-open), dropping the `main_branch` export, a checked `find_git_root` variant in
  `CWF::Common` (one caller). Reasons in each report's Author Response.
- Re-verified: 22 cases pass; `prove -r t/` Files=132, Tests=2720, PASS;
  `task-workflow.d/delete` → `71eb4386…`, `CWF/Versioning.pm` → `fbbae57e…`,
  `cwf-manage validate` OK.

### Changeset review, round 4 (run key `334d66dbcbc3-1790361172`) — fixes applied, phase closed
Reports: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/changeset-reviews/implementation-exec/334d66dbcbc3-1790361172/`.
No fail-open found in Check 8 (security: "Check 8 itself fails closed"); all five
lenses raised hardening or tidy-ups, all applied (Author Responses in each report):
the environment refusal moved to just after `check_perl5opt`, before any git call;
the non-`.git` branch reuses `$top_rp`; containment via `CWF::Common::path_contained`;
the config read via `CWF::ArtefactHelpers::read_json_file`, absent only on ENOENT
(a dangling link refuses); the task-tree check through `rev-parse --verify --quiet`
so a git failure is reported as one; an empty history walk cross-checked against the
trunk tip's tree; config-derived text escaped before it is echoed; the
`main_branch` accessor documents its value as untrusted; named predicates for the
two guards; test environment overrides scoped with `do { local … }`; TC-21 gains
`null` and dangling-link cases. **Owner decision:** record round 4 and close — the
post-round edits are hardening, each covered by a test, and testing exec's own round
sees the final code. Re-verified: `prove -r t/` Files=132, Tests=2720, PASS;
`task-workflow.d/delete` → `04e3cefe…`, `CWF/Versioning.pm` → `a982c5b9…`,
`cwf-manage validate` OK.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (verified in g-testing-exec)
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval (the checkpoints-branch gap was
  declared out of scope at design and recorded in BACKLOG.md)
- [x] If work deferred: Follow-up task created and linked — n/a

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/changeset-reviews/implementation-exec/334d66dbcbc3-1790361172/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/changeset-reviews/implementation-exec/334d66dbcbc3-1790361172/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/changeset-reviews/implementation-exec/334d66dbcbc3-1790361172/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/changeset-reviews/implementation-exec/334d66dbcbc3-1790361172/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/changeset-reviews/implementation-exec/334d66dbcbc3-1790361172/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec 284
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Check 8 answers "merged" from main's history of the task directory, so a task with no
commits is deletable and a merged task is refused whatever its branch or baseline
say. Check 9's read and the repository-top read now fail closed.

## Lessons Learned
Edits applied after the last round and committed with the checkpoint go unreviewed:
the next phase's changeset starts past them. See `j-retrospective.md`.
