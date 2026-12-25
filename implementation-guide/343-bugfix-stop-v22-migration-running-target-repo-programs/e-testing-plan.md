# Stop v2.2 migration running target repo programs - Testing Plan
**Task**: 343 (bugfix)

## Task Reference
- **Tracker ID**: internal-343
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/343-stop-v22-migration-running-target-repo-programs
- **Template Version**: 2.2

## Goal
Define test strategy and validation approach for Stop v2.2 migration running target repo programs.

## Test Strategy
### Test Levels
- **System**: the migration script run as a process against fixture repositories, as
  `t/migrate-v21-to-v22.t` does now. Every case below is one of these unless it says otherwise.
- **Regression**: the whole suite, and the existing cases of that file with no line changed.
- **By reading**: the survey, help and docs (TC-13).

### Test Coverage Targets
- Each closed route of the design's Routes table has a marker case (AC2).
- Each row of FR4's table has a case, on a file that is neither a phase nor a review file where the
  row's "Today" makes that distinction (AC5).
- Each FR5 case runs as a report and as a `--write`, except the committed record's, which AC6 asks of `--write`.

## Test Cases
### Functional Test Cases
**The three runs** are a report, a report on a tree whose `--write` stopped at another commit, and a
`--write`. A marker is a program that appends its name to a file outside the target.

- **TC-1 monitor, filters, submodule, hooks**: *Given* a target whose config names marker programs as the file
  monitor and as a filter in its `clean` and its `process` form, whose submodule's config names a
  monitor, and whose hooks directory holds a marker for each hook git has, *when* the three runs are made,
  *then* no marker has run. Each kind has its own target
- **TC-2 fetch**: *Given* a partial clone that lacks a phase file's object, with one target each for a
  marker as `uploadpack`, as `core.sshCommand`, as an `ext::` remote, as a transport alias, and for a bundle that holds the
  object, *when* the three runs are made, *then* no marker has run, the object is still missing and
  the run refuses the tree
- **TC-3 the markers can fire**: *Given* the script as it was before this task, *when* TC-1 and TC-2 run
  against it, *then* each marker but the hooks' runs in at least one of the three runs. A manual step,
  recorded in g-
- **TC-4 the operator's environment**: *Given* TC-1's monitor target, *when* the runs are made with
  `GIT_COMMON_DIR` set to its git directory, *then* no marker has run. *Given* a user-level config whose
  monitor is the relative path of a program in the target, *then* that has not run either
- **TC-5 the project config**: *Given* a target whose `status-values` differ from those of the
  repository the migration is run from, *when* a report is made, *then* the latter decide whether a
  phase counts as started, as before the fix
- **TC-6 accepted**: *When* `--write` runs, *then* it writes a tree which holds: a filtered file whose bytes equal
  HEAD's; a symlink whose target equals HEAD's; an ignored file, by `.gitignore` and by
  `info/exclude`; a file whose executable bit alone changed, and that bit is kept
- **TC-7 refused for its content**: *When* `--write` runs, *then* it exits 2, names the path and writes nothing,
  for a file outside the phase and review files that is: edited; edited behind an index flag;
  different by a line-ending conversion, with that cause named; missing, plainly and behind a flag;
  replaced by a symlink; a symlink to another target, plainly and behind a flag
- **TC-8 refused for its state**: *Then* the same, for: a staged edit, a staged removal, a staged executable bit, an intent-to-add file,
  an untracked file, a file and a directory that cannot be read (each
  named as unreadable, and a deleted file never so), a submodule that is clean and one that is dirty
- **TC-9 links in the migration's own places**: *Given* a symlink in place of a phase file, and one under a review directory,
  *when* `--write` runs, *then* it is refused and nothing at the link's target changed
- **TC-10 undo**: *Given* a stopped `--write` at the same commit, *when* it runs again, *then* the tree
  is undone and written, and any other change beside its output is refused (existing cases)
- **TC-11 unreadable objects**: *Given* a clone that lacks a phase file's object, one that lacks the task directory's tree object, one
  that lacks a subdirectory's, and one that lacks the committed migration record's, *when* a report and a `--write` run,
  *then* each exits 2, names the tree and says that the object is missing and to use a full clone, and
  the working tree is unchanged. A later tree is said not to be examined, and one named by `--exclude` lets the
  others be reported
- **TC-12 formats**: *Given* a SHA-256 target, one with a split index and a linked worktree, *when* `--write`
  runs, *then* each is written
- **TC-13 survey and text**: every row of the design's survey is checked against the shipped code; the
  help of the migration and of `cwf-history-scrub`, and `INSTALL.md`, say what D2 to D5 promise; no
  refusal names `git status`, `ls-files` or `check-attr` as a step

### Non-Functional Test Cases
- **Security**: TC-1 to TC-4.
- **Reliability**: the target's index file is byte-identical after a refused `--write`, and no temporary
  directory is left behind by a run, an exit on an unreadable object included.
- **Usability**: TC-7, TC-8 and TC-11 check that each refusal names its path and cause.
- **Performance**: none.

## Test Environment
### Setup Requirements
- Fixture repositories in temporary directories, with `HOME` and git's environment isolated by the
  fixture library. No network and no database. The target's submodule is a local repository.
- Cases that need file modes are skipped for root.
- A case whose fixture this git cannot make (SHA-256, `ext::`) is skipped with the reason.

### Automation
- `prove -rQ -j16 t/`, which runs `t/migrate-v21-to-v22.t` with the rest.

## Validation Criteria
- [ ] TC-1, TC-2 and TC-4 to TC-12 pass, and TC-3 is recorded with its output
- [ ] TC-13 is recorded, row by row
- [ ] The existing cases of `t/migrate-v21-to-v22.t` pass with no line changed
- [ ] The whole suite passes, and `cwf-manage validate` reports no violation

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every case was run; see g-testing-exec.md. TC-9 was incomplete until then.

## Lessons Learned
A test that a program did not run also needs the run's exit status, and a run that shows the program can start.
