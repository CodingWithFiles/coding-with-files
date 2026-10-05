# collapse trunk branch config keys - Implementation Plan
**Task**: 296 (chore)

## Task Reference
- **Tracker ID**: internal-296
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/296-collapse-trunk-branch-config-keys
- **Template Version**: 2.1
- **Review Anchor**: 942b3ae36c918935c2c2e81477d4f188f3855ef7
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Make every trunk reader use `versioning.main_branch`, and report the retired top-level
`trunk` key (`b-requirements-plan.md` FR1–FR6, D1–D5).

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Patterns Followed
- **Trunk handling**: `.cwf/scripts/command-helpers/task-workflow.d/delete` lines 283–302
  is the model. It resolves the name through `CWF::Versioning::main_branch`, validates it
  with `check-ref-format --branch`, passes it to git only as `refs/heads/<name>`, checks
  the branch with `show-ref --verify --quiet`, decodes each git exit status
  (`capture_git`: `<0` could not run, `1` a miss, other non-zero a git failure) and names
  the key in every refusal. This task lifts that sequence into `CWF::Versioning` so that
  both readers run the one copy. It is the security-relevant part, and a third reader
  would otherwise make a third copy.
- **Present-or-absent config read**: delete's `project_config` (lines 186–200) returns
  `{}` only on ENOENT and refuses on anything else, including a dangling link or an
  unreadable file. It does not use `CWF::Versioning::read_config`, which also requires
  `versioning.major_minor`. That requirement is why the changeset reader fails open
  today.
- **Retired keys**: `@RETIRED_KEYS` / `obsolete_keys` in
  `.cwf/lib/CWF/Validate/Config.pm`, printed at `.cwf/scripts/cwf-manage` lines 1161–1166.
  Violations in that module already carry a `fix` field, and obsolete entries gain one.
