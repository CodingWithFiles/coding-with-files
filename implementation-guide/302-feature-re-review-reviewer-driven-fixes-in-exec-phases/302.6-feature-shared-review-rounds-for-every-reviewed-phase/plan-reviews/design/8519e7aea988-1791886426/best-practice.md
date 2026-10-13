<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Plan type: design   Task: 302.6
     Plan revision: 8519e7aea988262c9cb0fc096a77963db25f1d19   Run key: 8519e7aea988-1791886426
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — the record names its runs (`run <key>` lines, digested); counting is by membership; the per-call refusal is dropped and provenance stays in validate (NFR4).

Best-practice review, design round 6, task 302.6.

**What I checked.** I read all of `c-design-plan.md`, last round's report for this lens, the committed and worktree change records (f9cc7bcc, and the status line going back to In Progress), and the amended `b-` diff (FR10, FR11, NFR4). I assessed them against:
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/security-design.md` (§ "What an Organisation Can Actually Enforce")
- `/home/matt/analysis/perl-best-practices/best-practice-analysis/error-handling.md`

I enumerated the Go and Postgres directories and the `explainers/` files. They don't apply, because the plan has no Go, no SQL, and no skill-authoring content. I could read every listed source.

The caller said 5 cited paths were supplied, but no `plan_source_history[...]` lines reached me. Nothing I assessed depended on them.

**Last round's finding is fixed.** D10 no longer judges the route by which a status changed. `--write` now re-runs v2.1 `closure_refusal` on every status item that is now terminal, so it checks the outcome. "Not chosen" records why. `b-` FR11 matches.

**The owner's decisions fit this lens.**
- The created-version check and the boundary-provenance check now run in `cwf-manage validate`, and are labelled as detection, not refusal (D9, D10).
- `b-` FR10, NFR4 and the accepted-risk list say the same thing: a lowered header, or a boundary or blank record written by hand, is reported, not refused.

That keeps enforced controls and conventions apart, as `security-design.md` § "What an Organisation Can Actually Enforce" requires. The deprecation notice still goes to stderr through `carp` (D13), in line with `error-handling.md`.

**Finding**

1. **The plan says a late boundary record is refused on every call, but nothing in the record can show when it was written.**
   - **What the plan says.**
     - D10: "A boundary record listed after a v2.2 run of its phase (by run epoch) is refused."
     - D4: `previous_round` returns `migrated` "until a v2.2 run follows it".
     - D6: only runs listed after the boundary count towards the round limit.
   - **Why it can't work as written.** All three rules depend on ordering the boundary against the run directories. The boundary has no epoch to order by:
     - It is a fixed file, `<family>-reviews/<phase>/boundary`, not a run directory.
     - Its body (§ "Boundary and blank records") holds only task/phase, the fixed middle line, the reason and the digest.
     - Runs from before the migration also have epoch-keyed directories.
     - Exec round records left `unchanged` look the same as v2.2 records (D10 item 2).

     So the per-call code cannot decide "after", and cannot decide which runs count. As written, D10's per-call refusal is a control with no mechanism behind it. `security-design.md` warns against presenting a check like that as an enforced control. This is the same pattern as last round's finding, now on the boundary record rather than the status route. It matters because a boundary written by hand is exactly what D10 says it guards against.
   - **Fix (either):**
     - Make the boundary record carry its own ordering key, for example a `cutoff <epoch>` line: the latest run epoch the migration saw, covered by the digest. D4, D6 and the refusal then compare run epochs against that line.
     - Or drop the per-call refusal and rely on `cwf-manage validate`'s provenance check alone. Then add "a boundary moved past a v2.2 run" to `b-` NFR4's accepted risks, and change FR11's "one listed after a v2.2 round of its phase is refused" to match.

```cwf-review
state: findings
summary: the migration boundary record is said to be refused when written after a v2.2 run and to separate counted from uncounted rounds, but it carries no epoch or other ordering key, so per-call code cannot tell before from after; add a covered cutoff epoch to the record or demote the refusal to the validate-time check and list it as an accepted risk
```