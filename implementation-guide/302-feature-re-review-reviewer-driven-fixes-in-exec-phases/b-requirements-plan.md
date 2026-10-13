# Re-review reviewer-driven fixes in exec phases - Requirements
**Task**: 302 (feature)

## Task Reference
- **Tracker ID**: internal-302
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/302-re-review-reviewer-driven-fixes-in-exec-phases
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for Re-review reviewer-driven fixes in exec phases.

**Relationship to Task 276.** This task builds the design Task 276 settled
(`implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/`, `b-` for the
requirements it was designed against, `c-` for the design). The 276 requirements below are
**restated as imperatives**, because this task's reviewers judge against them; their evidence and
worked shapes are cited. Where 276's `c-` and this file disagree, `c-` wins and this file is
corrected — **except for the deliberate departures marked "Departs from 276 c-"** below, which
come from constraints the backlog entry measured after `c-` was written. **Not required here** (deferred by owner decision, restated because a dropped exclusion
reads as permission): a parent crediting a subtask's recorded review (276 D5), and a human
attestation route (276 D8).

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### Core Features

**Recording what was reviewed**

- **FR1 — A review round's content is identifiable afterwards.** For every review run, the content
  the reviewers were shown has a recorded identity, and that identity resolves back to the
  content until the task's retrospective report has been produced; the keepalive is removed after
  that, not before and not on a timer. *Acceptance*: after a round and a subsequent `git gc
  --prune=now`, the recorded identity still yields, path by path, exactly the content the round's
  changeset was built from; after the post-retrospective sweep, the records still parse and the
  audit (FR11) reports the content as swept rather than failing. **Departs from 276 c- D2**, which
  accepted prunable ends degrading to `tree-absent`; the backlog entry measured the keepalive
  after `c-` and closed that gap.
- **FR2 — Excluded content is never credited.** Content the changeset rules withheld from a
  reviewer is not part of what that round is recorded as having reviewed, so it re-enters a later
  window when its exclusion lapses. *Acceptance*: a later-lettered wf stub edited during `f-` is
  excluded from `f-`'s round and appears in `g-`'s changeset (276 c- D2).
- **FR3 — Membership does not depend on commit state.** A change enters the window whether it is
  committed, staged, unstaged or untracked, and whether it is an addition, modification, deletion,
  rename or mode change; a rename is never credited by its old path's review. *Acceptance*: 276's
  shape 4 repro (an amended file whose content is already in the anchor commit) yields a
  changeset containing that file. Exclusions and the unexcludable floor are unchanged.
- **FR4 — Measuring a window never modifies the user's index or worktree.** *Acceptance*: the
  real index and the worktree are byte-identical before and after a measurement, including when
  SIGINT or SIGTERM is delivered to the measurement mid-build in `t/`. Any working index lives
  under the task's scratch directory (`.cwf/docs/conventions/tmp-paths.md`), and git is pointed
  at it only in the child process's own environment, never process-wide.

**Starting where review stopped**

- **FR5 — A window starts at the last disposition.** A review measures from the end of the last
  dispositioned window for this task at or before the current phase, not from the phase anchor.
  *Acceptance*: re-entering a phase after a terminal round yields a changeset containing only the
  content changed since that round (276 shape 1).
- **FR6 — Only a real disposition moves the start.** A review round moves the start only when at
  least one lens ran and every launched lens's state is in the deterministic classifier's
  terminal set — `findings` or `no findings`; `error`, `capture-absent` and any qualified
  `<token>: <reason>` are not terminal. A waiver also moves the start. A halt, a halt discharge,
  a deferral, or a round with any non-terminal launched lens does not. *Acceptance*: each case
  driven from constructed records, including four terminal lenses plus one `error` (start does
  not move); the `$members == 0` waived round is recorded as `waived`, never `reviewed`.
- **FR7 — The kind of disposition is recorded.** Each recorded end says whether content was read
  by a reviewer round or accepted unread under a waiver. A waiver the owner takes after a
  degraded path carries that path's reason. *Acceptance*: the two kinds are distinguishable from
  the record alone.
- **FR7a — Only the owner waives.** No waiver is ever written automatically. A degraded path
  produces a wider window or a halt, never a waiver; every waiver goes through the owner's
  permission-gated route. (The `$members == 0` case in FR6 is a waiver the owner already took on
  a halt, recorded with the kind it already has — not a new automatic route.) *Acceptance*: no
  degraded-path test produces a waiver record.

