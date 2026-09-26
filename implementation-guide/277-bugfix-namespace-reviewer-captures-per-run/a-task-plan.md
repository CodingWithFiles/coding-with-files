# Namespace reviewer captures per run - Plan
**Task**: 277 (bugfix)

## Task Reference
- **Task ID**: internal-277
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/277-namespace-reviewer-captures-per-run
- **Baseline Commit**: 556c81f8281c3b23954e1f57ada8d0e76db29fad
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Stop the review run boundary destroying reviewer reports: re-running
`plan-mechanical-check` or `security-review-changeset` mid-phase must not lose captures
that already exist on disk.

**Why (intent):** The run boundary currently sweeps the previous run's
`<reviewer>-review-output-<phase>.out` files out of the task scratch leaf
(`CWF::ArtefactHelpers::begin_review_run` step 1). Re-running either helper mid-phase is
natural and encouraged — to confirm a review exclusion took effect, to re-verify a path
finding you have just fixed, to re-scope after a cap breach — and nothing in the
invocation distinguishes "scan" from "start a new run and destroy the last one". One of
the two commands is even named `check`. This has now fired three times with observed
loss: Task 253 g-testing-exec (one report destroyed unread), Task 260 design (five
reports lost), Task 276 implementation round on 2026-09-18 (five reports lost,
`classify` reporting `missing:` ×5 and `review-report-preserve` recording
`preserved 0 of 5`). In each case the review itself had happened; what was destroyed was
the evidence that it happened, which this project treats as load-bearing.

**Explicit request:** "create a task to fix this" — against the backlog entry found for
"where we lost reviewer output multiple times due to a sweep". Two entries cover the
class and both retire against this task:
- "Namespace reviewer captures per run instead of sweeping them" (carries the proposal
  and scopes both helper families)
- "security-review-changeset destroys the current phase reviewer .out files when re-run"
  (which states the three candidate fixes "transfer unchanged to the plan-family helper",
  so whichever entry is worked should fix both paths)

## Success Criteria
- [ ] Re-running either helper mid-phase leaves every already-written report of the
      current phase readable afterwards — demonstrated by an automated test per family
      that writes a report, re-runs the boundary, and reads the report back
- [ ] A report from a previous run is never classified or preserved as if it belonged to
      the current one — the staleness property the sweep exists to provide is retained,
      demonstrated by a test that would fail if a previous run's report leaked in
- [ ] `security-review-classify` still emits a genuine `missing:` line for a reviewer of
      the current run that produced no report (absence is still detectable, not masked by
      an older run's file)
- [ ] `prove -r t/` green, and `cwf-manage validate` clean, on the finished change
- [ ] Both backlog entries above are retired against this task

## Original Estimate
**Effort**: 1 day
**Complexity**: Medium
**Dependencies**: Tasks 273 (run marker identity + lifetime) and 274 (exec skills own
report preservation) are merged; the run boundary is already factored into one function,
`CWF::ArtefactHelpers::begin_review_run`, and the report filename is spelled in exactly
one place, `CWF::Common::review_report_path`.

## Major Milestones
1. **Boundary decision**: choose between removing the destructive half (per-run capture
   namespace) and gating it (refuse/scan-only), with the staleness property preserved
   either way
2. **Producer/consumer agreement**: the capture hook, `security-review-classify --dir`,
   and `review-report-preserve` agree on where this run's reports live
3. **Regression cover**: a test per family that reproduces the observed loss and fails on
   today's code

## Risk Assessment
### High Priority Risks
- **A fix that silently disables capture**: the sweep and the marker are coupled — the
  helpers' own comments record that a missing sweep leaves stale reports and a missing
  marker silently disables capture. A half-applied change could leave the hook writing
  where nothing reads, which is loss by another route and is invisible.
  - **Mitigation**: treat producer and consumer as one change; assert at least one
    test reads a report back through the consumer path, not just off the filesystem.
- **Testing the fix destroys real reports**: Task 272 destroyed five real reviewer
  reports with a test that invoked one of these helpers for real, which is why the
  boundary was made testable under a localised `$CWF::Common::SCRATCH_BASE`.
  - **Mitigation**: tests drive the boundary through the localised scratch base; no test
    invokes a live helper against the real task scratch.

### Medium Priority Risks
- **Path-shape assumptions elsewhere**: `classify` runs in discovery mode
  (`readdir` + anchored `-review-output-` match) and the `.out` shape appears in skill
  docs (`plan-review.md`, `security-review.md`, `best-practice-review.md`,
  `stop-hooks-framework.md`) and in both exec SKILL.md files.
  - **Mitigation**: enumerate every site during design; grep a generated artefact for a
    stale path shape rather than grepping source only.
- **This task's own reviews run on the code being changed**: the helpers under repair are
  the ones this task's review phases invoke.
  - **Mitigation**: land behaviour before relying on it; expect the phase reviews of
    later phases to exercise the new boundary and treat that as signal.

## Dependencies
- No external dependencies. In-repo: `CWF::ArtefactHelpers`, `CWF::Common`,
  `CWF::SecurityReview`, `plan-mechanical-check`, `security-review-changeset`,
  `security-review-classify`, `review-report-preserve`,
  `subagentstop-changeset-review-capture`.

## Constraints
- Perl core modules only; `use utf8;` in every `.cwf` Perl file.
- Anything under `.cwf/` that is in `script-hashes.json` needs its hash updated and its
  recorded permissions respected as a ceiling.
- The two bounds the current implementation has must survive: the boundary can only touch
  scratch (never `plan-reviews/` or any committed artefact), and under one invocation per
  phase nothing is lost.
- Both families must be fixed by the same change — the trigger and the loss are identical.

## Open Decisions
- Does the fix remove the destructive half (write captures under a per-run directory and
  delete nothing) or gate it (refuse to sweep when a marker for this run/revision already
  has unpreserved captures, or add a scan-only mode)?
- If captures are namespaced, what names the run directory — the minted run id, the `rev`
  of the bytes reviewed, or both — and what reaps old run directories, given the marker
  already has a TTL?
- How do `security-review-classify` and `review-report-preserve` learn which run
  directory to read: an explicit `--dir` from the caller, or derived from the marker?
- What happens to a report written by a straggler reviewer from a *previous* run after a
  new run has begun — kept and attributed to its own run, or refused?
- Do the skill docs and both exec `SKILL.md` files need to change, or is the path shape
  fully encapsulated behind the helpers?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — the boundary is already one function.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — one boundary, one
      producer, two consumers, all in the same subsystem.
- [ ] **Risk**: Are there high-risk components that need isolation? No — the risks are
      mitigated by test placement, not by splitting.
- [ ] **Independence**: Can parts be worked on separately? No — producer and consumer
      must change together or capture silently breaks.

**Verdict**: 0 of 5 signals triggered — no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met. Estimate of 1 day held exactly. Both backlog entries
retired. Of the five Open Decisions, four were answered in `c-design-plan.md`; the first
("remove the destructive half or gate it") was answered *differently from the way it was
framed* — neither option, because the run marker's epoch already dates reports, so the
sweep was deleted and nothing replaced it. The decomposition verdict (0 of 5) was correct;
no subtask was needed.

## Lessons Learned
The goal was well stated and the risk assessment was accurate — both high-priority risks
were mitigated as written and neither materialised. The weakness was in the framing
inherited from the backlog: the task title names a mechanism ("namespace captures per
run") that the design then had to argue its way out of. An entry that states the observed
loss and leaves the fix open would have saved the design phase that work.
