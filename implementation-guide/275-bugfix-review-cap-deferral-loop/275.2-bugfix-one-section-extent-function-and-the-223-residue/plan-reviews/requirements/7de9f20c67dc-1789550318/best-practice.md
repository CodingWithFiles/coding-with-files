<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Plan type: requirements   Task: 275.2
     Plan revision: 7de9f20c67dcde6a13e351468aab853f8ba5ec5e   Run key: 7de9f20c67dc-1789550318
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

**The report body is missing from this artefact, and the reviewer is not at fault** — same
cause as the robustness lens this round: the capture reads the agent's final message only,
this reviewer summarised, and the plan family has no re-emit. Filed in `BACKLOG.md`. The
dispositions are recorded here; the reasoning is gone from the record.

- 1, FR1a/NFR2 never say whether the refusal throws or returns: **applied** — split into
  two outcomes with a named mechanism each. The reviewer's `croak` recommendation is
  **not** taken, and the reason is recorded in FR1a: `MarkdownParser.pm:295-297` requires
  `has_section` to return literal `0` and never die, and `alignment-resolve` relies on it.
  A distinguishable third return state instead.
- 2, no ASCII scoping or `\A`/`\z` anchoring on the heading grammar: **applied** — FR1 now
  requires `/a` and `\A…\z`, and FR6's "anchored, whole-line" is corrected the same way.
- 3, "one function" conflicts with NFR3's two invariants: **applied** — the deliverable is
  now stated as two exports over one fence map.
- 4, thin boundary set and the dropped `## Task Reference` exception: **applied** — AC3
  carries the boundary set; FR1 requires the stop-exception to be carried or explicitly
  dropped with the consequence stated. This was the sharpest finding of the round.
- 5, no failing-test-first requirement for FR6/FR8: **applied** — AC12 and AC16 now require
  a committed test demonstrated failing at `be711925`.
- 6, AC4 enforced by a one-time grep: **applied** — NFR3 now requires a committed check.

Report delivered: six findings (failure-signal mechanism unstated in FR1a/NFR2; no ASCII/anchoring constraint on the heading grammar; "one function" conflicting with NFR3's two invariants; thin boundary set plus the dropped `## Task Reference` exception; no failing-test-first requirement for FR6/FR8; AC4 enforced by a one-time grep), each cited to the user's perl, golang-abstraction or claude-code best-practice sources. Verdict `findings`.