**Re-reviewing fixes (the owner's request)**

- **FR8 — An exec phase cannot close over unreviewed post-round content.** In `f-` and `g-`,
  closure is refused while a window measured now — from the end of the phase's latest round in
  which at least one lens ran (a PARTIAL round included; owner decision at design review), over
  both the worktree and the content to be committed, under the changeset's own membership and
  exclusion rules — is non-empty.
  It is a clause of the **existing closure gate** (`closure_refusal`), so it binds both entry
  points (`cwf-checkpoint-commit` and `cwf-set-status`), refuses before the status is written,
  and exits with that gate's code and refusal shape; it is not a second check.
  - **Exemption, bounded — the one list, also used by FR14**: the review record a round writes
    into the phase's own wf file does not count — the roster and anchor lines, the `Run key:`
    line, the lens sections' recorded lines (state, summary, report pointer), the disposition
    record, the plan-review block (FR14), and the `**Status**:` line. Any other change to that
    file does, `**Next Action**:` and `**Blockers**:` included. The exemption applies to the
    closure decision only; the `--wf-step` file stays in the unexcludable review floor, so FR3's
    membership is unchanged.
  - **No round in which a lens ran** (none run; halted before any lens ran): FR8 adds nothing,
    and the existing gates govern (an evidence-free round and an unresolved halt are already
    refused). A PARTIAL round is a reference, not this case.
  - **`g-` is stricter** (owner decision, `b-` round 2): nothing reviews after `g-`, so in `g-`
    a round clears a post-round change only when every launched lens is terminal (`findings` or
    `no findings`), and closure further requires every finding to be fully resolved (FR15). A
    PARTIAL round leaves the gate refusing.
  - **Rounds whose end cannot be used**, including rounds that predate recorded ends: closure
    refuses with a named reason, and one more round clears it. No cutover exempts them (owner
    decision at design review: an upgrade is itself a task whose exec rounds run the new
    helpers, and no other task is in flight).
  - *Acceptance* (each a `t/` case): a fix after a `findings` round blocks the checkpoint; a fix
    round over it unblocks it; an owner waiver unblocks it and is recorded as a waiver; round →
    record → checkpoint succeeds with no second round; a code edit or a non-record wf edit made
    alongside the recording still blocks; an edited later-lettered stub (excluded) does not
    block; each no-terminal-round case and the pre-design case behave as stated.
- **FR9 — A fix round reviews with no weaker review.** A fix round's lens roster equals the
  phase's MAP (five in `f-`, two in `g-`), and its cap is the normal cap, applied to the
  fix-only window FR5 yields. A fix round that halts or returns `findings` leaves FR8 blocking,
  with the existing routes out. *Acceptance*: roster equality; a constructed over-cap fix halts
  and the gate stays shut.

- **FR10** — folded into FR8's exemption and acceptance at requirements review round 1; the
  number is not reused.
- **FR14 — The implementation plan cannot close over unreviewed post-review edits** (owner
  extension, `a-`; `d-` only, not `b-`/`c-`). `d-implementation-plan.md` cannot reach a
  terminal status while its content, with FR8's exemption list masked, differs from what its
  latest plan-review round read. A clause of the existing closure gate, as FR8 is.
  - **Identity**: what the round read is recorded, already masked, by the plan-review run
    boundary — the plan family's one producer of the reviewed-bytes identity — into a
    digest-bound round record outside the wf file, written every round (including an
    all-`no findings` round). The `Plan revision reviewed:` line is never trusted for this.
    No tree, keepalive ref or recorded end is involved.
  - **Evidence a round ran** lives outside the wf file (the round records under the task's
    plan-review directory for `d-`). Round records present but no usable review block, or an
    unverifiable record, refuses; a `d-` with no round record is governed by the existing gates
    only.
  - **Route out**: a further plan-review round over the difference, or the owner's waiver
    (FR15).
  - *Acceptance* (each a `t/` case): an edit after the round refuses at both entry points; a
    further round clears it; recording the round alone does not refuse; only a `**Status**:`
    change does not refuse; a non-record edit made with the recording refuses; a deleted block
    with round records present refuses; a tampered record refuses; an edited `Plan revision
    reviewed:` line changes nothing; `b-` and `c-` are unaffected.
- **FR15 — In `d-` and `g-`, every finding is fully resolved before closure, and review loops
  past two rounds only at the owner's choice** (owner decisions, `b-` round 2). The two phases
  gate correct task performance, which is why they may loop — but only at the owner's decision.
  - **Fully resolved** means one of: (1) **backlogged** — clearly out of scope, recorded as a
    backlog entry; (2) **fixed and reviewed** — the fix applied **and** read by a later round;
    (3) **answered by the owner** — the owner chose waive (recorded as a waiver) or re-review
    (a further round, after which (2) applies). A question raised but not yet answered is not
    resolution. A fix applied but not yet reviewed is not resolution.
  - **Rounds 1 and 2 run without asking**: findings are fixed or backlogged, and the next round
    reviews the fixes. Whether a finding is fixed at all turns on one test — **does the issue
    derive directly from a task requirement?** — a judgement the author makes, accepted as a
    risk. One that does not, and is clearly out of scope, is backlogged; one that does not but
    is not clearly out of scope is put to the owner.
  - **Before a third round**: if any finding is not fully resolved, the agent stops and asks
    the owner — waive, or re-review. If every finding is fully resolved, no question is asked
    and the phase closes.
  - **The gate**: closure of `d-` and `g-` refuses while any finding of the latest round lacks a
    per-finding resolution record (`applied`, `backlog <entry>`, or the owner's recorded
    answer), and — through FR8/FR14 — while any applied fix is unreviewed. The resolution
    records are written by the agent: an accepted risk, like the requirement test.
  - **The waiver** is owner-only and permission-gated (never seeded in the allowlist), and is
    recorded as a waiver, in `d-` as in `g-`.
  - `f-` is unchanged (FR8, FR9).
  - *Acceptance* (`t/` cases): a round whose findings are all backlogged closes with no
    question; a fixed-but-unreviewed finding refuses; a finding with no resolution record
    refuses; a "raised" record without an owner answer refuses; an owner waiver clears it and is
    recorded as a waiver; a third round does not start without the owner's choice (on the
    mechanism that enforces it); the `d-` waiver route is not seeded in the allowlist.

