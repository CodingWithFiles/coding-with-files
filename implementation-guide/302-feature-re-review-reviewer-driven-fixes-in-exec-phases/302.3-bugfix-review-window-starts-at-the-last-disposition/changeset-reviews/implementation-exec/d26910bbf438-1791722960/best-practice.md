<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 302.3
     Review anchor: d26910bbf4382f6fc6350ecb7ff5d4b8fbacfb82   Run key: d26910bbf438-1791722960
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Best-practice review: implementation-exec, Task 302.3 (fix round 2)

**Sources consulted.** I enumerated all five listed directories, and every one was readable. Of the Perl sources I read subroutines, control-structures, variables, values-expressions, code-layout, error-handling, documentation and testing-debugging. Of the Claude Code sources I read `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/coding-best-practices.md`. It is the only one that bears on the one skill-doc wording change; the others cover hooks, CLAUDE.md and settings, which this change does not touch. I sampled one golang file and one postgres file to confirm they could be read. They do not apply, because the changeset has no Go or SQL.

**What follows the sources:**
- `preserved_rel`: the postfix `unless` paired with a ternary is now a plain block, as control-structures.md #63/#65 recommend. It still uses `return undef` rather than `return;` (subroutines.md #124). That matches the rest of the function, and a bare `return` would collapse a pair inside hash construction, so I did not raise it.
- `is_decline_reason` now replaces the three direct `$DECLINE_REASON{...}` lookups, so there is one predicate for the set (values-expressions.md #50).
- `tracked_reports`: both git calls fail closed together, and the small `$set` closure is within the tiny-anonymous-sub exception (subroutines.md #115/#123).
- Moving the cache into `resolve_anchor_from_baseline` is safe. All three callers (lines 412, 652 and 1406) use it in scalar context.
- The new "edited after staging" test reuses the existing round directory, so it leaves the round file staged but changed in the worktree. It therefore fails against the old code, as testing-debugging.md #234 requires.

**Findings (advisory):**

1. **Two of the three new decline branches have no test** (testing-debugging.md #232/#233). In `round_records`, the `record-unreadable` decline now has three triggers:
   - the wf file cannot be read (`!defined $found`);
   - there is more than one `Run key:` line, so `exec_run_key_get` returns `(1, undef)`;
   - the key does not match `RUN_KEY_RE`.

   Only the third has a test, the new `not-a-key` subtest; `e_repo` writes no `Run key:` line, so that subtest is a lone malformed key, not a duplicate. Nothing in `t/security-review-changeset.t` covers the other two. The f-file's Round 2 note says an unreadable, duplicated or malformed key line declines the phase, which is more than the tests show.

2. **`count_production_lines` fixes a context problem with layout instead of `scalar`** (subroutines.md #119; code-layout.md #7, #12). The bug was `capture_git` being called in list context. The new code is an `if`/`else` that puts two statements on one line and leaves out the final semicolons in both blocks. `(scalar capture_git(@argv), 1)` states the intent directly and keeps the original single assignment.

3. **The `resolve_anchor_from_baseline` cache could be simpler** (control-structures.md #64/#65; documentation.md #93; R3):
   - It uses a postfix `unless` on an assignment. That form is meant for statements that exit, like `return` or `next`.
   - The `[...]` / `->[0]` wrapper is left over from the old list-based `$baseline_once`. `_baseline_of` always returns one value, and the `exists` check already handles a cached `undef`, so the hash can hold the value directly.
   - The comment says "steps 2" where it means "step 2".
   - The old docblock on parsing and the warning now sits above the wrapper, not above `_baseline_of`, which is the code it describes.

Files:
- /home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-changeset
- /home/matt/repo/coding-with-files/t/security-review-changeset.t
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm

```cwf-review
state: findings
summary: the duplicated-run-key and unreadable-wf-file decline paths in round_records have no test, though the phase record says they decline; count_production_lines fixes list context with a two-statements-per-line if/else instead of scalar; the baseline cache keeps a needless arrayref wrapper and a postfix unless
```