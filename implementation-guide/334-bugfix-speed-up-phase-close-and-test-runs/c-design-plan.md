# Speed up phase close and test runs - Design
**Task**: 334 (bugfix)

## Task Reference
- **Tracker ID**: internal-334
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/334-speed-up-phase-close-and-test-runs
- **Template Version**: 2.2

## Goal
Decide where answers from git are kept and for how long, and how the test suite gets shorter.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- The shared git helpers (`CWF::Common`): changes. `find_git_root` keeps its answer (D1);
  `capture_git` and `pinned_git` stay as they are, so no git call is answered from a store unless
  the code that owns the question says so.
- The history and seal checks (`CWF::PhaseSetHistory`, `CWF::Seal`, the round limit in
  `CWF::TaskState`): change. They take answers handed down by their caller (D2, D3), and stop
  reading a failed git call as an answer (D8). Useful, Correct and Efficient gain; Simple loses a
  little, one optional argument on four functions and the two that link them.
- `.cwf/scripts/cwf-manage`: stays. It already runs each validator once.
- The slowest files under `t/`: change (D6).
- Not named by a-: `CWF::Validate::Workflow` (starts the shared read, D2) and
  `CWF::WorkflowFiles::load_config` (its kept answer is wrong after a change of repository, D4).

### D1: Where a directory's repository is
- **Decision**: `find_git_root` keeps its answer for the process, per absolute directory asked about
  (the working directory when none is given) and per value of the variables that move git's search:
  `@GIT_LOCATION_VARS`, `GIT_CEILING_DIRECTORIES` and `GIT_DISCOVERY_ACROSS_FILESYSTEM`.
- Only the answer read from the common git directory is kept. The `--show-toplevel` fallback is
  asked again each time: it also runs when the first call failed, and a failure once must not turn a
  linked worktree's own directory into the kept answer.
- **Trade-off**: Efficient over a sliver of Correct. A repository created, moved or deleted under a
  directory already asked about would be missed. FR2 allows this, and no CwF program does it.
- Rejected: passing the root down. It has about 40 callers in 20 files, several with no caller
  that knows it.

### D2: One set of answers for one read-only check
- **Decision**: `CWF::Validate::Workflow::validate` makes an empty hash, `reads`, and hands it down
  the round-limit check. The code that owns each question looks in it first and stores its answer
  there. It is dropped when `validate` returns. A caller that passes none is answered afresh, as now.
- **Rationale**: this is the pattern already in use, one level up: `Seal::records` keeps its answer
  on the context, `PhaseSetHistory::_check` hands `%memo` down. The lifetime is the scope of a
  variable, so nothing has to be cleared after a commit, and a reader sees which calls share.
- **Trade-off**: Correct and Simple over Efficient. The close's own gates commit part-way through
  and pass no `reads`: they make 166 calls, not worth any risk.
- **Beside `seals`**: `limit_decision` already takes `seals`, records its caller has judged. Given
  those, it asks nothing and does not look at `reads`. `validate` cannot use it: it would have to
  repeat how an uncommitted task and an unreadable history are reported.
- Rejected: a store inside `capture_git`, keyed by the call. It would reach every gate, those that
  commit included, and each new caller would have to know when to clear it.
- Rejected: running validators at the same time, or one git process answering many questions.
  Neither is needed for the target, and the first does the same work on more cores.

### D3: The migration-record check
- **Decision**: `PhaseSetHistory::_migration_commit_why` answers once per task tree and adding
  commit, in the hash it is already handed (`%first`). It is asked for 746 records, and the records
  of one tree share a commit. Without this `validate` stays at about 3,000 calls.

### D4: Answers kept today
Every process-wide variable under `.cwf/lib/CWF/` was read. Those holding an answer from git, or one
that depends on which repository is asked:

| Kept answer | Decision |
|---|---|
| `%HISTORY_V22` (`Seal::seals_judge`) | Goes. It depends on `HEAD` and outlives a commit. Only v2.1 tasks reach it, a few times in a process, so asking again costs little |
| `%memo` (`PhaseSetHistory::_historical_set`) | Stays: per check, by full commit id; failures by D8 |
| `%first` (`_provenance_check`) | Stays: per check; failures by D8 |
| `$ctx->{judged}` (`Seal::records`) | Stays: on one context, by chain and signing level; failures by D8 |
| `$_config_cache` (`WorkflowFiles::load_config`) | Changes: the file is read each time, and the decoded config is reused only when its path and text are the same. File times could miss a quick edit of the same length |
| `$_status_map_cache` (`TaskState`) | Goes: read from `load_config` each time |

