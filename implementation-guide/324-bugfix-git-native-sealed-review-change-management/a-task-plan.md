# Git-native sealed review change management - Plan
**Task**: 324 (bugfix)

## Task Reference
- **Tracker ID**: internal-324
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/324-git-native-sealed-review-change-management
- **Baseline Commit**: 94381391f0e10b75e46f76ec3405df6259d97002
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Every commit range a phase produces carries either a review or a waiver, signed at the
level the repo user chooses; a range with no changes needs neither. A CwF install in the
state a sibling install's task reached then closes its f- without anyone hand-editing a
record CwF wrote.

**Why (intent):** Task 323 set out to fix two defects reported from a sibling install
(same-start waivers send the next window back to the baseline; a round with no record
blocks both the waiver and closure). It re-scoped to sealed records and split into
323.1 and 323.2, and after three tasks' worth of rounds an owner's verified "Waive
round" still could not be recorded. The machinery had grown to layered records, digests
and record-time checks on top of seal commits (about 18.5k lines across the review and
closure code, more than the V6 Unix kernel). The owner archived 323 and asked for a
fresh start from main on the model git already provides.

**Explicit request:** "from commit to commit there should be either a review or a
waiver. if there are no plan changes (for plan reviews) or code changes (for exec
reviews) then there should be no need for either 1) another review or 2) a sign off.
this should be very simple sealed change management"; "archive 323 and start fresh from
main"; "leave a note in the a- plan that the retrospective should also examine the
archive so that it can include this analysis and pivot but not the bulk of the old 323
task". 323's goal and acceptance carry over unchanged: "the [sibling task's] scenario
(record-absent rounds, two same-start window waivers) reaches a narrowed anchor and f-
can close without hand-editing CwF-written records."
<!-- Useful? and Existing code touched: see `planning.md`, "Objectives prompt".
     Leave the Explicit request line as written; answer each item below it. -->
**Useful?** Yes. Without it a phase in the sibling install's state never closes, and
every waiver costs a round of tooling failures. The alternative, salvaging 323, keeps
the complexity that caused the failures. The cost is replacing how review rounds and
owner decisions are recorded, which every reviewed phase depends on.
- "from commit to commit … either a review or a waiver": the whole task; worth it.
- "no plan changes … no need for either … another review or … a sign off": worth it;
  it removes rounds and sign-offs that cover nothing.
- "archive 323 and start fresh from main": done before this plan (archive refs below).
- "leave a note … retrospective should also examine the archive": recorded under
  Retrospective note.

**Existing code touched:** the review-anchor and closure rules
(`.cwf/lib/CWF/TaskState.pm`, `latest_end` and helpers, `waiver_cover`), the producer
(`security-review-changeset`), the disposition recorder
(`cwf-record-code-review-disposition`), the owner dialog (`CWF::OwnerDialog`), closure
(`cwf-checkpoint-commit`), the round writer (`review-report-preserve`), the review
commit helper (`cwf-review-commit`), the review docs (`security-review.md`,
`checkpoint-commit.md`, the glossary) and their tests. c- answers for each, mostly by
deletion.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## The model (owner, 2026-12-13)
Restated because the next phases must execute it:
- A **seal** is a git commit whose parent is the reviewed End. It says the phase, the
  kind (review or waiver) and the Start. Its tree is the digest of what it vouches for.
- **Chain**: each seal's Start is the previous seal's End.
- **Closure**: nothing has changed since the last seal, outside the phase's own output.
  An empty range needs no review and no sign-off.
- **Waiver**: a seal of kind waiver. Nothing else.
- **Assurance**: the repo user's own git signing setup. No pinned programs, signer files
  or level calculus of CwF's own.
- If the solution is more complex than the problem, it is the wrong solution.

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] For any phase, each range from baseline to its last reviewed point is covered by
  exactly one review or waiver, and the order and coverage are read from git, not
  inferred.
- [ ] A phase with no changes since its last review or waiver closes with no further
  review and no sign-off.
- [ ] An owner's waiver is recorded in one step and closure accepts it, at whatever
  signing level the repo user has set up; the default needs no keys.
