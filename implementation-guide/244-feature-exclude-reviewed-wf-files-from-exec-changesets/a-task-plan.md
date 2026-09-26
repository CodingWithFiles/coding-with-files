# Exclude reviewed wf files from exec changesets - Plan
**Task**: 244 (feature)

## Task Reference
- **Task ID**: internal-244
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/244-exclude-reviewed-wf-files-from-exec-changesets
- **Baseline Commit**: cd403cbef4cc4e33854282d165cd433f94271ddc
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Stop exec-phase changeset reviewers paying repeatedly for earlier-phase workflow prose
they have already reviewed, **without** losing the cross-phase consistency check that
prose currently buys.

**Why (intent):** Reviewer cost has crept up to the point where an exec MAP costs ~490k
tokens to review a 199-production-line change, because ~87% of what each reviewer reads
is the task's own workflow prose rather than the change. `a-`–`e-` are paid for three
times: once at the plan MAP, once at `f-`, once at `g-`. It is a feedback loop, not a
one-off regression — reviewers ask for more recorded rationale, the wf files grow, the
next phase's changeset grows, and the reviewers ask for more again. Left alone it
compounds every task.

**Explicit request:** The owner's words, preserved:

> "exclude already reviewed earlier phases *unless* there is an inconsistency. so for a
> case where there's no percevied issue then we don't pay the cost, but if there is an
> issue then we make sure we get to the bottom of it."

and, on scope:

> "create a new task to address this and fold it into the task (including the backlog
> item)"

The second is discharged by this file: `## Folded Backlog Item` and
`## Seeded Design Position` below carry the backlog entry and the agreed refinement.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

### Scope note surfaced to the owner

The folded backlog item names **four** levers. This task takes levers 1 and 2
(changeset composition, per-lens payload) as build work. The other two are not dropped:

- **Lever 3 — audit instruction growth for re-statement.** Out of scope. Re-seed as its
  own backlog entry at rollout rather than retiring it silently with the parent item.
- **Lever 4 — weigh the alignment set's cost against its yield.** Not a one-off
  investigation and not a build deliverable. It is a **standing measurement**, and this
  task's job is to leave behind a documented way of taking it. Carried into the
  maintenance phase (`i-maintenance.md`) as an ongoing concern — see
  `## Lever 4 → Maintenance` below for what that phase must cover. Nothing is written
  to `i-maintenance.md` until the maintenance phase is reached in its turn.

This task is **a step on a journey, not a destination**. Reviewer cost is a ratio that
drifts upward under normal use (the feedback loop described in the folded item); a
one-time cut leaves the loop intact and the ratio re-climbing. What makes the cut durable
is a recurring measurement that shows the ratio moving, so the framing of lever 4 as
maintenance rather than as a follow-up task is deliberate.

### Lever 4 → Maintenance

To be written into `i-maintenance.md` when that phase is reached, not before. The
maintenance phase must document **how the alignment set's cost and yield are measured
on an ongoing basis**, covering at least:

- **What "cost" means here**: the misalignment reviewer's token consumption relative to
  its four MAP siblings, which share the changeset but not `alignment-review.md`'s
  entry-by-entry corpus walk. The siblings are the natural control — the gap between
  misalignment and the MAP median is the alignment set's marginal cost, and it needs no
  separate instrumentation because per-reviewer cost is already in each task
  notification.
- **What "yield" means here**: alignment findings that were *acted on*, not findings
  raised. A finding adjudicated away still cost full price. Task 242's design phase
  produced a decisive alignment finding, so the yield is known to be non-zero; the open
  question is the rate, which is only answerable across many tasks.
- **Why it is a proportion question, not a removal argument**: the corpus has produced
  real findings. The measurement exists to detect the ratio going bad, not to build a
  case for deletion. Any threshold recorded should be stated as a review trigger
  ("re-examine if X"), never as an automatic cut.
- **Cadence and where the numbers accumulate**: a per-task datum is noise; the signal is
  a trend across tasks. The phase should name the review interval and a durable home for
  the running figures, since nothing currently accumulates them.
- **The confound, restated**: in this repo the reviewers review CwF's own documentation
  with the alignment corpus native to it, so the local cost is an upper bound and does
  not transfer unadjusted to a consuming project.

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] An exec-phase changeset reviewer no longer receives earlier-phase workflow content
      that was already reviewed and has not changed since that review.