The other process-wide variables hold constants, what this run has reported (`%SCAN`, `@OFF_SET`),
messages already shown, locks held, or the installed templates' names (`%LAYOUT_NAMES`), which
belong to the running CwF and not to the repository asked about.

### D5: Which change each reused answer depends on
| Change (FR2) | Answers it can affect | How it is kept right |
|---|---|---|
| A new commit; `HEAD` or another ref moved | history listing, task contexts | `reads` lives for one check that writes nothing |
| Config changed | signing level, history listing (the repository checks behind it) | the same |
| A file edited | project config; task contexts (the headers) | D4 compares the text; `reads` |
| Working directory, another repository, a git location variable | git root | in D1's key |
| | everything in `reads` | keyed by repository root and task path |
| A plain read before a hardened one | none | each answer is stored by the one function that asks, always with the same hardening |
| A file staged | none | no reused answer reads the index |

Fixed by full object ids, so right for as long as they are kept: a context's changed paths, and a
type's templates at a commit. `Seal::verify` is not one of these, as it depends on the signing keys
trusted: its result is kept only on a context, as now.

### D6: The test suite
- **What makes it slow** (measured with the machine busy, so as proportions): three files run for
  235 s, 166 s and 159 s when the rest are done in under 90 s. `t/exec-changeset-reviewers.t` and
  `t/security-review-changeset.t` each run `cwf-manage validate` on this repository, about 160 s of
  each and about a fifth of the suite's CPU. `t/history-scrub.t` starts the privacy scanner 1,614
  times, at about 0.09 s of CPU each.
- **Decision**, in this order, measured after each step, stopping when NFR1's suite targets are met:
  1. D1 to D4.
  2. Run `validate` on this repository once, not twice. The subtest `TC-VALIDATE` moves from
     `t/security-review-changeset.t` to `t/exec-changeset-reviewers.t`, beside `TC-10`. Both keep
     their names and every assertion, and read the output of the one run. Without its own run the
     first file is no longer among the slowest, so it is not split.
  3. Split `t/history-scrub.t` by subject into files of about equal time. The subs that more than
     one of them needs move to one module under `t/lib/CWFTest/`, except where
     `CWFTest::Fixtures` already has one that behaves the same. Subtests move unchanged, and what
     names the file (`t/lib/CWFTest/IOExempt.pm`, comments) follows them.
  4. `CWFTest::Fixtures::isolate_git` turns off git's automatic maintenance, which starts a process
     after each commit, in the throwaway home it makes. That reaches every test calling it.
     `t/security-review-changeset.t` starts to call it.
  5. If CPU is still over target: build the scrub tests' common origin once per file and copy it.
- **Trade-off**: Simple over Efficient. Steps 1 and 2 are estimated to leave the CPU at about 77 %
  of the baseline, against a target of 75 %, so steps 4 and 5 may be needed.
- Rejected: a faster lexer for `CWF::Validate::PerlConventions`, 1.3 s of each `validate`. It finds
  hidden shell calls, and a mistake there would weaken a security check.
- Rejected: asking the scanner about many texts in one run. It would change the scanner's contract
  for the sake of a test.

### D7: The documented command
- `CLAUDE.md` gives `prove -rQ -j16 t/`. `.cwf/docs/conventions/shell-hygiene.md` tells the reader to
  use the project's own documented command.
- **Proof that it is safe**: one traced run of the whole suite lists every file opened for writing,
  created, renamed or removed in the real repository, its `.git` included, or at a fixed path outside
  it. Each is fixed or named in f-. The trace is evidence for this task, not a new gate.

### D8: A failed git call is not an answer
- **Decision**: a function whose answer is kept accepts only the exit codes that answer its question.
  Any other (could not run, killed, a git error) is a failure: reported, never stored.

| Kept answer | Today a failure reads as | After |
|---|---|---|
| Signing level (`Seal::level`) | "signing not required", or no override in the repository's own config | Exit 0 is a value; 1 with nothing on stderr is "not set"; anything else dies |
| Repository checks (`_probe_repo`) | no commits, not shallow, not partial | Exit 0 is yes and 1 is no, for the two that can be answered no; otherwise the existing `git-failed`, naming the call |
| Migration record (`_migration_commit_why`) | "not the migration commit" | A missing parent or path is told apart, as `first_v22` does; otherwise `git-failed` |
| Judged seals (`Seal::records`) | a seal that does not pass | Still reported so for that question, but a list holding one is not kept |
| `%memo`, `%first` | the failure, for the rest of the check | Reported, not kept |