**Audit and housekeeping**

- **FR11 — Coverage by kind is reported.** The per-phase status walk and the retrospective report,
  per phase, the content behind the start by kind (reviewed, waived) and count unverifiable
  records in a named bucket with their reason. *Acceptance*: a constructed task with one reviewed,
  one waived and one tampered record reports all three.
- **FR12 — Terminology ships, without claiming the deferred route.** The glossary terms review
  window, mark, review end and disposition coverage describe what is built in the present tense;
  a narrowed deferral note keeps the `manual` kind and attestation route marked as not built.
  Sentences elsewhere saying only the waiver advances the anchor are revised. Every inbound
  link to the current notice heading is repointed or removed. `cwfref` is added, with an Index
  entry. *Acceptance*: no glossary sentence claims an unbuilt route; no broken anchor; hash
  refresh in the same commit.
- **FR13 — Subsumed entries retire.** "Implement the review-window mechanism: one producer,
  recorded ends"; "A re-run within a phase re-reviews the whole phase, because the anchor never
  moves"; "security-review-changeset --wf-step=testing-exec misses tracked-file changes on
  re-execution" — each retired under this task, or kept with what remains stated. Constraints
  the first entry carries beyond 276 `c-` are restated in this file (FR1, NFR4) before it
  retires.

**Plan-review fix rounds** *(Added at 302.5's `d-`, owner decision 2026-10-12: 302.5's `d-` ran 21 review rounds; every fix round read as a first round, and about one finding in five reversed an earlier fix.)*

