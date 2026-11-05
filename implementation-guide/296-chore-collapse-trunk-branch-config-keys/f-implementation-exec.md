# collapse trunk branch config keys - Implementation Execution
**Task**: 296 (chore)

## Task Reference
- **Tracker ID**: internal-296
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/296-collapse-trunk-branch-config-keys
- **Template Version**: 2.2
- **Review Anchor**: a4f7dab96d4ed8974bf79cd0763682aa49b068a4
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 0: Pre-edit integrity check
- **Actual**: `cwf-manage validate` OK. No commits touched any of the seven hashed files
  since the last hash record (735f78e8).

### Step 1: Shared trunk resolution
- **Actual**: `printable` moved from delete to `CWF::Common`. `CWF::Versioning::trunk_ref`
  added as planned. delete's lines 283–302 and `project_config` replaced by one call. The
  `t/task-workflow-delete-merged.t` missing-branch regex was updated, and nothing else
  in that file changed.
- **Deviations**:
  - `git_failed` also moved from delete to `CWF::Common`. `trunk_ref` needs it, and a
    second copy is what this task removes.
  - A git failure at `show-ref` in delete now reads `cannot check the trunk branch '<name>'
    (git show-ref exited N) — refusing to delete`, not delete's generic "cannot determine
    whether task N is merged" wrapper. It still refuses.
  - `trunk_ref` takes `chdir => …, git => [...]` named options for delete's `--git-dir`
    handling.

### Step 2: Changeset-review fallback
- **Actual**: `resolve_anchor_from_fallback` now calls
  `trunk_ref(CWF::Versioning::config_path())`. `merge-base` runs through
  `CWF::Common::capture_git` with its exit code checked, and the escaped name in the
  message. The `trunk` and `origin/HEAD` tiers are removed. The header and exit-code
  comments are updated, and the config-path divergence is recorded in the sub's comment.
- **Deviation**: test TC23 ("exactly one config read path") is a structural guard that
  listed the admitted `CWF::Versioning::` symbols. It now admits `trunk_ref` and
  `config_path`. It also asserts that the helper passes `trunk_ref` `config_path()`, and
  that `trunk_ref` reads only the path it is given. The invariant it guards (one resolved
  path, no overlay) is unchanged and still tested.

### Step 3: Retired-key report
- **Actual**: `@RETIRED_KEYS` is now `[key, replacement]` pairs, and `@OBSOLETE` entries
  carry `fix`. The `cwf-manage` line prints `$r->{fix}`. The value is still never stored.

### Step 4: Docs and hashes
- **Actual**:
  - `security-review.md` tier 3 rewritten.
  - The FR5 grep has no hits.
  - Seven sha256 entries re-recorded. Permissions are unchanged.
  - `cwf-manage validate` first flagged a `split /\n/` in `trunk_ref` under the
    line-model rule. It was replaced with a first-line substitution and re-hashed;
    validate then reported OK.

### Step 5: Validation
- **Actual**: `prove -r t/` passes (153 files, 3128 tests). `cwf-manage validate` OK.
  BACKLOG entry retired with `--task=296`.
- **Deviations**:
  - Tests were written straight after each code step rather than strictly red-first.
    Every case passed on its first run, so none was shown to fail first. TC-28 passes
    against the old code too, because `tag_at` already read `main_branch`.
  - TC-17 forces the git failure by running `show-ref` from a directory that is not a
    repository, rather than by damaging the ref store. It covers the same branch: an
    exit other than 0 or 1.

### Review fixes
- `printable` escapes `'` and `\` too (security #1), with a test.
- `trunk_ref` checks eval's return, not `$@` (best-practice #3).
- The merge-base check is an `if` with `||` (best-practice #2).
- `require CWF::Versioning` is inside the fallback's eval, so a broken module exits 1 as documented (robustness advisory).
- The TC-11 fixture is merged (improvements #1).
- Three hashes were re-recorded. The affected tests pass and validate reports OK.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/296-chore-collapse-trunk-branch-config-keys/changeset-reviews/implementation-exec/a4f7dab96d4e-1791179672/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/296-chore-collapse-trunk-branch-config-keys/changeset-reviews/implementation-exec/a4f7dab96d4e-1791179672/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/296-chore-collapse-trunk-branch-config-keys/changeset-reviews/implementation-exec/a4f7dab96d4e-1791179672/improvements.md`

### Robustness Review

**State**: no findings

### Misalignment Review

**State**: no findings

One alignment-set entry (`central-template-pool`) has truncated `applies-when` text. Its visible condition does not apply here.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable): n/a, chore
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked: none deferred

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Both trunk readers (delete and the changeset-review fallback) resolve through
`CWF::Versioning::trunk_ref`, which reads only `versioning.main_branch`. The
changeset-review fallback no longer uses `origin/HEAD` and no longer silently defaults on
a broken config. The retired top-level `trunk` key is reported by validate, which names
`versioning.main_branch` as its replacement.

## Lessons Learned
Write each test before its code step. When moving a helper, check that its output still
reads correctly in its new callers' quoting.
