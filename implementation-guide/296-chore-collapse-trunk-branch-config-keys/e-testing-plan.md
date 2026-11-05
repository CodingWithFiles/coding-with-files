# collapse trunk branch config keys - Testing Plan
**Task**: 296 (chore)

## Task Reference
- **Tracker ID**: internal-296
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/296-collapse-trunk-branch-config-keys
- **Template Version**: 2.2
- **Review Anchor**: a4f7dab96d4ed8974bf79cd0763682aa49b068a4

## Goal
Show that every trunk reader follows `versioning.main_branch` and fails closed, and that
the retired `trunk` key is reported (`b-requirements-plan.md` AC1–AC6).

## Test Strategy
### Test Levels
- **Unit** (`t/versioning.t`): `trunk_ref` against a temp git repo with a written
  `cwf-project.json`. It covers every resolve, refusal and escaping path.
- **Unit** (`t/validate-config.t`): retired-key entries through `validate_config_hash`.
- **Integration** (`t/security-review-changeset.t`): the helper run end to end on a task
  with no Review Anchor and no Baseline Commit, so that it reaches the tier-3 fallback,
  following TC-NF1's fixture shape.
- **Regression** (`t/task-workflow-delete-merged.t`): unchanged apart from the one
  missing-branch regex.

### Coverage Targets
Every refusal path in `trunk_ref` is exercised once at unit level. The changeset
integration tests cover the configurations FR1 names, plus one refusal per class, to
prove the helper propagates the refusal and computes no anchor.

## Test Cases
### `trunk_ref` (unit, `t/versioning.t`)
In each case, **Given** a temp repo on branch `main` with one commit and the stated config,
**When** `trunk_ref(<config path>)` is called, **Then**:

- **TC-1** no config file → returns `refs/heads/main`.
- **TC-2** `{"versioning":{"main_branch":"trunk"}}`, with branch `trunk` → returns
  `refs/heads/trunk`.
- **TC-3** a config with no `versioning.major_minor` and `main_branch: "trunk"` → returns
  `refs/heads/trunk`, never `main`.
- **TC-4** only `{"trunk":"trunk"}` → `refs/heads/main`. The retired key is not read.
- **TC-5** both keys set, to different names that are both branches → the `main_branch`
  one.
- **TC-6** config is invalid JSON → dies `cannot parse <path>`, on one line, without the
  `[CWF] ERROR:` prefix.
- **TC-7** config is unreadable (mode 0000; skip if running as root) → dies
  `cannot open <path>`.
- **TC-8** config is a dangling symlink → dies, and is not treated as absent.
- **TC-9** config is `[]` → dies `is not a JSON object`.
- **TC-10** `versioning` is not an object, or `main_branch` is `[1]` → dies naming the
  key.
- **TC-11** `main_branch: "--output=x"` → dies `is not a valid branch name`, and no git
  call other than `check-ref-format` runs (no file `x` is created).
- **TC-12** `main_branch: "a..b"` → dies `versioning.main_branch 'a..b' is not a valid branch name`.
- **TC-13** `main_branch: "@{-1}"` after a checkout, so it expands → dies at the branch
  check and never resolves to the previous branch.
- **TC-14** `main_branch: "release"`, with a tag `release` and no branch → dies
  `there is no branch 'release'; the trunk is versioning.main_branch … (default main)`.
- **TC-15** no `main` branch and no key → dies with the TC-14 message for `main`. This is
  FR3.
- **TC-16** `main_branch` holding an ESC byte, and one holding U+009B → each refusal shows
  it as `\x{1b}` / `\x{9b}`, and no raw control byte appears in the message. Run for the
  invalid-name and missing-branch messages.
- **TC-17** the ref store is damaged (`refs/heads/main` replaced by a directory, or
  `.git/packed-refs` unreadable) → dies with a git-failure message, not "there is no
  branch".

### Changeset-review fallback (integration, `t/security-review-changeset.t`)
**Given** a task branch with no Review Anchor and no Baseline Commit:
- **TC-18** (TC-NF1 moved) `versioning.main_branch: ".."` → exits non-zero, and the
  message names `versioning.main_branch`.
- **TC-19** key set to `trunk`, branch `trunk` forked earlier than `main` → the anchor is
  `merge-base HEAD trunk`.
- **TC-20** no key, only `"trunk":"trunk"` → the anchor comes from `main`.
- **TC-21** a tag and a branch both named `main`, at different commits → the anchor comes
  from the branch.
- **TC-22** config present but missing `major_minor`, with key set → the anchor comes from
  the configured branch. Today this silently falls back to `main`.
- **TC-23** config invalid JSON → exits non-zero, and no changeset files are written.
- **TC-24** no `main` branch, no key → exits non-zero with the FR3 message.

### Retired key (unit, `t/validate-config.t`)
- **TC-25** `trunk` set to a string, to `null`, and to `[1]` → each gives one obsolete
  entry: key `trunk`, `fix` = `set 'versioning.main_branch' instead`, with no value
  stored, and no violation.
- **TC-26** no `trunk` → no `trunk` entry.
- **TC-27** `source-management` → its `fix` is still `remove the block`.

### Tagging (unit, `t/versioning.t`)
- **TC-28** `main_branch: "trunk"` with `tag_version` on, HEAD on `trunk` → tags. On
  `main` → error `expected trunk`.

### Docs (FR5)
- **TC-29** `git grep -nE '"trunk"|`trunk` field|trunk field|origin/HEAD|\{trunk\}' -- .cwf .claude ':!*.json'`
  → no hits that describe a trunk config key or tier.
  `security-review.md` tier 3 names `versioning.main_branch`.

### Non-Functional
- **Security**: TC-11, TC-13, TC-14, TC-16, TC-17 and TC-21 (option injection,
  non-literal ref, tag shadowing, terminal escapes, git-failure decoding).
- **Reliability**: TC-3, TC-6–TC-9, TC-22 and TC-23 (fail closed, no silent default).
- **Usability**: every refusal names `versioning.main_branch` or the file. TC-14 and
  TC-15 name the default.
- **Performance**: n/a (NFR1).

## Test Environment
- Temp git repos via `File::Temp` / the existing fixtures in each test file. Every
  `git init` uses `--initial-branch=main`.
- `prove -r t/` bare (`PERL5OPT` is already set in the environment).
- No live repo state is touched. `cwf-manage validate` on the live tree runs only as the
  final gate.

## Validation Criteria
- [ ] TC-1 to TC-29 pass.
- [ ] `prove -r t/` green.
- [ ] `cwf-manage validate` OK, with hashes re-recorded after the Step 0 drift check.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All 29 cases pass, and a quote-escape case was added after the security review. TC-28
cannot fail on the old code and is kept as a regression guard.

## Lessons Learned
Flag any planned case that cannot detect the change, as TC-28 could not.
