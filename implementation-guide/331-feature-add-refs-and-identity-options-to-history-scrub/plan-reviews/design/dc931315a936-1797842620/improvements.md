<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 331
     Window start: dc931315a9360188bd82ddf3382923925cef4006   Run key: dc931315a936-1797842620
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; Simple: `transform_text` is left alone; `transform_identity` checks for text itself and calls `fix_clear` directly, so the function AC7 pins is untouched.
- improvements-2: applied — minor; Efficient: one `for-each-ref --contains` call replaces the loop, with the listed names as patterns (as misalignment-2).
- improvements-3: applied — important; Correct: D5 follows tag chains, as robustness-3 and misalignment-1.

Improvements review, design: Task 331, c-design-plan.md.

**What I read.** I read the plan file, a-task-plan.md and b-requirements-plan.md in full. I also read the b- requirements-phase improvements report, and its marker names this lens. There is no previous round on this file. In the changeset I read the b- part in full: FR5/FR9 were split and FR8 now states the general reachability rule. The c- part is the file under review, which I read directly. I did not read the four source-history artefacts, because nothing turned on history. Entries #5 and #6 were refused for their path shape, and I did not need them. In the code I read these parts of `cwf-history-scrub`: `rewrite_clone` (222–301), `note`, `write_report`, `rewrite_object`, `rewrite_commit`, `rewrite_tag`, `transform_text`, `transform_name`, `remap_hex` and `verify` (1050–1100). In `.cwf/lib/CWF/Privacy.pm` I read `scan` and `fix_clear`.

**Last phase's finding** (verify should check one general reachability rule) was applied in b- FR8. D3 then narrows it to commits and tags, and gives a code-grounded reason: the map is keyed per id, while trees and blobs are rewritten per path. I accept that.

**Overall.** Extending the tool in place is the right call: a module would need `%R` passed around. D1's prune reuses the existing transaction and gc. D4 adds an `option` kind to the existing report rather than a new file. D5's temporary file is needed, because `scan`'s `message` mode only takes `file`, and the alternative would be a new scanner mode. Three findings.

## Findings

1. **D2's split of `transform_text` is not needed: `transform_identity` can call `fix_clear` directly**
   Location: D2, first bullet, and "Existing code: `transform_text` changes by a split".
   Problem: `transform_text` (944–951) is a not-text guard, one `fix_clear` call, a stop on failure and the hex remap. The split exists only so the identity path can get "undef for not text" and skip the remap. But `transform_identity` has to stop on not-text anyway (FR4), so it gains nothing from a shared helper that returns undef. The split also changes a function about ten existing callers rely on, all to keep behaviour the same.
   Fix: leave `transform_text` alone. In `transform_identity`, check for NUL or non-UTF-8 and stop, then call `CWF::Privacy::fix_clear(...)` and stop if it returns undef. NFR3 still holds, because the one redaction implementation is `fix_clear`, not `transform_text`.
   Trade-off: the not-text check is duplicated, about two lines. In return there is no new sub and no edit to a function that FR6/AC7 pin byte for byte.
   Grade: Simple, minor

2. **D1 step 3: one `for-each-ref --contains` call can replace the `merge-base --is-ancestor` loop**
   Location: D1 step 3 ("one call per listed ref until one answers yes").
   Problem: with many listed refs, the loop runs up to N processes, and its stop logic is a loop with an early exit.
   Fix: run `git for-each-ref --count=1 --contains=<HEAD commit> --format=x <listed names…>`; empty output means stop. Matching is safe: for-each-ref treats a pattern as a prefix up to `/`, but each listed name already passed `check-ref-format`, so it has no glob characters. Each name also exists, and git cannot hold both `a` and `a/b`, so each pattern matches only itself. A second option: run it with no patterns after step 4's delete transaction and before the gc, since only listed refs are left by then.
   Trade-off: one process instead of N. A very long FILE could reach the argv limit, and the post-prune form avoids that. The cost is minor either way, so take this only if it is no harder to read.
   Grade: Efficient, minor

3. **D5 does not scan the tagger of a tag that another tag points to, though the rewrite redacts it**
   Location: D5 step 1 ("tagger from each tag object reached through `for-each-ref`").
   Problem: `rewrite_tag` sends its `object` header through `rewrite_object` (515, 445), so the rewrite reaches and redacts a tag of a tag. D5 reads only the tag objects that refs name directly, so an inner tag's tagger is never scanned. That breaks FR5's "every distinct identity value in DEST's reachable … tags" for that shape, and `verify` passes over it. This is mainly a robustness/correctness point. It is in scope here because the simpler fix reuses a read D5 already does.
   Fix: in D5, when a tag object read through `cat_file_batch` has an `object` that is itself a tag, read that one too. This needs no new git call. Add a nested-tag case to AC6's fixture.
   Grade: Correct, important

```cwf-review
state: findings
findings: 3
summary: verify's identity scan skips the tagger of a tag pointed to by another tag although the rewrite redacts it; the transform_text split and the per-ref merge-base loop each have a smaller existing-call alternative
```