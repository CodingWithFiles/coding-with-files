# Close the disposition binding and halt fail-open - Plan
**Task**: 275.1 (bugfix)

## Task Reference
- **Task ID**: internal-275.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.1-close-the-disposition-binding-and-halt-fail-open
- **Baseline Commit**: 867a6d0dee553b1a6dcbf0069eb1518d1c55795d
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Close the two fail-opens Task 275's own review round found in the over-cap disposition
machinery — the disposition record's tamper-evidence binding, and the halt's closure
refusal — together with the discharge record and four small fixes that depend on or sit
beside them.

**Why (intent):** Task 275 shipped the halt and its routes, then its plan-review round found
that the machinery can be defeated by the actor it exists to detect (the agent). A sealed
record with its `digest` line removed verifies clean; a sealed record copied into another wf
file verifies there; a halted phase that also carries an earlier round's lens sections
**closes**, so the anchor is held, the next window widens and breaches again — Task 275's
own bug re-entering through Task 275's own fix. Separately, a waived or discharged record
permanently occupies the one section a later breach must write into, so `--halt` exits `3`
and no bar is recorded.

This is a subtask rather than more of Task 275's `f-` because 275's `f-` window already
measures **1838 production lines against a cap of 1000** before any of this work is written.
Those 1838 lines are committed inside the window and the anchor is write-once, so the split
does not rescue 275's `f-`; it keeps **this** work inside a window reviewers will actually
read.

**Explicit request:** "`.1 is S1 + S3 + S2 + S6` and `S4 + S5` is .2. so create the .1
subtask please" — this subtask is steps **S1, S3, S2 and S6** of
`../d-implementation-plan.md`, and nothing from S4 or S5. Followed by "call **all** the
remaining plan wf steps applicable for this task then we'll review the plans before we
exec" — planning phases `a-` through `e-` are to be completed and then held for the
owner's review; `f-` does not start without it.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] **A disposition record the writer did not produce is not relied on.** A record edited
      inside itself, a record with its integrity line removed, and a record transplanted into
      a different wf file — including between a task and its own subtask — are each refused
      at closure with a diagnosis naming the edit, and none counts as a discharge. An honest
      record still verifies after the status line, the round and `## Actual Results` are
      written beneath it.
- [ ] **A halted phase never closes**, whatever other review evidence its file carries. A
      file whose fence state is undecidable still reports that, not the halt.
- [ ] **Discharging a halt by review leaves a visible record, and that phase closes.** The
      record is not a bar, not a waiver and not a lens. **Any** record — waived, deferred
      or reviewed — can be superseded by a fresh halt carrying a fresh measurement, and the
      superseded waiver is still counted by the retrospective.
- [ ] **Four small defects are gone**: a window line carrying non-ASCII digits is rejected;
      a recorded halt names its phase even when its window could not be derived; a machine
      consumer of task status can see the code-review disposition; the comment describing
      the unreviewed-marker predicate sits above that predicate.
- [ ] **Every existing sealed record has a documented route out** of the refusal the new
      binding produces, the full suite is green, integrity validation is clean, and **this
      subtask's own `f-` changeset is reviewed by the lens reviewers rather than halted**.

## Original Estimate
**Effort**: 1–2 days
**Complexity**: High — security-sensitive tamper evidence in a gate the agent is the
adversary of, with a forced ordering and a migration that invalidates every existing record.
**Dependencies**: Task 275's shipped disposition machinery (`008d575c`); 275's re-run
`c-` (D2, D11a, D12) and `d-` (S1, S2, S3, S6).

## Major Milestones
1. **The binding and the discharge record land together (S1 + S3).** They are one landing,
   not two: S1 invalidates every sealed record, and its only route out is a re-halt, which
   works for `(Waived)`/`(Deferred)` only once S3 permits `* → halted`. Within the landing S1
   is test-first ahead of S3, because `(Reviewed)` must not enter the grammar while an
   unverified record can carry it.
2. **The halt refuses closure unconditionally (S2).**
3. **The four grouped fixes (S6).**
4. **Gates**: suite green, hashes re-recorded in the same commit, validate clean, and the
   operator-facing route-out sentence present in `security-review.md` § "On resume".

## Risk Assessment
### High Priority Risks
- **This subtask's own `f-` breaches the cap**, which would halt the very split meant to
  keep the work reviewable. Unmeasured: no code exists yet.
  - **Mitigation**: measure the window with `security-review-changeset` at the end of each
    milestone rather than only at the phase's end. S6 is independent of S1/S3/S2 and is the
    release valve — if the measured count approaches the cap, S6 moves out as an owner
    decision, never by unilateral deferral.
