# Own the phase-set/task-directory contract - Retrospective
**Task**: 265 (feature)

## Task Reference
- **Task ID**: internal-265
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/265-own-the-phase-set-task-directory-contract
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-01

## Executive Summary

- **Duration**: 1 day actual against a 3–5 day estimate — **~70% under**. The
  estimate was not wrong about the work; see *Variance Analysis*.
- **Scope**: Delivered as scoped, then widened three times during execution, each
  widening argued and recorded rather than absorbed silently.
- **Outcome**: `CWF::TaskLayout` owns the pair *(task directory, phase set)*.
  Nine consumers stopped deriving it themselves. Three backlog entries retired.
  76 files changed (+8734/−765); 34 non-workflow (+3533/−765); 16 commits;
  suite 1685 → **1726** tests, PASS; `validate` OK.

**The headline of this task is not the module.** It is that three separate
security fixes were needed for the *same class of defect* in the *same subsystem*,
each found by a reviewer after the previous pass declared the class closed. That
pattern is the retrospective's subject.

## Variance Analysis

### Time and Effort
Estimated 3–5 days, complexity High. Actual: one day.

The estimate reasoned about the cluster's reach — twelve backlog entries, two
format backends, nine consumers — and that reasoning was correct; the reach was
exactly as described. What it could not price is that an agent executing this
workflow does a day's reading in minutes. **The variance is a property of the
executor, not of the estimate**, and re-estimating future tasks downward on this
evidence would be the wrong inference: the same 3–5 days remains the right
number for the human-executed case the estimate is written for.

Where the day actually went is the more useful number:

| | share |
|---|---|
| Planning phases (a–e), including four plan-review rounds | ~40% |
| Tranches 1–3 of the first exec pass | ~25% |
| **Passes 2 and 3 — rework, both opened by review findings** | **~30%** |
| Rollout, maintenance, retrospective | ~5% |

**Nearly a third of the task was rework on defects introduced by the task
itself.** Not on the original problem.

### Scope Changes

**Widened, three times, all in Pass 3, all on one argument** — not leaving a
demonstrated fail-open in a sibling of a file already being fixed:

1. `context-inheritance-v2.0`'s emitter, alongside `-v2.1`'s.
2. `context-inheritance-v2.0`'s own bare `-f` presence loop — a third instance of
   the defect Pass 2 was opened to fix.
3. Both `status-aggregator` emitters, after the security reviewer *demonstrated
   by execution* that a task directory named `1-feature-a", "injected": "yes`
   forged a top-level key into the agent-read status map.

Each was flagged to the owner at the time and each remains the owner's to
endorse. (3) is the one that matters: it was found by a reviewer using this
task's own sentence — *"a rule that holds in one backend and not its sibling is
not a rule"* — against a pass that had stopped one helper short of exactly such
a sibling.

**Held out, deliberately**: *A malformed subtask type makes the child invisible
to the subtask gate*, excluded at kickoff and still open. The `[a-z]+` / `(\w+)`
disagreement is unchanged rather than widened, and all three type-token readers
now sit in one file — which makes the excluded entry cheaper, not harder.

**Not done, and named**: interface tidying (`compare()`'s discarded `off_set`,
the double comparison, `wantarray`, seven dead `@EXPORT_OK` names). Each changes
an interface nine consumers had just migrated onto. Correct findings; each is a
task, not a pass.

### Quality Metrics
- **Suite**: 1685 → 1726 tests, 96 files, PASS. Four new injection tests, two
  changed, one **inverted**.
- **Revert-checked**: five Pass 3 fixes restored from `d871a14a` and confirmed
  red. The restore-from-commit method beats a hand-written approximation,
  because the pass touched exactly one concern per file — so the previous commit
  *is* the un-fixed source.
- **Performance (NFR1)**: `status-aggregator-v2.1` +4.9% against its own
  baseline, inside the 10% threshold — and *faster* than mid-task, because
  routing `_get_all_statuses` through `compare()` replaced a `resolve` plus a
  per-file `-f` loop with one comparison. Separately, the router-default change
  costs +0.10s (+61%) on a no-argument whole-tree sweep, which is the task's one
  user-visible cost and is accepted for per-directory format correctness.
- **Derivation counts (NFR3)**: phase-letter strips 5 → 0; local task-type
  sniffs 4 → 0; direct backend calls outside the owner 4 → 0; hand-rolled
  completion pre-checks 2 → 0.
