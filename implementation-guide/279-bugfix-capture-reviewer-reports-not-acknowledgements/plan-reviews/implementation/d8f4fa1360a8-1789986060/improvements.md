<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 279
     Plan revision: d8f4fa1360a8cb8a7763f4b9632d3311c8fdd52b   Run key: d8f4fa1360a8-1789986060
     Over cap: n/a
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->


# Author Response

**Capture failure.** Instance #25; body below is the acknowledgement. Seven findings. Hand-
copying refused — no run attribution.

- **The module's justification is falsified by the plan's own Step 4**: **applied, and it is
  the contradiction I should have caught.** If Step 4 retires the stop hook's write path,
  `capture_report` has exactly **one** caller, so "lets two hooks share the monotonic gate" is
  false. § Files to Modify now states the true position and makes the module's scope an owner
  decision coupled to Step 4.
- The retained detector duplicates `capture-absent`, which `review-report-preserve:296`
  already computes per lens: **applied** — verified. Recorded in Step 4 as the alternative
  `c-` D11 never weighed, with the honest counter (the parent signal cannot separate a matcher
  miss from a reviewer that never handed back) so it reads as a weighing, not a reversal.
- Observation 3 decides nothing: **applied — deleted.** Every outcome led to the same action.
- AC4 re-baseline measures a number that cannot move: **applied** — cite the measured figure;
  take a post-change number only if a rewrite lands.
- ~170 lines of dead Branch-A text: **APPLIED — 172 lines removed**, after the owner confirmed
  the condition that mattered to them: that deletion does not remove it from the record. It
  does not. The block is retrievable at `ad489542` (pre-rewrite) and `183d2a6c` (with the
  superseded banners), both on the task branch, and the one clause worth keeping — the content
  predicate — was already promoted out. My initial deferral ("keep it one more round") was
  overruled and the reviewer was right: Branch A binds nothing, unlike `c-` D5 which binds the
  live fallback.
  **One thing did NOT get deleted and should not have been**: the "superseded list" inside
  § Files to Modify carried three **live** obligations under a heading telling the reader to
  disregard them — the misalignment lens's finding. Those are re-headed as live rather than
  removed.
  **Caveat recorded with the deletion**: the two commits holding the text are on the task
  branch. If that branch is squashed onto main, they survive only on the checkpoints branch,
  which was deleted earlier in this task and is to be recreated. Recreate it before squashing.
- Three stale passages: **applied** — Blockers, Scope Completion and the shared-rules deferral
  all rewritten; the last now correctly reads as part of Step 4's decision.
- **Writer-neutral provenance phrase instead of a rename**: **applied, and it is the best
  cost-saving in the round.** Verified the literal occurs in exactly two source files. Renaming
  keeps a doc/script mirror in step and guarantees the later retirement task reopens both plus
  every future artefact header; "captured by the CwF review-capture hook" loses nothing.

Report delivered.