<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 316
     Window start: 487f8c8b779ab9018516af86f708219b3a4b9004   Run key: 487f8c8b779a-1796080064
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- improvements-1: applied — the wrapper and its location-strip regex are removed; the test asserts `preserve_lens` dies and writes nothing (Simple)

## Improvements review: Task 316 implementation-exec changeset (round 3)

**What I checked.** I read the changeset in full. I also read the round-2 improvements report, and its marker names this lens. Then I checked the code as it stands now: `ReportPreserve.pm` lines 56–185 and 465–497, the `review-report-preserve` call sites at lines 243–389, the hand-back caller at `ReviewCapture.pm:495–522`, and the docs at `plan-review.md:798–811` and `security-review.md:1134–1140`.

**The two round-2 findings are applied.**
- `private_locations` now returns a plain fixed-order list. Its duplicate removal and sort are gone, its comment points to `normalise_paths`, and the `'longest first'` test assertion has been removed. `%KIND_RANK` is now used only in `normalise_paths`.
- `plan-review.md` keeps the point that the hook and the helper must derive the same locations, and links to `security-review.md#preserving-the-reports` for what each refusal means. The one sentence left at line 805–806 is a short pointer, not a list that could drift, so I am not raising it again.

**New code this round.**
- The `\G` boundary is a two-token change to the existing alternation. It needs no new structure, and it is the smallest fix for glued locations.
- `our $MAX_PASSES` follows the module's existing test-knob pattern (`our $HOME_OF`).
- The new eval-and-refuse wrapper in `preserve_lens` duplicates handling that already exists (finding 1).

**Observation for another lens (not counted).** The helper calls `normalise_paths` three times without a guard (`review-report-preserve:265, 334, 346`). In a v2.2 round, any body that failed to settle would croak at line 265 before `preserve_lens` is reached. So the new guard in `preserve_lens` only covers the v2.1 helper path and the hook.

## Findings

1. **The new eval in `preserve_lens` repeats a catch its hook caller already has, and adds a third copy of the "strip ` at FILE line N.`" idiom**
   `ReportPreserve.pm:487–493` wraps `normalise_paths` in an `eval`, strips Perl's location suffix and maps the croak to `location-undetermined`. Three things show it is not needed:
   - **Nothing is written before the croak.** It fires before `_write_in_run`, so letting it propagate already fails closed.
   - **The hook already catches it.** The hand-back caller wraps `preserve_lens` in an eval that maps any die to `internal-error` (`ReviewCapture.pm:504–513`).
   - **The strip regex is now in three places.** It is near-identical to `IO.pm:261` and `cwf-version-seed:85`. That reaches the Rule of Three, but no shared helper exists.

   The wrapper also brings some awkwardness of its own. It tests success with `defined $rewritten || !defined $body` instead of the `eval { …; 1 }` idiom used in `IO.pm:259` and in the test, and it needs a `'no result'` fallback.

   It also gives `location-undetermined` a second meaning that its docs do not describe. `security-review.md:1138–1140` says the cause is a location that could not be determined and to "fix it and re-run". A rewrite that does not settle is a code defect, and re-running will not fix it.

   Fix: delete lines 487–492 and call `$body = normalise_paths($body, $locs);` as before. In `t/report-preserve.t:385–388`, assert that `preserve_lens` dies with `did not settle` and writes nothing.

   What this loses: in the helper's v2.1 path, a body that fails to settle would die instead of printing `refused (location-undetermined)`, and the `wrote:`/`not written:` record would be lost. That is the same exposure the helper's three unguarded calls already have. The croak, which is the control that blocks the leak, stays, so this does not weaken a security control.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the new catch-and-refuse wrapper around the path rewrite in the per-lens writer duplicates the hand-back hook's existing catch, adds a third copy of the Perl error-location strip, and gives the location-undetermined cause an undocumented defect meaning; letting the croak propagate already writes nothing
```