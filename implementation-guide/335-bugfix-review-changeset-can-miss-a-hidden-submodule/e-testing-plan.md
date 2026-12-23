# Review changeset can miss a hidden submodule - Testing Plan
**Task**: 335 (bugfix)

## Task Reference
- **Tracker ID**: internal-335
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/335-review-changeset-can-miss-a-hidden-submodule
- **Template Version**: 2.2

## Goal
Show the defect through CwF's own helpers on today's code, then show that no ignore setting
changes what they answer, and that a submodule git did not stage always stops them.

## Test Strategy
### Test Levels
- **Unit**: where `capture_git` puts the option (`t/common.t`).
- **Integration**: `t/hidden-submodule.t` runs the real helpers and `CWF::Seal` on throwaway
  repositories holding a submodule.
- **Regression**: the full suite, with no expectation changed.

### Test Coverage Targets
- Every answer FR1 lists, in every place a setting can live, compared with no setting.
- Every new stop: on a hit, when the check itself fails, and the cases that must not stop.
- Every place that carries the option: a test fails when it is removed.

## Test Cases
**Settings** below means `all` in `.gitmodules`, in `submodule.<name>.ignore` and in
`diff.ignoreSubmodules`, each on its own. "As with no setting" compares with the same steps run
on a repository without one, so the expected answer is measured and not written by hand.

### Functional Test Cases
- **TC-1** (FR1, D1): the option's place
  - **Given**: a stand-in `git` that prints its arguments
  - **When**: `capture_git` runs `diff`, `diff-tree`, `diff-index`, `diff-files`, `log` and `show`,
    alone and behind `-c x=y`, `-C dir`, `--git-dir=x`, `--git-dir x` and `--no-replace-objects`;
    and `status`, `rev-parse`, `for-each-ref --format=log`, `-c log`, no arguments
  - **Then**: the option comes directly after the six commands and nowhere else; a caller's own
    later value stays after it; the caller's array is unchanged

- **TC-2** (AC1, AC5): a moved submodule in the changeset
  - **Given**: a v2.2 task whose committed work adds, removes or moves a submodule, per setting
  - **When**: a review round opens
  - **Then**: the changeset body, its file list and its count are as with no setting

- **TC-3** (AC1, AC5): a moved submodule not yet committed
  - **Given**: the same three states in the index and in the working tree, per setting
  - **When**: a round opens; the closure gate is asked; the commit hook runs on a phase's commit
  - **Then**: each refuses as with no setting and names the submodule's path

- **TC-4** (AC1, AC5): seal and squash checks
  - **Given**: a seal commit that also moves a submodule; a squash whose tree has a moved one
  - **When**: the chain and the squash are judged, per setting
  - **Then**: both are refused as with no setting

- **TC-5** (AC1): `cwf-seal work` finds a move
  - **Given**: only a moved submodule to commit, per setting
  - **When**: `cwf-seal work` runs in an exec phase
  - **Then**: it commits the move and never says "nothing to commit"

- **TC-6** (AC2): edited and untracked-only
  - **Given**: a submodule with an edited file, with `all`, `dirty` and no setting; one with only
    an untracked file, with `all`, `none` and no setting
  - **When**: a round opens and the closure gate is asked
  - **Then**: the edited one is refused, with advice; the untracked-only one is neither listed nor
    refused. After following the advice, both pass

- **TC-7** (AC7): staging skips the submodule, v2.2
  - **Given**: `all` set, a stand-in `git` whose `add` skips a tracked submodule that has moved
    unless given `-f`, and a moved submodule beside another change; and a tracked file replaced
    by a submodule
  - **When**: `cwf-seal work` runs; then a round opens
  - **Then**: `cwf-seal work` exits 1, names the submodule, says nothing was committed, and `HEAD`
    has not moved; the round gives the uncommitted refusal. After the advice, with the setting
    still on, both go through

- **TC-8** (AC7): staging skips the submodule, v2.1
  - **Given**: as TC-7, in a v2.1 task, run from the main checkout and from a linked worktree
  - **When**: a round opens
  - **Then**: it exits 1, names the submodule and opens no round. After the advice it opens

- **TC-9** (AC7): what must not stop
  - **Given**: other work beside an edited submodule; a planning phase beside a moved one; a v2.1
    round with a moved one that an active exclusion rule sets aside
  - **When**: `cwf-seal work`, `cwf-seal work` and the round run
  - **Then**: each goes through

- **TC-10** (AC7): `--add` with a name git would read as a pattern
  - **Given**: a moved submodule whose name holds `[` and `*`, staging that skips it, and a
    planning phase
  - **When**: `cwf-seal work --add=<that name>` runs, with the name as it is, after `./`, and as
    an absolute path
  - **Then**: it stops and names the submodule

- **TC-11** (NFR4): a check that cannot run
  - **Given**: a stand-in `git` that fails only the new check's call; one that fails only the
    staged check's call; one that prints a record the check cannot parse
  - **When**: `cwf-seal work` runs, and for the first and last a v2.1 round opens
  - **Then**: each exits 1 with a message under the helper's prefix, says nothing was committed or
    no round was opened, and `HEAD` has not moved

- **TC-12** (AC9): a closed phase and a hidden move
  - **Given**: a closed phase, then a commit that moves a submodule, per setting
  - **When**: the closure gate judges the phase again
  - **Then**: it reads as open

- **TC-13** (AC9): the changelog's command
  - **Given**: a history with a hidden add, move and removal, one of them on a side branch, and a
    commit that touches only a file
  - **When**: the command runs as the changelog prints it
  - **Then**: it lists the three and not the fourth

- **TC-14** (D3): `status` with a hidden submodule
  - **Given**: a moved, an edited and an untracked-only submodule, per setting
  - **When**: `status_records` and `cwf-manage`'s check for uncommitted changes run
  - **Then**: each lists all three, as with no setting

### Non-Functional Test Cases
- **Failing first (AC5)**: `t/hidden-submodule.t` runs on today's code before any fix; f- lists
  which cases fail. A case that passes there stays as a guard.
- **Nothing else changed (AC3)**: the no-setting answers recorded on today's code equal those after
  the fix; the full suite passes with no expectation changed.
- **Each rule is held (AC6)**: in a scratch copy, remove the option from `capture_git`,
  `status_records`, `dirty_records` and the new check, and put back the two direct calls, one at a
  time. Each makes a test fail.
- **Closed phases (AC8, NFR5)**: `cwf-manage validate` prints the same before and after.
- **Size**: net production lines against the goal of 40, reported in g-.

## Test Environment
### Setup Requirements
- Repositories in temporary directories, with the user's git configuration kept out
  (`isolate_git`). Submodules are nested repositories added by path; nothing is fetched.
- The stand-in `git` goes first on `PATH` and passes everything else to the real one.
- git 2.43 is what this machine has. The newer git's staging is imitated by the stand-in, from
  what git's own source does; it has not been run here.

### Automation
- `prove -rQ -j16 t/`. The new file is in `t/`, so it runs with the suite.

## Validation Criteria
- [ ] TC-1 to TC-14 pass, and the ones that show the defect are recorded failing first
- [ ] The full suite passes with no expectation changed
- [ ] Every removal in the AC6 check makes a test fail
- [ ] `cwf-manage validate` prints the same before and after
- [ ] Net production lines reported

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All 14 cases run; see g-. TC-7, TC-8 and TC-10 gained cases in f-.

## Lessons Learned
Trying one spelling of a path is not enough where a program resolves the others differently.
