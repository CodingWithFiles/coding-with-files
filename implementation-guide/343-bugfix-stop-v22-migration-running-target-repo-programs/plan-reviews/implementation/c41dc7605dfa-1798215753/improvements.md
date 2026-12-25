<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation   Task: 343
     Window start: c41dc7605dfaa77475a61f5c1941e321624143d2   Run key: c41dc7605dfa-1798215753
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; the list prints whenever there is one, through the block that exists now, moved to a sub (Simple)

**Inputs**
- Read in full: `d-implementation-plan.md`, the written prior plans `a-task-plan.md`, `b-requirements-plan.md` and `c-design-plan.md`, and the changeset since the last round.
- Design-phase report and previous-round report for this lens: both read whole. Both markers name improvements.
- Source histories: 7 cited, 6 supplied. I did not open any, including the supplied `migrate-v2.1-to-v2.2` history. I judged the plan against the current code instead.
- Code read: `migrate-v2.1-to-v2.2` (all but a few label helpers and the end of its help), and `status_records`, `paths_differing_from_head`, `pinned_git`, `head_commit` and `@GIT_LOCATION_VARS` in `./.cwf/lib/CWF/Common.pm`.
- I ran no git probe. The finding does not depend on one.

**Previous round's findings, checked in the plan as it stands**
- **improvements-1, fixed.** Step 2 and "After" set the variables once in `%ENV`. `$git` and the `paths_differing_from_head` call are unchanged. `owner_confirms` uses the `delete local` idiom that `head_commit` already has. D1's wording was updated to match.
- **improvements-2, fixed.** Step 3 accepts the exit through the `eval` in `stopped_elsewhere`, and Step 5 lists that comment for rewriting.
- **improvements-3, fixed.** The run against the old script is now only in Step 6, with hooks exempt.

**Weighed and kept**
- **Separate targets per fetch route:** more fixtures, but one target would let the first route hide the others, so the evidence needs them.
- **`fsmonitor = false` in the private config:** one line, and it closes a route from the operator's own config.
- **`head_modes` with `head_paths` over it:** the smallest way to get modes without changing the shared helper's result.
- **The `owner_confirms` edit:** that code is unreachable today. But once the environment is private, the check would compare a fixed `HEAD` with itself, so one changed line is cheaper than leaving a dead check or widening the task to remove it.

## Findings

1. **Print the list of unreadable directories whenever there is one, not only "if an earlier tree promised it"**

   Where: Step 3, first bullet.

   What is wrong: the condition needs new state, a flag set where the loop prints "listed below", and a test for it. The existing print at the loop's end has no such condition: it prints whenever `@unreadable` is non-empty. The plan also says both places print through the same sub, so the condition would sit in only one of the two callers. "That list" is also called "unreadable phase files", but `@unreadable` holds the paths that `enumerate_tasks` could not read, printed as "unreadable (its tasks not examined)".

   Alternative (mine, built on the existing print): move the current `if (@unreadable) { ... }` block into a small sub, and call it from `unreadable()` and from the loop's end, with no condition beyond its own.

   Trade-off: a run that stops early may list an unreadable directory in a tree that the loop had not reached. The statement is still true and useful to the operator, because the list is complete before the loop starts. Nothing is lost.

   Grade: Simple, minor

Otherwise the plan is the smaller of the options I weighed. It adds no new module, reuses `pinned_git`, `write_bytes`, `tree_line` and `paths_differing_from_head`, and removes `record_state`'s own listing call and its `git-failed` state.

```cwf-review
state: findings
findings: 1
summary: the early exit for an unreadable git object prints the list of unreadable directories only if an earlier tree promised it, which needs an extra flag; printing it whenever it is non-empty, as the end of the run already does, is simpler and loses nothing
```