# Exec phases refuse closure over unreviewed fixes - Plan
**Task**: 302.4 (chore)

## Task Reference
- **Tracker ID**: internal-302.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.4-exec-phases-refuse-closure-over-unreviewed-fixes
- **Baseline Commit**: 4e10238be470b6636243087cb515d546d856fbfe
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Exec phases refuse closure over unreviewed fixes

**Why (intent):** the owner's request behind Task 302. A fix made in answer to a review finding
can today reach a checkpoint that no reviewer has read: the phase closes as soon as the
review record is written. 302.1–302.3 built what this needs: the reviewed end tree, the
round record and the window that starts at the last disposition. This subtask makes closure
of `d-`, `f-` and `g-` refuse while any content changed after the latest round is unreviewed.
In `d-` and `g-`, closure also needs every finding resolved. Review loops past two rounds only
at the owner's choice.

**Explicit request:**
- The parent's row (parent `d-` § Subtasks): "302.4 — Exec phases refuse closure over
  unreviewed fixes", owning parent `b-` FR8, FR9, FR14, FR15 and `c-` D-E, D-F, D-I, D-J.
  Test cases: parent `e-` § 302.4, TC-4.1–4.25.
- Parent `d-` § Files to Modify, every 302.4 entry:
  - `security-review-changeset`: `--probe --from-end` (worktree and index sides, record mask,
    `BACKLOG.md` entries named by the round's `backlog` flags masked); the `g-` third-round
    stop on review-opening runs only (`--probe` is never stopped).
  - `CWF::TaskState`: `closure_refusal` clauses for D-E (`f`/`g`), D-I (`d`) and D-J (`d`/`g`).
    Each also requires that the wf file's run key names the latest round and that
    `round_record_of_wf` verifies it. Refusal classes `post-round-change`, `round-end-unusable`,
    `post-round-probe-failed`, `round-not-terminal`, `finding-unresolved`.
    `_disposition_locate` generalised to the plan owner-choice heading, and the mask extended
    to it. A probe spawn that fails closed. A revised POD in place of the "spawns no git" claim.
  - `cwf-record-code-review-disposition`: `--round=<run-key>` with `--waive` or a new
    `--re-review`. `--re-review` is a fifth member of the exactly-one route set; `--round` is
    refused with `--halt`.
  - Both exec skills: finish wf prose before Step 8; the fix-round instruction; a remedy for
    every refusal class. `cwf-testing-exec` only: record a flag per finding and follow
    `control`'s line.
  - `plan-mechanical-check`: the third-round stop (reads a `Re-review` owner record).
  - `cwf-record-finding-resolution`: **new**; records a judgement as a digest-bound flag;
    seeded by its hash registration, never by hand.
  - `workflow-manager control`: for `d`/`g`, maps `finding-unresolved`, `round-not-terminal`
    and `third-round-needs-owner` to `ask-user` / `owner-choice: …`; any error → `ask-user`.
  - `cwf-implementation-plan` skill: record a flag per finding; follow `control`'s line; the
    owner answers only through the owner route.
  - `security-review.md`: the gate. `plan-review.md`: drop the "retain a superseded block as
    evidence" allowance and forbid round-history prose inside a block.
- Parent `d-` Step 4:
  - A round is usable only if every `findings`/`error` lens passes `_lens_corroborated`
    (reason `reports-uncorroborated`). Revise `security-review.md` § "What a refusal actually
    costs": in `f-`/`g-` an uncorroborated lens now refuses closure.
  - The masked free-text lines (`Summary:`, the `<state>: <reason>` qualifier, `**Status**:`)
    are not bound by the hash. Close that before the gate relies on it (Open Decision 1).
  - **Owner step**: after the new helper's hash is registered, the owner runs
    `cwf-claude-settings-merge` and starts a fresh session before this subtask's `g-`.
  - Exit (AC3): in this subtask's own `f-`, an edit after the round → closure refused → fix
    round → closure succeeds. FR15's `g-` side is first live in this subtask's own `g-`, run in
    a fresh session.
- Carried from 302.2 and 302.3 (`f-`/`j-`):
  - the round digest is unkeyed, so a verifying round does not prove the reviewers ran;
  - a verifying `round_record_of_wf` does not prove its `Report:` pointers exist
    (`_lens_corroborated` does);
  - a waiver with no end must not widen narrowing.

**Not in this subtask** (restated, because a dropped exclusion reads as permission):
- No ref sweep, coverage audit, glossary terms or backlog retirements (302.5).
- **No route writes a waiver automatically** (FR7a). The owner's answers (`--waive`,
  `--re-review`) are **never seeded** in the allowlist; the seed stays `--halt:*` plus the new
  judgement helper only (NFR4).