- **Escaping**: delete's `printable` escapes every byte outside `\x20-\x7e` as `\x{..}`.
  That covers C1 controls such as U+009B, which `CWF::TaskPath::diag_path` lets through.
  It moves to `CWF::Common` so that both readers show a bad value the same way.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Common.pm`: move `printable` here from delete and export it, keeping
  delete's comment.
- `.cwf/lib/CWF/Versioning.pm`: add an exported `trunk_ref($config_path, %git_opts)`. It
  returns `($ref, $shown)`, where `$ref` is `refs/heads/<name>` and `$shown` is the
  printable name. On failure it dies with a single line that ends without a newline-run,
  so the caller can append its consequence clause. Step by step:
  1. If `lstat` fails with ENOENT, the config is `{}`. Otherwise it reads the file with
     `CWF::ArtefactHelpers::read_json_file`. On failure it strips the `[CWF] ERROR: `
     prefix, keeps the first line, and passes that through `printable`, keeping
     `read_json_file`'s wording (`cannot open <path>`, `cannot parse <path>`). A value that
     is not an object dies `<path> is not a JSON object`.
  2. It calls `main_branch($cfg)`. A die becomes
     `cannot read the trunk name from the project config (<msg>)`.
  3. It runs `capture_git({stderr => 'discard', %git_opts}, 'check-ref-format', '--branch', $name)`.
     If the code is `< 0`, it dies `cannot check the trunk name (<git_failed>)`. Any other
     non-zero code dies `versioning.main_branch '<shown>' is not a valid branch name`. A
     branch name cannot begin with `-`, so an option-shaped value stops here.
  4. It runs `capture_git({%git_opts}, …, 'show-ref', '--verify', '--quiet', $ref)`. Code
     1 dies `there is no branch '<shown>'; the trunk is versioning.main_branch in cwf-project.json (default main)`.
     Any other non-zero code dies naming the git failure. `@{-1}` and similar shapes pass
     `check-ref-format` but stop here, because the ref is taken literally.

  `%git_opts` carries delete's `chdir` and its leading `--git-dir/--work-tree` arguments
  (`@git`, line 267), so delete keeps its separate-git-dir handling. The comment says
  callers use `trunk_ref` and never `main_branch` directly to reach git.
- `.cwf/scripts/command-helpers/task-workflow.d/delete`:
  - Lines 283–302 become a single call:
    `my ($trunk_ref, $trunk) = eval { CWF::Versioning::trunk_ref("$rbase/cwf-project.json", …) } or die_err("$@ — refusing to delete")`.
  - `project_config` and `printable` are removed. `printable` is imported from
    `CWF::Common` for its other uses.
  - It keeps reading the task tree's own config, as before.
- `.cwf/scripts/command-helpers/security-review-changeset`:
  - `resolve_anchor_from_fallback` becomes `trunk_ref(CWF::Versioning::config_path())`. On
    a die it emits `warn "$PROG: $@\n"` and `exit 1`.
  - `merge-base HEAD $ref` then runs through `CWF::Common::capture_git` (code checked).
    Its failure message uses `$shown`, never the raw name. The script's own `capture_git`
    wrapper prints `git @_` raw, so it is not used for this call.
  - It drops the `trunk` and `origin/HEAD` tiers.
  - Update the header comment, lines 22–25 and line 115. The comment records why this
    reader uses `config_path()` while delete uses its task tree's file: this script only
    ever reads `implementation-guide/cwf-project.json` (comment at around line 1076), and
    the task tree is fixed there (Task 292). With the default base path the two are the
    same file.
- `.cwf/lib/CWF/Validate/Config.pm`:
  - `@RETIRED_KEYS` becomes a list of `[key, replacement]` pairs:
    `(['source-management', undef], ['trunk', 'versioning.main_branch'])`.
  - Each `@OBSOLETE` entry gains
    `fix => "set '<replacement>' instead"` or `'remove the block'`.
  - It still never stores the value.
- `.cwf/scripts/cwf-manage` lines 1163–1166: append `$r->{fix}` in place of the literal
  `remove the block`.
- `.cwf/docs/skills/security-review.md` lines 79–82: tier 3 becomes
  `git merge-base HEAD refs/heads/<trunk>`, where `<trunk>` is `versioning.main_branch`
  in `cwf-project.json`, default `main`. A config that is present but unusable, an
  invalid name, or a missing branch refuses. The name is validated before use.

### Supporting Changes
- `.cwf/security/script-hashes.json`: re-record sha256 for every hashed file edited above,
  following `.cwf/docs/conventions/hash-updates.md`:
  - Before the first edit, run `cwf-manage validate` and the per-file
    `git log <last-hash-set-commit>..HEAD -- <path>` check, so that any existing drift is
    surfaced, not absorbed.
  - The files are Common.pm, Versioning.pm, Validate/Config.pm, delete,
    security-review-changeset, cwf-manage and security-review.md.
  - Recorded permissions are unchanged.
- `t/versioning.t`:
  - `trunk_ref` cases.
  - A `tag_at` case with a non-`main` `versioning.main_branch`.
- `t/security-review-changeset.t`: TC-NF1 moves from `"trunk": ".."` to
  `versioning.main_branch: ".."`, and its comment about `read_config` is dropped. The new
  fallback subtests are listed in `e-testing-plan.md`.
- `t/task-workflow-delete-merged.t`: the one regex that matches the old missing-branch
  wording (`… to check the task against; …`, line 191) is updated to the shared wording.
  Every other delete message is unchanged.
- `t/validate-config.t`: `trunk` retired-key cases, which check the `fix` text, the
  absence of the value, and that no violation is raised.
- `BACKLOG.md` / `CHANGELOG.md`: run `backlog-manager retire` for the entry "Two config
  keys name the trunk branch: versioning.main_branch and trunk" with `--task=296`.

- **Deletes**: project_config

## Implementation Steps
### Step 0: Pre-edit integrity check
- [ ] Run `cwf-manage validate` and the per-file hash-history check on the seven hashed
      files.

### Step 1: Shared trunk resolution
- [ ] Write the `trunk_ref` tests in `t/versioning.t` (red).
- [ ] Move `printable` to `CWF::Common`, then add `trunk_ref`.
- [ ] Move delete onto it. `prove t/task-workflow-delete-merged.t` must pass with only the
      one regex edit.

### Step 2: Changeset-review fallback
- [ ] Write the fallback tests from `e-testing-plan.md` (red).
- [ ] Rewrite `resolve_anchor_from_fallback` onto `trunk_ref` and a code-checked
      `merge-base`, and update the comments.

### Step 3: Retired-key report
- [ ] Write the `t/validate-config.t` cases (red).
- [ ] Change `@RETIRED_KEYS`, `@OBSOLETE` and the `cwf-manage` line.

### Step 4: Docs and hashes
- [ ] Update `security-review.md` tier 3.
- [ ] Re-record the hashes and run `cwf-manage validate`. Clamp any permission drift with
      `fix-security`.
- [ ] Run the FR5 grep (in `e-testing-plan.md`).

### Step 5: Validation
- [ ] `prove -r t/` passes and `cwf-manage validate` reports OK.
- [ ] Retire the BACKLOG entry.

## Code Changes
### Before (`security-review-changeset`, `resolve_anchor_from_fallback`)
```perl
my $cfg = eval { require CWF::Versioning; CWF::Versioning::read_config(); };
if ($cfg && ref $cfg eq 'HASH' && defined $cfg->{trunk}) { $trunk = $cfg->{trunk}; }
# … origin/HEAD tier, then 'main'
my $base = capture_git('merge-base', 'HEAD', $trunk);
```

### After
```perl
my ($ref, $shown) = eval { CWF::Versioning::trunk_ref(CWF::Versioning::config_path()) };
unless (defined $ref) { warn "$PROG: $@\n"; exit 1 }
my ($base, $code, $detail) = CWF::Common::capture_git({}, 'merge-base', 'HEAD', $ref);
```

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

## Decomposition Check
No signals triggered: about 6 files and one config surface, under a day's work.

## Plan Review — implementation

Plan revision reviewed: `b2763584829f360ea7c62a1d7368fd20ea45700a`
Run key: `b2763584829f-1791142849`

### Security Review

**State**: findings

Summary: new trunk-guard tests (option-shaped name, @{-1} passing check-ref-format, tag shadowing, escaping, dangling config) are unplanned; changeset and delete read the config from different paths, so a missing file silently defaults the trunk to main

Report: `implementation-guide/296-chore-collapse-trunk-branch-config-keys/plan-reviews/implementation/b2763584829f-1791142849/security.md`

### Best-Practice Review

**State**: findings

Summary: the planned trunk-name and branch-exists checks reuse an exit-status helper that reads a signal-killed git as success and a git failure as "no such branch"; they should decode statuses as delete does

Report: `implementation-guide/296-chore-collapse-trunk-branch-config-keys/plan-reviews/implementation/b2763584829f-1791142849/best-practice.md`

### Improvements Review

**State**: findings

Summary: shared read_config_if_present plus a delete rewire buys about three shared lines at the cost of a new library API and edits to a destructive script, so inline it in the changeset reader; a new cwf-manage test file checks a string join that a fix field on the obsolete-key entry would let the existing validate-config unit test cover

Report: `implementation-guide/296-chore-collapse-trunk-branch-config-keys/plan-reviews/implementation/b2763584829f-1791142849/improvements.md`

### Robustness Review

**State**: findings

Summary: changeset trunk fallback would report a git failure as a missing branch and a killed git as success; its escaper lets C1 terminal controls through where deletion's does not; error text and the shared reader's wording are left unspecified

Report: `implementation-guide/296-chore-collapse-trunk-branch-config-keys/plan-reviews/implementation/b2763584829f-1791142849/robustness.md`

### Misalignment Review

**State**: findings

Summary: trunk validation (check-ref-format, refs/heads, show-ref, messages) stays copied between delete and the changeset while only the config read is shared, and the two sites render the same untrusted name with different escapers

Report: `implementation-guide/296-chore-collapse-trunk-branch-config-keys/plan-reviews/implementation/b2763584829f-1791142849/misalignment.md`

Mechanical check: two `path-advisory` (`origin/HEAD`, a git ref; `t/cwf-manage-retired-keys.t`, a planned new file since dropped) — no action.

**Reviewer conflict, resolved by the author:** improvements wanted the config read inlined and delete left alone; misalignment wanted the whole trunk validation shared. Shared (`trunk_ref`): the duplicated part is the security-relevant sequence, not the three-line read, and delete's tests pin its behaviour. Flagged to the owner for the plan review.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The plan was followed, with three deviations recorded in f-:
- `git_failed` also moved to `CWF::Common`.
- delete reports its own message when `show-ref` fails.
- The TC23 guard was extended.

## Lessons Learned
Run validate before recording hashes. The line-model rule forced a second re-hash.
