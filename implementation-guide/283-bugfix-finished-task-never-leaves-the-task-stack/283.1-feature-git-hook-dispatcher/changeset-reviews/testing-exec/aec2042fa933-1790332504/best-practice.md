<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 283.1
     Review anchor: aec2042fa933c22c45f2e318bf03d4b182d4bd8a   Run key: aec2042fa933-1790332504
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 no recorded red for the env-skip fix: applied — run against `aec2042`'s code in the scratch copy: "unrelated override: path set" red. The equal-override case stayed green there (the old blanket skip also kept the originals and matched `/overrid/`), so it was tightened to assert the step went ahead and the re-read's own message; it then went red on the old code, and red again on the current code with only the re-read's env removed. Recorded in g.

**Best-practice review: task 283.1, testing-exec changeset**

**Scope.** The changeset has four parts:
- Perl production changes in `.cwf/lib/CWF/GitHooks.pm`, `cwf-apply-artefacts` and `cwf-git-hook-dispatch`.
- A test rewrite in `t/cwf-apply-artefacts-hooks.t`, for TC-I8.
- The `INSTALL.md` wording and the hash refresh.
- The g-testing-exec record.

**Sources consulted.** I listed every source directory and could read all of them. I read these files in full:
- `/home/matt/analysis/perl-best-practices/best-practice-analysis/subroutines.md`
- `/home/matt/analysis/perl-best-practices/best-practice-analysis/variables.md`
- `/home/matt/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md`
- `/home/matt/analysis/golang-best-practice/best-practice-analysis/pre-commit-hooks.md` (the only file in the golang or postgres sets about git hooks)

I also searched all of `/home/matt/analysis` for `GIT_CONFIG`, `hooksPath`, `ENOEXEC` and `execvp`. The postgres, the rest of the golang, and the claude-code sources do not apply to a Perl git-hook change: the claude-code material covers Claude Code hooks and skills, not git hooks.

**Consistent with the sources:**
- **Return values (subroutines.md 119–124).** `effective_hooks_path` has explicit returns, and its comment states what it returns in list context. Returning `(undef, $code)` on failure is a documented two-value return, not the `return undef` failure trap in guideline 124. The caller tests `defined $out` correctly.
- **`%ENV` handling in tests (variables.md 53/54).** Every `local %ENV = %ENV` and `local @ENV{...} = ...` localises and sets the value in one statement.
- **Test isolation.** Hermetic: `repo()` calls `isolate_git`, which deletes every `GIT_*` variable before each case sets its own overrides. The harness's `safe.directory` and proxy overrides therefore cannot leak into TC-I8.
- **Negative tests (testing-debugging.md 232/233).** TC-I8 now covers three cases: an override that changes the path, one that leaves it alone, and one equal to the current value. The last is the boundary case.
- **Dead code.** Removing the `/bin/sh` fallback and the unused `use Errno ()` is consistent with testing-debugging.md 237. A test (TC-D11) showed the fallback never ran, and the comment keeps the reason. I did not verify the `execvp`/ENOEXEC claim against a source; the g file says TC-D11 measured it.
- **Hook conventions (pre-commit-hooks.md).** Nothing diverges: `.githooks` is kept under version control via `core.hooksPath`, and the `INSTALL.md` change narrows the documented skip condition accurately.

**Findings (advisory):**

1. **The fix for "the environment skip fired in every Claude Code session" has no recorded test failure before the fix.**
   - `testing-debugging.md` guideline 234 says to write a failing test that reproduces a bug before fixing it; guideline 232 adds that a test which passes before the fix is testing the wrong thing.
   - In `g-testing-exec.md`, § "Fail-first, re-established here" records red runs only for TC-V5/V7/V9/V10 and TC-NO-GRANT. The three new TC-I8 cases are described as "rewritten", with no red observation. They are in `t/cwf-apply-artefacts-hooks.t`, TC-I8 subtest, diff lines 612–653.
   - By reading the code, both new cases should fail on the old code:
     - The "unrelated override" case: the old code skipped whenever any `GIT_CONFIG_*` variable was set.
     - The "equal override" case: without `$p->{env}` passed to `hooks_path_is_githooks`, the re-read sees `.githooks` and moves the originals, so the "original kept" assertion fails.
   - That argument was not run. Suggestion: run it once against the scratch copy already used for the other fail-first runs (revert the env handling in `_hooks_resolve` and `_hooks_configure`), and record the result beside the V/NO-GRANT entries.

```cwf-review
state: findings
summary: the fix for the over-broad environment skip has no recorded run showing its new tests failing beforehand, unlike the other fail-first entries; the Perl and test changes otherwise follow the Perl practice sources
```