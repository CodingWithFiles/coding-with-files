# Speed up phase close and test runs - Implementation Plan
**Task**: 334 (bugfix)

## Task Reference
- **Tracker ID**: internal-334
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/334-speed-up-phase-close-and-test-runs
- **Template Version**: 2.2

## Goal
Make closing a phase, `validate` and the test suite faster, by the design in c-, without reusing an answer that could be stale or failed.

## Trade-offs
- **Spends / buys**: see c-, per decision. In short: buys Efficient (a third of the time to close a
  phase) and Correct (a failed git call no longer reads as an answer); spends a little Simple (one
  optional argument, `reads`).
- **Expected size**: 220
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Common.pm`: `find_git_root` keeps the common-directory answer (D1)
- `.cwf/lib/CWF/IO.pm`: `decode_json_text`, the decoding half of `read_json`, which calls it (D4)
- `.cwf/lib/CWF/WorkflowFiles.pm`: `load_config` compares path and text (D4)
- `.cwf/lib/CWF/PhaseSetHistory.pm`: `origin` takes `reads` (D2); `_migration_commit_why` answers once
  per tree and commit (D3); `_probe_repo`, `_migration_commit_why`, `_historical_set` tell a failure
  from an answer, and `violations` and `origin` say what failed (D8)
- `.cwf/lib/CWF/Seal.pm`: `task_context`, `level` and `_origin` take `reads`, `_read_seals` reads
  every seal's changed paths in one call (D2); `seals_judge` keeps nothing (D4); `_cfg`, `level`,
  `records` (D8)
- `.cwf/lib/CWF/TaskState.pm`: `limit_decision`, `_at_limit`, `_round_count` pass `reads` on (D2);
  the status map is read each time (D4)
- `.cwf/lib/CWF/Validate/Workflow.pm`: `validate` makes `reads` and hands it down (D2)

### Supporting Changes
- `.cwf/security/script-hashes.json`: refreshed in the commit of each step that edits a `.cwf/` file
- `t/exec-changeset-reviewers.t`, `t/security-review-changeset.t`: one `validate` run (D6.2)
- `t/history-scrub.t`: split; new `t/history-scrub-refs.t`, `t/history-scrub-identities.t` and
  `t/lib/CWFTest/ScrubFixtures.pm` (D6.3)
- `t/lib/CWFTest/Fixtures.pm`: `isolate_git` (D6.4, only if step 7 needs it)
- `CLAUDE.md`, `.cwf/docs/conventions/shell-hygiene.md`: the documented command (D7)
- `BACKLOG.md`: the entry "Two config readers and two config worlds" says the config cache is
  unkeyed; a note that this task keyed it
- Tests, detailed in e-: `t/find-git-root-worktree.t` (D1), `t/workflowfiles.t` and
  `t/task-state.t` (D4), `t/phase-set-history.t` (D3, D8), `t/seal.t` (D8), and a new
  `t/validate-reads.t` (D2, FR1's doubling test)

- **Deletes**: %HISTORY_V22, $_status_map_cache, _ensure_status_map

## Implementation Steps
Each step: write its tests and see them fail, change the code, run the affected test files, refresh
the hashes, commit with `cwf-seal work`. Before a hash refresh, the pre-refresh check in
`.cwf/docs/conventions/hash-updates.md`.

### Step 1: Failed calls are told apart (D8)
First, so nothing kept later can hold a failure.
- [ ] `Seal::_cfg` captures stderr: exit 0 returns the value; exit 1 with nothing on stderr returns
      undef, "not set"; anything else dies, naming the call and showing git's own text through
      `printable`. It tests only that stderr is empty, never its wording, which git translates. With
      `GIT_TRACE` set to stderr every such call refuses; the text shown makes the cause plain.
- [ ] `Seal::level`: the `local` and `worktree` listings become one
      `config --show-scope --no-includes --name-only --list`. The filter on key names stays today's
      Perl one, case-insensitive, applied to `local` and `worktree` lines, with today's message. (Git's
      own `--get-regexp` compares with the lower-cased key, so a pattern in the usual spelling misses
      without a word.) A line that is not a scope, a tab and a key dies.
- [ ] `t/seal.t`'s loop of refused keys covers every key of the filter, `includeIf.<condition>.path` and
      `cwf.reviewSigning` included, and one set in the worktree scope.
- [ ] `records` marks a seal `unread` when the round file or the j- range could not be read, or
      `verify-commit` exited other than 0 or 1; it still reports the seal as not passing, and stores
      the list on the context only when no seal in it is `unread`. Git exits 1 both for a signature
      that does not verify and for an object it cannot read, so that case stays a kept "not passing";
      the comment says so.
- [ ] `PhaseSetHistory::_probe_repo`: `HEAD` is absent only on exit 1; `--is-shallow-repository`,
      `--absolute-git-dir` must exit 0; the partial-clone read is yes on 0, no on 1, as
      `CWF::Upstream` already reads it. Any other result is `git-failed`. This read covers all scopes at
      once, where stderr tells nothing: git is silent about a global file it cannot open, and exits
      128 for the repository's own.
- [ ] The probe returns, with `git-failed`, which call failed (`Common::git_failed`). `violations` shows
      it, and the replay's error it drops today; `origin`'s refusal shows it too.
- [ ] `_migration_commit_why`: when `show $sha^:…` fails, `rev-parse --verify -q $sha^` with exit 1 is a
      root commit, and an empty successful `ls-tree $sha^` an absent file: both
      `not-the-migration-commit`. Anything else is `git-failed`.
- [ ] `violations`: a record whose cause is `git-failed` gets git-failure wording, "git could not say
      …, re-run validate". Today's text advises removing the record, which may be sound.
- [ ] `_historical_set` stores only answers, not failures.

### Step 2: Kept answers that outlive a change (D4)
- [ ] `seals_judge` asks each time.
- [ ] `load_config`: `read_text` each time; when path and text equal the kept pair, return the kept
      config; else decode with `CWF::IO::decode_json_text`. A path that is absent or does not decode
      moves to the next, as now.
- [ ] `TaskState`: `_status_map()` returns the config's map or the default; its three readers call it.

### Step 3: The git root (D1)
- [ ] `find_git_root`: the key is the absolute directory (`Cwd::getcwd` when none is given, else
      `File::Spec->rel2abs`) and, for each variable, whether it is set and its value. No store when the
      working directory cannot be read, or on the fallback path.

### Step 4: One set of answers for `validate` (D2, D3)
- [ ] `PhaseSetHistory::origin(…, reads => …)`: keep the replay under `history` once the probe has
      passed and the replay has no error.
- [ ] `Seal::level(…, reads => …)`, `Seal::task_context($task, start => 0, reads => …)`: as c-. With
      `reads` but without `start => 0`, `task_context` ignores the kept contexts.
- [ ] `Seal::_read_seals` reads the changed paths of all its commits with one
      `diff-tree --stdin --always`, today's flags less `--no-commit-id`, and puts them in the
      entries; `records` takes them from there. No store is needed, and the close's own gates gain
      too.
- [ ] It dies unless the ids answered are exactly the ids asked for. Git exits 0 and says nothing about
      a commit it cannot read, and a waiver or start seal passes only when it changes no file, so a
      missing id read as "no changes" would let one through. `--always` lists a commit with no changes.
      Every line sent ends with a newline (git drops an unterminated last one), and no seals means no
      call. Measured: the same paths as one call per commit, for an ordinary, an empty, a merge and a
      root commit.
- [ ] Tests in `t/seal.t`: an id missing from the answer dies; a waiver that changes a file is refused
      when it is the oldest seal in the range; an empty, a merge and a root seal commit are judged as
      today.
- [ ] `limit_decision` adds `reads` to its option list. In `_at_limit` and `_round_count` the optional
      `$seals` becomes named, `seals => …, reads => …`. `Workflow::validate` passes its hash through
      `_check_files` and `_check_file` to `_agent_close_violation`.
- [ ] `_migration_commit_why`: the hash it is handed keeps the final answer by tree and commit, unless
      `git-failed`, in place of `_first_raise`'s answer by tree.
- [ ] Count the calls of a `validate` and of a close from a trace, against FR1's limits. Counts do not
      depend on how busy the machine is.

### Step 5: The test suite (D6.2 and D6.3)
One commit each, so step 7 can time them apart. The machine is too busy to time them now, so both are
made on c-'s measured shares.
- [ ] Record the subtest and assertion counts per file before any move.
- [ ] Move `TC-VALIDATE` beside `TC-10`; one `validate` run at file level feeds both, with
      `TC-VALIDATE`'s stop when `cwf-manage` cannot run.
- [ ] Split `t/history-scrub.t`: the rewrite and verify subtests stay (lines 121 to 486); `TC-1`, `TC-2`,
      `TC-3`, `TC-11` and the ref-name, inherited `GIT_DIR` and usage subtests go to `-refs`; `TC-4` to
      `TC-10` and the raw-header subtests to `-identities`. Measured shares: about 75, 55 and 60 s of
      189 s, on a busy machine. If one file takes more than half as long
      again as another, move whole subtests until none does.
- [ ] `ScrubFixtures.pm` holds the constants and the subs more than one file uses; a sub used by one
      file stays in it. Each file calls `isolate_git` itself.
- [ ] Compare counts: the total is unchanged but for tests this task adds, and every moved subtest
      name is found once.
- [ ] Run each split file alone, then the suite at `-j4`.

### Step 6: Documents (D7)
- [ ] `CLAUDE.md`: `prove -rQ -j16 t/`.
- [ ] `shell-hygiene.md`: use the project's documented test command; keep the advice on `-v`.
- [ ] The note on the backlog entry, through `backlog-manager`.

### Step 7: Evidence, on an idle machine
- [ ] One traced suite run for writes to the real repository or a shared fixed path (D7). Fix or name
      each.
- [ ] Time a close, `validate` and the suite, before and after, by b-'s recipe.
- [ ] Only while the suite is over target, in this order, measuring after each: D6.4, `isolate_git`
      writes `maintenance.auto=false` to the throwaway home's `.gitconfig` and
      `t/security-review-changeset.t` calls it; then D6.5, the scrub tests' origin built once per file.

## Code Changes
The rule for a config read that names its file or scope:
```perl
# git config exits 1 for "not set", and also for a file it cannot open; only
# the second prints anything.
return undef if $code == 1 && !length($err // '');
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Decomposition Check
One signal of five (Independence: step 5 could be done separately), as in c-. No subtasks.

## Scope Completion
Every step is done in this task. Dropping one needs the owner's approval.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All seven steps done. Step 4 needed one more shared answer, the task's format version, to reach the target.

## Lessons Learned
Ordering the steps so that failed calls were told apart before any answer was kept was right: a kept
failure would have been harder to find later.
