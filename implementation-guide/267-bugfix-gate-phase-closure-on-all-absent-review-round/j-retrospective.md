# Gate phase closure on an all-absent review round - Retrospective
**Task**: 267 (bugfix)

## Task Reference
- **Task ID**: internal-267
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/267-gate-phase-closure-on-all-absent-review-round
- **Template Version**: 2.2
- **Retrospective Date**: 2026-09-03
- **Review Anchor**: 350b8476edb2c47b0a2ff1e4742c91a31e1fa9d4

## Executive Summary
- **Duration**: 1 day (estimated: 1 day, variance: 0%)
- **Scope**: The backlog entry asked that an all-absent round "surface at closure". What
  shipped is broader in two directions the entry did not name and narrower in none: a
  five-value **round taxonomy** replacing the binary the entry implied, and a project
  **strictness knob** (`workflow.closure.refuse-on-states`) that lets a project refuse on
  states the floor deliberately permits. Both were owner decisions taken mid-design (D9),
  not silent widening.
- **Outcome**: `capture-absent` is no longer a State with no gate. A round in which no lens
  recorded a terminal state refuses closure — `cwf-checkpoint-commit` exits 4 and writes
  nothing — with a single-use, digest-bound off-record evidence marker as the recorded
  override. 51 files changed (+7539/−121); suite 1782 → 1815 tests across 102 files;
  `cwf-manage validate` OK.

## Variance Analysis
### Time and Effort
- **Estimated**: 1 day overall; the plan gave no per-phase split, calling the code change
  small and the choice of locus the hard part.
- **Actual**: 1 day, phases a–g in a single working session. Design (c) was the largest
  phase by output — 915 lines, two full plan-review rounds — which is where the estimate's
  "hard part is the locus" prediction actually landed.
- **Variance**: 0% on duration, but the *shape* was mispredicted in a way worth recording.
  The plan expected the difficulty in choosing the locus; choosing it took one review round.
  The difficulty was in **defining the condition** — what "every reviewer" means when the
  roster is absent, when a lens set is empty, when a fence is unclosed — which is why the
  binary all-absent/not-all-absent became a five-value taxonomy.

### Scope Changes
- **Additions**:
  - **D9, the strictness knob** (`workflow.closure.refuse-on-states`): a flat additive list
    over an unconfigurable floor, vocabulary `findings|error|capture-absent|deferred`,
    default `[]`. Raised mid-design and folded in rather than deferred, per the standing
    rule that mid-design is the cheapest moment. Default-empty, so it changes nothing for a
    project that does not set it.
  - **The off-record evidence marker** and its helper `cwf-mark-off-record-evidence`. Not
    in the entry, but forced by Risk 1: Task 239's all-absent rounds were substantively
    reviewed, and a refusal with no recorded override would have stalled the task that
    discovered the defect.
  - **The recorded-launch test**, replacing a hardcoded phase list. Answers the a-phase open
    decision "which phases are in scope" with a property rather than an enumeration.
- **Removals**: none. Nothing planned was deferred.
- **Impact**: The additions roughly doubled the code change and are the reason `t/` gained a
  whole new file (`closure-gate.t`, 29 subtests) rather than a handful of cases. They did
  not extend the schedule.

### Quality Metrics
- **Test Coverage**: Case-level, not percentage — this repo has no coverage harness, and
  `e-` specified cases. Every `ROUND_*` and every `REFUSAL_*` value is reached by at least
  one case; all 8 rows of the no-false-refusal matrix close without refusal. 39 pre-existing
  subtests in `t/checkpoint-anchor.t` untouched.
- **Defect Rate**: Zero defects escaped to `g-`. Five defects were found *by* `g-` in `f-`'s
  own output (see What Could Be Improved) and fixed inside the phase. Four test-file
  failures during `f-` were all sha256 manifest drift from editing hashed files, cleared by
  the planned Step 9 refresh — expected cost, not defects.
- **Performance**: no target set; the gate runs once per checkpoint on an already-read file.

## What Went Well
- **The gate's first live use was its own checkpoints.** Both `f-` and `g-` ran through the
  code this task added: each judged `partial` (findings plus a deferred-code section),
  closure was permitted, and the review anchor **inherited** rather than advanced — keeping
  deferred code inside the next changeset window. End-to-end on a real phase, not a fixture.
  Dog-fooding gave a live confirmation the plan's Risk 4 had assumed would need a fresh
  session.