- **FR16 — A plan fix round sees its previous round.** Before a plan phase's first checkpoint
  commit, the committed copy of the plan file has no `## Plan Review` block, so
  `plan-round-resolve` reports every fix round as `none — first round on this plan file`, and
  the reviewers get neither their previous report nor the change since that round. A plan fix
  round receives its previous round's per-lens report and the change since the plan revision
  that round reviewed, whether or not the plan file is committed. `none — first round` is
  claimed only when the phase has no preserved round at all; any other shortfall is
  `not supplied — <why>`. *Acceptance*: in an uncommitted `d-` with two preserved rounds, the
  third round's inputs name round 2's reports and a diff from round 2's reviewed revision;
  with no preserved round, `none`; with a preserved round whose record does not verify,
  `not supplied`.
  - *(Amended at 302.6's `c-`, owner decisions 2026-10-13.)* Delivered by 302.6, re-scoped:
    for tasks in wf-file format v2.2 a fix round in **every** reviewed phase (`b-`, `c-`, `d-`,
    `f-`, `g-`) sees its previous round, through one round mechanism for plan and exec. For
    v2.2 tasks, FR8, FR14, FR15 and this FR are superseded by 302.6's `b-`: the same closure
    rules in every reviewed phase, a round limit set in `cwf-project.json`, format v2.2, the
    v2.1 → v2.2 migration and the deprecation of v2.1. v2.1 tasks, this one included, keep FR8
    and FR14–FR16 as written above.

### User Stories
- **As the maintainer** I want a fix I make in response to a finding to be reviewed before the
  phase closes **so that** no code reaches a checkpoint that no reviewer has read.
- **As the maintainer** I want a fix round to be charged only for the fix **so that** acting on
  findings does not re-charge content already reviewed.
- **As a reader of a task's history** I want to know, per phase, what was reviewed and what was
  waived **so that** I can tell how much of a task shipped unread.

## Non-Functional Requirements
### Performance (NFR1)
- Window resolution reads a bounded number of records — never a walk proportional to the task's
  history (276 NFR1).
- A fix round's measurement cost is proportional to the worktree, as today's measurement is; no
  per-round full re-hash of the repository.

### Usability (NFR2)
- When a window is narrowed, the changeset the reviewer receives says what was credited and on
  which kind of disposition, readable without Bash (276 NFR2).
- A closure refused under FR8 names the phase, the reason, and the routes out (re-review, waive).

### Maintainability (NFR3)
- Window computation has one owner; what-was-reviewed has one producer, and every other site
  transcribes it (276 NFR3, c- D1).
- The narrowing paths are testable as pure functions over constructed inputs, with no live
  review round: window-start resolution, the reviewed-content build, the start-advance
  predicate, and the FR8 closure decision.

### Security (NFR4)
- Every record that can narrow, or open the FR8 or FR14 gate (the `d-` plan round record
  included), is bound to its task and phase by the
  project's existing digest, verified before use (276 NFR4). **This is detection, not
  prevention** (owner decision, 2026-10-08): the digest is unkeyed, so it detects an edit to an
  honest record but not a forgery. Stated residuals: replay of a record; forgery by anything
  that can run Bash, build a tree and recompute the digest; deletion of a whole record (widens,
  so safe). This matches the posture of today's waiver and disposition records.
- **Keepalive refs** (from the backlog entry, measured after 276 `c-`): under `refs/cwf/` only,
  never `refs/tags/` or `refs/heads/`; a keepalive, never a lookup path — the tree sha is always
  taken from the verified record; no digest of their own, because tampering can only deny and
  denial widens; local by default. Ref names are built only from the validated task number and
  phase letter, passed to git in list form. **Exposure stated**: under FR3 the refs keep
  non-ignored untracked content in the object store, so an explicit `refs/cwf/*` push or `push
  --mirror` publishes it.
- Record paths resolve under the task tree only; symlinks refused; refusal widens.
- No new always-run disposition route is added to the allowlist seed; the seed stays
  `cwf-record-code-review-disposition --halt:*` only. The owner's answers (waive, re-review)
  are never seeded. The one seeded addition is the helper that records the author's own
  judgement (FR15's accepted risk), which cannot record an owner answer (`c-` D-J).
- An owner route is evidence of the owner's act only in a permission mode that prompts; under
  an auto-approving or bypass mode the audit (FR11) is the control.
- Record-derived fields that reach a reviewer's context are rejected, not sanitised, when outside
  their closed set.

### Reliability (NFR5)
- **Fail wide, never narrow**: every missing, unreadable, malformed, tampered or unattributable
  record yields a wider window (276 NFR5).
- Each degraded state is named in-band and distinguishable from "no prior review". The closed
  set is 276 `c-` D6's tokens (`record-absent`, `record-unreadable`, `record-field-invalid`,
  `digest-unverified`, `end-uncorroborated`, `end-malformed`, `end-not-a-tree`, `tree-absent`,
  `start-not-the-mark`, `phase-too-new`, `probe-failed`, `end-ambiguous`,
  `clean-filter-configured`, plus the mapping for `<duplicated>`), together with the FR8 and
  FR14 gates' own reasons, which `c-` of this task names.
- Where content identity cannot be established safely (e.g. a configured clean filter), the
  measurement refuses with a named reason rather than recording an identity no reviewer saw.
- The FR8 and FR14 gates fail closed: if either cannot determine whether post-round content
  exists, closure is refused, not granted.

## Constraints
- Forward-only, single-developer, linear git. A task in flight when this lands takes its
  window **start** from the existing anchor ladder; its **closure** is not exempted (FR8, no
  cutover). Completed tasks' records are unchanged and still parse.
- Perl core modules only; `-z` git path output; scratch via `CWF::Common::scratch_dir`.
- Every changed hash-recorded file is refreshed in the same commit.
- Delivered as subtasks (owner decision, a-): 302.1 reviewed-content producer and tree diff;
  302.2 recorded ends and kinds; 302.3 window starts at the last disposition; 302.4 in-phase
  re-review gate (FR8, FR9, FR14, FR15); 302.5 audit and docs; 302.6 shared review rounds
  for every reviewed phase (FR16, added at 302.5's `d-`, re-scoped at 302.6's `c-`, with its
  own `b-`). Each FR is owned by exactly one
  subtask (mapped in `d-`).

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: Will this take >1 week? Yes.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — the five FR groups.
- [x] **Risk**: Are there high-risk components that need isolation? Yes — FR5/FR6 narrow.
- [x] **Independence**: Can parts be worked on separately? Yes.

Decomposition already decided by the owner at `a-`; no change.

## Acceptance Criteria
- [ ] AC1: Every FR's acceptance holds, each demonstrated by a `t/` case on constructed state
      (FR1–FR11, FR14, FR15) or a recorded check (FR12, FR13).
- [ ] AC2: Every token in NFR5's closed set is driven from `t/` and shown to widen (or, for the
      FR8 gate, to refuse), with its reason.
