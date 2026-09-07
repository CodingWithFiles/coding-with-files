# Give the run marker identity and a lifetime - Retrospective
**Task**: 273 (bugfix)

## Task Reference
- **Task ID**: internal-273
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/273-give-the-run-marker-identity-and-a-lifetime
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-07
- **Review Anchor**: 7db6371cb2271ac105c013ce25ff7d4a6860298d

## Executive Summary
- **Duration**: one working session, a–g plus j. No estimate was recorded in
  `a-task-plan.md`, so there is no duration variance to report and none is
  invented here.
- **Scope**: as planned, minus the sidecar (D4, dropped by owner decision at `d`)
  and plus one unplanned change to `cwf-claude-settings-merge` that the plan
  verified was necessary rather than assumed.
- **Outcome**: the marker contract, run identity, lifetime bound, launch ledger
  and read-time attribution all shipped and are covered by tests. **Two things
  are not closed**: the code was never reviewed by a changeset reviewer (deferred
  twice over the cap), and the `agent_id` correlation gate the ledger rests on
  has still not been run against a live hook.

## Variance Analysis

### Time and Effort
No per-phase estimates were recorded at planning time, so per-phase actuals are
not compared against anything. The one estimate the task *did* make was a size
projection, and it is worth recording because it held:

- **Projected** in `d-implementation-plan.md`: ~445 lines of new code across the
  named files.
- **Actual**: 423 lines of executable code. Within 5%.

The same measurement produced the finding that mattered more than the accuracy:

| measure | lines |
|---|---|
| executable code added | 423 |
| production lines added (all kinds) | 1032 |
| — of which comments + POD | 54% |
| test lines added | 1368 |
| changeset the cap measured, phase f | 1350 |
| changeset the cap measured, phase g | 1492 |

A design plan counts the first row; the review cap counts the fourth. They differ
by roughly 3×, so a plan can be accurate to within 5% and still breach a cap it
never contradicted. On these ratios any task touching ~350 lines of executable
code will breach a 1000-line cap.

### Scope Changes
- **Removal — the sidecar (D4)**. `c-design-plan.md` D4 specifies a `.run`
  sidecar per report, `review_sidecar_path`, five attribution conditions and an
  `unattributed` migration rule. Dropped at `d` by owner decision: once D8's
  ledger refuses a late reviewer at write time, the sidecar's remaining job is
  "is this report older than the current run?", which one `stat` against the
  epoch already inside `run=` answers. Dropping it removed the write-ordering
  rule, the abort-on-sidecar-failure path, the monotonic-upgrade rewrite, four
  classifier validation rules and `.run` from both sweeps.
  **`c-design-plan.md` was deliberately not re-opened.** Rewriting D4 to look
  like the sidecar was never chosen would delete the reasoning that made it look
  right, which is the part a later reader needs. `d` records the supersession;
  this file names it.
- **Correction — the ledger is compacted at a run boundary, never truncated**.
  The first shape wiped it, which would have erased the start-time record that is
  the only thing distinguishing a run-A straggler whose stop reads run B's marker
  and therefore looks native. `foreign-run` would have been reachable only from
  planted fixtures. Entries outside `RUN_MARKER_TTL` are dropped; everything else
  survives.
- **Addition — `cwf-claude-settings-merge` event allowlist**. Verified, not
  assumed: the helper validated the event against a five-value list that excluded
  `SubagentStart`, and an unmatched value fell back to `Stop` **silently**. The
  ledger hook would have been registered against `Stop` with a reviewer matcher,
  never fired, and emitted no error. The allowlist was widened and an unsupported
  event now warns loudly.

### Quality Metrics
- **Suite**: 106 files / 1967 tests before, 108 files / 2061 tests after. Green.
- **`cwf-manage validate`**: clean.
- **Mutation testing**: 19 rules removed one at a time, suite re-run, rule
  restored. 17 went red on the named case immediately. **2 stayed green, and both
  were test defects, not surplus rules**:
  - the symlink case asserted the *target* survived, which `unlink` never
    threatens; rewritten to assert the planted link is left in place;
  - `defined $now_opt ? … : time` collapsed to `$now_opt || time` stayed green
    because every case passed a truthy `now`; a `now => 0` case was added.
  Both were fixed until red. This is the strongest evidence the task produced
  about its own tests, and it is evidence of correctness — not a substitute for
  the review that did not happen.
