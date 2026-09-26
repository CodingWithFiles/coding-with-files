# Make reviewer reports recoverable - Plan
**Task**: 281 (bugfix)

## Task Reference
- **Task ID**: internal-281
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/281-make-reviewer-reports-recoverable
- **Baseline Commit**: 2f37911990329f02ee6fe16b75b8736276a2b616
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
A reviewer's report, once handed back, cannot be lost or substituted before it is
committed as review evidence — in either review family.

**Why (intent):** a review round's evidence is the only thing that lets a later reader
tell a clean review from one that never happened, or from one whose record was replaced.
Tasks 243, 251, 277 and 279 closed the capture defect itself, but three gaps remain
between hand-back and commit: a bad capture is still preserved as a report-shaped file,
the report sits in reapable scratch until a skippable helper call preserves it, and the
capture slot accepts a file that the capture hooks did not write.

**Explicit request:** "create a new task that folds all three into the one task" — the
three BACKLOG entries:
1. *Plan-family review capture has no re-emit, so a summarising reviewer's report is lost
   with no recovery* (Very High)
2. *Plan-review reviewer output is never persisted* (High)
3. *Reviewer .out files are unprotected against post-stop overwrite (observed twice, once
   pre-emptive)* (High)

**Scope decision (owner, 2026-09-23 — "Residual hardening").** Each entry was checked
against what has since landed; the task takes the residue, not the entries as written:
- Entry 1's defect is closed by Task 279's `SubagentHandback` capture, which covers the
  plan family (Task 280's 19 plan-review reports captured at 4–10 KB). This task proves
  that for the plan family and retires the entry. **Its fix 1 — a plan-family re-emit on a
  missing verdict — is excluded**: it reverses the Task 279 owner decision that recovery
  from a lost report is a human re-run.
- Entry 2's residue: preservation is still one helper call a session can skip, and the
  report waits in `/tmp` scratch until it runs. Folds in BACKLOG *reviewer reports sit in
  /tmp between capture and preserve* (Medium), whose fix is the same.
- Entry 3's residue: the writer was attributed to this repo's test suite and fixed in Task
  243; the threat is a same-uid process. What remains is that monotonic capture protects a
  well-formed file planted before the reviewer writes, and nothing distinguishes a file
  the capture hooks wrote from one they did not.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A plan-family reviewer that ends its turn with a summary after handing back its
      report still has its full report captured — demonstrated by a test and by this
      task's own plan rounds.
- [ ] A capture that carries no verdict (an acknowledgement, a placeholder) is never
      committed as a report; the round records it as `error` and nothing report-shaped
      stands in for it.
- [ ] A handed-back report reaches committed-evidence form without depending on a later
      step the session can skip or on scratch surviving the round.
- [ ] A report file at the capture slot that the capture path did not itself write is
      refused as evidence and surfaced as a tampering signal — including one planted
      before the reviewer finishes.
- [ ] The three named BACKLOG entries, and the folded /tmp-window entry, are retired to
      this task with notes naming what closed each part.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1 h · c Design: 1.5 h · d Implementation plan: 1 h
- e Testing plan: 0.5 h · f Implementation: 3 h · g Testing: 1.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 9.5 h
**Complexity**: Medium
**Dependencies**: Task 279 capture path (`pretooluse-changeset-review-capture`,
`CWF::ReviewCapture`); Task 277 preserve fold (`review-report-preserve`, classify).

## Major Milestones
1. **Evidence**: plan-family capture proven by test; current preserve and capture-slot
   behaviour characterised against the four criteria.
2. **No laundering**: verdict-less captures are never preserved as reports.
3. **No window**: a handed-back report is preserved without a skippable later step.
4. **No substitution**: the capture slot refuses and flags a file it did not write.
5. **Close-out**: live proof on this task's own review rounds; entries retired.

## Risk Assessment
### High Priority Risks
- **Write-once conflicts with the monotonic upgrade.** The slot must still accept an
  `error` → verdict upgrade (Task 243/279), so plain write-once breaks it; BACKLOG entry 3
  already notes the two directions must be one piece of work.
  - **Mitigation**: design provenance and upgrade together; keep the Task 279 two-write
    bound tests green.
- **Hook changes load only at session start.** A registration change cannot be proven in
  the session that makes it (Task 206, 279).
  - **Mitigation**: prefer changes to hashed scripts and libraries over registrations; if a
    registration changes, plan a fresh-session live proof as 279 did.
- **Preserving from a hook mutates the index.** Task 277's design disqualified the
  `SubagentStop` hook as a preserve site (per-reviewer, fail-open, non-mutating).
  - **Mitigation**: settle in design whether capture-time preservation writes the task dir
    only and leaves staging to the round, rather than re-litigating DD0.

### Medium Priority Risks
- **Tests that reach the live scratch dir** (the Task 243 incident).
  - **Mitigation**: all new cases use the isolated throwaway-repo default in `run_hook`.
- **The review cap**: hook, library, preserve helper and tests may breach the changeset cap.
  - **Mitigation**: size the change in the implementation plan; split exec passes if needed.

## Dependencies
- Task 279's hand-back capture and shared writer; Task 277's per-run namespacing and
  preserve fold; `security-review-classify` as the verdict authority.
- The owner, for any `.claude/settings.json` registration change and fresh-session proof.

## Constraints
- Core Perl only; hashed scripts refreshed in `.cwf/security/script-hashes.json` in the
  same commit, perms clamped to recorded.
- Capture hooks stay fail-open with empty stdout on the PreToolUse path.
- No automatic retry or re-emit of a lost report (Task 279 owner decision).
- Fails closed: any doubt about a report's provenance records `error`, never a verdict.

## Open Decisions
- Where does a report become committed evidence at hand-back time — the capture hook, the
  shared writer, or a step the classifier owns — and does that write stage, or only place?
- How does the classifier or preserver know the capture path wrote a file — a recorded
  digest, a nonce, an exclusive create, or ownership metadata — and where is that record
  kept so a same-uid writer cannot forge it trivially?
- What marks a capture as verdict-less at preserve time: the classifier's `error` alone,
  or an additional shape check?
- Does the `SubagentStop` fallback keep writing to the capture slot, and under what
  provenance rule?
- Is the Medium *Stop-hook backstop* entry made redundant by capture-time preservation
  (retire), or does it remain as a separate control?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — ~9.5 active hours.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — three properties of one
      path (hand-back → capture slot → preserved report), sharing one writer.
- [ ] **Risk**: Are there high-risk components that need isolation? No — each change fails
      closed and is covered by the existing capture test suites.
- [ ] **Independence**: Can parts be worked on separately? Partly — laundering is separable,
      but provenance and capture-time preservation change the same writer.

0–1 signals: no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 281
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met; see `j-retrospective.md` Executive Summary. Measured 2.5 active hours against the 9.5 h estimate.

## Lessons Learned
Hours estimates for plan phases cannot yet be checked: the measure reads 0.1 h for each of a–d, which looks under-counted.