- [ ] AC3: An end-to-end exec phase on this repo: round with findings → fix → closure refused →
      fix round over the fix only → closure succeeds.
- [ ] AC4: `prove -rQ t/` passes and `cwf-manage validate` is clean.

## Plan Review — requirements

Plan revision reviewed: `068c6b89e36f1d51771d19b65eaaab59d8544ff1`
Run key: `068c6b89e36f-1791446877`

Round 2. Round 1 (`adb3cd4c7eb1-1791441429`) is superseded; its reports stay in its run
directory with their Author Responses.

### Improvements Review

**State**: findings

Summary: the d- plan re-review gate can reuse the plan review's existing recorded content hash and committed preserved-report markers instead of inheriting the exec-phase recorded-end, keepalive and digest machinery, which also separates a deleted review record from a never-reviewed plan

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/plan-reviews/requirements/068c6b89e36f-1791446877/improvements.md`

### Misalignment Review

**State**: findings

Summary: the new d- plan-review closure gate doesn't reuse plan-round-resolve's existing change derivation and assumes a tamper digest plan-review blocks lack; Constraints still promises an in-flight fallback the owner's no-cutover decision removed

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/plan-reviews/requirements/068c6b89e36f-1791446877/misalignment.md`

### Robustness Review

**State**: findings

Summary: the d- plan closure gate cannot work as written: the recorded plan revision is a hash of content git does not keep, a deleted review record looks like no review, and with no waiver applying findings never ends; the exec gate also still treats partial rounds as having no baseline although it now uses them

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/plan-reviews/requirements/068c6b89e36f-1791446877/robustness.md`

### Security Review

**State**: findings

Summary: the new implementation-plan closure gate trusts a plan-review revision line that carries no digest and is itself exempt from the comparison, so a hand edit with no Bash can close the plan over unreviewed edits; also a partial fix round in the testing phase can let a fix ship that the security lens never read, and that is unstated

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/plan-reviews/requirements/068c6b89e36f-1791446877/security.md`

### Best-Practice Review

**State**: no findings

Summary: requirements match the applicable Claude Code and Perl practice: the new implementation-plan closure gate is enforced by the existing gate rather than prompts, fails closed, and every requirement including its failure paths has a test case

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR15 delivered in 302.1–302.5; FR16 superseded by 302.6; FR13's three entries retired under this task.

## Lessons Learned
None new; see j-.
