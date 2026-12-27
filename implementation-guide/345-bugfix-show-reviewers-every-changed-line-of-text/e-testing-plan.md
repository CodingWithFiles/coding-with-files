# Show reviewers every changed line of text - Testing Plan
**Task**: 345 (bugfix)

## Task Reference
- **Tracker ID**: internal-345
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/345-show-reviewers-every-changed-line-of-text
- **Template Version**: 2.2

## Goal
Define test strategy and validation approach for Show reviewers every changed line of text.

## Test Strategy
### Test Levels
- **Unit**: the two shared functions, in `t/common.t`
- **Helper runs**: `security-review-changeset` and `plan-round-resolve` run whole against throwaway repositories, in their
  own test files; `t/validate-perl-conventions.t` for the two exemptions
- **Red first**: the hidden-content cases run against the code before this task, and must fail there (AC5)

### Test Coverage Targets
- Each acceptance criterion has a case, and each refusal and failure path that the plan adds has one
- **Regression**: the full suite

## Test Cases
### Functional Test Cases
Shared functions:
- **TC-1**: a hostile environment
  - **Given**: a repository whose committed attributes say `* -diff`, and `GIT_ATTR_SOURCE`, `GIT_SHALLOW_FILE` and
    `GIT_TEMPLATE_DIR` set to hostile values
  - **When**: a diff of two of its commits runs with `isolated_git_opts`, from the top of the work tree
  - **Then**: the changed lines show, and the repository is unchanged
- **TC-2**: `isolated_git_opts` outside a repository
  - **Then**: it returns no options, and a reason
- **TC-3**: marking awkward names
  - **Given**: UTF-16 files marked `diff`, whose names hold a space, a backslash, a quote, `*`, `?`, `[`, a leading `!` or `#`,
    a tab, a newline or an accented letter
  - **When**: `mark_text_paths` is called twice, each time with half of the names
  - **Then**: numstat counts every one of them; a file with no such mark is still binary

Changeset (AC1, AC2):
- **TC-4**: each hiding route, one case each: `-diff`, `binary` and a configured driver in the committed attributes; the
  git directory's own attributes; the file `core.attributesFile` names; `core.bigFileThreshold`; a replacement object
  - **When**: the helper runs, and runs again on the same change with nothing hiding it
  - **Then**: the changed lines are in the body, and the two counts are equal
- **TC-5**: a file marked `-diff` with more lines than the cap
  - **Then**: exit 2
- **TC-6**: a file with a NUL byte near its start
  - **Then**: one `Binary files` line, none of its bytes in the changeset, and `note not-shown 1`, which
    `read_context_block` returns; with no such file there is no such note
- **TC-7**: a UTF-16 file marked `diff`, and one with a tab in its name
  - **Then**: both show in the body and are counted, and there is no `not-shown` note

Hidden committed change (AC3), in a round not under a seal:
- **TC-8**: refused, with the file named, exit 1, no round opened and the live index unchanged
  - a configured filter prints the old content; `ident` hides the change; a line-ending conversion hides it; one change is
    visible and `ident` hides another
- **TC-9**: opens
  - the working tree undoes a committed change, and a committed deletion; a checkout with converted line endings has an edit;
    a `working-tree-encoding` file has a committed change and an edit; a configured filter applies only to a file with no change
    in the window; a changed file is excluded from review
- **TC-10**: a filter with only a `smudge` command, on a file that a commit changed and that differs from HEAD
  - **Then**: `clean-filter-configured`, and the command did not run
- **TC-11**: a round-trip step fails on a file with a newline in its name
  - **Then**: exit 1; the name and git's error each stay on one line, escaped
- **TC-12**: HEAD cannot be read
  - **Then**: exit 1

Plan reviewers' history (AC4):
- **TC-13**: a cited file marked `-diff`, and a cited UTF-16 file marked `diff`
  - **Then**: the history artefact shows the earlier changed lines
- **TC-14**: a cited file with a NUL byte
  - **Then**: one `Binary files` line for each commit that has it, and none of its bytes
- **TC-15**: a plan file marked `-diff` in a v2.1 task, with a committed and an uncommitted change
  - **Then**: both parts show their lines
- **TC-16**: the comparison directory cannot be made
  - **Then**: `plan-round-resolve` exits 0 and says `not supplied` with a reason from the fixed set; the changeset helper
    exits 1; the over-cap credit is declined

File-list check:
- **TC-17**: the body call and the uncommitted plan change are exempt; another call with their flags is not

### Non-Functional Test Cases
- **Security**: TC-1, TC-8, TC-10 and TC-11
- **Reliability**: TC-2, TC-12 and TC-16
- **Performance**: the helper's run time on this task's own changeset, before and after, noted in g-; no target

## Test Environment
### Setup Requirements
- Throwaway repositories in temporary directories, with the fixtures those test files have
- A `git` stand-in on `PATH` for the failures that a real repository cannot give

### Automation
- `prove -rQ -j16 t/`; core Perl modules only

## Validation Criteria
- [x] TC-1 to TC-17 pass
- [x] TC-4, TC-5, TC-8, TC-13, TC-15 and the note in TC-6 fail on the code before this task, wherever their content was hidden
- [x] The full suite passes
- [x] `cwf-manage validate` reports no violation

## Decomposition Check
No signal triggered: no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All 17 cases pass; reviews added six.

## Lessons Learned
Seeing the hiding cases fail first proved that the fixtures hid something.
