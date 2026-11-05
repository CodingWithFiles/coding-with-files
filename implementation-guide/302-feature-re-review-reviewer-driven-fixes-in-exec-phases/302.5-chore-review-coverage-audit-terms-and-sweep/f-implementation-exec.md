# Review coverage audit, terms and sweep - Implementation Execution
**Task**: 302.5 (chore)

## Task Reference
- **Tracker ID**: internal-302.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.5-review-coverage-audit-terms-and-sweep
- **Template Version**: 2.2
- **Review Anchor**: f117eac968b1e74421691f0e49aa4dee2d5e1f4c
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met (subtask gate passed)
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–5 of `d-`; Step 6 (exit) is `g-`'s.

## Step Results

### Step 1: Ref patterns
- **Actual**: `CWF::TaskPath::ref_in_task` — anchored
  `\Arefs/cwf/\Q$task\E(?:\.[1-9][0-9]*)*/`, croaks through `validate`. TC-S1 in
  `t/taskpath.t`, plus `302.05` and a ref outside `refs/cwf/`.
- **Deviations**: none.

### Step 2: Round shape and audit
- **Actual**: `round_shape` (exported); its three sites switched (`round_records` in
  `security-review-changeset`, the `g-` check in `finding_resolution_refusal`,
  `third_round_refusal`, where an empty lens set still counts). `_flags_owed_round` is
  shared by the gate and the audit, the gate's order unchanged. `phase_review_audit` and
  `_audit_owner` (owner judged by `owner_round_record` under `eval`, decided on its success
  flag). `latest_end` POD and the `t/latest-end.t` fixture move to `evidence-free`.
- **Deviations**: the TC-S2 tests are in `t/closure-gate.t`, not `t/task-state.t`, to reuse
  its `rounded_wf` fixture rather than write a second one.

### Step 3: Status walk
- **Actual**: `status-aggregator-v2.1` prints `review round` lines for `d-`/`f-`/`g-`
  before the disposition `next`; `round <key>`, `(does not bind)` (Waived only) and
  `(unverified: …)` on the `code review:` line; superseded entries carry their round. One
  `for-each-ref` per walk; per-task `keepalive refs: none | N kept`; walk-level
  `keepalive refs: not listed`, exit status unchanged. No JSON change. A croak in the
  audit prints `review rounds: unverified (audit-failed)` (untested, as planned).
- **Deviations**: the `keepalive refs:` line prints directly under the task's line, before
  its phases. Live check on task 302 matches the plan's line shapes.

### Step 4: Sweep
- **Actual**: `checkpoints-branch-manager`: `task_in_worktree` resolves the task once under
  this worktree's top; `create_gates` (subtask gate on that tree, then
  `refuse_task_record_gaps`, which now returns `"$top/$rel"`); `sweep_refs` (regular
  `Finished` `j-` only, one listing, symrefs first, `--no-deref`, hooks off, old-value
  guard, `printable` on refs left); `sweep` subcommand (exit 0 only when it swept);
  `verify` resolves through `task_in_worktree`. Usage strings name `sweep`.
- **Deviations**:
  - An unreadable `j-` is refused by the record-gap gate (git cannot hash it, so it
    reads as modified) before the `j-` check, so it prints that refusal, not the decline
    line. Fails closed either way; the test asserts the refusal.
  - A `create` re-run with the branch present exits git's status (128), as before; the
    test asserts non-zero and that it swept first.

