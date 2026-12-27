<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 346
     Window start: 5787d49e5ec6c9c9db460d063bb510d6f41eab23   Run key: 5787d49e5ec6-1798370906
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: declined — minor; the file name is unique in the repository, and an edit to a closed plan costs a review for no reader's gain (Efficient)

# Misalignment review: Task 346, implementation-exec (first round)

I read the changeset whole, the alignment set, `t/lib/CWFTest/Fixtures.pm`, and most of the changed tests in part. I checked the code by reading and grep; I ran nothing.

**State of the alignment set.** The header shows `dropped: 0` and `defects: 1`. The `applies-when` of `.cwf/docs/abstractions/central-template-pool.md` is truncated. The visible part concerns workflow templates and phase sets, which this change does not touch, so I judged it not applicable from a partial condition.

## What I checked

- **`.cwf/docs/conventions/tmp-paths.md`** (applies: the change builds and removes scratch paths). Followed.
  - The sweep asks `CWF::Common::scratch_parent` for the path instead of copying the dash rule.
  - The scratch base stays independent of `$TMPDIR`, and no shipped code changes.
  - The payload-capture test writes to `/tmp/<dash>-tool-check`. That is the hook state directory the convention names as an exception, with its own dash rule. The test asserts the directory exists before removing it, so drift from the hook's rule would fail the test.
- **One place for the clean-up.** `Fixtures.pm` is the right home. All 206 `t/*.t` files refer to it, and `t/test-suite-io.t` already requires each one to call `tap_utf8()`, so a new test cannot miss the clean-up unnoticed.
- **Removal is complete.** None of the list names that `d-implementation-plan.md` says are deleted remain under `t/`. The `File::Path` imports left in the thirteen tests are still used. The remaining `chdir` `END` blocks and `CLEANUP => 1` calls are kept on purpose by the requirements.
- **Reuse of a directory lister (considered, not a finding).** `CWF::GitHooks::dir_entries` has the same contract as the inline `opendir` in `Fixtures.pm:51-52`: an absent directory is empty, and any other failure is reported. Using it would load a git-hooks module and its dependencies into every test file to save about one line. Inline `opendir`/`readdir` is also the common form across `.cwf/lib` and `t/`. The name-or-name-dash match has the same form as the one at `.cwf/lib/CWF/ActiveHours.pm:362`.
- **Older duplicate (considered, not a finding).** `scratch_of` in `t/plan-round-resolve.t:106-112` and `scratch_tree` in two capture tests build the scratch path by hand. That predates this task, and the change only removes the list pushes beside it.
- **`.cwf/docs/conventions/standing-requirements.md`** (applies). The spliced block in `b-requirements-plan.md` matches the source by eye, and the trade-offs name their objectives.
- **`docs/conventions/cross-doc-references.md`** (applies: new phase files refer to other documents). One divergence, below.
- **Not triggered:** session hygiene, shell hygiene, subagent tool selection, worktree process and design alignment. The commit-message convention applies when a commit is written, and no commit message is in the changeset.

## Findings

1. **A reference to a named section is not written as a link**

   `b-requirements-plan.md:61-62`, in the constraint that `CWF::Common`'s scratch base stays independent of `$TMPDIR`, cites the convention as a bare file name plus a quoted heading. `docs/conventions/cross-doc-references.md` says to write new references to part of another document as a markdown link to the heading. The bare name also omits the directory, so a reader cannot follow it. `a-task-plan.md:60` has the same bare file name, without a heading.

   Fix: link to `.cwf/docs/conventions/tmp-paths.md#sandbox-alignment`. Nothing depends on this. If editing an already sealed phase file would cost another round, declining it is reasonable.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the test clean-up reuses the project's scratch-path helper and shared test library as it should; only divergence is a planning-doc reference to the temp-path convention given as a bare file name and quoted heading instead of a followable link
```
