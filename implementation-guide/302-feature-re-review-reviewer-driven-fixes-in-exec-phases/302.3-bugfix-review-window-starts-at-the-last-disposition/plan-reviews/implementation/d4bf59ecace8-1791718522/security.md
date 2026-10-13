<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Plan type: implementation   Task: 302.3
     Plan revision: d4bf59ecace87c5599e95ace3c307c213f86f285   Run key: d4bf59ecace8-1791718522
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 literal pathspecs: applied — in status_records' fixed argv.
- 2 exit-0 unreadable-directory test: applied — mode-000 subdirectory case in Step 5.
- 3 device skip follows symlinks: applied — lstat; symlink-to-/dev/null refuses.
- 4 symlinked task dir: applied — delete's same-path check reused, with a test.
- 5 malformed run name escaping: applied — Step 6 case.

I reviewed the 302.3 implementation plan (`/home/matt/repo/coding-with-files/implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/d-implementation-plan.md`) for security. Verdict: **findings** — two small gaps, three minor ones.

**Inputs:** This is the first round on this plan file, so there is no same-file predecessor or change record. The design-phase security report is marked as the security lens, and I used it. I did not open the eight source-history artefacts, because nothing I assessed depended on them. Instead I read the current code in `TaskState.pm`, `Common.pm`, `delete` and the parent `c-design-plan.md` D-C/D-D.

**Last phase's design findings are carried into this plan:**
- Stderr is merged in `status_records`, and the caller's git context is passed in.
- Every record that is neither ignored nor a device refuses, and there is a nested-repo test.
- Symlinks are checked at every level of the D4 walk.
- A `# credited` record is read from the context block only, with a diff-body test.

**What is sound:**
- **Step 0's probe input is validated.** The probe gets a 40-hex value checked by `$REV_RE`, both in `round_record_read` (`TaskState.pm:1088`) and in the waiver grammar (`:2440`). That rules out option injection.
- **A failed probe fails safe.** `tree-absent` or `probe-failed` declines, which widens the window.
- **D1 does not echo `--reason`,** and a test checks that.
- **No new exec, hook, env-var read or allowlist change.**

**Findings**

1. **Step 5 / D3 — the new caller does not state `--literal-pathspecs`.** `capture_git` does not add it (`Common.pm:398`). In `delete` it comes only from that script's own `@git` prefix (`delete:233-234`). The plan's `status_records(\%capture_opts, \@git_prefix, $dir_rel)` leaves the prefix to each caller, and Step 5 says nothing about what `checkpoints-branch-manager` passes. Today a task directory name is a plain slug, so this is FR4(e): safe here, but the next caller can drop it. **Fix:** have `status_records` always put `--literal-pathspecs` in its fixed argv (it is harmless when repeated), or require it in Step 5 for `task_record_gaps`.

2. **Step 5 — no test for the exit-0 unreadable-directory warning.** This is the fail-open case that merging stderr exists to catch. The test "git cannot be read ⇒ refuse" covers git failing, not git succeeding with a warning. **Fix:** add a test with an unreadable subdirectory inside the task directory (mode 000), where `create` and `verify` must refuse with the merged warning named.

3. **Step 5, minor — the device-placeholder skip needs `lstat`.** Perl's `-c`/`-b` follow symlinks, so an untracked symlink to `/dev/null` in the task directory would be skipped silently instead of refused. **Fix:** test after `lstat`, and add "untracked symlink to a device ⇒ refuse" to the test list.

4. **Step 5, minor — a symlinked task directory is not addressed.** `delete` refuses one, or one with a symlinked level above it in the task tree (`delete:236-245`), because git status on a link does not look at the files inside its target. `task_record_gaps` has no such check, so a symlinked task directory could pass `create` without its contents being checked. **Fix:** reuse `delete`'s same-path check and refuse, or state why it is out of scope.

5. **Step 6, minor — D4 has no control-character test.** D4 now returns names it used to drop (`malformed`), and those are arbitrary directory entries printed on stderr. Step 5 tests escaping, but Step 6 does not. **Fix:** add a malformed run name containing an escape sequence, and assert the output goes through `printable`.

```cwf-review
state: findings
summary: completeness guard leaves literal pathspecs to each caller and has no test for git's exit-0 unreadable-directory warning; device skip follows symlinks; symlinked task dir unguarded; malformed run names untested for escaping
```