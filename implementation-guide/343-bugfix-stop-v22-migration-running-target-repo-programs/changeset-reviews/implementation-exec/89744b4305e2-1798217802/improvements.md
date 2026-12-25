<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 343
     Window start: 89744b4305e21b7212d49eb0177adbeacc662666   Run key: 89744b4305e2-1798217802
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: declined — minor; reading the whole file also names one that opens but cannot be read to its end, where the shorter read would leave a bare git failure. The files are small, so the second read costs little (Efficient)
- improvements-2: applied — minor; the subtest goes, as the refusal table's "a missing file" row already proves it (Efficient)
- improvements-3: applied — minor; the shared `git_must` and `git_output` replace `git_in` (Simple)
- improvements-4: applied — minor; the two mode cases use `permissions_enforced` and `mode_guard` (Correct)

## What I checked

I read the changeset and compared it with the code it touches:
- the migration script: `./.cwf/scripts/migrations/migrate-v2.1-to-v2.2`
- the git helpers in `./.cwf/lib/CWF/Common.pm`
- `CWF::CommittedStore`, `CWF::PhaseSetHistory` and `CWF::IO`
- the test library: `./t/lib/CWFTest/Fixtures.pm`

This was by reading only. I ran nothing.

**Production code: mostly reuses what exists.**
- It uses `@GIT_LOCATION_VARS`, `pinned_git`, `status_records`, `paths_differing_from_head`, `CWF::IO::write_bytes`, `display` and `error_line`.
- No existing helper builds a private git directory. The nearest relative, the private index in `security-review-changeset`, solves a different problem, so `own_git_dir` is not a duplicate.
- `at_head`'s "absent or unreadable" test resembles `CWF::CommittedStore::load`. That sub accepts only mode 100644, takes a parser and compares the working copy. Using it for links and arbitrary blobs would add code, so the four lines here are the smaller choice.
- The new `status_records` argument is one defaulted parameter, and its other callers are unchanged.
- `print_unreadable_dirs` factors out a block that now has two callers. `record_state` loses its own `ls-tree` and the `git-failed` state, which is a real reduction.
- `head_modes` with `head_paths` as a thin wrapper avoids a second listing routine.
- The `owner_confirms` edit is in code its own comment calls unreachable. It is still needed while that code stays, because the private directory's `HEAD` never moves.

The findings below are all small. One is in production code and three are in the tests.

## Findings

1. **The readability probe reads each whole file and throws the bytes away**

   In `changed_paths`, `CWF::IO::read_bytes($disk)` runs on every regular file HEAD holds in the tree, only to test `defined`. `paths_differing_from_head` then has git read the same files again. `read_bytes` already takes `head => N`. By my reading, `head => 0` opens the file with the same refusals and returns an empty, defined string. So `read_bytes($disk, head => 0)` answers "can it be opened" without loading the content. What is lost: a file that opens but fails part way through a read would no longer be named "cannot be read". `hash-object` would then fail and the sub would die instead.

   Grade: Efficient, minor

2. **The subtest "a deleted file is not called unreadable" repeats a case in the refusal table**

   In `./t/migrate-v21-to-v22.t`, the `@REFUSED` row "a missing file" already deletes a tracked file, expects exit 2, and matches `qr{/notes\.txt$}m`. That end anchor fails if "(cannot be read)" is appended, so the row already proves the claim. The separate subtest differs only in deleting a phase file, which takes the same branch in `changed_paths`. The eight-line subtest can go. What is lost: the explicit label for that part of TC-8, which a word in the row's label would keep.

   Grade: Efficient, minor

3. **The new `git_in` helper re-creates `git_must` and `git_output`**

   The new `git_in` in the same test file runs git in a repository, dies on failure and returns the output. `CWFTest::Fixtures` already exports `git_must` (run or die) and `git_output` (stdout or die). Most new calls ignore the output and could be `git_must`. The few that read an id could be `git_output` plus a `chomp`. Several other test files carry their own `git_in`, so this adds one more copy. The saving is small.

   Grade: Simple, minor

4. **The root check for the mode cases is hand-rolled where the fixture library has a probe**

   The refusal subtest skips its two mode cases on `$> == 0`, and restores modes with a trailing `chmod`. `CWFTest::Fixtures::permissions_enforced` exists for this. Its header says that `$> == 0` is only a proxy, which misjudges a non-root process with `CAP_DAC_OVERRIDE` or a filesystem that ignores mode bits. There these two cases would fail for the environment's sake. Most other tests that rely on denied access use the probe. `mode_guard` likewise restores the mode even if the case dies. An older block in this same file also uses `$> == 0`, so the change matches its neighbour but not the shared helper.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 4
summary: production code reuses the existing git helpers well; small savings remain: a readability check that loads whole files where a zero-byte read option exists, one redundant deleted-file subtest, and test code that re-creates the shared git runner and permission probe
```