<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 287
     Review anchor: 6d781d5fdf2a51a73b5053bb43bf9e76fec1ba96   Run key: 6d781d5fdf2a-1790512401
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

I reviewed the Perl in the testing-exec changeset: `CommittedStore.pm`, `PhaseBaseline.pm`, `cwf-manage`, `t/committed-store.t`, `t/cwf-manage-phase-baseline.t` and `t/phase-baseline.t`. The sources I checked it against are in `/home/matt/analysis/perl-best-practices/best-practice-analysis/`: `error-handling.md`, `testing-debugging.md`, `regular-expressions.md` and `subroutines.md`. I listed every directory in the source list and could read all of them. The golang and postgres sources do not apply, because the diff has no Go or SQL. The claude-code sources also do not apply: the diff changes no hooks, skills, agent definitions or CLAUDE.md.

**What conforms:**
- `$WHY` anchors with `\A`/`\z` and uses `/a` (regular-expressions.md §149–150 and the `/a` note). Its test cases include a trailing `"\n"`, uppercase, over-length and empty input (testing-debugging.md §233).
- Every catch uses `eval { ...; 1 }`, which avoids the trap where an error that is false is treated as no error.
- `upd()` now reads `$@` before `close` (error-handling.md §184).
- `rename` and `unlink` now die on failure (§172).
- The failed-write test now proves which step refused (testing-debugging.md §232).
- `update()` throws instead of returning a status (error-handling.md §171, §175).
- Raw `eval` is used instead of `try`/`Try::Tiny`. That fits the project's rule of core modules only and its macOS system-Perl target, so I am not raising it.

**Findings (all advisory, test code or low severity):**

1. **`do` failure is not checked.** `t/cwf-manage-phase-baseline.t`, in the TC-11/TC-14 subtest, has `{ package main; do $cm; die $@ if $@; }`. If `do` cannot read the file, it returns undef, sets `$!` and leaves `$@` empty, so the load failure passes silently. Later assertions then fail with a misleading "undefined subroutine". Source: error-handling.md §172–173 (make failed builtins fatal). Fix: when `do` returns undef, die with `$@`, or with `$!` if `$@` is empty. This was raised last round and is still present. The same pattern is in `t/cwf-manage-phase-set-history.t`, so it fits the backlog item for consolidating the duplicated test fixture builders.

2. **The `$WHY` shape test has gaps.** In `t/committed-store.t`, subtest `unreadable`, the four iterations of the `for my $why (...)` loop share one test name, so a failure does not say which input broke it. There is also no accepted case at the 40-character limit. That limit (`'x' x 40`, or a 40-character lowercase phrase) is exactly where an off-by-one in `{0,39}` would hide. Source: testing-debugging.md §233 (values just inside and just outside the limits). This was raised last round and is still present.

3. **The error handler reads the message wording.** `cwf-manage` `_update_phase_baseline` strips `\A\[CWF\] ERROR: ` from the caught `$@`, because two kinds of error reach one handler:
   - `load_worktree`'s die already carries the prefix (pinned by the new `t/phase-baseline.t` expectation `"[CWF] ERROR: phase-baseline.json does not parse; ..."`);
   - `update()`'s own dies do not (e.g. `"1 task director(ies) could not be checked ..."`).

   A later rewording of either message would silently double or drop the prefix. Source: error-handling.md §179–180 (don't parse data back out of a formatted message; §177 on consistent wording). A fix proportionate to this code is one wording convention for the dies that reach this handler, not exception classes.

4. **Bare `die` with no message.** `open my $fh, '>', \$buf or die;` in the new TC-11 block of `t/cwf-manage-phase-baseline.t`, and in `upd()` in `t/phase-baseline.t`. A failure reports only "Died at ...". Source: error-handling.md §177. Test-only, and it follows the existing pattern.

**Outside this review's scope, surfaced for the owner:** the changeset adds a committed `implementation-guide/phase-baseline.json`, and HEAD is "Task 287: phase baseline". But `h-rollout.md`, `j-retrospective.md` and the CHANGELOG entry all say the owner runs and commits the store after the merge, and that AC1/AC2 are still pending. The changeset cannot show who wrote or committed the store. The owner should confirm it was their own run of the human-only command, and update the h-/j-/CHANGELOG text to match.

```cwf-review
state: findings
summary: advisory test and error-handling gaps: a do-file load failure passes unchecked, the reason-shape test has no accepted 40-char case, and the update error handler strips a message prefix by regex
```