- The `# breach` grammar and its cross-check stay **unchanged** (owner decision, 302.1 `d-`).
- **Fail closed**: a gate that cannot tell whether post-round content exists refuses (NFR5).
- No subtask-end adoption by the parent (276 D5) and no attestation route (276 D8): deferred.
- The helper that would write the exec `Run key:` line (BACKLOG, from 302.3) is not this
  subtask.

## Success Criteria
- [ ] In `f-` and `g-`, a phase cannot close while content changed after its latest round is
      unreviewed, in the worktree or in what the checkpoint would commit. A fix round, or the
      owner's waiver of that round, clears it. Recording the round alone, or editing an
      excluded later-lettered stub, does not block (FR8, FR9; TC-4.1–4.13).
- [ ] `d-` cannot close while the plan, outside its review record, differs from what its latest
      review round read (FR14; TC-4.16, 4.17).
- [ ] In `d-` and `g-`, closure is refused while any finding of the latest round is unresolved.
      A third round does not open without the owner's recorded choice, and the owner's answers
      are reachable only through a permission prompt (FR15, NFR4; TC-4.18–4.22, 4.24).
- [ ] Every refusal names the phase, the reason and the way out. When to stop and ask the owner
      is decided by code, never by the agent's reading of the record (NFR2; TC-4.15, 4.23).
- [ ] Any state in which the gate cannot decide refuses closure (NFR5; TC-4.9, 4.10, 4.14,
      4.25).
- [ ] Live: in this subtask's own `f-`, an edit after the round is refused and a fix round
      clears it. Its own `g-` closes through finding resolution in a fresh session (parent `d-`
      Step 4 exit).

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.25 h · b Requirements: 0.1 h (Skipped) · c Design: n/a · d Implementation plan:
  1 h
- e Testing plan: 0.25 h · f Implementation: 5 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 7.6 h
**Complexity**: High (three gate clauses, a probe, a new helper, two owner routes, and skill
text that is session-cached)
**Dependencies**: 302.3 (`latest_end`, step 0), merged into the parent. 302.5 depends on this.

## Major Milestones
1. **Mask closed**: the masked free-text lines can no longer hide a post-round edit.
2. **Probe**: measures post-round content from a recorded end, worktree and index sides.
3. **Gate clauses**: D-E (`f`/`g`), D-I (`d`), D-J (`d`/`g`) refuse with named classes, at both
   entry points.
4. **Owner routes and judgement flags**: `--round` with `--waive`/`--re-review`; the new
   helper; the third-round stop; `control` maps the stops to `ask-user`.
5. **Skills and docs**: exec skills, `cwf-implementation-plan`, `security-review.md`,
   `plan-review.md`.
6. **Live**: own `f-` refused then cleared; owner settings merge; own `g-` in a fresh session.