- **The identity string disagrees between the seal and a verify**, so every honest record
  refuses closure with no diagnosis — and under this subtask a refusal is a closure refusal.
  - **Mitigation**: one producer for the identity, called by every site; the honest-record
    test (criterion 1, last sentence) is written first.
- **The migration strands an honest record.** Every sealed record fails verification once
  the recipe changes, including Task 275's own `(Halted)` record at
  `../f-implementation-exec.md:378-385`.
  - **Mitigation**: the re-halt route, which S3's `* → halted` makes available to every kind;
    a test that a sealed `(Waived)` under the old recipe can be re-halted and then routed.

### Medium Priority Risks
- **Hoisting the halt clause to the wrong place** loses the fence-undecidable diagnosis.
  - **Mitigation**: the clause goes after the undecidable floor and before the round arms;
    an unclosed-fence-plus-halt test pins it.
- **The parent plan disagrees with itself about the digest.** `../d-implementation-plan.md`
  § "Code Changes" (`:615-621`) still shows a positional signature and an anchor sha in the
  identity; S1's own text (`:178-205`) withdraws both. **S1's text governs**: named
  arguments, and the identity is task number and phase letter only. Carried into `d-` here
  as a correction, not left for exec to arbitrate.
  - **Mitigation**: stated in this subtask's `c-`/`d-`.
- **`_wf_file_task_num` is "fixed" into the identity path** by a later reader, collapsing
  `275.1` → `275` and re-opening the task↔subtask transplant.
  - **Mitigation**: the full dotted number is read at the call site with the divergence
    commented there, and the transplant-to-subtask case is a test.

## Dependencies
- Task 275's shipped machinery and its re-run `c-`/`d-`/`e-` (all Finished).
- 275.2 (S4 + S5) depends on **this** subtask: S4's narrowing extent is only safe once an
  absent digest refuses. 275.2 is not yet created.

## Constraints
- **Scope is S1, S3, S2, S6 only.** Nothing from S4 (section-extent convergence) or S5
  (Task 223 residue sweep) — those are 275.2. Retired items stay retired: no discharge
  predicate, no `Discharged-by:` field, no confined-pointer test, no window comparison, no
  change to `_lens_corroborated` (275 D11).
- **Do not edit Task 275's `f-implementation-exec.md`** from this subtask; its uncommitted
  status change and its halt record are 275's, resolved when 275's `f-` resumes.
- `halted` does not enter `%REFUSE_VOCABULARY`; nothing new enters `%REVIEW_TERMINAL`.
- Never `cwf-manage recompute-hashes`; re-record changed hashed files in the same commit;
  chmod edited scripts to their recorded mode.
- Perl core modules only; `use utf8;`; POSIX-only.

## Open Decisions
- **Does the `TemplateCopier` subtask-slug fix fold into this subtask?** It is filed in
  `BACKLOG.md` (commit `4eb99b05`). The recommendation is to keep it filed — it is in a
  hash-registered library this subtask does not otherwise touch, and every line added here
  spends the cap headroom the split exists to protect. Folding it in would widen the goal,
  so it is the owner's call.
- **If this subtask's own window approaches the cap, does S6 move to 275.2?** Decided only
  on a measurement, and only by the owner.
- **Which refusal class does a failed verification report at closure?** The parent plan
  requires "its own class"; whether that is a new refusal code or a reason on an existing
  one is a design question for `c-`.

## Decomposition Check
- [ ] **Time**: No — 1–2 days.
- [ ] **People**: No — single developer.
- [x] **Complexity**: Four concerns (binding, halt refusal, discharge record, small fixes).
- [ ] **Risk**: The binding is high-risk, but it cannot be isolated from S3 — they must
      land together.
- [x] **Independence**: S2 and S6 are separable from S1+S3.

Two signals trigger, and this is already a decomposition of 275. **Not decomposing
further**: S1+S3 are one landing by necessity, and S2 is a one-clause move that exists to
close the same loop. S6 is the only piece that could go, and it goes only if the cap
measurement forces it (Open Decisions).

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 275.1
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
2 days against a 1–2 day estimate. All five success criteria met. Scope held to S1, S3, S2
and S6 exactly as the owner specified; nothing from S4 or S5 moved in, and nothing was
deferred out. Of the three high-priority risks, the migration and identity-divergence risks
were mitigated as planned; the cap-breach risk fired — the phase halted at 1140 production
lines and was discharged by a five-lens review round, not by the threshold moving.

## Lessons Learned
The two open decisions this plan named were both answered by events rather than in advance:
the `TemplateCopier` fix stayed filed, and S6 did not move to 275.2 because the measurement
that would have triggered it was never taken. The release valve was real, but it depended on
a measurement cadence rather than on a design property — which is why it was not used.
