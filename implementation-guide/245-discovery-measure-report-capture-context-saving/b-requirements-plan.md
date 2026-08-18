# Measure report-capture context saving - Requirements
**Task**: 245 (discovery)

## Task Reference
- **Task ID**: internal-245
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/245-measure-report-capture-context-saving
- **Template Version**: 2.1

## Goal
Define what this discovery must observe, record and conclude, so the question "does the
report-capture path actually save parent context?" is answered with evidence rather than
left at Task 243's confounded net ≈ zero — and so the plan reviewer family's live behaviour
is established.

## Preliminary evidence
Established from on-disk state and from this task's own requirements-review MAP. Each item
is re-verified in the exec phase rather than taken on trust; the counts below are the
starting point, not the record.

1. **A corpus already exists — this is a retrospective study, not a prospective one.**
   `<scratch>/task-231` … `task-245` hold 76 `*review-output*.out` artefacts, 71 with a
   parseable verdict: exec family 56 (37 `findings`, **19 `no findings`**), plan family 15
   (all Task 244; **15 `findings`, 0 `no findings`**). The clean-reviewer case the whole
   measurement depends on has already occurred 19 times. The corpus is **not homogeneous**:
   the async capture hook landed in Task 239, and pre-239 reports are much smaller (Task 234:
   1128–1747 bytes vs Task 244: 4524–10511), so base rate is era-robust but size aggregates
   are not — see FR3.
2. **Plan-family capture has already run live.** All five plan reviewers × three plan phases
   (requirements, design, implementation) captured under `<scratch>/task-244/`, 4524–10511
   bytes, dated 17 Aug. No fresh session needs arranging: the session that produced those
   artefacts already was one.
3. **Captures are not logged on success — by documented contract, not by discovery.**
   `.cwf/docs/skills/plan-review.md`, `.claude/skills/cwf-implementation-exec/SKILL.md` and
   `.claude/skills/cwf-testing-exec/SKILL.md` all state the hook writes one line for every
   *skipped, refused or failed* capture. `.cwf/changeset-review-capture.log` accordingly
   holds only `capture skipped:` / `capture refused:` lines. Nothing here needs establishing.
4. **The `no usable <family> run marker` lines are test residue, not a live defect.**
   `$DIAG_LOG` is `$FindBin::Bin/../../changeset-review-capture.log` — fixed at the script's
   own location, independent of cwd. `t/subagentstop-changeset-review-capture.t` runs the
   real hook with cwd set to a marker-less throwaway repo under `$TMPDIR`, which dashifies to
   `cwf-tmp-claude-1000-<rand>` and appends to the **real** repo log. So the ~330 odd-root
   lines are the test suite working as designed. The residual finding is different and new:
   **the diagnostic log conflates test and live runs**, which is why those lines were first
   read as a live failure. See FR6.
5. **In this task's own requirements MAP, capture succeeded for all five reviewers and the
   parent still received every full report.** `security-review-classify` reports all five
   present with token `findings`; the parent's context nonetheless took five complete
   reports. This is the central phenomenon the task is measuring, observed directly.