- **Defects found in review**: 7 reviewers across two rounds, every one returning
  `findings`. ~15 applied in-task; the remainder filed as BACKLOG entries.

## What Went Well
- **The measurement discipline held.** Every load-bearing claim in this task was
  measured rather than asserted: the settings-merge allowlist was read before
  being called a defect; the UID scheme was probed against the real corpus (385
  titles, one genuine collision, 22 characters) before being written into a
  backlog entry; the size projection was checked against the shipped diff.
- **Red-first mutation testing earned its cost.** Two of nineteen mutations
  exposed tests that could never have failed. Neither would have been found by
  reading the tests, and both were in cases that read as thorough.
- **Refusing the tempting repair, twice.** 35 capture-hook failures came from
  legacy two-field marker fixtures; making the reader tolerant would have cleared
  them and defeated the migration signal the change exists to produce. Six
  classifier failures came from the new always-emitted `run-attribution:` line;
  suppressing the line would have hidden a wrong `--dir`. Both were fixed at the
  fixtures instead.
- **A no-op that was the right call.** The `agent_id` probe hook specified at
  Step 2 was never created, so no probe teardown is owed — no unrecorded hook
  file, no temporary registration. `cwf-manage validate` checks only files
  recorded in the manifest and never scans for unexpected ones, so a forgotten
  probe hook would have passed the very check the teardown step leaned on, and
  would then have run on every subagent start in later sessions.

## What Could Be Improved
- **The code shipped unreviewed by any changeset reviewer.** Phase f breached at
  1350 production lines, phase g at 1492; both times the reviewers received the
  docs subset only. `deferred` is non-terminal, so the anchor correctly stayed at
  `7db6371c` and the code remains in every subsequent window — a third breach at
  `h` is the default outcome, not a risk. The remedy the convention names is a
  split, not a raised cap; a split needs three passes under the 1000-line cap and
  there is no tooling to step the anchor, which is why the follow-up is the cap
  mechanism itself rather than a bespoke review task.
- **The `d` Step 2 gate was passed rather than met.** The plan reads "**Equal** →
  Step 3" and Steps 3–9 were implemented without running the correlation check,
  on the reading that the gate belongs to the merge and that the fail-open design
  degrades a failed gate to today's behaviour rather than a broken one. That
  reading was recorded and put to the owner rather than assumed, but it remains a
  deviation from an explicit gate. It is now cheap to settle: `0f41aad5`
  registered the hook, and the real ledger records `agent_id` itself, so the
  probe the plan specified is no longer needed — the next genuine review round in
  a fresh session answers it.
- **Two self-inflicted errors from tooling written in haste.** The
  hand-rolled preserve script overwrote two already-committed
  `implementation-exec` reports because its `$DEST` still named the previous
  phase; recovery was `git checkout`, possible only because the earlier copy had
  been committed. Separately a `perl -i -pe` run mangled an em-dash to mojibake
  and a second ate a `$path` through shell escaping. Both classes are covered by
  standing conventions that were known and not applied.
- **A checkpoint commit was refused for the documented reason.** Lens headings
  were written as `###` rather than `##`, which the phase parser reads as
  unreviewed. This is a recorded failure mode from Task 272 and it recurred.
- **One offer went unanswered twice** and is recorded here so it does not
  evaporate: `CHANGELOG.md` carries two `## Task 243:` sections (around lines
  3988 and 4080). It is the single real title collision in the corpus, and
  `backlog-manager validate --all` does not detect it.

## Key Learnings

### Technical Insights
- **`agent_id` sharing between `SubagentStart` and `SubagentStop` is undocumented
  and load-bearing.** The whole ledger rests on it. The documentation says
  `agent_id` is "present when running in a subagent" and says nothing about
  stability across the two events; Task 241 records that caller-identity fields
  in hook payloads shift between builds. Treating this as a merge gate rather
  than an assumption is the right posture, and it is still open.
- **mtime orders, it does not identify.** The report-dating check
  (`security-review-classify:469`, `$st[9] < $run_epoch`, non-strict so a
  same-second report is kept) fails safe for a backdated file, a stepped clock or
  a restored archive — all yield `capture-absent`, which reads as less reviewed
  than reality. It fails **unsafe** for exactly one case: a stale report *copied*
  in, which gets a fresh mtime. That gap is the sidecar's residual advantage and
  it was accepted knowingly, on the argument that against a same-uid adversary
  the sidecar was no stronger, since its contents are copied from a marker that
  adversary can read.
