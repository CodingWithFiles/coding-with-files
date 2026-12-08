<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 318
     Window start: 438fa9f0ee56d77651f597681714e0e27dfe47e5   Run key: 438fa9f0ee56-1796669872
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — same fix as best-practice-1: the contract line reads (\@held, $why) and lists epoch (Correct)

## Misalignment review: Task 318, implementation-exec (fix pass after round 33aa00347165-1796657468)

**Degradation.** The alignment set header shows `dropped: 0`, `defects: 1`: the `central-template-pool` entry's `applies-when` is truncated. This changeset touches no template and no phase set, so I judged that entry on the visible text, but the set is knowingly incomplete.

**Prior round.** The prior report's marker names the misalignment lens. Both of its findings are resolved in the code as it stands:
- **1:** `refresh_block` now keeps the reader's third value and refuses `block-unwritable` when it is defined (review-report-preserve:813–816). It reuses an existing cause, and that cause's usage text (around line 1329) already covers "fix the block by hand".
- **2:** `_collect_review_states` now builds `@order` in its main loop (`push @order, $name unless $states{$name}`), and the second walk is gone.

**Entries whose condition the change meets:**
- `.cwf/docs/conventions/hash-updates.md`: Common.pm, ReportPreserve.pm, TaskState.pm and review-report-preserve each have a new sha256 in the same change. No permissions changed. Aligned.
- `docs/conventions/perl.md`: no new modules and no shell spawns. Aligned.
- `.cwf/docs/glossary.md`: no term coined. Aligned.

The other entries' conditions are not met.

**Reuse and conventions checked:**
- `review_lock` now matches whole cause tokens (`symlink`, `not-regular`). Those are the causes `with_flock` documents (IO.pm:566–567), so it no longer matches an error-string prefix. Aligned.
- `privacy_inputs` replaces the two copies of the locations-plus-scanner setup in the script. `preserve_lens`'s own fallback (ReportPreserve.pm:534–540) resolves the same inputs per lens and handles a broken scanner through `fix_clear`. That is a different, caller-optional shape, so I am not raising it.
- `previous_round` now returns `key` on every unusable path, and its POD says so.
- Every `held_reports` caller (cwf-checkpoint-commit:274, review-report-preserve:568 and 642, and the tests) uses list context.
- In `_classify_held`, the new `$newer` test in the unusable branch restates the rule already at ReportPreserve.pm:917: a held run newer than the latest round is `not-recorded`. Folding both into one loop is possible. The two branches treat an undefined key differently, though, and the saving is a line or two against a regression risk in the classifier, so I am not raising it.

## Findings

1. **`held_reports`' header still documents the scalar return this change removed**
   - ReportPreserve.pm:811 still reads `-> [ { run, key, lens, phase, path, octets, cause } ], or (undef, $why)`.
   - The `wantarray` branch is gone. The sub now always returns `(\@held, $why)` (line 889), or `([], undef)` when there is no scratch parent.
   - A caller that follows the header and writes `my $held = held_reports(...)` now gets the last list element: `undef` or the problem string, not the array reference. The test changes in this changeset had to move from that scalar form to `my ($held) = ...`.
   - The key list also omits `epoch`, which `_classify_held` reads.
   - Fix: make the header `-> (\@held, $why) | (undef, $why)` and add `epoch` to the key list.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the held-report listing now always returns a two-value list, but its header comment still documents a bare array-reference return, so a caller following it gets the error string or undef instead of the list; the previous round's two findings are resolved
```