- **Integrity**: seven hash-recorded files edited across the task, seven digests
  refreshed in-diff. No recorded permission raised at any point.

## What Went Well

- **The reviewers found what the tests could not.** Every one of the three
  security defects was found by a review lens, none by the suite — and the suite
  was green at each point. Pass 2's opener came from *robustness*, Pass 3's two
  from *robustness* and *security*, and the demonstrated forgery from *security*
  running code rather than reading it.
- **A test written to fail on purpose did its job.** `t/versionrouter.t`'s
  residual subtest was written to pass *while* a defect was present, carrying an
  instruction for the day it stopped: *"if it starts FAILING, someone has guarded
  status-aggregator-v2.0 rather than removing it — check which, do not simply
  delete this test."* It failed. The check was done, the accidental guard
  identified, and the residual re-pinned where the exposure actually moved to.
  A plain green suite would have told nobody the exposure had changed shape.
- **Choosing the encode over the escaper.** The escape helper was the smaller
  diff. The encode removes the class, and the evidence for needing that is
  first-hand: Pass 2 added an unescaped print line to that very emitter in the
  same commit as the paragraph explaining the sink was dangerous.
- **The `h-` carry list was honoured.** Three items were carried from Pass 2 by
  name and all three were acted on in rollout. This is worth noting only because
  the failure mode is so easy: a rollout written from the template's prompts
  alone would have merged all three unaddressed, and the record would have shown
  a clean rollout.
- **A `PerlConventions` row instead of a grep.** Task 264's survey missed four
  consumers; this task's rules catch the next one mechanically. A grep in one
  task's test plan protects that task; a row protects every file written after.

## What Could Be Improved

- **Three passes, three claims of closure, three counter-examples.** Pass 1 said
  the presence route was closed while `context-inheritance-v2.1` ran exactly that
  loop. Pass 2 said it again while `security-review-changeset` tested presence at
  two sites. Pass 3 found a third loop. The comment now claims nothing and tells
  the reader to check the site. **The lesson is not "be more careful" — it is
  that a closure claim over a route that cannot be mechanically checked is worth
  less than no claim at all**, because it gets trusted as coverage it does not
  have.
- **The fix stopped one helper short, twice.** Pass 2 fixed `-v2.1` and not
  `-v2.0`; Pass 3's first cut fixed `context-inheritance` and not
  `status-aggregator`. Both times the sibling was demonstrably broken. The
  correction is procedural: **when fixing an emitter or a presence test, the unit
  of work is every file that shares the shape, enumerated before the first edit
  rather than discovered by review.**
- **Only one lens saw the Pass 3 diff**, by instruction. Not a complaint — it was
  the owner's scoping call — but it should be recorded that in Pass 2 it was
  robustness and misalignment that found the two defects Pass 3 existed to fix,
  and security found neither. The narrower round is a narrower net.
- **The review anchor never moved.** It is still at `4e5278a` (step 1). A phase
  whose code review is `deferred` must not advance it, so every subsequent window
  re-included the whole task and breached the cap again — which deferred the code
  review at *every* exec phase. Pass 2's manual round did read the deferred core,
  so this task's coverage gap is closed; the mechanism that caused it is not, and
  `security-review-changeset` has `--max-lines` but no anchor override, so there
  is no way out from inside a task. Already filed **High**.
- **A rollout phase found two live defects in the backlog tooling** —
  documentation that contradicts the helper's actual argument shape, and a
  `validate` that passes on a file the suite rejects. Both were found by *using*
  the tooling to record a finding. Neither would have been found by reading it.

## Key Learnings

### Technical Insights

- **`present` and `files_seen` are different questions**, and using one for the
  other is invisible. `present` asks *"which expected files are readable phase
  files"*; `files_seen` asks *"is there anything here yet"*. Conflating them sent
  an all-symlink directory down the "fresh task, measure it 0%" branch — the row
  the design says must not move, moved by exactly the planted symlink the
  presence rule had just been tightened to catch.
- **One assertion doing duty for two questions is how a conflation survives.**
  The existing symlink subtest asserted `files_seen == 1` under the description
  *"not counted as an expected file present"*. Both halves were true; the
  description named a different property from the assertion, and nothing was
  checking the property the description named. It is now three assertions.