- [ ] A fixture reproducing the sibling install's state (record-absent rounds, two
  same-start window waivers, a halt) reaches a closable phase through documented owner
  routes, with no CwF-written record edited by hand.
- [ ] The review and closure code is smaller after the task than on main: new code
  stays within the line budget below and the net change is a deletion. `prove -rQ t/`
  passes.

## Line Budget
- New production code for seals and closure: at most 300 lines of Perl, tests excluded.
- Net change across the review and closure code (production, excluding tests and
  docs): negative. b- measures main's figure and sets the deletion target.
- Going over either is a stop: put it to the owner, never carry on.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1.5 h · c Design: 2 h · d Implementation plan: 1 h
- e Testing plan: 1 h · f Implementation: 6 h · g Testing: 2 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 1.5 h · **Total**: 15.5 h
**Complexity**: Medium (small model, wide deletion)
**Dependencies**: main at 94381391; the archived 323 analysis (refs below).

## Major Milestones
1. **Reproduced**: a failing fixture reproduces the sibling install's loop on main.
2. **Seals**: reviews and waivers are recorded as seals; closure reads them.
3. **Deleted**: the record-time rules seals replace are gone.
4. **Existing records**: records written before this change have a route to closure.
5. **Closed**: the fixture closes end to end; the line budget holds.

## Risk Assessment
### High Priority Risks
- **Risk 1**: Complexity creeps back in, as it did in 323.
  - **Mitigation**: the line budget is a stop, not a target; each plan review checks
    the plan against the model above.
- **Risk 2**: In-flight tasks (the sibling install's included) break on upgrade.
  - **Mitigation**: b- requires a route from old records to closure; fixture from both.
- **Risk 3**: An unsigned seal is taken as proof of who decided.
  - **Mitigation**: docs say an unsigned seal proves structure only; signing proves
    what the user's git setup proves.

### Medium Priority Risks
- **Risk 4**: The squash onto main drops seal commits.
  - **Mitigation**: c- states where seals live after the squash (checkpoints branch).
- **Risk 5**: Sandbox placeholder files read as uncommitted work.
  - **Mitigation**: closure compares commits, not the worktree.

## Dependencies
- Owner run on the sibling install after release, to confirm its task closes (outside
  this repo; not part of this task's acceptance).

## Constraints
- Perl core modules only; `use utf8;` in every touched Perl file.
- Hashed scripts and libs: update `.cwf/security/script-hashes.json` through the hash
  convention, never by hand.
- Records already written are read as they are, never rewritten by hand.
- Single-developer, linear git, forward-only tooling.
- Do not port code from the 323 archive. Read it for lessons only.

## Open Decisions
- Where seal commits sit: inline on the task branch, or on a side ref? (c-)
- How a phase's own output (its phase file, review reports) is told apart from the
  work under review in the closure diff. (c-)
- Which existing rules and records are deleted, and which stay for old records. (b-/c-)
- The route for records written before this change: read as today, or one owner seal
  over them. (b-/c-)
- Whether the review commit step folds into the seal. (c-)

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No (~15.5 h)
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one model (seal,
  chain, closure); assurance is git's own
- [x] **Risk**: Are there high-risk components that need isolation? Yes: the record
  every review reads
- [ ] **Independence**: Can parts be worked on separately? No: closure, waiver and
  review share one record

One signal; no subtasks. 323's split was one of the points where complexity grew.

## Retrospective note
The j- retrospective must also examine the 323 archive, for the analysis and the pivot
only, not the bulk of the old task: why 323's design grew (the 12-11 re-scope, 323.1's
design and 323.2's requirements, the repeated three-round findings), why a verified
waiver still could not be recorded, and when the plan should have changed. The refs:
- `refs/archive/323-parent`, `refs/archive/323.1`, `refs/archive/323.1-checkpoints`,
  `refs/archive/323.2`, `refs/archive/323-tree-ends`, `refs/archive/323.1-premature`.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 324
**Blockers**: None

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All five milestones were met. Active hours: 5.0 against 15.5 estimated. The 323 archive is examined in j-.

## Lessons Learned
Stating the model in one sentence first kept the scope to that sentence (see j-).
