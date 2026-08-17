# Reviewer writes its own report - Rollout
**Task**: 243 (feature)

## Task Reference
- **Task ID**: internal-243
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/243-reviewer-writes-its-own-report
- **Template Version**: 2.1

## Goal
Ship the capture-then-block reviewer report path (Alternative A) to CwF users.

## Deployment Strategy
### Release Type
- **Strategy**: single-shot — squash to `main`, then `cwf-manage update` in each installed
  project. There are no phases to roll: CwF is a file-set installed per repo, so a user
  is either on the old skills or the new ones. The "gradual rollout" the template assumes
  has no analogue.
- **Rationale**: the changeset is internally coupled. The hook, the classifier, the two
  exec skills and the ten agent definitions form one contract — a partial install (new
  hook, old skills) would capture reports that no skill knows to classify.
- **Rollback Plan**: `git revert` the squashed commit, then `cwf-manage update`. No data
  migration, no persisted state beyond `.out` files in scratch, which are disposable.

### Pre-Deployment Checklist
- [x] Code review completed — **with a caveat**: both exec phases breached the review cap
      (1331 and 1521 production lines vs the 1000 cap), so the agent MAP reviewed docs only
      and code review was *deferred*, per the Task 223 contract. A manual self-review
      (`2932bd7`) covered the deferred code. That closes the coverage gap, not the
      independence gap — the author reviewed the author's code. **Owner decision
      outstanding**: accept, or re-run the MAP with `--max-lines` raised.
- [x] All tests passing — `prove -r t/`: 85 files, 1326 tests, PASS.
- [ ] Security scan completed with no critical issues — **not ticked.** The security
      reviewer returned `findings`, not `no findings`, in both exec phases; the findings
      were surfaced, triaged and recorded rather than all fixed. Separately, the code
      portion was never security-reviewed by an agent (see above). Ticking this box would
      assert a clean scan that did not happen.
- [x] Integrity gates green — `cwf-manage validate`: OK (hashes and permissions).
- [ ] Performance testing validated against requirements — **not ticked.** The headline
      NFR (keep reports out of parent context) measured **net ≈ zero and confounded**:
      all five reviewers returned `findings`, so all five reports were read anyway. The
      mechanism works; the saving is unproven at n=1 worst case. See `g-testing-exec.md`.
- [x] Documentation updated — `cwf-agent-shared-rules.md` § "Report contract",
      `glossary.md` (`run marker`, `writer marker`, `acknowledgement`),
      `tmp-paths.md`, both exec SKILLs, `plan-review.md`.
- [x] Monitoring configured — `.cwf/changeset-review-capture.log` records every skipped,
      refused or failed capture with its cause. Both exec skills now instruct the reader
      to consult it on `capture-absent` or unexplained `error`.
- [x] Rollback plan tested — revert is a single commit; the pre-Task-243 path (reviewer
      returns its report inline) is what the system degrades to anyway if the hook is
      absent, which is the same end state.

## Rollout Plan
The template's three-phase user-percentage rollout does not apply. The real staging is
by *reviewer family*, and it has already happened in part:

### Phase 1: changeset family — already exercised live
- **Scope**: the five changeset reviewers, run against this task's own two exec phases.
- **Evidence**: seven real reports captured intact (7111–11634 bytes); 110 `capture
  refused` log lines showing monotonic capture rejecting inferior writes.
- **Status**: complete. This was unplanned — hook scripts are re-read from disk per
  execution, so the feature went live in its authoring session.

### Phase 2: plan family — pending a fresh session
- **Scope**: the five plan reviewers (`plan-mechanical-check` writes `plan-review-run`).
- **Blocker**: the matcher lives in `.claude/settings.json`, which is session-cached. It
  cannot run live in the session that wrote it.
- **Verification**: first `/cwf-*-plan` invocation in a new session. Check
  `<scratch>/<reviewer>-review-output-<plan_type>.out` exists and the reviewers returned
  acknowledgements rather than full reports.
- **Covered by tests meanwhile**: TC-P1–P3 exercise the plan-family marker and phase enum.

### Phase 3: user projects
- **Scope**: `cwf-manage update` on merge to `main`.
- **Monitoring**: the capture log, per project.

## Monitoring
### Key Metrics
- **Capture success**: a `<reviewer>-review-output-<phase>.out` per launched reviewer.
  The `--expect` reconcile in both exec skills makes a missing report visible as
  `capture-absent` rather than inferring it clean.
- **Refusals**: `capture refused` lines in `.cwf/changeset-review-capture.log`. Some are
  healthy (monotonic capture rejecting a re-emit); a *first* write refused is not.
- **Contamination**: nothing should ever write into a live scratch dir from a test run.
  `probe-isolation.pl` reproduces the check.

### Alerting
No automated alerting — this is a developer-machine tool with a human in the loop on
every phase. The reconcile step is the alert: it fails the phase rather than passing
silently, which is the property that matters.

## Rollback Plan
### Triggers
- A reviewer's report is not captured and the reconcile reports `capture-absent`
  repeatedly across phases.
- Monotonic capture refuses a genuine first write (would mean reports are being lost).
- The block-and-re-emit loop fails to terminate (would mean `stop_hook_active` and the
  monotonic gate have decoupled — see the LOOP SAFETY note in the hook header).

### Procedure
1. **Immediate**: read `.cwf/changeset-review-capture.log` — it names the cause. Do not
   re-run blind.
2. **Rollback**: `git revert` the squashed commit; `cwf-manage update`. Reviewers return
   reports inline again, as before this task.
3. **Analysis**: the `.out` files in scratch survive rollback and are the evidence.

## Success Criteria
- [x] Rollback procedure documented and single-step
- [x] Changeset family verified live
- [ ] Plan family verified live — deferred to a fresh session (Phase 2)
- [ ] Context-saving benefit demonstrated — unproven, see Performance above
- [x] No silent-failure path: an uncaptured report is reported, never read as clean

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None blocking rollout. Two items carried forward as open, not resolved:
the deferred-code-review independence gap (owner decision), and plan-family live
verification (needs a fresh session).

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Rollout is a merge, and the merge is the owner's to run. What this phase actually
established is that two checkboxes the template invites you to tick cannot honestly be
ticked — the security scan (findings, plus never-agent-reviewed code) and the performance
validation (net ≈ zero, confounded). Both are recorded as unticked with the reason
attached rather than being smoothed into a clean checklist.

## Lessons Learned
- **A pre-deployment checklist is a place where template momentum does real damage.**
  Every box here has a plausible tick available: tests pass, so tick; a review happened,
  so tick; a security reviewer ran, so tick. Two of them would have been false. The
  checklist is only worth having if an unticked box is a normal outcome.
- **The rollout phases that matter were not the template's.** Percentage-of-users staging
  is meaningless for a per-repo file set; the real staging axis was reviewer *family*,
  and one of the two families cannot be verified in the session that built it. That
  constraint is a property of session-cached registrations, and it will recur for any
  future change touching `.claude/settings.json`.