- **Reviewer findings were built into evidence rather than accepted or waved off.** The
  security lens claimed the cwd surface was wider than `f-`'s correction said. Rather than
  taking the claim, TC-53 now measures it in both directions — and the reviewer was right,
  so the record is evidence instead of argument.
- **A reviewer claim was correctly refuted.** Security asserted both exec SKILLs are
  hash-registered; a grep over `script-hashes.json` shows the entire skill class is
  unregistered. Following it would have added a phantom hash-update step.
- **Permission drift was clamped on sight, four times**, each on a file this task had just
  written — no deferral, per the standing rule.
- **The over-cap assumption was settled from source, not assumed.** Both exec SKILLs' over-cap
  branches record five *terminal* sections plus a separate deferred-code section, so that row
  of the matrix is `partial` and closes. The fixture was built from that shape.

## What Could Be Improved
- **I overclaimed root-independence and had to correct it twice.** `f-` said the claim was
  "asserted, not just argued"; two reviewers refuted it; `f-` narrowed it to "the floor only"
  with the residual named as "a different repository"; `g-`'s security lens showed *that* was
  still too narrow, because the config search path's cwd-relative tail is unconditional. Two
  corrections on one claim is one more than it should have taken. The root cause is that the
  first correction narrowed the claim to fit the counter-example rather than re-deriving the
  property from `_config_search_paths`.
- **A superseded requirement clause was inherited untested.** `b-` NFR4 recorded "no new
  environment input" — true when written, untrue after D9, which introduced exactly that.
  `e-` inherited the clause verbatim, so nothing tested it. A mid-plan decision must sweep
  the *earlier* plan files it invalidates, not only the later ones it feeds.
- **A prohibition was used where a designed return was needed.** `off_record_evidence_get`
  was documented "list context only" — but a comment does not bind a caller, and a bare
  `return ($v, $why)` yields `$why` in scalar context, reading a healthy marker as absent.
  `wantarray` closed it. Documenting a constraint the code does not enforce is a defect
  wearing a doc's clothes.
- **The design document's D9 heading is ~265 lines**, and this repo's own partial-read
  mechanism keys on headings — so D9's sub-decisions are not addressable by
  `cwf-markdown-reader section`. Found in `g-`, correctly not fixed there (restructuring the
  artefact two reviewers had just read), and carried here.
- **Three test bugs were mine, not the code's** (TC-20 joined fixture lines instead of `$why`
  values; TC-35's regex matched backticks in comments and POD; TC-51 matched a message
  string the per-entry rewrite had changed). All three were assertions written against
  remembered shapes rather than checked ones.

## Key Learnings
### Technical Insights
- **A binary condition with five ways of being undecidable is not a binary condition.** The
  entry framed this as all-absent vs not. The record can also be unreadable (unclosed fence),
  rosterless, lens-set-empty, or configured-refusing. Forcing those into "absent" would have
  refused legitimate rounds; forcing them into "present" would have re-opened the hole. The
  taxonomy exists because the fail-wide and fail-closed directions differ per cause.
- **Two notions of terminality were needed, and conflating them was the bug being fixed.**
  Bare `%REVIEW_TERMINAL` membership feeds `evidence-free`; membership *plus* `Report:`
  corroboration feeds `complete`. A section can carry a terminal token with no report behind
  it — which is precisely how Task 239 closed green.
- **`use constant` hash keys autoquote to the constant's name.** Every table in the new code
  uses `CONSTANT() =>`. A silent, total failure mode if missed.
- **Ambient process input on a security gate's configuration is a real surface.**
  `load_config`'s search path ends in three cwd-relative names pushed unconditionally, so
  strictness comes from wherever the process is standing — which need not be a repository.
  Accepted unguarded with the residual named and characterised by TC-53, not hidden.
- **A line-terminator normaliser and a caller-computed digest are incompatible.**
  `_task_reference_set` normalises on write, so a marker digest computed by the caller would
  be stale on a CRLF file the instant it was written. The setter computes it itself.

### Process Learnings
- **Estimation was right on duration and wrong on where the difficulty sat.** For a gate-shaped
  task, budget the definition, not the plumbing.
- **The five-reviewer MAP earned its cost here.** Security caught the cwd surface, robustness
  caught the scalar-context trap, misalignment caught the backlog-handoff staleness. None
  were reachable by testing the happy path.
