<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 318
     Window start: 33aa00347165c6ddb6a4bcf7ebd0a076472b69bc   Run key: 33aa00347165-1796657468
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — refresh_block refuses block-unwritable when the reader returns an undecidable class (Correct)
- misalignment-2: applied — the lens order is collected in the main pass (Simple)

## Misalignment review: Task 318, implementation-exec (fix pass after round 2f23804ca4fe-1796656730)

**Alignment set degradation.** The header shows `defects: 1` and `dropped: 0`. The `central-template-pool` entry's `applies-when` is truncated. This changeset touches no template and no phase set, so I judged that entry on the visible text. The set is still knowingly incomplete.

**Prior round.** Its marker names the misalignment lens. All four findings are resolved in the code as it stands:
- **1:** `held_reports` stores `capture_record_admits`' answer and its reason as they come back. `held_line` gives unknown provenance its own wording. `refresh_run` reads the hash and does not ask again.
- **2:** summaries and lens order now come from `_collect_review_states`, which applies the fence map and the rule that any heading ends a lens. The private heading loop is gone.
- **3:** the privacy locations and the scanner are resolved once in `refresh_run`. A broken scanner is refused (`scanner-broken`), as the record step refuses it. `held_summary` no longer repeats `fix_clear`'s check.
- **4:** `security-review.md` § "Late reports" and the "Held, never refreshed" bullet now name the new causes and notice lines.

**Entries whose condition the change meets:**
- `.cwf/docs/conventions/hash-updates.md`: every changed file that has an entry (security-review.md, IO.pm, Common.pm, ReportPreserve.pm, TaskState.pm, cwf-checkpoint-commit, review-report-preserve) has a new sha256 in the same change. No permissions changed. Aligned.
- `docs/conventions/perl.md`: core modules only (`JSON::PP` and `File::Path` are used in tests). I/O goes through `CWF::IO`. `$LINE_BREAKING` now has one definition, in `CWF::IO`, and Common re-exports it (Common already `use`s CWF::IO), so the restated class in `append_text` is gone. Aligned.
- `docs/conventions/design-alignment.md`: `is_aside_name` and `_phase_finished` were removed, and a grep finds no remaining reference outside the task folder. Aligned.
- `.cwf/docs/conventions/shell-hygiene.md`: helper output gains only one-line `held: unknown (...)` notices. Aligned.
- `.cwf/docs/glossary.md`: no term was coined. Aligned.

The other entries' conditions are not met.

**Good reuse:**
- `review_lock` tells a failed lock call apart by `with_flock`'s documented `lock-failed:` reason (IO.pm:567).
- `previous_round` now also returns `key`, rather than `_classify_held` working the latest run out a second way.
- `refresh_main` lets `run_marker_family_for_phase` stand in for the hard-coded family list.
- `held_line` uses `CWF::Common::printable`.

## Findings

1. **`refresh_block` uses the gate's reader but throws away its "undecidable" verdict, so it rewrites a block the gate refuses**
   - review-report-preserve:820 is `my (undef, $states, undef, $about) = review_states_of_lines(...)`. That discards `$undecidable`.
   - The gate's callers treat undecidable as unknown: TaskState.pm:2095 (`state-undecidable`), 2545, and 6289, which refuses.
   - `_classify_held` decides "takeable" from the round record alone (ReportPreserve.pm:911–920), so nothing earlier checks the block.
   - Effect: suppose a block holds a `### Notes` inserted inside it, or a State line stranded from its lens (an orphan). The gate refuses that block. The refresh instead writes a clean block from the lens order, silently drops the stranded content, and the gate then passes.
   - The comment says the rewrite "carries what the gate reads". It carries the states but not the gate's refusal.
   - Fix: refuse `block-unwritable` (or a named cause) when the third value is defined.
   Grade: Correct, minor

2. **The new lens-order pass in `_collect_review_states` walks the block a second time to find headings the main loop already finds**
   - TaskState.pm:7154–7159 loops over `$from..$to` again, with the same fence skip, `$head_re` match and `%lens_of` lookup as the main loop (7104–7110).
   - The main loop already reaches each lens heading in order. `$states{$name} ||= {}` marks the first time a lens is seen.
   - Fix: `push @order, $name unless $states{$name};` just before that line gives the same order. That is one line instead of a second walk, and there is no second copy of the heading rule to drift.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: the late-report refresh discards the review-block reader's "undecidable" verdict that every gate caller honours, so it can silently rewrite a block the closure gate would refuse; the new lens-order list re-walks lines the reader's main loop already walks with the same heading rule
```