- **Rationale**: the first row lets an unsigned seal pass. Today one failure affects one phase
  file; kept in `reads` it would affect the whole run. The other rows fail closed, with a wrong cause.
- **Why stderr counts**: git also exits 1 for a global, system or `--file` config that exists but
  cannot be opened, and only a warning tells the two apart (measured with git 2.43, together with
  the cases below). A missing file or key prints nothing, so a normal machine is not refused. This
  covers every read `level` makes, the one under `XDG_CONFIG_HOME` included.
- The two reads of the repository's own config, one per scope, become one that asks git to name the
  scope of each key (`--show-scope`), and refuses on a `local` or `worktree` one. Git then decides
  when the worktree file applies, and stops with an error when either file cannot be opened. The
  option needs git 2.26. An older git fails the call, so it refuses, but only where signing is required.
- **Trade-off**: Correct over Simple. A `validate` or a gate that met a broken git config used to
  carry on as unsigned, and now stops and says so.

## System Design
### Component Overview
- **`CWF::Common::find_git_root`**: where a directory's repository is, and the only place that keeps it.
- **`CWF::Validate::Workflow`**: starts and drops `reads`.
- **`CWF::TaskState::limit_decision`**: hands `reads` on; asks and stores nothing itself.
- **`CWF::Seal`**: owns the task context, a commit's changed paths, and the signing level.
- **`CWF::PhaseSetHistory`**: owns the history listing and the checks on the repository before it.
- **`CWF::WorkflowFiles::load_config`**: the project config, by path and text.

### Data Flow
1. `cwf-manage validate` calls `Workflow::validate`, which makes `reads`.
2. For each finished phase file with a recorded limit, `limit_decision` receives `reads` and passes it
   through `_at_limit` and `_round_count` to `Seal::task_context` and `Seal::level`.
3. `task_context` returns the task's stored context, or builds one: `PhaseSetHistory::origin` takes the
   history listing from `reads`. The first time, it checks the repository and reads the listing. A
   stored listing means the checks passed, so neither is asked again.
4. `Seal::records` judges each seal, taking its changed paths from the context, which read them all in one call.
5. `validate` returns and `reads` is gone.

## Interface Design
### Changed signatures
`reads => \%reads` is optional everywhere, and its absence means the behaviour of today:
- `CWF::TaskState::limit_decision($task_dir, $family, $letter, $file, reads => …)`
- `CWF::Seal::task_context($task, start => 0, reads => …)`
- `CWF::Seal::level($root, reads => …)`
- `CWF::PhaseSetHistory::origin($git_root, $base_rel, $task_rel, reads => …)`

A context is taken from `reads` only when asked for with `start => 0`, so one built without a
derived start is never handed to a caller that needs it.

### Data Model
```
reads {
  history => { "<root>\0<base>" => the replayed listing }
  context => { "<task dir>\0<num>" => the task context }
  level   => { "<root>"          => the signing level }
}
```
Each function stores only on success, as D8 defines it. A refusal, a git failure or a repository that
cannot be checked dies or returns before the store, so the next question asks git again (NFR4).

## Constraints
- About 1,930 git calls remain for a close and 1,760 for `validate`, counted from the saved trace
  less the repeats above. The limits are 2,500 and 2,000.
- A `validate` whose history cannot be read asks again for each phase file, as slowly as today.
  That is the price of never reusing a failure, on a run that fails anyway.
- Every `.cwf/` file this task edits, documents included, is hash-tracked.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no, two concerns
- [ ] **Risk**: no; D5 names the test for each change
- [x] **Independence**: yes, D6 could be done separately

One signal, so no subtasks.

## Validation
- [ ] Design review completed
- [ ] Each row of D5 and of D8 has its test in e-

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed. D6.4 was built, measured and removed: no gain. D6.5 was not built: measuring first
showed it could save about 2 s per file.

## Lessons Learned
The trace counted git calls only. Repeated reads of the same files are just as much repeated work, and they
showed only in a profile once the git calls had gone.