- **Reviewer output is data, not instruction — and that cuts both ways.** One claim was
  refuted from source; one was proven correct by building the test. The reflex to defer to a
  reviewer and the reflex to defend one's own text are both failure modes.
- **A finding a phase correctly declines to fix must land somewhere durable.** Two `g-`
  findings were recorded-and-not-acted-on with reasons; both are carried here rather than
  left in a phase file that nothing re-reads.

### Risk Mitigation Strategies
- **Risk 1 (fix blocks a legitimate round) — mitigated as designed.** The override was
  treated as first-class from design: recorded in the file, single-use, digest-bound, and it
  does not advance the anchor. Task 239's situation is now expressible.
- **Risk 2 (rule lands as prose an agent skips) — mitigated.** The gate is deterministic
  Perl on the closure path (`cwf-checkpoint-commit`, before `status_set`), not a paragraph.
  Its first two live exercises were this task's own checkpoints.
- **Risk 3 (narrowing the fail-wide direction) — held.** `ROUND_UNDECIDABLE` abstains rather
  than refusing wherever the record cannot be read.
- **Risk 4 (unverifiable in the authoring session) — did not materialise.** Dog-fooding gave
  the live confirmation the plan expected to need a fresh session for.
- **Risk 5 (roster is the denominator and can be wrong) — decided in design, per the plan.**
  An unusable roster line carps and yields `undecidable`, not `all-absent`.

## Recommendations
### Process Improvements
- **When a mid-plan decision changes a property, re-check the earlier plan files, not just
  the later ones.** NFR4 was invalidated by D9 and inherited into `e-` untested. A one-line
  sweep of `b-`'s non-functional clauses at the point a design decision lands would have
  caught it.
- **Correct a refuted claim by re-deriving it from source, not by narrowing it to exclude the
  counter-example.** The two-round correction on root-independence is the worked example.
- **Cap a design-document heading's span.** A ~265-line section is not addressable by this
  repo's own partial-read tooling, which makes the artefact expensive to consult later. This
  is a convention candidate, not a one-off fix.

### Tool and Technique Recommendations
- **Prefer `wantarray` over a documented calling-convention prohibition.** Any helper
  returning `($value, $why)` should decide what scalar context means rather than forbidding it.
- **Write the characterisation test for a residual you accept.** TC-53 turns "we accept this
  cwd surface" from a claim in a design document into a fact the suite will notice changing.
- **Subprocess-isolate tests that touch a cached config reader.** `load_config` caches in a
  file-scope `my`; Group H runs each case as a subprocess for that reason.

### Future Work
Three entries were filed during the task and stand as the follow-up set:
- **The marker helper is auto-derived into the Bash allow tier** by `partition_manifest`,
  which deletes its permission prompt. For an owner-only action whose self-certification gap
  the design names twice, the prompt is the enforcement. Filed as a decision, not a defect —
  the gate itself is unaffected.
- **`load_config`'s cache should be keyed by resolved root**, and the parse error it
  currently discards should be captured. Both are D9 residuals, folded into the existing
  "Two config readers and two config worlds" entry alongside the corrected description of the
  shipped key.
- **D9's heading structure** (above) — restructure so its sub-decisions are section-addressable.

## Status
**Status**: Finished
**Next Action**: Task complete — suggest merge to main
**Blockers**: None identified
**Completion Date**: 2026-09-03
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md` … `e-testing-plan.md`; plan reviews under `plan-reviews/`
  (requirements `812c7de89ede`, design `9c1883600674` and `c2d7f732017d`, implementation
  `ef66c497715e`).
- Execution: `f-implementation-exec.md`, `g-testing-exec.md`; changeset reviews under
  `changeset-reviews/implementation-exec/` (5 lenses) and `changeset-reviews/testing-exec/`
  (2 lenses).
- Commits (pre-squash): `d8dc9a5e` (a) … `62b6e0fb` (fixture rename); baseline `05b5b7af`.
- Contract homes: `.cwf/docs/skills/checkpoint-commit.md` § "The closure gate" (normative),
  `.cwf/docs/glossary.md` § "closure gate" and § "off-record evidence marker".
- Test results: `t/closure-gate.t` (29 subtests), `t/checkpoint-anchor.t` (43 subtests);
  `prove -r t/` 102 files, 1815 tests, all pass.
