<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Phase: implementation-exec   Task: 298
     Review anchor: 29bffff7546bb8f68ec733f4e61fd8ee1d2c4e08   Run key: 29bffff7546b-1791195956
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 decision record partly stale after the reversal: applied — `a-task-plan.md` Open Decisions and `f-implementation-exec.md` Steps 1 and 3 now note the reversal and point to NFR4.

## Security review: Task 298, implementation-exec changeset (round 2)

This round's changeset includes the review fixes and the owner's reversal on symlinks: `escapes_via_symlink` is new and closes the escape.

**(a) Bash injection.** No new shell construction. `basename_index` uses list-form `capture_git(..., 'ls-files', '-z')`. `plan-round-resolve` only swaps its anchor strip for `cited_path`. Clean.

**(b) Git output and input validation.**
- `ls-files -z` is still split on `\0`, and basename extraction now uses `\z`.
- `cited_path` cuts at the first `#` with `index`/`substr`. Its suffix strip is `[0-9]` with `\z`, which TC-298-2 pins.
- `$BARE_RE` is anchored at both ends, and the bare pass only does index lookups, never the filesystem.
- **Out-of-tree guard.** Both probed strings (`$tok` and `$c`) go through `out_of_tree` and `escapes_via_symlink` before either `-e` runs. Every probe is therefore checked.
- **`escapes_via_symlink` is sound.**
  - It `lstat`s each prefix and calls `path_contained` (`Cwd::abs_path` on both sides, prefix check) on any symlink prefix.
  - It returns at the first escaping link, so nothing past that link is touched.
  - A dangling or looping link fails `abs_path`, so it is treated as escaping. An existing and a missing outside target therefore get the same finding, so the output does not act as an existence oracle.
  - It stops at the first missing component. The later `-e` can't succeed through a missing prefix, so nothing is revealed there either.
  - `.` prefixes resolve to `$ROOT` itself, and `..` has already been refused lexically.
- **`plan-round-resolve`.** `cited_path` only shortens the path, and the result still goes through `source_path_refusal` (which includes `path_contained`) before any probe or git call. It is no wider than before.

**(c) Prompt injection.** Finding text interpolates `$tok`. The extractor refuses whitespace, and bare tokens are bounded by `$BARE_RE`, so a token can't inject a line or record syntax. Unchanged in kind.

**(d) Environment variables.** None introduced.

**(e) Pattern risk.**
- `escapes_via_symlink` followed by `-e` is a check-then-use pair with a race window. That is safe here because the only result is one advisory existence line from a single-user tool. If it is reused as a containment gate before a read or write, re-check containment on the resolved path at use time (as `path_contained` callers do), rather than trusting the earlier walk.
- `out_of_tree` stays deliberately looser than `source_path_refusal`, and its comment already says so.

**Integrity.**
- The working-tree sha256 of `MarkdownParser.pm`, `plan-mechanical-check` and `plan-round-resolve` matches the refreshed manifest entries.
- Modes are 0600, 0500 and 0500, all within the ceiling.
- TC-298-15, -19 and -23 write the outside file, the symlinks and the corrupt `.git/index` only inside the `tempdir(CLEANUP => 1)` fixture, never the working repository.

### Findings

1. **Low: the security decision record is only partly updated after the reversal.**
   - **Where:**
     - `a-task-plan.md` § Open Decisions, in the added "Resolved" line: "symlink escape accepted as a recorded risk".
     - `f-implementation-exec.md` Step 3: "`out_of_tree` carries a comment saying … symlinks are an accepted risk".
     - `f-implementation-exec.md` Step 1: "accepted the symlink risk".
   - **What is wrong:** `b-requirements-plan.md` NFR4, `c-design-plan.md` and the code comment now say the escape is *closed* by `escapes_via_symlink`. These three places still say it was *accepted*, and the `out_of_tree` comment no longer says what Step 3 claims. The code is stricter than the record, so nothing is exposed. But the record of a security decision contradicts itself, which is the same defect the previous round flagged with the direction reversed. A later reader could take `escapes_via_symlink` for unrequested hardening that can be removed.
   - **What to do:** In each place, note that the acceptance was reversed at exec on 2026-10-05 and point to NFR4.

No other actionable concerns.

```cwf-review
state: findings
summary: the symlink escape is now closed in code and in the requirements and design, but the task plan and implementation log still record it as an accepted risk — the security-decision record contradicts itself
```