## Risk Assessment
### High Priority Risks
- **Risk 1 — The gate traps the owner.** A refusal with no reachable way out (a bad record, a
  probe failure, a mask that sees the round's own record as a change) stops every phase.
  - **Mitigation**: every class names its remedy (TC-4.15); "round → record → checkpoint
    succeeds with no second round" is tested (TC-4.4); the owner waiver by run key is always a
    route out; guide, don't hamstring.
- **Risk 2 — The gate opens over unreviewed content.** A mask that is too wide, a forged or
  stale round, or a probe that fails open would let a fix through unread.
  - **Mitigation**: fail closed everywhere; the run key must name the latest round and verify
    against the roster; the free-text lines are closed first (Open Decision 1); TC-4.6, 4.8,
    4.14 test the security cases.
- **Risk 3 — The owner's routes leak into the allowlist.** A seeded `--waive` or `--re-review`
  would let the agent answer for the owner.
  - **Mitigation**: `--round` refused with `--halt`; grants generated from the hash manifest;
    a test asserts no `--waive`/`--re-review` grant (TC-4.21, 4.24).

### Medium Priority Risks
- **Risk 4 — Skill text and grants are session-cached.** The new skill text and the new
  helper's grant are not live in this session.
  - **Mitigation**: follow the new text by hand in `f-`; the owner merges settings and starts a
    fresh session before `g-` (parent `d-` Step 4 owner step).
- **Risk 5 — Size.** This is the largest 302 subtask, and an exec window over the cap halts.
  - **Mitigation**: small commits; 302.3's narrowing keeps fix rounds to the fix.
- **Risk 6 — Process deadlock in this subtask's own `d-`.** The `d-` gate does not exist yet
  when 302.4's `d-` closes, so FR14 is first live in 302.5's `d-`.
  - **Mitigation**: accepted by the parent plan; stated here so its absence is not read as a
    pass.

## Dependencies
- 302.1–302.3: end tree and marker `end=`, round record, `phase_round_records`,
  `round_record_of_wf`, `review_record_masked`, `latest_end`, step 0.
- Parent `b-` FR8, FR9, FR14, FR15, NFR2, NFR4, NFR5; parent `c-` D-E, D-F, D-I, D-J; parent
  `e-` § 302.4.
- Owner: the settings merge and a fresh session before `g-`.

## Constraints
- Perl core only; `git … -z`; scratch via `CWF::Common::scratch_dir`.
- The closure decision stays testable as a pure function over constructed records; the only
  git it touches is the probe child (NFR3).
- Forward-only: no cutover; a round without a usable end refuses and one more round clears it.
- Hash-recorded files refresh in the commit that changes them; `.claude/settings.json` is never
  hand-edited.
- `b-` is Skipped (parent `d-` § Subtasks): the requirements are the parent's. A defect in the
  parent `c-` goes back to the parent `c-`.

## Open Decisions
For `d-` to resolve (no `c-` in a chore; a design change goes to the parent `c-`):
1. The masked free-text lines (`Summary:`, the `<state>: <reason>` qualifier, `**Status**:`):
   give each a strict shape and length bound, bind its content to the round record, or leave it
   unmasked when it fails the strict form?
2. Does an in-phase waiver (`--waive --round`) carry a `reason`, given that it has no artefact
   to take one from (302.3 `c-` trade-off)?
3. Which paths does the probe's index side exclude as "staged by `cwf-checkpoint-commit` from
   the worktree": one list shared with that helper, or derived again?
4. Does the uncorroborated-lens rule (`reports-uncorroborated`) belong inside the records
   `phase_round_records` returns, so 302.3's mark and this gate share it, or only in the gate?

## Decomposition Check
- [ ] **Time**: no — about a day.
- [ ] **People**: no.
- [x] **Complexity**: yes — the exec gate (FR8/FR9) and the `d-`/finding-resolution gate
      (FR14/FR15).
- [ ] **Risk**: isolated within the gate; fails closed.
- [ ] **Independence**: partly. The parent's `d-` review weighed splitting 302.4 and rejected
      it: both gates share the mask, the round enumerator and the owner route, so a split adds a
      subtask's overhead without reducing code.

One signal: no further decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five milestones were delivered. Active hours: 4.1 against an estimated 7.6 (see `j-`).

## Lessons Learned
The goal held without a scope change. The decision record in `d-` carried the design, so `f-` came in at half its estimate.
