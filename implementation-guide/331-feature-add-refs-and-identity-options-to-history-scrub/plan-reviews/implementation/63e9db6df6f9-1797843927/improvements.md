<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation   Task: 331
     Window start: 63e9db6df6f9ac3d9cd80f3a3fe767d65b380115   Run key: 63e9db6df6f9-1797843927
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; Correct: `detached_head()` returns undef for a symbolic `HEAD`, the commit id for a detached one naming a commit, and stops itself otherwise, on every run (with robustness-1's raw-id read).
- improvements-2: applied — minor; Correct: the two transactions keep c-'s two messages, and the cross-reference now says the map feeds the check below it.

Improvements review, implementation plan: Task 331, d-implementation-plan.md (first round on this file).

**What I read.** I read the whole plan file, and I read a-task-plan.md, b-requirements-plan.md and c-design-plan.md in full. I read the design-phase improvements report whole. Its marker names this lens. Both of its findings were applied in c-: there is now one `detached_head()` helper, and the exit-2/exit-1 split is stated consistently in Interface Design and Data Flow. d- carries both through, in Step 3 and in the preamble. I read the whole changeset. I did not read the five source-history artefacts, because nothing turned on history. Entries #4 and #5 were refused for path shape, and I did not need them. In `.cwf/scripts/command-helpers/cwf-history-scrub` I read `stop`, `note`, `rewrite`, `fail2`, `git_read`, `git_ok` and `rewrite_clone` (lines 140–301), `transform_text`, `transform_name` and `transform_ref` (lines 940–990), and `verify`, `verify_acceptances` and `verify_roots` (lines 1050–1140). I also grepped the subroutine list and the git call sites.

**Checked and accepted.**
- The plan has one primary file and two supporting ones, and deletes nothing. Every step names the existing routine it extends, and I confirmed each one exists: `fail2` (line 191), `stop` (line 145), `note` (line 149), the line 289–291 transaction, the line 294–295 reflog expire and gc, `transform_ref`'s `check-ref-format` call (line 987), `transform_name`'s memo (line 955), `verify_roots`' tag loop (line 1128), `read_bytes` and `write_bytes` (line 85), and the `rev-list --objects --all` listing (line 1069). The Expected size of 160 is at the top of c-'s 120–160 estimate.
- Step 1, the AC7 baseline fixture recorded as literals, is the cheapest way to meet FR6 without running old code. It is needed.
- Step 4's new `redact_part` is justified. `transform_name` goes through `transform_text`, which remaps hex, and FR3 forbids that. c- D2 accepted the small repeated text check deliberately.
- Step 7 extends `verify_roots` rather than walking the history again, so it reads no extra objects.
- The integration points are covered by e- tests rather than separate probes, so no probe step needs to be written.
- I considered dropping the extra `reflog expire` in Step 3. A bare mirror clone probably has no reflogs, and the clone sets `core.logAllRefUpdates false` (line 227). But the call is one line, matches line 294, and protects the gc's completeness. I am not raising it.

## Findings

1. **`detached_head()`'s return contract cannot express the stop its caller needs**
   Location: Step 3, second bullet: "`symbolic-ref -q HEAD` fails → `rev-parse --verify -q HEAD^{commit}` id, else undef; a detached `HEAD` that names no commit is a stop for the caller."
   Problem: undef is returned in two cases: `HEAD` is symbolic (not detached), or `HEAD` is detached but names no commit. `select_refs` must stop on the second case (FR2) and carry on with the branch check on the first. With this contract it cannot tell them apart without running `symbolic-ref` again. That would rebuild the second copy of the rule the design review removed (NFR3).
   Fix: give the helper three outcomes. It returns undef for a symbolic `HEAD`, returns the commit id for a detached `HEAD` that names a commit, and calls `stop()` itself for a detached `HEAD` that names no commit. Trade-off: on a no-option run, a `HEAD` detached at a non-commit then stops too. That case already falls outside what FR8 can satisfy, since there is no rewritten commit for `HEAD` to name. If the author wants plain runs untouched, the alternative is a `(detached, id)` pair, and the selection caller stops on `(1, undef)`.
   Grade: Correct, minor

2. **Ref-transaction messages and one cross-reference disagree with c-**
   Location: Step 5, second bullet ("Both ref transactions stop with a fixed message ("moving the refs failed")") and Step 3 ("its failure the fixed message"). Also Step 6, second bullet ("The parsed map feeds Step 7").
   Problem: c- D1 step 4 gives the selection prune its own message, "removing the unlisted refs failed". d- gives both transactions one message, so a failure no longer tells the owner which transaction failed, and stderr is discarded, so nothing else does either. Separately, the map parse feeds Step 6's third bullet, the reachable-old-commit check. Step 7's identity scan does not read the map.
   Fix: keep c-'s two messages: "removing the unlisted refs failed" in Step 3, "moving the refs failed" in Step 5. Change "feeds Step 7" to "feeds the check below". Neither change costs any code.
   Grade: Correct, minor

Apart from these two findings, the plan is already the smaller option. Every step extends an existing routine, and no step produces output that nothing reads.

```cwf-review
state: findings
findings: 2
summary: the detached-HEAD helper returns undef both for a branch HEAD and for a detached HEAD naming no commit, so the selection stop cannot be told apart; the plan also merges the two ref-transaction failure messages the design kept distinct
```