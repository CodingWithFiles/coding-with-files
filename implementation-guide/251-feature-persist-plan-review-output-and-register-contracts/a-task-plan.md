# Persist plan-review output and register contracts - Plan
**Task**: 251 (feature)

## Task Reference
- **Task ID**: internal-251
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/251-persist-plan-review-output-and-register-contracts
- **Baseline Commit**: b2c5320f91a700314344be216d2478a00e3199bb
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Make review evidence complete and classifiable: bring the four review-contract docs
under integrity tracking, and make plan-review outcomes as recoverable from the task
record as exec-review outcomes already are.

**Why (intent):** Two gaps sit under a cost finding measured this session. Turns per task
went 530 (June) to 1,451 (August), and because cost per turn also rises with session
length, cost per task went roughly 3.8×. Re-work is the dominant driver of turns, and
review is the mechanism meant to prevent re-work — but plan-review effectiveness is
currently unfalsifiable from the record, so no claim about it can be tested. Separately,
`script-hashes.json` membership is the only mechanical classifier CwF has for "binding
prose vs record prose"; four of the largest binding docs are outside it, so the
classifier cannot yet be used to split a changeset verdict (BACKLOG: "Changeset review
verdicts carry no information").

**Explicit request:** "Register the four review-contract docs in script-hashes.json,
then widen the capture hooks to the plan reviewers. Both are prerequisites for the rest,
both small, and together they make every later claim measurable."

<!-- Scope note for the owner — surfaced, not silently resolved. See Open Decisions D1.
     The second half of the explicit request is ALREADY SATISFIED in the tree. Task 243
     widened `subagentstop-changeset-review-capture` to a second `plan` reviewer family:
     its `cwf-hook-matcher` line names all five `cwf-plan-reviewer-*` agents, and
     `plan-mechanical-check` owns the plan-family run boundary and writes the
     `plan-review-run` marker. `plan-review.md` § 2 already mandates a disk reconcile via
     `security-review-classify`. The BACKLOG entry "Plan-review reviewer output is never
     persisted" (identified in Task 241) is stale on capture.
     What is NOT satisfied is the RECORD: exec appends per-reviewer `## <Lens> Review`
     sections with `**State**:` into `f-implementation-exec.md`; plan review only
     "presents a summary to the user" (plan-review.md § 2 step 6), which leaves nothing
     in the committed record. The goal above is worded to the outcome the request was
     reaching for. Owner decides whether to accept this reading. -->

## Success Criteria
- [ ] Tampering with any of the four review-contract docs is detected by the repo's
      existing integrity check, and an untampered tree passes clean.
- [ ] What a reviewer said about a plan is recoverable from the committed record — not
      merely that it had something to say.
- [ ] After a plan-review phase completes, a reader of the committed task record can
      tell, per reviewer, whether it reported findings, reported none, errored, or did
      not report at all — without access to the session transcript.
- [ ] A plan review that did not happen cannot be read from the record as one that
      found nothing.
- [ ] The change adds no additional turn to any workflow phase.

<!-- Amended after requirements review, with the owner's decision (b-requirements D1).
     The second criterion originally read: "Every binding-prose doc in the tree is
     distinguishable from record prose by a mechanical test, with no manual list to
     maintain." It was refuted on two counts and is recorded here rather than quietly
     dropped, because a goal that overclaims is how a task is later judged to have
     succeeded at something it never did.
     1. It is ALREADY SATISFIED, by machinery this task does not touch.
        `security-review-changeset` separates binding from record by path: the markdown
        discount applies only under `directory-structure.base-path`
        (`implementation-guide/`), so everything under `.cwf/` and `.claude/` already
        counts as production. That test is mechanical and needs no list.
     2. Registration could never have satisfied it anyway. `cwf-manage` supports no glob
        or pattern; all 112 manifest entries are literal paths, so `script-hashes.json`
        IS the manual list the criterion forbids — at any scope, including all 33.
     The replacement states what this task adds that nothing else provides: durable
     recovery of review substance (owner decision D2). The integrity outcome the original
     was reaching for is already the first criterion, so no coverage is lost. -->

<!-- Note on the first criterion's scope: it says "the four review-contract docs", which
     is the owner-named subset. 29 further binding docs under `.cwf/docs/` remain
     unregistered and are a separate task (BACKLOG). This criterion is deliberately not
     worded as coverage of the tree. -->

<!-- Note on the third and fourth criteria: they are about the plan-review RECORD. The
     capture they were first assumed to need already landed in Task 243; only the record
     was missing. See `b-requirements-plan.md` § "Findings that reshaped these
     requirements", F1. -->

## Original Estimate
**Effort**: 0.5 days
**Complexity**: Low
**Dependencies**: None blocking. Two BACKLOG entries are retired or amended by this work.

## Major Milestones
1. **Verify the gap**: confirm against the tree which half of the request is
   outstanding, and what the residual is. (Largely complete — see the scope note above;
   requirements phase confirms and records it.)
2. **Contracts tracked**: the four review-contract docs are under integrity tracking and
   the tree validates clean.
3. **Plan-review disposition recorded**: plan phases leave a per-reviewer disposition in
   the committed record, in the same shape exec already uses.

## Risk Assessment
### High Priority Risks
- **R1 — Integrity-signal fatigue**: the four docs total ~70KB and are edited often. If
  the hash-update path does not cover doc edits as smoothly as script edits, every task
  that touches a review contract will produce a `cwf-manage validate` failure that reads
  as tampering. Repeated false positives are how a real tampering signal gets ignored.
  - **Mitigation**: measure how often these four have actually changed (git log over the
    baseline window) before committing to registering all four; confirm the
    `hash-updates.md` path covers docs; requirements phase decides the set.
- **R2 — This task feeds the cost problem it exists to address**: adding prose to plan
  wf files enlarges every future changeset, and changeset size drives review cost.
  - **Mitigation**: the disposition block is bounded and machine-shaped (the exec
    `**State**:` form), not narrative. Reject any design that writes findings text into
    the plan file; the `.out` files already hold that.

### Medium Priority Risks
- **R3 — Stale premises**: one half of this task's own premise was already stale. Other
  BACKLOG entries feeding this chain may be too.
  - **Mitigation**: verify each claim against the tree before designing on it; record
    what was found stale so the entries get amended rather than silently dropped.
- **R4 — Cap blindness**: `security-review-changeset` discounts docs against its
  production-line cap. If a registered binding doc is still counted as a doc, the cap
  under-counts binding change; if it flips to production, previously-passing tasks start
  hitting the cap.
  - **Mitigation**: determine which way the helper classifies a registered doc before
    registering; treat a behaviour change here as in-scope to surface, not to fix.

## Dependencies
- `.cwf/security/script-hashes.json` and `cwf-manage validate` / `fix-security`
- `.cwf/docs/conventions/hash-updates.md` (the registration path)
- `.cwf/docs/skills/plan-review.md` § 2 REDUCE (where a disposition step would attach)
- `subagentstop-changeset-review-capture` and `plan-mechanical-check` (already carry the
  plan family; this task consumes them, it does not change them)

## Constraints
- No added turns. Any design that inserts a step into a phase is out of scope; the cost
  finding that motivates this task makes turn count the binding constraint.
- Reuse the exec-phase mechanism rather than inventing a second one — same `.out` path
  convention, same classifier, same `**State**:` vocabulary.
- Surface security signals, never smooth them: nothing in this task may make an
  integrity or capture failure quieter than it is today.
- Recorded permissions are an upper bound; a newly registered doc is recorded at the
  mode its siblings already carry, not raised.

## Open Decisions
- **D1**: Does the owner accept that the request's second half is already satisfied by
  Task 243, and that the residual is the *record* rather than the *capture*? If not,
  what capture behaviour is still considered missing?
- **D2**: Register all four review-contract docs, or only the subset that is stable
  enough that hash churn will not train the maintainer to ignore validate failures?
- **D3**: What identifies a binding doc mechanically — manifest membership alone, or
  manifest membership plus a marker the doc itself carries?
- **D4**: Where does the plan-review disposition live — appended sections in the plan wf
  file (mirroring exec), a single block, or a separate per-task artefact?
- **D5**: Does the disposition record a pointer to the `.out` path, a hash of it, both,
  or neither? Task 241 recorded hashes for exec reports because a forgery had been
  planted at one of those paths; whether that threat applies to plan reports is open.
- **D6**: `a-task-plan` and `e-testing-plan` receive no plan review at all — the plan
  family's phase set is `requirements|design|implementation`. Is that absence intended,
  and is it in scope here? (Default: out of scope, name it for the BACKLOG.)

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — under a day.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — two, and they share a
      motive (making review evidence classifiable) without sharing code.
- [ ] **Risk**: Are there high-risk components that need isolation? No — both changes are
      additive and reversible.
- [ ] **Independence**: Can parts be worked on separately? Technically yes, but each is
      small enough that splitting would cost more workflow overhead than it saves — and
      turn count is the constraint this task is written under.

**Result**: 0 of 5 signals triggered. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All five success criteria met, with criterion 4 qualified: the record can now *express* that
a review did not happen, but nothing *enforces* the write. That was stated as D3 at design
time, not discovered late.

The plan phases ran **twice**. The owner rejected the container shape after `f-`/`g-` pass 1,
and the root cause traced back to `b-` rather than `c-`, so `b-`–`e-` were re-run and
`f-`/`g-` re-executed. See `j-retrospective.md` § Variance Analysis.

## Lessons Learned

The success-criteria amendment recorded in this file — replacing a criterion that was
already satisfied by machinery this task does not touch — was worth the cost of writing it
down rather than quietly editing it. A goal that overclaims is how a task is later judged to
have succeeded at something it never did, and this task's own review chain leaned on the
amended wording more than once.

The `<!-- Scope note for the owner -->` comment on the explicit request turned out to be the
most load-bearing thing in this file: half the request was already satisfied in the tree
(Task 243 had widened capture), and surfacing that rather than silently re-implementing it
is what let the task target the record gap that actually existed.
