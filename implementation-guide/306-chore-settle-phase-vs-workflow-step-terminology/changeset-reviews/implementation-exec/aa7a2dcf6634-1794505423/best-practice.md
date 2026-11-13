<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 306
     Window start: aa7a2dcf6634bd645a8785c9b4c4ace9ee5ccd82   Run key: aa7a2dcf6634-1794505423
     Over cap: yes
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## What I checked

I read the Part A changeset in full (`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-306/split-A-code.diff`, 2111 lines, Perl production code only) and the best-practice source list. I listed all six source directories with Glob, so every one was readable. The Perl set at `/home/matt/analysis/perl-best-practices/best-practice-analysis/` is the one that applies, and I read `subroutines.md`, `error-handling.md`, `command-line.md`, `naming-conventions.md` and `documentation.md` in full. The golang and postgres sources don't apply: the diff has no Go and no SQL. The requirements sources cover requirement documents, not code. Of the claude-code sources, `hooks-implementation.md` is the only one near this diff, and it says nothing about the one hook edit, which just renames a field.

Most of the diff is a mechanical rename, and the renamed names follow the naming guidance (23, 27, 32). The new flag parsing follows CLI guideline 191: the old-name handling is factored into one shared helper, `resolve_renamed_flag`, rather than copied into each script. The stem allowlist moved from fixed lists to a set derived from the templates, and it still fails closed (it refuses rather than accepting a shorter list). New regexes use `\A…\z`. The comments mostly explain why. Four divergences remain.

## Findings

1. **A misplaced comment leaves `format_error` without one.** In `.cwf/lib/CWF/Common.pm:50-73`, the new `resolve_renamed_flag` was inserted between `format_error`'s header comment ("Format error message consistently / Args … / Returns: formatted error string") and `sub format_error`. That header now sits above the new sub, merged with its D3 comment, so the new sub is described by two unrelated blocks and `format_error` has no comment at all. Source: `documentation.md` 93/96 (comments document the code they sit on; a misleading comment is worse than none). Fix: move the three `format_error` lines back above `sub format_error`.

2. **A library function can end the process even though its documented contract returns a reason.** `CWF::Common::resolve_renamed_flag` calls `warn` and then `exit 1` when both flag names are given with different values. It is reached through `CWF::TaskLayout::phase_group_from_flags` (TaskLayout.pm, new block), which is documented as returning "`($group)` or `(undef, $reason)`", and that function already has a reason channel. So a library caller of `phase_group_from_flags` can be terminated without the contract saying so. Source: `error-handling.md` 171/176 (library code signals failure to its caller and lets the caller decide; it does not decide policy itself). The project already does this in one place (`CWF::Options::parse` exits on usage errors), which softens the finding. But `phase_group_from_flags` has a reason channel, so the minimal fix is to return the conflict as a reason there. Failing that, document the exit on `phase_group_from_flags`.

3. **`round_stem_of` can now return `(undef)` where it documents "the empty list".** `.cwf/lib/CWF/TaskState.pm` `round_stem_of` now ends with `return CWF::TaskLayout::stem_of_review_token(...)`, and that helper fails with `return undef`. The same is true of `review_token_of`, `phase_group_of` and `plan_type_of_letter`. In list context, `return undef` gives a one-element `(undef)`, not `()`. `round_stem_of` is called in list context at TaskState.pm:3678 (`sort map { round_stem_of($_) } @letters`) and :3750 (`for my $step (round_stem_of($letter), 'review')`). There a failed lookup would produce an `undef` entry and an uninitialised hash key, not drop out. The path can't be reached with today's self-consistent round table, so this is a contract defect, not a live bug. Source: `subroutines.md` 124 (use a bare `return;` to signal failure). Fix: in `round_stem_of`, write `stem_of_review_token(...) // return;`, or use bare `return;` in the new lookups.

4. **Help text and messages no longer match the code they describe.** Source: `command-line.md` 190 (options, messages and docs must agree; the classic rot is a renamed option the help text no longer matches). Two cases:
   - (a) The `security-review-changeset` header comment (around lines 99–103 of the script) still says `<step> is one of the ten phase stems` and lists all ten. The code now derives the set from the installed templates, and `print_usage` says so. The comment is a second copy that will go stale, and it still says `<step>` where usage says `<stem>`.
   - (b) In `security-review-classify`, `$phase` is now always a review token taken from the derived allowlist, so the later `$phase !~ /\A[a-z-]+\z/a` check can never fail. Its message also names `--phase-stem` even when the old `--phase` was the flag given. Either delete the check or keep it as an explicit assertion that it can't fail, worded without a flag name.

```cwf-review
state: findings
findings: 4
summary: library flag helper exits the process behind a reason-returning contract; round_stem_of can yield (undef) in list context; a header comment is misplaced and two help texts drift from the derived stem set
```