### Step 5: Docs, glossary, backlog
- **Actual**:
  - `retrospective-extras.md`: Step 6 point 5 names the round lines and keepalive line;
    Step 6a reports owner records, `(does not bind)`, unverified rounds and flags,
    `flags: absent`, `applied`/`raised` counts; § 10.1 states the sweep, the decline
    line, the repair from the task branch or `<branch>-checkpoints`, and the act-before-10.2
    rule.
  - `security-review.md` "What this exposes": the sweep removes refs, not objects;
    publishable until the sweep; the sweep is local (pushed refs and bundles survive);
    the manual command rewritten with both patterns, `--no-deref` and hooks off, mirroring
    `sweep_refs`; **run before the retrospective it also deletes open subtasks' refs**
    (the second security advisory, now stated).
  - `session-hygiene.md`: `sweep` beside `create` and `verify`.
  - Glossary: notice and the four "Designed, not yet built" lines gone, four inbound links
    repointed; present tense; attestation and `manual` marked not built (deferred);
    `code-review waiver` and `review anchor` rewritten; new `round record` (unkeyed,
    NFR4) and `cwfref` entries; Index gains both and `keepalive ref → cwfref`; `run key`
    states the same limit.
  - Parent `c-` D-H amendment note: Decisions 2, 3 (the round-11 scope change: "one swept
    round" is `keepalive refs: none`), 4 and 6, and the owner's guard and shape-check
    decisions.
  - Retired under 302 with notes: `hcd6RDBmjgh2ql0RxXbsZA`, `vM8tC-lyKvvNmc4QwChdfA`,
    `htiTpd3bIH2STNhqdyVssw` (creates 302's CHANGELOG entry early).
  - Hashes refreshed for all nine edited recorded files; `cwf-manage validate` OK.
- **Deviations**: the glossary's `cwfref` cites `security-review.md` § "The changeset context
  block", the heading that holds the "What this exposes" paragraph (validate refused the
  paragraph name as a section).

### Test results
`prove -rQ t/`: 161 files, 3394 tests, all pass (before the two phase-set cases were added
to `t/checkpoints-branch-manager.t` and the undetermined-phase-set case to the walker test;
both files re-run green after).

## `d-` review baseline (owner's re-review data collection)

The owner re-reviewed `d-` past the waive recommendation, on purpose, to measure rework.
From round 11 each Author Response tags its finding; counted from the preserved reports:

| Round | Findings | New code | Old code | Oscillation |
|---|---|---|---|---|
| 1–5 | 16, 13, 12, 8, 10 | – | – | – |
| 6–10 | 11, 5, 5, 6, 8 | not tagged | not tagged | not tagged |
| 11 | 3 | 2 | 1 | 0 |
| 12 | 3 | 2 | 1 | 0 |
| 13 | 5 | 4 | 1 | 0 |
| 14 | 5 | 3 | 0 | 2 |
| 15 | 5 | 1 | 3 | 1 |
| 16 | 5 | 3 | 1 | 1 |
| 17 | 6 | 3 | 2 | 1 |
| 18 | 2 | 2 | 0 | 0 |
| 19 | 7 | 3 | 3 | 1 |
| 20 | 6 | 2 | 1 | 3 |
| 21 | 8 | 4 | 3 | 1 |
| **11–21** | **55** | **29 (53%)** | **16 (29%)** | **10 (18%)** |

Rounds 6–10 were not tagged at the time; a retroactive classification is owed to `j-`.
Root cause of the oscillation: `plan-round-resolve` read every pre-checkpoint fix round as a
first round, so reviewers never saw the previous round's reports (subtask 302.6).

**Process error recorded**: in rounds 2–5 the reviewers were given stale
`plan_source_history` paths.

## Review rounds

**Round 1** (`f117eac968b1-1791804714`): all five lenses `findings`, 14 in total, all on this
phase's new code. Four lenses (security, robustness, best-practice, misalignment) found the
same defect: the manual delete in `security-review.md` matched `refs/cwf/302.backup/…`,
which `ref_in_task` refuses. It repeats `d-` round 21's security finding, fixed in the code
and not in the doc copy. Applied: the command now filters to the sweep's scope and passes
the old value (checked against hand-made refs in a throwaway repo); § 10.1's decline
diagnosis; `ROUND_TERMINAL`; `_flags_owed_round`'s return; link-form citations; the local
`commit_all`; a root guard. To the backlog: the shared test helpers (`gWK8XfgOA6XZzHTTzb2vYQ`).
Declined: passing the disposition into the audit (unmeasured cost, widens the API).

**Round 2** (`d8ed017e459f-1791805079`, fixes only, 325 lines): all five `findings`, 9 in
total, **all new code** from round 1's fixes. Three lenses on the manual delete again: an
unescaped dot widens it, and there was no preview or symref order. Applied: a preview
line, an escape warning, symrefs first (checked with a `z → b` chain); `// ROUND_NONE`;
the glossary link names its heading; the walker skip uses `SKIP:` and `mode_guard`.

**Round 3** (`034f0e9d92f4-1791805608`, 180 lines): security and misalignment `no findings`;
improvements, best-practice and robustness one each, all on the manual delete: 2 new code
(round 2's escape text and symref claim) and 1 oscillation (improvements asked for a
`sweep` opt-in, reversing `d-`'s accepted duplication). **Owner decision**: apply the small
doc fixes and waive round 3. Applied: `[.]` for the dot; the symref order covers one level,
an `update-ref` error means a ref was left, and the "lists nothing" convergence claim is
dropped. Checked in a throwaway repo for task 302.5: `30215`, `302.5.backup` and `302.5.x/k`
are kept.

| `f-` round | Findings | New code | Old code | Oscillation |
|---|---|---|---|---|
| 1 | 14 | 14 (this phase's first draft) | 0 | 0 |
| 2 | 9 | 9 (round 1's fixes) | 0 | 0 |
| 3 | 3 | 2 (round 2's fixes) | 0 | 1 |

Ten of the 26 were the hand-run delete in `security-review.md`. Four lenses found the
first defect at once (round 1); after that each fix to the prose drew a narrower finding on
itself, the pattern `d-` showed.

## Blockers Encountered

None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed (Step 6 is `g-`'s)
- [x] All success criteria from a-task-plan.md met, pending `g-`
- [x] All requirements from b-requirements-plan.md addressed (skipped phase; parent FR11–FR13)
- [x] All design guidance in c-design-plan.md followed, with D-H's amendment recorded
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (none deferred)


## Review: implementation-exec

Run key: `034f0e9d92f4-1791805608`

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.5-chore-review-coverage-audit-terms-and-sweep/changeset-reviews/implementation-exec/034f0e9d92f4-1791805608/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.5-chore-review-coverage-audit-terms-and-sweep/changeset-reviews/implementation-exec/034f0e9d92f4-1791805608/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.5-chore-review-coverage-audit-terms-and-sweep/changeset-reviews/implementation-exec/034f0e9d92f4-1791805608/robustness.md`

### Misalignment Review

**State**: no findings

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–5 delivered as above, with three review rounds (14, 9, 3 findings). The owner
waived round 3 after its doc fixes. `prove -rQ t/` green (161 files, 3396 tests);
`cwf-manage validate` OK.

## Lessons Learned
A doc copy of code logic drifts: the hand-run delete repeated a defect fixed in the code and drew 10 of 26 findings.

## Review: Owner Choice (Waived)

**State**: waived

Owner: f- round 3 findings all on the manual delete doc; small doc fixes applied after it; keep d- accepted duplication, no sweep opt-in

```text
round 034f0e9d92f4-1791805608 digest-of-round a32c7627fc3f
digest 8a2216afe942
```