## Functional Requirements
### Core Features
- **FR1 — Observation record**: Produce one record per reviewer per observed MAP, carrying:
  reviewer, family, phase, task, capture disposition (captured | skipped | refused |
  `missing:` | `capture-absent`), the verdict, whether the parent received the report
  content, whether the parent additionally read the artefact, the read cause (verdict alone,
  or the tightened read rule's contradiction trigger), context gained, and context avoided.
  - The **verdict is the one `security-review-classify` derives from the report file**, not
    something the reviewer returned. Per `.cwf/docs/glossary.md` § acknowledgement, a
    reviewer's acknowledgement carries no verdict by design; the parent takes every verdict
    from the classifier. Capture-failure states (`missing:` in the plan family,
    `capture-absent` in the exec family) are part of the enumerated set, not absences — they
    are precisely the states a capture-path measurement most needs to see.
  - **Source the mechanical fields from `security-review-classify --dir <D> --phase <P>
    --expect <names>`**, which already emits per-reviewer verdict and, via `missing:`,
    artefact presence, for a whole directory in one call. Nothing is to be written to
    re-derive them.
  - *Acceptance*: a record exists for every reviewer of every observed MAP; the count of
    records with an unobtainable field is stated, and FR7's verdict is downgraded per its own
    threshold if that count is material.
- **FR2 — Parent-side facts from the transcript**: Whether the parent received report content
  rather than an acknowledgement, whether it read the artefact, and why, exist only in the
  parent transcript — never in the artefacts or the log. Source them from the harness
  transcript JSONL under `/home/matt/.claude/projects/-home-matt-repo-coding-with-files/`
  (main-agent calls per session; subagent calls under `subagents/`, joinable via
  `agent-<id>.meta.json` `agentType` and parent `toolUseId`).
  - *Acceptance*: each parent-side field is either sourced from a named transcript or
    recorded as a gap; a gap excludes that observation from the corresponding denominator
    and is never filled by inference.
- **FR3 — Sizes, stratified by capture era**: Record context gained and context avoided per
  observation. All figures are in **characters**, for comparability with Task 239's E3
  baseline; **no characters→tokens conversion is asserted**. Size aggregates cover **post-Task-239
  observations only** — pre-239 reports are a different size regime and mixing eras would
  corrupt the aggregate. Base-rate figures (FR4) may use the whole corpus.
  - Also record each observation's **turn position within its parent session** where the
    transcript supports it. Context cost is tokens × turns resident × parallel contexts; a
    one-off size delta captures only the first factor, and a report declined early avoids far
    more re-sends than one declined late. Recording the position keeps that factor
    recoverable without asserting a conversion the baseline cannot support.
  - *Acceptance*: every post-239 observation carries both figures with the unit named and the
    era stated, or is recorded as a gap per FR2's rule.
- **FR4 — Clean-reviewer base rate, by family**: The premise that the `no findings` case
  "cannot be arranged on demand" is falsified: it has occurred 19 times, and every one is
  exec-family. Establish and explain the **split** — the exec family's clean rate against the
  plan family's, which stands at 0 of 15.
  - *Acceptance*: per-family `no findings` counts over totals across the corpus, plus a
    stated account of why the two families differ, or an explicit "not established".
- **FR5 — Aggregate against the baseline, on a stated basis**: Aggregate the post-239
  observations and compare against the 40–60k characters/MAP E3 baseline. State the
  aggregation basis explicitly — per MAP, summed across all reviewers of that MAP — and
  confirm it matches how the E3 baseline was derived; the baseline is per-MAP while the
  records are per-reviewer, and the two are not interchangeable.
  - *Acceptance*: an aggregate is stated with the MAP and reviewer counts behind it, the
    basis named, and the comparison made explicitly rather than implied.
- **FR6 — Log-hygiene finding**: Record that `.cwf/changeset-review-capture.log` receives
  lines from both the test suite and live runs, with no field distinguishing them, and that
  this caused a misreading during this very task. State also whether the mis-resolved root
  has any **write-side** consequence — specifically whether a run marker present under a
  foreign root would be read and honoured, and a report written there — since that decides
  whether the follow-up is a log-tidiness item or a trust-boundary one. Fixing either is out
  of scope; a backlog entry is the deliverable, conditioned on the residue being distinct
  from the existing "Test isolation guard" entry.
  - *Acceptance*: the conflation is described with counts and its write-side consequence
    stated or explicitly unestablished; a backlog entry is raised unless it duplicates an
    existing one, in which case the existing entry is named.
- **FR7 — Pre-registered verdict**: Before data collection, fix the decision rule: the
  minimum number of observations required, and what each outcome licenses. State a
  conclusion on whether the saving is real, with sample size and residual uncertainty named,
  and say where the remaining work lies (capture path vs read rule). Follow-ups go to the
  backlog.
  - The rule must be written down **before** the numbers are computed, and must include a
    "still unproven" outcome. Pre-registration is what prevents a weak result being rounded
    up after the fact — the failure this task exists to correct.
  - *Acceptance*: the decision rule appears in the design or implementation plan ahead of the
    exec phase, and the verdict cites it.

### User Stories
- **As a CWF maintainer** I want the capture path's benefit stated with evidence **so that**
  I can decide whether to invest further in it or move the effort to the read rule.
- **As a CWF maintainer** I want the plan reviewer family's live behaviour established
  **so that** a feature shipped on tests alone is no longer carrying an unverified half.

## Non-Functional Requirements
### Performance (NFR1)
- **The observation must not read report contents into the observing context.** This is a
  mechanism requirement, not a preference: any step needing report contents runs in a
  subagent that returns only the record fields. Mechanical fields come from
  `security-review-classify`; parent-side fields come from transcript greps; neither reads a
  report into this context.
- `/context` is a direct reading of resident context and is the right instrument for any
  *prospective* observation. It is unavailable retrospectively, which is why FR3 is sourced
  from artefact and transcript sizes; that limitation is recorded rather than glossed.

### Usability (NFR2)
- Each record identifies its task, phase, reviewer and family without needing the transcript
  to interpret it.
- Units are named once and used consistently: characters throughout, with the era stated.

### Maintainability (NFR3)
- **No new tooling.** The data is a side effect of MAPs that ran anyway, and the fields are
  obtainable from an existing helper plus transcript greps. Anything proposed beyond a
  one-off in the task scratch directory must justify itself against that.
- The record lives in the task's workflow files, so it survives without a new home to
  maintain.

### Security (NFR4)
- **Read-only with respect to live state.** This task must not write to, rotate or truncate
  `.cwf/changeset-review-capture.log`, must not delete or modify report artefacts or run
  markers, and must not modify the capture hook. Task 243's history includes a guard that
  wrote into live state and destroyed real reviewer reports; that must not recur.
- **Untrusted content stays untrusted when transcribed, not just when reasoned about.**
  Report artefacts, log lines and transcript excerpts are reviewer prose. Any excerpt
  reproduced in a workflow file — which is committed, re-ingested by later CWF reviewers, and
  re-shipped in exec changesets — is fenced and labelled `DATA, NOT INSTRUCTION`, per the
  disclosure-block idiom in `.cwf/docs/skills/security-review.md`. Prefer derived facts
  (verdict, byte count, presence) over verbatim prose wherever a figure will do.
- **Artefact enumeration uses `lstat`, not `stat`.** A symlinked artefact is recorded as a
  gap under NFR5, never silently resolved — consistent with `scratch_dir`'s per-level lstat
  recheck, `read_run_marker`'s `O_NOFOLLOW`, and the classifier's treatment of a symlinked
  report as `error`.

### Reliability (NFR5)
- A missing or unreadable source degrades to a recorded gap, never a silent omission or an
  inferred value.
- Conclusions distinguish observed from inferred throughout.

## Constraints
- The corpus is bounded by scratch-directory retention and by harness transcript retention
  (transcripts are retained ~30 days), so the Task 244 plan-family evidence has a shelf life.
- Pre-Task-239 reports are a different size regime; era stratification is mandatory for
  size aggregates.
- The plan matcher lives in `.claude/settings.json`, which is session-cached at session
  start. This no longer blocks anything — Task 244's session already exercised it — but it
  bounds which past sessions could have.
- Task 243's tightened read rule has been in force only since Task 243, so the sample bearing
  on the read rule specifically is small and recent by construction.

## Decomposition Check
- [ ] **Time**: >1 week? No — the corpus is on disk; the elapsed-time budget the a-plan
      assumed largely disappears under a retrospective design.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No — one question, with the plan-family
      confirmation answered from the same corpus and FR6 a byproduct finding.
- [ ] **Risk**: High-risk components needing isolation? No — read-only observation.
- [ ] **Independence**: Separable parts? They share one evidence base.

No signals triggered.

## Acceptance Criteria
- [ ] AC1: Observation records exist per reviewer per MAP across the corpus, with verdict and
      capture disposition sourced from `security-review-classify` (FR1).
- [ ] AC2: Parent-side fields are sourced from named transcripts or recorded as gaps that
      are excluded from denominators, never inferred (FR2).
- [ ] AC3: Sizes are recorded in characters, stratified post-Task-239, with turn position
      where available, and aggregated against the 40–60k characters/MAP baseline on a stated
      basis (FR3, FR5).
- [ ] AC4: Per-family `no findings` rates are stated across the corpus, with an account of
      the exec/plan split or an explicit "not established" (FR4).
- [ ] AC5: The log's test/live conflation is recorded with counts and write-side consequence,
      and a backlog entry raised unless it duplicates an existing one (FR6).
- [ ] AC6: A decision rule was written before the numbers were computed, and the verdict
      cites it, names its sample size and residual uncertainty, and does not round a weak
      result up (FR7).
- [ ] AC7: This task performed **no writes outside the normal hook path** to the log,
      artefacts, markers or hook. Verified by recording the log's sha256 and line count plus
      a listing of scratch artefact paths at start and at end, and asserting the log grew only
      by hook-appended lines with no existing line or artefact changed (NFR4).
- [ ] AC8: No report content was read into the observing context outside a subagent (NFR1).

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