- [ ] Earlier-phase content that *did* change after it was reviewed still reaches the
      exec reviewers — the drift signal is never silently dropped.
- [ ] Every exec review still performs a cross-phase consistency check between the
      current phase's record and the plan it implements; the check happens whether or not
      any reviewer chooses to look.
- [ ] The token cost of an exec-phase MAP is lower than the pre-change cost on a
      comparable changeset, with before and after figures recorded.
- [ ] The selection behaviour is covered by tests that fail if unchanged earlier-phase
      content reappears, or if drifted content stops being supplied.
- [ ] A repeatable way to measure the alignment set's cost against its yield is left
      behind as an ongoing maintenance concern, such that a later reader can take the
      measurement without re-deriving the method.

## Original Estimate
**Effort**: 1-2 days
**Complexity**: Medium
**Dependencies**: `security-review-changeset` file selection; the five changeset reviewer
agent definitions; the reviewer instruction docs under `.cwf/docs/skills/`

## Major Milestones
1. **Baseline measured**: pre-change per-reviewer token cost and changeset composition
   captured for a comparable exec MAP, so the saving is demonstrable rather than asserted.
2. **Selection narrowed**: exec changesets carry the production diff plus the current
   phase's own record, with already-reviewed-and-unchanged earlier-phase files omitted.
3. **Drift path proven**: earlier-phase files that changed after review still reach the
   reviewers, exercised by a test.
4. **Consistency obligation placed**: cross-phase checking is discharged by a
   non-optional route, not by reviewer discretion.
5. **Saving measured and recorded**: post-change MAP cost compared against the baseline.

## Risk Assessment
### High Priority Risks
- **Risk 1 — the "unless there is an inconsistency" test cannot live in the reviewer.**
  A reviewer cannot judge whether earlier-phase files are consistent without reading
  them, and reading them is the cost being removed. Any design that makes the reviewer
  the trigger saves nothing.
  - **Mitigation**: the trigger must be computed outside reviewer context. Treated as the
    central design constraint, not an implementation detail — see
    `## Seeded Design Position`.
- **Risk 2 — a discretionary read affordance will be skipped.** The project's own
  recorded lesson is that agents skip optional work and that checks must be mandatory.
  A "read the earlier phases if you suspect a problem" instruction would leave the
  cross-phase check nominally present and actually absent — worse than removing it,
  because the loss is invisible.
  - **Mitigation**: the mandatory part must be the mechanically-computed trigger; any
    pull affordance is an addition, never the mechanism. At least one lens carries a
    non-optional obligation to reconcile the phase record against the plan.
- **Risk 3 — losing a real finding class.** The plan MAP and the exec MAP read the same
  files through different lenses and at different times; the exec reading is not purely
  redundant. Cutting it may lose findings that only surface once the implementation
  exists.
  - **Mitigation**: keep the current phase's own record always in the changeset, and
    size the loss explicitly rather than assuming it is zero.

### Medium Priority Risks
- **Risk 4 — starving reviewers raises false positives.** A reviewer without the recorded
  rationale may flag as unjustified something the design already justified, moving cost
  from reviewer tokens to adjudication tokens.
  - **Mitigation**: measure the *net* change, including adjudication, not the reviewer
    figure alone.
- **Risk 5 — agent definitions are session-cached.** Edits to `.claude/agents/*.md` and
  skills do not take effect in the running session, so a live end-to-end check can
  misread stale behaviour as a defect.
  - **Mitigation**: live-test only in a fresh session; rely on tests against the helper
    for in-session verification.
- **Risk 6 — before/after figures are not comparable.** Changeset size varies per task,
  so a raw token comparison across two different tasks proves little.
  - **Mitigation**: normalise (cost per production line, or re-run the old and new
    selection over the same historical changeset).

## Dependencies
- `security-review-changeset` — owns exec changeset file selection.
- The five changeset reviewer agent definitions and their instruction docs under
  `.cwf/docs/skills/`.
- Checkpoint-commit history — the per-phase commits are what make "reviewed at this ref"
  answerable at all; if that mapping is unreliable the drift trigger needs another anchor.
- BACKLOG item retirement (and re-seeding of levers 3 and 4) at rollout.

