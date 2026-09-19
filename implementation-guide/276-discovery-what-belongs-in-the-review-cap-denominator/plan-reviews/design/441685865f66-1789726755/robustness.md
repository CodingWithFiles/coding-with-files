<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 276
     Plan revision: 441685865f66f50319c7abce85a9f4f03e969343   Run key: 441685865f66-1789726755
     Over cap: n/a
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

**Capture failure — the body below is not this reviewer's report.** The hook stored the 17-byte
acknowledgement `Report delivered.`; the real report was received in session and applied. Live
instance of the recorded `BACKLOG.md` capture entry.

Verbatim summary, transcribed from the hand-back:

> the reviewed end is recorded on a record that only exists when a review was skipped, and it
> names whole-worktree content while reviewers were shown an excluded subset — both credit code
> nobody read

**This was the most damaging report of the round.** Three findings were fail-open holes that each
credited unreviewed code. Dispositions:

- (1) End has no carrier on the ordinary path — the disposition record only exists on the breach
  lifecycle: **applied**, and it changed D1's central choice. The carrier is now the round record
  `review_complete` keys on, not the disposition block. The old design fixed shapes 1 and 2 only
  for phases that had already breached, and its own shape-1 walkthrough described something that
  could not happen.
- (2) A `waived`/`deferred`/`halted` disposition would carry an end: **applied** — D7 gained a
  second axis. This was the worst of the three: Task 275.3's `waived` record (2080 lines, no
  reviewer launched) would have been credited as reviewed. Exactly the unfalsifiable narrowing
  FR4 exists to reject, arriving through the carrier rather than a forged record.
- (3) Exclusions applied to the diff but not the end tree: **applied** — D2 now builds the end as
  the start tree overlaid with non-excluded changes only. The reviewer's citation of the helper's
  own "reviewed one phase later, never never" comment is what made the severity clear: D3 removes
  the anchor-independence that guarantee rests on, so a whole-worktree end would have turned
  "one phase later" into "never".
- (4) Commit/tree type mismatch: **applied** — D4 normalises both endpoints to trees; the anchor
  stays a commit so steps 1–3 keep their guards. Found independently by security and misalignment.
- (5) No too-new freshness analogue for step 0: **applied** — step 0 bounded by phase letter.
- (6) No per-round aggregation rule: **applied** — D7 axis 1b, every launched lens terminal.
- (7) Temp-index underspecification: **applied** — seeded from the real index for the stat cache;
  `git add -u` plus filtered untracked add, because a path-filtered add alone misses deletions,
  which is the property D3 claimed came free.
- (8) Rename detection / gc-pruned trees: **applied** — `--no-renames` stated with its reasoning;
  the prune case is cross-referenced to D6's `tree-absent`.