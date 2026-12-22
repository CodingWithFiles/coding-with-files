# Speed up phase close and test runs - Testing Plan
**Task**: 334 (bugfix)

## Task Reference
- **Tracker ID**: internal-334
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/334-speed-up-phase-close-and-test-runs
- **Template Version**: 2.2

## Goal
Show that a close, `validate` and the suite do less work, give the same answers, and never reuse one that is stale or failed.

## Test Strategy
### Test Levels
- **Unit**: each kept or handed-down answer, in one process: ask, change, ask again. `CWF::Common`,
  `WorkflowFiles`, `TaskState`, `PhaseSetHistory`, `Seal`.
- **Integration**: the same through a gate (`limit_decision`, `commit_closed_refusal`) and
  `CWF::Validate::Workflow::validate`.
- **System**: old and new code on b-'s fixed clone: output, git call counts, times.
- **Regression**: the whole suite; subtest and assertion counts before and after.

### How a failure is made
Tests replace `CWF::Common::capture_git` for a scope with one that fails the first call matching a
pattern and passes the rest on, and counts the calls that match. Where git's own behaviour is the
subject (TC-5, TC-6, TC-7) the test uses real git and a real unreadable file, and skips when modes are
not enforced (running as root).

### Test Coverage Targets
- Each row of c-'s D5 and D8 has at least one test, named in the tables below.
- Each new test is seen to fail first: a reuse test against a version that keeps the old answer, a
  failure test against the code before step 1.

## Test Cases
### Failed calls (D8, NFR4)
- **TC-1** (`t/seal.t`): **Given** a repository with signing required, **when** each key of the filter is
  set in the repository's config in turn, `includeIf.<condition>.path` and `cwf.reviewSigning`
  included, and one in the worktree's own config, **then** `level` refuses and names the key.
- **TC-2** (`t/seal.t`): **Given** no key and no config file at all, **then** `level` is `default`; a normal
  machine is not refused.
- **TC-3** (`t/seal.t`): **Given** git failing once on each config read of `level` in turn, **then** it dies
  naming the call, and the next `level` with the same `reads` asks again and answers.
- **TC-4** (`t/seal.t`): **Given** a message on stderr with exit 1, **then** the refusal shows that text, with
  control bytes escaped.
- **TC-5** (`t/seal.t`): **Given** a global config that cannot be opened, **then** `level` refuses; the same for
  the file under `XDG_CONFIG_HOME`.
- **TC-6** (`t/seal.t`): **Given** signing required and a `.git/config`, then a `config.worktree`, that cannot
  be opened, **then** `level` refuses.
- **TC-7** (`t/seal.t`), the one-call read of changed paths:
  - a waiver that changes a file is refused when it is the oldest seal in the range;
  - an id missing from git's answer dies, and so does one that was not asked for;
  - an empty, a merge and a root seal commit are judged as today, and a range with no seals makes no
    call;
  - a file whose name is 40 hex characters is read as a path.
- **TC-8** (`t/seal.t`): **Given** the round file, the j- range, or `verify-commit` failing once (exit -1, and
  128), **then** the seal is reported as not passing, and the next `records` on the same context asks
  again and passes it.
- **TC-9** (`t/phase-set-history.t`): **Given** each call of the repository checks failing in turn, **then** the
  token is `git-failed`, the violation names the call, and `origin` refuses with it. `no-commits`,
  `shallow` and `partial-clone` are still told apart (TC-17, unchanged).
- **TC-10** (`t/phase-set-history.t`): **Given** a migrated record and git failing on `show $sha^:…`, **then** the
  violation says git failed and does not say to remove the record. A root commit and a parent without
  the file still read as "not the migration commit".
- **TC-11** (`t/phase-set-history.t`): **Given** the historical `ls-tree` failing once with two tasks of one type,
  **then** the first is `git-failed` and the second is answered; the same for the migration record.