## Constraints
- The saving must be **measured**, not asserted — the folded backlog item requires
  before/after figures.
- Levers 3 and 4 of the backlog item are out of scope and must survive this task as a
  new backlog entry.
- Agent-definition changes cannot be validated live in the authoring session.
- Anything that weakens a review gate has to be visible in a diff; a reduction that is
  only visible as an absence is not acceptable.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- What ref answers "the state in which this earlier-phase file was already reviewed" —
  the phase checkpoint commit, the baseline commit, or a recorded review marker?
- When an earlier-phase file has drifted since review, is the reviewer given the whole
  file or only the post-review diff?
- Which lenses get the reduced payload and which (if any) get the full set — is
  misalignment special-cased as the cross-document lens?
- How is the mandatory cross-phase consistency obligation discharged: as helper-computed
  input placed in the changeset, or as a required question in a reviewer's instructions?
- Does a discretionary pull affordance survive at all, given Risk 2, or is it dropped as
  false assurance?
- Does the same reduction apply to the plan MAP, or is this exec-only?
- Is the reduction unconditional, or configurable per project?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — no, 1-2 days.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — no.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition — borderline: selection, per-lens payload, and the consistency obligation. They share one helper and one decision (what counts as "already reviewed"), so they are facets of one concern rather than three.
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — no; the risks are analytical, not isolable components.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition — no; the payload and obligation decisions both depend on the selection decision.

**Outcome**: 0 signals firmly triggered (1 borderline). No decomposition.

## Folded Backlog Item

Verbatim from `BACKLOG.md`, "Reviewer token cost has crept up — exec changesets are ~87%
of the task's own wf documents" (High, discovery, identified in Task 242). Retire at
rollout; re-seed levers 3 and 4 separately per the scope note above.

### Measurements

**Changeset composition — the dominant driver.** Task 242's `testing-exec` changeset was
2,155 lines across 11 files, of which 271 were production. Seven of the eleven were the
task's *own* workflow documents (`a-`, `c-`, `d-`, `e-`, `f-`, `g-`, `j-`). Roughly 87% of
what every changeset reviewer read was prose about the change, not the change.

It also re-serves the same content. The `implementation-exec` changeset was 1,841 lines;
the `testing-exec` one 2,155 — the same plan documents again plus the two exec records.
And `a-`/`c-`/`d-`/`e-` had *already* been reviewed by the five-column plan MAP. They are
paid for three times: once at plan phase, once at `f-`, once at `g-`.

**Observed cost.** Task 242's `implementation-exec` MAP: misalignment 122,011 /
improvements 97,879 / best-practice 96,630 / security 94,878 / robustness 78,052 = ~490k
tokens for a 199-production-line change. The `testing-exec` MAP added 222k for 271
production lines. Plan reviewers, which get one plan file rather than a changeset, ran
40–47k.

**Instruction surface (older install → here).**

| Doc | older | here |
|-----|-------|------|
| `plan-review.md` | 88 | 165 |
| `security-review.md` | 260 | 317 |
| `cwf-agent-shared-rules.md` | 83 | 109 |
| `alignment-review.md` | absent | 304 |
| skills docs total | 1,196 | 1,675 |

`alignment-review.md` (Task 237) has no counterpart in the older install. It directs the
misalignment reviewer to check a resolved set entry-by-entry against 11
convention/abstraction/system-metaphor files (1,049 lines) and cite paths per finding.
Misalignment was the most expensive reviewer in the MAP.

Agent bodies are **not** the driver: 513 lines total in the older install versus 570 here,
and the ten agents are the same ten.

### The mechanism

It is a feedback loop, not a one-off regression. Reviewers ask for more recorded rationale
→ wf files grow → the exec changeset grows → the next phase's reviewers read more → they
ask for more. Task 242 is a live instance: its `f-` record is long because it documents
every reviewer adjudication, and `g-`'s changeset then included that record in full.

### Confound, stated

The comparison project is a different codebase. Here the reviewers review CwF's own
reviewer documentation, in the repo where the alignment corpus is native, so some
amplification is local rather than universal. The two structural drivers — changeset
composition and instruction growth — are not local.

### Candidate levers, cheapest first

