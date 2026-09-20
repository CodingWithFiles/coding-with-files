<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 278
     Review anchor: d5864a7ffa38100c3e259ebc551857b377873f53   Run key: d5864a7ffa38-1789916073
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

## What I reviewed

The changeset is three distinct kinds of change: eighteen one-line data edits (`Template Version: 2.0` → `2.1`) across tasks 27/28/29, one substantive amendment to `/home/matt/repo/coding-with-files/t/task-reference-template-version.t`, and the `e-`/`f-` wf-file prose recording the plan and its execution. I read the amended test in full, read `detect_format` and its warn-once memo at `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskPath.pm:613-651`, and checked what outside `implementation-guide/` depends on those three task dirs being v2.0.

**The data edits.** The interesting edge case here is not the edit but its consequence: moving the header to 2.1 switches tasks 27–29 from the v2.0 branch of the status aggregator to the v2.1 branch, and all three have incomplete phase sets (27 and 29 have no `b-`/`h-`/`i-`; 28 has no `f-`/`g-`). That is exactly where a v2.1 path could trip on an absent letter. The exec record shows it was captured rather than assumed — all six `status-*.stderr` go 474/520/478 → 0 bytes, `hierarchy` stderr 736 → 0, `task-context-inference` exit stays 1, `validate.stdout` byte-identical. The one behavioural move (`status --workflow` stdout 64→386 etc.) is explained by the same mechanism and is the correction, not a regression.

I checked the two helpers the exec record names as still pinned to 2.0. `/home/matt/repo/coding-with-files/.cwf/scripts/validate-migration.sh:46-58` does hard-`exit 2` when no file carries `Template Version.*2\.0` — but it is a manually-invoked v1.0→v2.0 migration validator taking a task dir as argv, it is not wired into any test, hook or workflow, and it already fails identically for every other v2.1 task in the tree. The exec record's characterisation is accurate, and the stale pin is already recorded at `BACKLOG.md:12139`. Not a new failure class introduced by this diff.

**Verification shape.** Several choices here climb the spectrum rather than sit on it, and are worth naming because they are the reason I have so little to report: `e-testing-plan.md:191-196` replaces a containment check (`stdout contains Format: v2.1`) with a diff against baseline, closing the hole where a truncated capture passes; TC-4 at `e-testing-plan.md:226-231` is an absence assertion, which is normally the fragile kind, but it is read off the same list TC-3 pins at exactly 19 entries, so an empty or failed diff cannot satisfy it vacuously; and `e-testing-plan.md:258-261` gives TC-6 a stop condition — a *pass* under inversion blocks the change rather than becoming something to explain.

## Finding

**1. The S7 subtest lost its only loop-completeness guard and got nothing in its place** — `/home/matt/repo/coding-with-files/t/task-reference-template-version.t:113-136` (diff hunk `@@ -83,18 +110,29 @@`), deleting `plan tests => scalar @CASES` in favour of a trailing `done_testing;`.

The stated rationale is correct as far as it goes: the assertion set really is asymmetric (3 per firing case, 2 per silent one = 17), no multiplier of `@CASES` expresses it, and a hard-coded 17 would throw a second, confusing plan failure during TC-6's inversion, because `next unless $want_warnings` drops the count to 16. I am not disputing the removal of the arity-coupled plan.

What is not replaced is the *other* thing `plan tests` was doing: asserting every case ran. `done_testing` accepts any non-zero count, so if a future edit adds a `next`/`last` to the loop, or a case is commented out of `@CASES`, S7 now passes while silently covering fewer fixtures — and the fixtures are the whole point of the subtest, since the paired `(want, want_warnings)` columns are the only thing distinguishing a detector that discriminates from one that does not. The two sibling subtests in the same file (`:100-111` S6, `:142-165` S8) both retain `plan tests`, so S7 is the only one of the three where truncation is now silent. The change is a net widening of a fragile path in a test whose stated purpose (per the amended header comment at `:14-18`) is to fail when the warning stops firing.

The remedy is one assertion and is immune to the asymmetry objection, since it counts iterations rather than assertions, and is unaffected by TC-6's inversion: `$n` is already incremented per case at `:121`, so adding `is($n, scalar @CASES, 'every case ran');` immediately before `done_testing;` restores the guarantee without reintroducing the coupling that motivated the deletion.

## Advisory, not findings

- **The warn-once memo is documented but not covered.** The count of 5 holds only on the *first* `detect_format` call per path (`.cwf/lib/CWF/TaskPath.pm:645-646`). That dependency is now recorded in three places (`t/task-reference-template-version.t:44-47`, `e-testing-plan.md:236-242`, and the exec record), which is the right handling and why this is not a finding. It could climb further: a second call on one fixture asserting 0 warnings would turn a documented landmine into a covered contract, so the "reads as a detector bug" failure mode the plan warns about becomes a test that explains itself.
- **`capture-baselines.pl` defaults its output leaf to `baseline`** (`f-implementation-exec.md`, Step 3). A bare re-run with no argv overwrites the pre-edit baseline the whole comparison rests on. The script is out-of-tree scratch, the captures are already taken, and the destructive window has closed, so there is nothing to act on — noting it only because a default that clobbers the reference copy is the wrong direction for a fail-safe default, should that script ever be reused.

The eighteen data edits themselves handle their edge cases soundly: full-metadata-line search text, `replace_all` unused, 24-vs-0 grep counts both directions, tree-wide `--numstat -z` at exactly 19 entries, and `--porcelain=v1 -z -uall` confirming no added file.

```cwf-review
state: findings
summary: deleting a subtest's test-count plan in favour of done_testing removed the only guard that every fixture case ran, so a future early-exit or dropped case would make the warning coverage shrink silently while the suite stays green
```