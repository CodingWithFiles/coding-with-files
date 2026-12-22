<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 334
     Window start: 09afcf2e766a36cddeda992b195934c5ea23221b   Run key: 09afcf2e766a-1797966522
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; the rule is split into a half that takes the version, which `resolves_findings` and `validate` both call.
- misalignment-2: applied — minor; `CWFTest::Fixtures::git_calls` replaces the four counters.
- misalignment-3: applied — minor; the comment is back above its own subtest.

# Misalignment review: Task 334, implementation-exec

## What I checked

**Alignment set.** 17 entries, `dropped: 0`, `defects: 1`. The defect is `central-template-pool (applies-when-truncated)`, so the set is slightly degraded. I read that file in full to decide whether it applies. There is no prior round for this lens.

**Entries whose condition is met**

- **`docs/conventions/perl.md`: followed.**
  - `load_config` still reads through `CWF::IO`. The new `decode_json_text` is `read_json`'s own second half, split out and called by `read_json`, so there is no second JSON decoder.
  - Git goes through `capture_git`, `pinned_git` or the existing per-module adapters.
  - The new listing in `Seal::_level` uses `split /^/`.
  - No shell is spawned and only core modules are used.
  - Every new test file declares `use utf8;` and calls `tap_utf8()`.
- **`docs/conventions/git-path-output.md`: followed.** The new `diff-tree --stdin` and `ls-tree` calls carry `-z` and split on NUL.
- **`.cwf/docs/conventions/hash-updates.md`: followed as far as the diff shows.** Each of the ten edited recorded files has a changed `sha256` entry, and no recorded mode changes. I did not recompute the digests; `cwf-manage validate` checks those.
- **`.cwf/docs/conventions/shell-hygiene.md`: followed.** The shipped document now defers to the project's own test command. The job count is only in `CLAUDE.md`, which fits the `docs/` versus `.cwf/docs/` audience split.
- **`.cwf/docs/abstractions/central-template-pool.md`: followed.** `_historical_set` still reads type directories through `phase_entry_name`, and no new consumer bypasses `CWF::TaskLayout`.
- **`docs/conventions/design-alignment.md`: followed.** The removed names (`%HISTORY_V22`, `$_status_map_cache`, `_ensure_status_map`, `Seal::verify`) have no remaining caller under `.cwf/` or `t/`.

**Reuse**

- `reads` extends the existing "answers handed down by the caller" pattern (`%memo`, `$ctx->{judged}`) and is not a new cache layer.
- Moving `GIT_OPTIONAL_LOCKS` into `status_records` removes two caller copies.
- `ScrubFixtures.pm` builds on `CWFTest::Fixtures` and `CWFTest::PrivacyFixtures`, and does not repeat them.
- Failure text goes through the existing `git_failed` and `printable`.

The changeset is well aligned overall. The three findings below are small.

## Findings

1. **`validate` restates a rule that has a declared single home**

   `_agent_close_violation` (`.cwf/lib/CWF/Validate/Workflow.pm:357-360`) used to call `CWF::TaskState::resolves_findings`. It now tests `shared_rounds && keeps_rounds`, with the comment "At v2.2 every phase that keeps rounds resolves its findings".

   `resolves_findings` (`.cwf/lib/CWF/TaskState.pm:1101-1113`) describes itself as "The one statement of that rule". Six other call sites still go through it, in `Seal.pm`, `TaskState.pm`, `cwf-record-finding-resolution`, `security-review-changeset` and `workflow-manager.d/control`.

   The two agree today, so behaviour is unchanged. If the v2.2 rule is later narrowed, the closure gate would follow and `validate` would not.

   The reason for the change is sound: it avoids reading every phase header again. An aligned form keeps the saving. Split out a version-taking half, as `keeps_rounds($version, $letter)` already is, have `resolves_findings` call it, and call that half here.

   Grade: Simple, minor

2. **The same git-call counter is written out four times beside a new shared helper**

   The change adds `git_fails_once` to `CWFTest::Fixtures`, so that tests do not each wrap `CWF::Common::capture_git`. The matching "count the calls" wrapper is hand-written at four new sites:
   - `t/find-git-root-worktree.t:101`
   - `t/find-git-root-worktree.t:119`
   - `t/phase-set-history.t:568`
   - `t/validate-reads.t:134`

   Each repeats `no warnings 'redefine'`, the saved real sub and the `local` override. That is past the project's Rule of Three, and `docs/conventions/perl.md` (The test suite) names `CWFTest::Fixtures` as the home for shared test I/O. A small `git_calls(qr/…/, sub { … })` returning a count would replace the first three. `t/validate-reads.t` counts four patterns at once, so it may reasonably stay as it is.

   Grade: Simple, minor

3. **A new subtest separates an existing comment from the test it describes**

   In `t/task-state.t:86-87` the new subtest "the status names follow the config (Task 334)" sits directly under "Task 294 D5: undef means unrecognised, 0 means recognised at 0%". That comment belongs to `TC-S1..S4`, now at line 110. It currently describes the wrong test and leaves the right one unexplained. Move the new subtest above the comment, or below `TC-S1..S4`.

   Grade: Simple, minor

Relevant files:
- ./.cwf/lib/CWF/Validate/Workflow.pm
- ./.cwf/lib/CWF/TaskState.pm
- ./t/lib/CWFTest/Fixtures.pm
- ./t/find-git-root-worktree.t
- ./t/phase-set-history.t
- ./t/validate-reads.t
- ./t/task-state.t

```cwf-review
state: findings
findings: 3
summary: validate now restates the rule for which phases must resolve findings instead of calling its single home; a git-call counter is copied four times in tests; one test comment is stranded above the wrong subtest
```