1. **Exclude already-reviewed earlier-phase wf files from exec changesets.** The plan MAP
   has already reviewed `a-`/`b-`/`c-`/`d-`/`e-`. An exec changeset arguably needs the
   production diff plus the current phase's own record. This is a change to
   `security-review-changeset`'s file selection and looks like the single largest win —
   potentially most of the 87%. **[in scope]**
2. **Decide whether every lens reviewer needs the full changeset.** The five-reviewer exec
   MAP each read all 2,155 lines. Some lenses may only need the production portion.
   **[in scope]**
3. **Audit instruction growth for re-statement.** Task 242 removed one restated rule from
   an agent body after two reviewers flagged it; the same pattern likely exists elsewhere.
   Note `BACKLOG.md` already carries an item to hoist duplicated agent-body text into
   shared-rules. **[out of scope — re-seed]**
4. **Weigh the alignment set's cost against its yield.** It has produced real findings
   (including the decisive one in Task 242's design phase), so this is a proportion
   question, not a removal argument — but it is the largest single instruction addition
   since the older install and its cost has never been measured against its hit rate.
   **[out of scope as build work — carried into the maintenance phase as a standing
   measurement; see `## Lever 4 → Maintenance`]**

Measure before and after: token cost per reviewer is in each task notification, and
`security-review-changeset` prints its own line/production counts.

## Seeded Design Position

Agreed with the owner before this task was created. It is **input to the design phase**,
not a resolved design — the questions in `## Open Decisions` are genuinely open.

The owner's refinement was "exclude already-reviewed earlier phases *unless* there is an
inconsistency". The refinement is right in shape, but the word "inconsistency" has to be
relocated before it can be built, because the naive reading is self-defeating: a reviewer
cannot detect an inconsistency in files it was not given, so if detection lives in the
reviewer, the cost is already paid. The trigger must be computable outside reviewer
context. That splits the idea into two mechanisms of very different value:

1. **Mechanical trigger — cheap and mandatory.** Have the changeset selection ask git
   whether each earlier-phase wf file has changed *since the point at which it was
   reviewed*. Unchanged → omit entirely; it was reviewed, it is byte-identical, and
   re-reading it is pure waste. Changed → supply the post-review drift. This costs zero
   reviewer tokens to evaluate and catches the failure mode that actually matters: an
   exec phase quietly amending the plan it is supposed to be implementing. "Inconsistency"
   becomes "git says it changed after it was reviewed" — decidable, and decided before any
   agent is spawned.

2. **Discretionary pull — add with suspicion, do not rely on.** All five changeset
   reviewers already hold Read/Grep/Glob, so the earlier files can be named by path rather
   than pushed as content, and pulled on demand. This converts a fixed cost into a
   demand-driven one. But per Risk 2 a voluntary read will be skipped, so it must not be
   the mechanism by which cross-phase consistency is checked. If the pull needs to fire
   reliably it has to be made non-optional for at least one lens — e.g. the misalignment
   reviewer is *required* to state whether the phase record is consistent with the design
   it implements, which forces the read for that lens and leaves an auditable answer.

Point 2 composes with lever 2 of the folded item: differentiate by lens. Misalignment is
the lens whose job is cross-document consistency and plausibly warrants the full set;
security, robustness and best-practice plausibly want the production portion only.

Net position: the owner's compromise stands, with "unless there is an inconsistency"
re-expressed as "unless git says it drifted since review", plus one lens under a standing
obligation to reconcile. Whether that obligation is expressed as helper-computed input or
as a required reviewer question is an open decision.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All six success criteria met. Lever 1 delivered; lever 2 deferred once `g-` showed
lever 1 alone cleared the bar (earlier-phase prose −98.9% against a 60% target);
lever 4 discharged as a maintenance concern per the scope note; lever 3 re-seeded to
`BACKLOG.md` at retrospective. Estimate held: 1–2 days planned, 2 days actual.

## Lessons Learned
Risk 1 — "the inconsistency test cannot live in the reviewer" — was named here before
any code existed and became the whole design: "inconsistency" had to be re-expressed as
"git says it drifted since review", decidable before any agent is spawned. Naming the
self-defeating shape at plan time was worth more than any later review found.

The plan's insistence that the saving be *measured* rather than asserted is what made
`g-` reach for the pre-change helper from git and run both versions over the same repo
state, which is a stronger result than the constraint asked for.
