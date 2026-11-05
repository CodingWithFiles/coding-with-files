# Define what belongs in a reviewer changeset - Plan
**Task**: 252 (feature)

## Task Reference
- **Task ID**: internal-252
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/252-define-what-belongs-in-a-reviewer-changeset
- **Baseline Commit**: 706478428aedf27256328d71e05fa82447b5345b
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Define what belongs in a reviewer changeset, and implement the definition.

**Why (intent):** CwF has never stated a membership rule for a reviewer's changeset. Four
mechanisms have accreted that each remove or discount *something* — `max-lines-exclude-paths`,
the `directory-structure.base-path` markdown discount (Task 223), the over-cap doc split, and
the Task 244 reduction — and only the last removes content, applying solely to the `[a-j]-*.md`
wf-file slice returned by `wf_candidates`. Everything outside that slice is in the changeset
unconditionally, because `@included = tracked changes + untracked` and nothing else filters it.
The cost is measured, not supposed: on Task 251, 111,274 bytes of preserved plan-review report
sat in **each** exec docs changeset and was read by 7 reviewer-events — ~195,000 tokens per
task — where the one consumer that needs it (the FR5 chained read of a predecessor's report)
accounts for ~27,000. Roughly seven times more of that content is read by reviewers with no use
for it than by the consumer that does, and it never trips the size gate because
`implementation-guide/**` is discounted from the production count. Task 245 measured the same
shape from the other end: ~60% of an exec changeset carrying no review surface, 315 of 524
added lines being pristine template stubs and plan files already read three times.

**Explicit request:** From the BACKLOG entry "Define what belongs in a reviewer changeset, and
implement the definition" (High, recorded in `7064784`), three parts, none splittable:

1. **Define it.** Write the rule down before writing code. A file belongs in a given reviewer's
   changeset when all three hold: **authored** (this task created or altered it, as opposed to
   instantiating it from a template); **has a surface for that lens** (the reviewer can say
   something about it); **not already reviewed by that same lens** (at a point that still
   corresponds to the bytes now present). The definition must separate three currently-conflated
   axes — *production vs doc* (today a counting concern used as a proxy for a membership
   concern: say which it is), *reviewed vs unreviewed* (the Task 244 reduction's axis, the only
   one with an implementation), *authored vs instantiated* (no mechanism at all; Task 245's 315
   lines and Task 251's later-lettered template stubs both live here) — and decide the per-lens
   question explicitly: either membership is per-lens or it is not; say which, and say why. The
   definition lands in `.cwf/docs/skills/security-review.md` alongside § "Changeset coverage".
2. **Implement it.** In `security-review-changeset` and `CWF::ChangesetReduction`. Both are
   hash-registered; the change needs the digest refresh and tests in `t/` in the same commit.
   Non-negotiable, because it is the existing contract: **every omission is declared in-band**
   in the `# changeset-reduction:` block. Content may be removed from a reviewer's changeset; it
   may never be removed silently.
3. **Measure it again.** Re-run the Task 251 measurement after implementation and record the
   number. Method: Task 251's `g-testing-exec.md` § TC13 and the scratch scripts it names —
   attribute changeset bytes per source file, multiply by the reviewer-event count for the phase.

The entry also carries binding anti-deferral instructions, reproduced here because they are part
of the request: it is **not** closed by writing the definition (Part 1 without Part 2 is a
document describing behaviour the code does not have — the very state complained of); **not**
closed by an assertion of improvement (Part 3 is a number or it is not done); **no part on the
scope list may be split into a follow-up entry** (if scope must shrink, that is a question put
to the owner and answered by the owner); not closed by re-rating, re-recording or re-describing;
and **not** closed by raising the cap or adding another discount that changes a count without
changing what a reviewer reads.

**Retires** (closed by this work, per the entry): "Exclude unstarted later-lettered wf files
from the exec changeset" (Medium, Task 251); "Move the preserved-report write into
plan-mechanical-check, and exclude review reports from doc review" — the **exclusion half
only**, the move-into-a-helper half is a different subject and stays; "Exec changesets supply
template stubs and already-reviewed plan files" (Medium, Task 245).

**Explicitly NOT retired**: "Bind changeset reduction to reviewed CONTENT, not to a commit
count" (Low, Task 244) is the **inverse** direction — content wrongly *omitted* (under-supply, a
review-evasion shape) where this entry is content wrongly *supplied* (over-supply, a cost
shape). Same module, opposite failure. Do not merge them; the new definition must be consistent
with it, since a membership rule that removes more content raises the stakes on the omission
mechanism being sound. "Changeset review verdicts carry no information: 42 of 42 are findings"
is a **beneficiary**, not a duplicate.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A reader can find, in one place, a stated rule for whether a given file is in a given
      reviewer's changeset, and can apply it by hand to any file in a task directory and get the
      same answer the tooling gives.
- [ ] That rule separates the three axes (production/doc, reviewed/unreviewed,
      authored/instantiated) and answers the per-lens question, each with its reasoning stated.
- [ ] Content a reviewer has no use for is no longer handed to it: preserved review reports,
      unstarted template stubs, and already-reviewed plan files are absent from the changesets
      where the rule says they do not belong.
- [ ] Every omission remains visible to the reviewer that suffered it — no content leaves a
      changeset without an in-band declaration naming what was withheld.
- [ ] The read cost is re-measured by the same method as the Task 251 baseline, and both the
      before and after numbers are recorded.
- [ ] Content a reviewer *does* need still reaches it: no lens loses review surface it had
      before, and the under-supply failure of the Task 244 entry is not made easier to hit.

## Original Estimate
**Effort**: 2-3 days
**Complexity**: High
**Dependencies**: Task 251 (preserved plan-review reports, the measurement method in its
`g-testing-exec.md` § TC13); Task 244 (the existing reduction mechanism and its in-band
declaration contract); Task 245 (the 60%/315-of-524 measurement).

## Major Milestones
1. **Baseline re-measured**: the Task 251 method re-run on this repo's current state, so the
   "after" number in Part 3 has a like-for-like "before" to sit against.
2. **Rule written**: the membership definition lands in `.cwf/docs/skills/security-review.md`
   alongside § "Changeset coverage", with the three axes separated and the per-lens question
   answered.
3. **Rule implemented**: `security-review-changeset` and `CWF::ChangesetReduction` produce
   changesets matching the definition, every omission declared in-band, digests refreshed and
   tests in `t/` in the same commit.
4. **Effect measured and recorded**: Part 3's number taken and written down; the three retired
   backlog entries closed and Task 244's entry confirmed still open and still consistent.

## Risk Assessment
### High Priority Risks
- **Risk 1 — Under-supply**: a membership rule that removes more content is one step from
  hiding real changes from review. This is exactly the Task 244 failure (review evasion) seen
  from the other side, and the entry forbids merging the two.
  - **Mitigation**: keep the in-band declaration contract absolute — every omission named in the
    `# changeset-reduction:` block; treat "no lens loses review surface" as a success criterion,
    not a hope; test the omission path explicitly, including the case where a file is *changed*
    after being reviewed.
- **Risk 2 — Part 1 ships without Part 2**: writing a definition is cheaper than implementing
  it, and the entry exists because this work was deferred three times by people holding the
  evidence.
  - **Mitigation**: the anti-deferral instructions are copied into the Goal above and are part of
    the request; no part may be split into a follow-up without the owner deciding that. Scope
    pressure is surfaced as a question to the owner, never recorded as "deferred to entry N".
- **Risk 3 — "Authored vs instantiated" has no existing mechanism**: unlike the other two axes,
  nothing in the codebase distinguishes a file this task wrote from a file it copied from a
  template. Whatever distinguishes them has to be sound, or template stubs stay in and the
  Task 245 60% is not recovered.
  - **Mitigation**: name it as an open decision (below) and resolve it in design against the real
    artefacts, not in the abstract; check the chosen test against Task 245's and Task 251's
    actual changesets before relying on it.

### Medium Priority Risks
- **Risk 4 — The measurement is not reproducible**: Part 3 is a number or it is not done, and
  the method lives in another task's scratch scripts, which may not survive.
  - **Mitigation**: re-run the method early (Milestone 1) rather than at the end; if the scratch
    scripts are gone, reconstruct and keep them under this task's scratch dir so the "after" run
    is like-for-like.
- **Risk 5 — Hash-registered surfaces drift**: `security-review-changeset` and
  `CWF::ChangesetReduction` are both in `script-hashes.json`; an edit without a digest refresh
  leaves `cwf-manage validate` red.
  - **Mitigation**: digest refresh and `t/` tests in the same commit as the change, per the
    entry; run `cwf-manage validate` before each checkpoint commit.
- **Risk 6 — This task's own changeset changes shape mid-task**: the tooling being modified is
  the tooling that assembles the changesets its own reviewers read.
  - **Mitigation**: expect it, and read it as signal; record what the reviewers of the later
    phases of this task were actually handed, since that is a free confirmation run.

## Dependencies
- Task 251's `g-testing-exec.md` § TC13 and the scratch scripts it names — the measurement
  method for Parts 1 and 3.
- The existing in-band declaration contract in `CWF::ChangesetReduction`
  (`# changeset-reduction:`), which constrains the implementation rather than being open to it.
- `.cwf/security/script-hashes.json` and `t/` — both surfaces are hash-registered, so the change
  is not complete without a digest refresh and tests.
- BACKLOG.md — three entries to retire, one (Task 244's) to leave deliberately open.

## Constraints
- Every omission is declared in-band. Content may be removed from a reviewer's changeset; it may
  never be removed silently. Non-negotiable — it is the existing contract.
- The definition lands in `.cwf/docs/skills/security-review.md` alongside § "Changeset coverage"
  (named in the request, not a free choice).
- Implementation is in `security-review-changeset` and `CWF::ChangesetReduction` (likewise named).
- Raising the cap, or adding a fourth mechanism that changes a count without changing what a
  reviewer reads, does not count as progress.
- Perl core modules only; the digest refresh and tests ship in the same commit as the change.
- No part of the scope may be split into a follow-up entry without the owner deciding it.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Is membership **per-lens** or shared across all reviewers of a phase? The doc/code split is
  already a crude per-lens scoping, applied only on a cap breach — either membership is per-lens
  or it is not. Which, and why?
- Is *production vs doc* a **counting** concern or a **membership** concern? It is used today as
  a proxy for the latter while implemented as the former.
- What distinguishes an **authored** file from an **instantiated** one, given no mechanism exists
  today? (Content comparison against the template, a status predicate, a recorded provenance
  marker, something else?)
- At what point is "**already reviewed by that same lens**" evaluated, such that it still
  corresponds to the bytes now present — and how does that interact with Task 244's open
  under-supply entry?
- Where does the rule get **enforced**: in changeset assembly (`security-review-changeset`), in
  the reduction module (`CWF::ChangesetReduction`), or split across both? The request names both
  files but not the division of labour.
- What **form** does the in-band declaration take for a newly-excluded class — does the existing
  `# changeset-reduction:` block carry it unchanged, or does a new omission class need its own
  declaration shape?
- Does the rule apply to **untracked** files the same way as to tracked changes? Today
  `@included = tracked changes + untracked`, and untracked files are the ones most likely to be
  freshly instantiated stubs.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — 2-3 days across three parts.
- [ ] **People**: Does this need >2 people working on different parts? No — single maintainer.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — a written definition, a
      two-module implementation, and a measurement, plus three axes to separate.
- [x] **Risk**: Are there high-risk components that need isolation? Yes — the under-supply /
      review-evasion risk sits in the same module as the change.
- [ ] **Independence**: Can parts be worked on separately? **No, deliberately.** The parts are
      sequentially dependent (define → implement → measure) and the entry forbids splitting any
      of them into a follow-up. Decomposition here would reproduce the deferral pattern the entry
      exists to stop.

**Verdict**: 2 signals triggered (Complexity, Risk), which would ordinarily suggest subtasks.
**Not decomposing.** The Independence signal is the deciding one and it is negative: the three
parts are a chain, not parallel work, and the entry explicitly forbids splitting any part into a
follow-up. Splitting would create exactly the "Part 1 shipped, Part 2 deferred" outcome the entry
names as the failure mode. The Complexity and Risk signals are handled by sequencing (measure
first, define, implement, re-measure) and by the mitigations above.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**All six success criteria met, one with a caveat.** Delivered in 2 days against a 2–3 day
estimate, 12 checkpoint commits.

| Criterion | Result |
|---|---|
| A stated rule, findable in one place, applicable by hand | Met — `security-review.md` §§ "The rule" / "The anchor" / "Exclusions" |
| The three axes separated, per-lens question answered, reasoning stated | Met — the three-axis table in § "The rule" |
| Content a reviewer has no use for is no longer handed to it | Met — but by the **anchor window** for preserved reports and already-reviewed plan files, and by position + untracked-ness for template stubs, rather than by a declared exclusion for each class |
| Every omission visible in-band | Met, and strengthened — the `# changeset-context: v1` block is now **always** emitted |
| Read cost re-measured by the Task 251 method, before and after recorded | Met — 559,527 → 319,589 bytes, **−42.9%** |
| No lens loses review surface; under-supply not made easier | Met after correction. The first corrected guard was **fail-open**; two reviewers found it and the two-part rule closed it |

**Milestones**: all four hit, in order. Milestone 1 (re-measure the baseline first) was the
decisive one — see Lessons Learned.

**Two owner-decided deviations from this plan**, both surfaced rather than absorbed:
`CWF::ChangesetReduction` was **deleted** rather than modified, and `cwf-checkpoint-commit` /
`CWF::TaskState` were added as implementation sites the request did not name.

**The decomposition verdict held.** Two signals fired and the plan declined on Independence.
The three parts were a chain, they were worked as a chain, and nothing was deferred.

## Lessons Learned

**The Independence signal deserves veto weight over the count.** Complexity and Risk both
fired, and the arithmetic said "decompose". Decomposing would have produced exactly the
"Part 1 shipped, Part 2 deferred" outcome the BACKLOG entry existed to prevent. A signal count
is an input, not a verdict.

**Copying the anti-deferral text into the Goal was what made it binding.** It sat in context
for every phase and was reachable at the three moments deferral was tempting. A constraint
cited by reference in a BACKLOG entry nobody re-reads is not a constraint.

**Risk 4's mitigation paid off for a reason it did not anticipate.** "Re-run the measurement
early in case the method is not reproducible" is what caught a 20.2% regression that no test
would ever have failed on. Mitigations sometimes earn their keep against a different risk than
the one they were written for.

**The estimate was accurate because the scope was fixed by someone else.** The BACKLOG entry
forbade splitting, so there was no scope to negotiate mid-task. Most estimate variance in this
project comes from scope moving, not from work taking longer.
