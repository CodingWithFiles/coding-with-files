# Show reviewers every changed line of text - Implementation Plan
**Task**: 345 (bugfix)

## Task Reference
- **Tracker ID**: internal-345
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/345-show-reviewers-every-changed-line-of-text
- **Template Version**: 2.2

## Goal
Implement Show reviewers every changed line of text following the approved design and requirements.

## Trade-offs
- **Spends / buys**: spends Efficient (a few short git calls per round, two shared functions) to buy Correct
  (no setting hides a changed line; no conversion hides a committed change)
- **Expected size**: 280
- **Existing code (from a-)**: see c-

## Planned Subtasks
none

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Common.pm` - `isolated_git_opts` and `mark_text_paths`, exported, beside `pinned_git`
- `.cwf/scripts/command-helpers/security-review-changeset` - the body, the count, the `not-shown` record and the
  hidden-change refusal
- `.cwf/scripts/command-helpers/plan-round-resolve` - the three captures and the header text that explains them
- `.cwf/lib/CWF/Validate/PerlConventions.pm` - the exemption that quotes the body's diff call, and one for the
  uncommitted plan change

### Supporting Changes
- `.cwf/docs/skills/security-review.md` - the contract: how the diff is made, the new record, the new refusal
- `.cwf/security/script-hashes.json` - the recorded hash of each file above that it lists
- `t/common.t`, `t/security-review-changeset.t`, `t/plan-round-resolve.t`, `t/validate-perl-conventions.t` - new
  cases, and the two fixtures that quote text this task changes

## Implementation Steps
Each step's new tests are written first and seen to fail.

### Step 1: The two shared functions
- [ ] `isolated_git_opts($git_root)`, per c- D1. It asks git for the repository's object directory
  (`rev-parse --path-format=absolute --git-path objects`) and refuses an answer that is not one absolute line. It writes
  `config` (`repositoryformatversion = 0`, `bare = true`), `HEAD`, `refs` and `info` in a `File::Temp` directory that is removed
  at exit. `bare = true` matters: without it git takes the current directory for a work tree and reads
  its attributes.
- [ ] Its `unset` list is every `GIT_` name in the environment plus `@GIT_LOCATION_VARS`, because
  `security-review-changeset` sets `GIT_INDEX_FILE` later in its run. `chdir` is the new directory.
- [ ] `mark_text_paths(\%opt, $git_root, @paths)`, per c- D2: `check-attr -z diff` in batches of the existing
  `$ARGV_BATCH`, and the escaped lines appended to the directory's `info/attributes` with `append_text`. Every byte outside
  printable ASCII is written as an octal escape, so that function, which encodes characters, changes nothing; measured
  with an accented name.
- [ ] Cases in `t/common.t`: hostile inherited variables (`GIT_ATTR_SOURCE`, `GIT_SHALLOW_FILE`, `GIT_TEMPLATE_DIR`),
  each awkward file name from c- D2, a second marking that adds to the first, and a directory that is not a repository.

### Step 2: The body and the count
- [ ] The local `capture_git` and `capture_git_soft` accept a leading option hash, as `CWF::Common::capture_git` does.
- [ ] The options are made once, on first use. A failure exits 1 with the reason; for the credit, which is measured
  softly, it declines the credit.
- [ ] A new function, named for its job, runs a numstat over a span without the cap's exclusions and marks the paths that git
  calls binary. It is called by name before each of the three counts; the call before the cap's count serves the
  body too, which has the same two trees. Each row is split into at most three fields, so a tab in a name
  stays in the name. The two comments that say one numstat pass is made, and that the path is never read, are corrected.
  Both functions take the numstat arguments from one place.
- [ ] The body is made with the same options, before the context block's size check. A failure there exits 1 before
  a round opens, as the other failures there do.
- [ ] Every new call writes its options inline (`{ %$isolated }`), the form that the check for file lists without `-z`
  recognises. The body's exemption in `PerlConventions.pm` and its fixture take the new text.
- [ ] Changeset cases include a UTF-16 file marked `diff` that shows in the body, and one with a tab in its name.

### Step 3: The `not-shown` record
- [ ] The number of lines in the body that start with `Binary files ` joins the block's notes as `['not-shown', <n>]` when it
  is not 0, both for the size check and for the final block. The block's legend gets one entry: n files are not
  shown, each is a `Binary files … differ` line below, and the reviewer has not seen its content.

### Step 4: Refuse a hidden committed change
- [ ] After the submodule check, in the same branch for a round not under a seal, per c- D5. The end tree written before
  the exclusions is kept in a variable for it. HEAD is the commit read before the end tree was built. When it could not be
  read, the run exits 1, on a branch with no commits too: git gives the same answer for a damaged branch (measured).
- [ ] HEAD's side comes from `diff --raw -z --no-renames` between HEAD and that tree, which gives each path's mode and object id
  in HEAD; only modes that start with `100` stay. The paths that commits changed come from `diff --name-only -z` between the start
  and HEAD. Both use the isolated options and the active exclusion specs.
- [ ] `refuse_clean_filters` takes an option to look for `smudge` commands too. The end-tree staging still calls it without.
- [ ] The round trip per file, as c- D5 gives it. Both calls use `CWF::Common::capture_git` directly, because the local
  wrapper prints its arguments. The refusal, and the message for a step that failed (`git_failed`), print the path
  through `scrub_token`. Git's stderr can hold the path too, so it is captured and printed through `display`. One case has a failing step and a
  newline in the name.

### Step 5: The plan reviewers' history
- [ ] The committed plan change and a cited file's history use the options, with `HEAD` as `head_commit($ROOT)`; when
  that cannot be read, the input is `not supplied`, with the reason its failed `git log` has today. A cited
  file is marked first. The uncommitted plan change uses them with its own `chdir`, and drops its
  `-c core.attributesFile` and `GIT_ATTR_NOSYSTEM`. Without the `-c`, the check for file lists sees that call, so it
  gets its own exemption, for the body's reason: a patch is written out whole and no path is read from it. The
  comment there about calls the check cannot see is corrected.
- [ ] A failure is `not supplied — could not make the comparison directory`, or for a cited file `capture failed: could not
  make the comparison directory`. Both join the fixed set in the test that closes it.
- [ ] The header: the second accepted residual goes; the first is narrowed to the searches that still run in the
  repository; the three-condition table, the paragraph on the inline flag and the list of git calls describe what is
  there now. The outside-a-work-tree check stays.

### Step 6: Documents, hashes and backlog
- [ ] `security-review.md`: the diff paragraph, the record list, and `conversion-hides-change` beside
  `clean-filter-configured` in the exit 1 list. The helper's own header and its `--measure` text: it writes nothing in the
  repository or the scratch directory.
- [ ] Refresh the recorded hashes in the commit that changes the files.
- [ ] Retire both backlog entries under this task, in j-.

## Code Changes
None shown: c- gives the interfaces, and no step needs an algorithm that is hard to state in words.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Decomposition Check
No signal triggered: no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Followed, with the deviations in f-.

## Lessons Learned
The size was underestimated: 280 lines planned, 458 measured.
