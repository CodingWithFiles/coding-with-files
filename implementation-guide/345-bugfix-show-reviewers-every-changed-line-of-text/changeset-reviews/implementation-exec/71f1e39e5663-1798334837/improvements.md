<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 345
     Window start: 71f1e39e566386012abb560f86b887daea2a5eac   Run key: 71f1e39e5663-1798334837
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; same change as misalignment-4 (Simple)
- improvements-2: applied — minor; the two-commit repository is built from the shared fixtures (Simple)

I read the whole changeset. I compared its new code with `CWF::Common`, `CWF::IO`, `security-review-changeset`, `plan-round-resolve`, the v2.1 migration, and the test fixtures. I ran nothing, so the findings come from reading the code.

**Shipped code: no findings**
- `isolated_git_opts` overlaps `own_git_dir` in `./.cwf/scripts/migrations/migrate-v2.1-to-v2.2:319`. They share only the few lines that write `config`, `HEAD`, `refs` and `info`. The migration also needs a work tree, an index and an exclude link. That is two uses, below the Rule of Three, and the design records the choice.
- `pinned_git` cannot replace it, because it does not neutralise attributes or `core.bigFileThreshold`.
- The new code reuses what exists:
  - `head_commit`, `_scratch_levels`, `git_failed`, `append_text` and `$ARGV_BATCH`
  - `refuse_clean_filters`, which is extended rather than copied
  - `scrub_token` and `display`
- `numstat_rows` serves both the count and the marking, so the numstat arguments have one home.
- `@base_notes` now feeds the final block too, which removes a duplicated list.
- `isolated_opts` and `comparison_opts` both cache the directory, but they fail differently (exit 1 or soft, against `not supplied`). Merging them would save little.
- On the credit path, the marking numstat and the count are the same call when no file is binary. Removing the repeat would tie two simple functions together to save one short git call, so I do not raise it.

Both findings are in the tests.

## Findings

1. **New byte helpers in `t/security-review-changeset.t` repeat helpers already in that file**
   - `put_bytes` (line 3766) and `commit_bytes` (line 3768) do the work of `put` (line 2345) and `commit_files` (line 3633).
   - The only difference is that the old pair encodes text as UTF-8. Every value the new cases write is ASCII, including the NUL-interleaved UTF-16 strings, the CRLF lines and the `\0SECRET-BYTES` blob. UTF-8 encoding leaves those bytes unchanged.
   - `commit_files` also handles the tab and newline file names these cases use.
   - Both new helpers can go, with their calls pointed at `put` and `commit_files`. If a byte-exact name is wanted for clarity, `CWFTest::Fixtures::write_file_bytes` already provides it.
   - `failing_git` (line 3930) also finds the real git with its own `grep` over `$PATH`, while `real_git` in the same file (line 4043) does that and dies when there is none. Calling `real_git()` replaces that line.
   - What is lost: the fixture files' 0600 mode, which no case checks.

   Grade: Simple, minor

2. **`_two_commit_repo` in `t/common.t` rebuilds shared fixtures and drops their failure checks**
   - The helper (line 944) runs its own init, identity options, add, commit and `rev-parse`.
   - `./t/lib/CWFTest/Fixtures.pm` already has these: `create_git_repo($base, unborn => 1)` (line 868) for a repository with an identity and no commit, `write_file_bytes` (line 250), and `commit_all` (line 1030), which stages, commits and returns the id. `t/common.t` already loads that module.
   - With them, the helper is one repository call and a loop of write and `commit_all`.
   - `unborn => 1` matters, because the first subtest asserts that the log holds exactly two commits.
   - The current version ignores every git exit code, so a failed commit shows up later as a confusing assertion. `commit_all` dies and names the step.
   - What is lost: the inline `commit.gpgsign=false`. `commit_all` does not set it, so a developer who signs by default needs `isolate_git` or a `git_must($repo, 'config', 'commit.gpgsign', 'false')` line.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: shipped code reuses existing helpers; only the tests duplicate, with new byte-writing, commit, real-git lookup and two-commit repository helpers that existing test fixtures already cover
```