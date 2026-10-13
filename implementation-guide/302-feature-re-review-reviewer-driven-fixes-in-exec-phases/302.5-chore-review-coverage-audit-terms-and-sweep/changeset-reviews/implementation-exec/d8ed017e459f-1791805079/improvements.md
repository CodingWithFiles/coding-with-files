<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 302.5
     Review anchor: d8ed017e459f8a46e21cb1ddcfee239fae0cc25e   Run key: d8ed017e459f-1791805079
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied [new code: round 1] — `// ROUND_NONE`.

Improvements review of the 302.5 implementation-exec changeset (window d8ed017e..worktree: 18 files in scope; production code is TaskState.pm, two test files, and docs).

What I checked:
- **`ROUND_TERMINAL`**: no `'terminal'` round-shape literal is left in `.cwf/` code. All four comparisons and `round_shape`'s return now use the constant, and the one external consumer (`security-review-changeset:1447`) stores whatever `round_shape` returns. The `'terminal'` literals left in `t/closure-gate.t:1560` and `t/latest-end.t:15` pin the stored string on purpose, which is correct.
- **`commit_all`**: removing the local copy from `t/checkpoints-branch-manager.t` reuses `CWFTest::Fixtures::commit_all` (`t/lib/CWFTest/Fixtures.pm:584`), so this is net removal. The shared version adds `--allow-empty` and a fixed date. No test in that file depends on the commit failing when there is nothing to commit.
- **`permissions_enforced`**: the new guard in `t/status-aggregator-walker.t:451` reuses the existing fixture. The fully-qualified call matches the file's three other uses (lines 145, 203, 225).
- **Manual delete in `security-review.md`**: the shell regex `refs/cwf/<task-re>(\.[1-9][0-9]*)*/` mirrors `CWF::TaskPath::ref_in_task` (`.cwf/lib/CWF/TaskPath.pm:147`) exactly. It is a hand-run fallback for the case where the sweep refuses, and the doc says it is kept in step with `sweep_refs`. The duplication is deliberate and documented, so I don't flag it.
- **`_flags_owed_round`**: the extra line (`my @lenses = sort …; return @lenses`) guards against `sort` being called in scalar context. Both current callers use list context (line 2779, and `() =` at 2854), so it costs one line and keeps working if a scalar-context caller is added. Acceptable.
- **Backlog entry**: deferring the three-way test-helper lift is the right call. Doing it here would have widened the diff well beyond scope.

Finding:

1. `.cwf/lib/CWF/TaskState.pm:1780`, `_end_accepted`: `my $round = $r->{round} // 'none';` still uses a bare literal. The diff converted the next line to `ROUND_TERMINAL` / `ROUND_PARTIAL`, and `ROUND_NONE => 'none'` already exists (line 120). Using `// ROUND_NONE` finishes the literal-to-constant change in the one function it touched (R2). It is a one-token change with no behaviour difference. Minor and advisory.

Nothing else in the diff duplicates existing code or adds avoidable code.

```cwf-review
state: findings
summary: one round-state literal was left behind: _end_accepted still defaults to the bare string 'none' beside the newly converted ROUND_TERMINAL and ROUND_PARTIAL, where the existing ROUND_NONE constant applies
```