- **Git is the wrong tool for live attribution and the right one for re-runs.**
  It cannot date a report at classify time — the reports live in scratch, and the
  classify happens before any commit exists; committer dates are environment
  variables anyway. But once a report is preserved and committed, a re-run of the
  phase overwrites it at the same path, so round 2 is a *diff* against round 1
  rather than an unrelated file. That answers "did the finding I fixed actually
  go away, or did the reviewer simply not mention it?", which no `**State**:`
  token can.
- **A two-sided lifetime bound needs both sides.** `RUN_MARKER_TTL` refuses a
  future-dated marker as well as an expired one; a one-sided check is defeated by
  a clock that moved.

### Process Learnings
- **The review cap's unit and a design plan's unit are different measurements.**
  Recorded above with numbers. The consequence is that "the plan was accurate" and
  "the changeset breached" are both true and neither predicts the other.
- **A deferral compounds.** The second breach was not a new fact — it was the
  first breach's anchor still in place, plus a phase's worth of tests. Any
  standing entry about the cap needs to say this: the number of unreviewed lines
  only ever grows within a task.
- **Preservation of reviewer reports is outside every check the pipeline applies
  to itself.** Both exec skills stop at classify-and-record; copying the `.out`
  files into `changeset-reviews/` is per-task scratch code. Filed.

### Risk Mitigation Strategies
- **Fail-open was the right default and was stated, not smoothed.** An unreadable
  marker falls open rather than discarding the round, because discarding would let
  an adversary who can only *delete* the marker destroy a whole round's evidence.
  The residual is recorded at the decision rather than buried.
- **Separating "cannot tell" from "absent" repeatedly proved load-bearing** — in
  the marker reader, in the sidecar rules before they were dropped, and in the
  classifier's `ledger-absent` vs `ledger-unavailable` split, which names a
  deployment step and a regression as different problems with different responses.

## Recommendations

### Process Improvements
- **Fix the cap mechanism before the next large task, not after.** Two worked
  examples now exist inside one task. Until it is fixed, any task expecting to
  touch ~350+ lines of executable code should plan its phase boundaries around
  the cap rather than discovering the breach at review time.
- **Make report preservation a step the skill owns.** Filed as a BACKLOG entry;
  the round-over-round record should exist by construction.
- **When a plan states a gate, a decision to pass it belongs to the owner before
  the work, not after.** The reading taken here was defensible and was recorded,
  but recording a deviation is not the same as clearing it.

### Tool and Technique Recommendations
- **Red-first mutation testing should be standard for any change to a refusal
  path.** Cost was modest; it found two tests that could not fail.
- **Probe the corpus before specifying a scheme.** The UID design changed three
  times under measurement — width, collision policy, and whether to qualify the
  hash with a task number — and each change came from a number rather than an
  argument.

### Future Work
- **Run the `agent_id` correlation gate** in the next fresh session with a real
  review round. Check `run-attribution:` moves off `ledger-absent` and that the
  ledger holds one entry per reviewer with distinct `agent_id` values. This is
  not a task of its own.
- **BACKLOG entries filed by this task** (10): the review-cap entry (updated with
  this task's measurements as a second worked example), `backlog-manager modify`
  beyond `--priority` carrying the full UID specification, report preservation,
  and seven entries from reviewer findings not applied in-task.
- **The duplicated `## Task 243:` section in `CHANGELOG.md`** — determine whether
  it is a stale double-write or two genuinely different records, and whether
  `backlog-manager validate` should detect it.

## Status
**Status**: Finished
**Next Action**: Task complete; merge to main at the owner's discretion
**Blockers**: None blocking closure. Two items remain open by decision, both
recorded above: the deferred code review, and the `agent_id` correlation gate.
**Completion Date**: 2026-09-07
**Sign-off**: Retrospective completed by the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Workflow files: `a-task-plan.md` … `g-testing-exec.md` in this directory.
- Preserved reviewer reports: `changeset-reviews/implementation-exec/` (5 lenses)
  and `changeset-reviews/testing-exec/` (2 lenses). Both sets are the **docs**
  subset only — the code review was deferred over the cap in both phases.
- Phase checkpoints: `78b45839` (a), `7131790f` (b), `c4e0deb0` (c), `7db6371c`
  (d), `001e3018` (e), `c1c3912a` (f), `b1b8ac54` (g).
- Deployment: `0f41aad5` registers the `SubagentStart` ledger hook in
  `.claude/settings.json`.