- **Assert the round-trip, not the absence.** TC-20d asserts a heading title
  survives the emit byte for byte. Asserting only "no forged key appeared" would
  pass for an escaper that destroys the data it escapes.
- **Verify a safety property; do not assert it.** The reviewer's finding on the
  still-interpolating markdown branch is the model: it named *both* reasons the
  branch is safe today (a title cannot contain a newline by construction; a
  parent name containing one fails the dirname parse) and the conditions that
  would end that. A verified property with named expiry conditions is usable;
  "believed safe" is not.

### Process Learnings

- **Estimate variance can be a property of the executor.** One day against 3–5 is
  not evidence the estimate was bad. Recording *where the day went* — 30% on
  self-inflicted rework — is the number that improves the next task.
- **"Carried to `h-`" is only a real disposition if `h-` reads the carry list.**
  Otherwise it is deferral with better manners, and it produces a clean-looking
  record.
- **Deriving something that comes out safe is not wasted work.** The
  `detect_version` second-caller derivation confirmed the flip was fine and, on
  the way, found a live mismatch on an instruction executed at the top of every
  phase. The finding was on the path to the answer, not in it.
- **Re-run the suite even for a documentation-only change.** `h-` edited four
  prose files and two digests; the suite went red on none of them, and on a
  `BACKLOG.md` blank line instead.

### Risk Mitigation Strategies

The plan's High-priority risk — *"changing an exported completion metric
mis-reports status silently"* — was the right risk and its mitigation
(characterisation tests before touching the answers) worked. The defect that
actually landed was one layer along: not the metric's *formula*, but the *input*
it was computed from. A mitigation aimed at a function's output does not cover a
change to what feeds it.

## Recommendations

### Process Improvements

1. **Enumerate the shape-sharing set before the first edit.** When a fix targets
   an emitter, a presence test, or any other recurring shape, list every file
   sharing it up front. This task discovered that set by review three times.
2. **A closure claim needs a mechanism or it needs deleting.** If a route cannot
   be checked by a `PerlConventions` row or a test, the comment should say what
   is *actually* true and direct the reader to check, never assert closure.
3. **Fix the anchor deferral loop before it defers another task's code review.**
   Filed **High**. Every task large enough to matter hits it.

### Tool and Technique Recommendations

- **Revert-check by restoring source from the pre-fix commit**, not by writing an
  approximation of the old behaviour. Stronger, simpler, and it cannot drift from
  what was actually there. The first design for this — reintroducing the
  injection by handing `JSON::PP` a raw scalar ref — was wrong, since `JSON::PP`
  dies on scalar refs other than `\1`/`\0`.
- **`backlog-manager validate` should assert the round-trip property.** Three
  calls, and it would have caught this task's red suite at the point of the edit
  rather than 80 seconds into a run. Filed.

### Future Work

Eight items are recorded open on merge in `h-rollout.md`, none blocking. In
priority order: the two remaining interpolators (the markdown branch, the
template copier); Pass 2 findings 3 and 4; the interface tidying; off-set
detection above top level; the anchor loop; and the v2.0 removal, which expires
four separate carve-outs at once — `i-maintenance.md` holds that list.

Two new **High** entries were filed from the rollout phase: the
`context-manager inheritance` path/number documentation mismatch, and the
`backlog-manager validate` round-trip gap.

## Status
**Status**: Finished
**Next Action**: Task complete — merge is the maintainer's to run
**Blockers**: None
**Completion Date**: 2026-09-01
**Sign-off**: Completed by the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- **Planning**: `a-task-plan.md` … `e-testing-plan.md`; plan-review reports in
  `plan-reviews/`
- **Execution**: `f-implementation-exec.md` (three passes), `g-testing-exec.md`
- **Reviews**: `changeset-reviews/` — three distinct sets preserved under three
  names, none standing in for another: Pass 1 docs-only (`<lens>.md`), the manual
  code round (`<lens>-code-pass1.md`), Pass 2 (`<lens>-code.md`), and Pass 3
  (`security-code-pass3.md`)
- **Rollout and maintenance**: `h-rollout.md`, `i-maintenance.md`
- **Commits**: `c7460f5b`..`HEAD`, 16 commits, squashed to one on main; per-phase
  checkpoints preserved on the checkpoints branch