### Reused answers (D5, FR2)
| Change | Test |
|---|---|
| New commit; `HEAD` moved to an existing commit; another ref moved | **TC-12** (`t/validate-reads.t`): `validate`, then the change, then `validate` again gives the new answer; and `seals_judge` for a v2.1 task whose history gains a 2.2 header (`t/seal-start.t`) |
| Config changed | **TC-13** (`t/validate-reads.t`): signing becomes required between two `validate` runs |
| A file edited | **TC-14** (`t/workflowfiles.t`, `t/task-state.t`): the project config edited to text of the same length and file time; `load_config` and the status names follow. **TC-12** covers a task's headers |
| Working directory | **TC-15** (`t/find-git-root-worktree.t`): two repositories, with and without an argument |
| Another repository | TC-15, and TC-14 with a second project config |
| A git location variable | **TC-16** (`t/find-git-root-worktree.t`): each variable of the key set, set to the empty string, and unset, between two calls |
| Plain read before a hardened one, with a replace ref | **TC-17** (`t/validate-reads.t`): the replaced commit is still the one judged |
| A file staged | none: no reused answer reads the index (c- D5) |

- **TC-18** (`t/find-git-root-worktree.t`): **Given** the common-directory call failing once in a linked
  worktree, **then** the next call gives the main root: the fallback was not kept. Outside a repository,
  `git init` between two calls is seen.
- **TC-19** (`t/validate-reads.t`): with `reads`, a context asked for with a derived start is built afresh;
  two tasks with the same number text in different repositories do not share one.
- **TC-20** (`t/seal-closure.t`): the close's gates see a commit made between two of their checks in one
  process.

### Less work (FR1)
- **TC-21** (`t/validate-reads.t`): **Given** a fixture with n sealed tasks and the same with 2n, **when**
  `Workflow::validate` runs, **then** the calls about the whole repository (common directory, history
  listing, repository checks, signing level) are equal in number. It counts through `capture_git`, by
  subcommand.
- **TC-22** (manual, g-): calls traced on the fixed clone: a close at most 2,500, `validate` at most 2,000.

### Same answers (FR3)
- **TC-23** (manual, g-): old and new code on the fixed clone print the same `validate` output and exit
  status, and close the phase with the same output.
- **TC-24**: one violation of each kind from the validators whose git reads change, and one refusal by
  each gate of a close. The list, each with the existing test that asserts it, is made in f-; a gap gets a
  test. Two differences are meant, from D8, and appear only when a git call fails: a `git-failed`
  violation or refusal now names the call, and a broken git config stops a gate that ran as unsigned.

### The suite (FR4, FR5, NFR5)
- **TC-25** (script in scratch): per file, how often each subtest name occurs, its assertions, the
  assertions outside subtests and the skips, before and after, with a split file compared as the sum
  of its parts. The only differences are the tests listed here.
- **TC-26**: each of the three scrub files, `t/exec-changeset-reviewers.t` and
  `t/security-review-changeset.t` passes when run alone.
- **TC-27** (manual, g-): one traced suite run lists no write in the real repository, its `.git`, or a fixed
  path that another test file uses.
- **TC-28**: `CLAUDE.md` holds the parallel command, and `shell-hygiene.md` no job count (read, not
  tested).

### Non-Functional Test Cases
- **TC-29** (NFR1, idle machine): the median of three alternated pairs, baseline and final code. A close and
  `validate` at most a third of the elapsed time; the suite at `-j16` at most half the elapsed time and
  three quarters of the CPU time. If the suite is over, d-'s step 7 takes D6.4 and then D6.5.
- **TC-30** (NFR5): the suite passes in those three `-j16` runs of the final code.
- **TC-31** (NFR3): net new production lines, against the goal of 150.

## Test Environment
- Fixture repositories in temporary directories, with a throwaway home (`isolate_git`). No test reads the
  developer's git config, and none uses the network or a database.
- The fixed clone of b-'s Baseline, in scratch.
- Until the machine is idle: `prove -j4` at most, one heavy command at a time, no timings. TC-29 and TC-30
  wait for it; if it is not idle in time, the owner decides whether the task waits (AC5).

### Automation
`prove -rQ -j16 t/`. No CI is configured in this repository. TC-22, TC-23, TC-25, TC-27 and TC-29 are
evidence for this task and are not kept as tests.

## Validation Criteria
- [ ] TC-1 to TC-21 pass, and each was seen to fail first (AC1, AC2, AC6)
- [ ] TC-22: call counts within FR1 (AC1)
- [ ] TC-23, TC-24: answers unchanged but for the two named (AC3)
- [ ] TC-25 to TC-28 (AC4)
- [ ] TC-29 (AC5); TC-30 (AC6)
- [ ] `cwf-manage validate` reports no new violation

## Decomposition Check
As in c-: one signal, no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every case ran; TC-20 is covered by existing subtests.

## Lessons Learned
Tracing the suite's writes found three real leaks, and its stderr one new warning that a passing suite hides.
