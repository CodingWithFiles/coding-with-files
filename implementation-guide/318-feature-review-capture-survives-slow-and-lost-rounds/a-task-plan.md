# review capture survives slow and lost rounds - Plan
**Task**: 318 (feature)

## Task Reference
- **Tracker ID**: internal-318
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/318-review-capture-survives-slow-and-lost-rounds
- **Baseline Commit**: 68ce35fdbbf3f10c4386b1908bd03b8b30d6e8ed
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
review capture survives slow and lost rounds

**Why (intent):** a review round that really ran must leave its own verdict on record,
however long it ran, and a reader must never take one round's verdict or summary for
another's. In Task 317's `g-` round 2 the security reviewer ran about 3 hours, outlived
its run marker's 2-hour lifetime, and its report was dropped (`capture-absent`). The
phase file then showed round 1's summary under round 2's block. A lost verdict forces a
re-review; a misattributed one lets the record say a review covered what it did not.

**Explicit request:** "make a task for that, and since we'll be folding in similar issues /
fixes (retire as many backlog items related to this / these issues) make it a feature task."
("that" = the backlog entry "Marker expiry destroys a real verdict, and NFR5 does not admit it".)

**Useful?** Yes. The alternative is the status quo: any reviewer slower than 2 hours
(a suspended laptop, a stalled round, a large changeset) costs a full re-review round,
roughly 1 h of wall time and a round's tokens, and the record misleads meanwhile.
Cost: about 13 active hours, touching the capture hook and the closure gate, both
security-relevant, so the review rounds will be heavy.
- "make a task for that": the marker-expiry entry is the core of the task.
- "retire as many backlog items related to this / these issues": eleven entries folded
  in (below). Nine near neighbours are left out, each with its reason, for the owner to
  overrule at plan review.
- "make it a feature task": done; the task is `318-feature-…`.

**Existing code touched:** the run-marker reader and ledger (`.cwf/lib/CWF/Common.pm`,
`.cwf/lib/CWF/ArtefactHelpers.pm`); the capture hooks
(`.cwf/scripts/hooks/subagentstop-changeset-review-capture`,
`subagentstart-changeset-review-ledger`); report preservation
(`.cwf/lib/CWF/ReportPreserve.pm`, `review-report-preserve`); the closure gate's record
reading (`.cwf/lib/CWF/TaskState.pm`); `security-review-classify`; the exec skills'
classify step and `.cwf/docs/skills/security-review.md`; `.cwf/docs/conventions/tmp-paths.md`;
their tests under `t/`; and `.cwf/security/script-hashes.json`.

### Backlog entries folded in (retired by this task)
| Entry (title) | Priority | Why it belongs |
|---|---|---|
| Marker expiry destroys a real verdict, and NFR5 does not admit it | High | the request |
| review-report-preserve writes a stale summary for a capture-absent lens | Low | same incident (317 `g-`) |
| Lens corroboration accepts a previous round's report, so a re-run can advance the anchor fail-open | High | another round's verdict read as this round's |
| Recorded review sections carry a verdict with no summary, so nothing crosses the phase boundary | High | summary lost between rounds; appears fixed by the helper-written `## Review:` block (v2.2) — verify end to end, then retire |
| Exec-phase review sections omit the Summary line, so findings do not cross the phase boundary | High | duplicate of the row above; same verification |
| A malformed **State**: verdict line silently voids a phase review | High | a recorded verdict lost silently |
| A reconcile run as reviewer hand-backs arrive races the SubagentStop capture | Medium | a completed round recorded as lost |
| Test the capture hook's fail-open write-failure branch (planned TC-5, never implemented) | Medium | the capture-loss path that has no test |
| security-review-classify does not check its own stdout | Medium | verdict lines lost on a short write, exit 0 |
| tmp-paths.md does not admit the parent-level run marker | Low | documents the marker this task changes |
| Changeset-review capture hardening (FIFO stall, marker parent, tampering signal) | Low | same two files; item 1 already fixed (Task 281's bounded reader) — check the other five, fix or carry |

### Near neighbours left out (owner may overrule)
- "Make the exec-review capture path unique per concurrent run" and "Namespace the scratch
  capture path per run (deferred from Task 277)": concurrency, not slowness; the owner
  deferred namespacing in Task 277 until a collision loss is observed, and 317's loss was
  expiry.
- "Decide whether ledger-absent should gate phase closure": an owner decision (discovery),
  not a fix.
- "A follow-up review round has no route…", "The over-cap review route leaves no captured
  evidence": rounds run outside the MAP; a different mechanism.
- "A preserved findings copy is trusted without the capture record": deliberate-plant
  hardening, owner-deferred in Task 281.
- "security-review-classify --expect has no valid retrospective use": survey tooling.
- "Add write-outcome checks at the two exec-review-capture write sites": its remaining item
  is the classifier pipe in `CWF::SecurityReview.pm`, a different path.
- "Hook tests append throwaway-repo diagnostics to the real scratch-base log": test
  hygiene; may be picked up if the new hook tests hit it.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A reviewer that runs longer than the marker lifetime (simulated: report handed back
  well past 2 hours) has its own verdict captured, preserved and recorded for its round.
- [ ] No round's record shows a verdict, summary or report pointer taken from another
  round: a lens with no report reads as captured-nothing, and a pointer to an earlier
  round's report does not count as review of this round.
- [ ] A completed round is never recorded as lost because the record was taken before
  its capture finished, and a verdict stream cut short is reported, not read as complete.
- [ ] A verdict line the gate cannot parse is reported to the author, not read silently
  as "unreviewed".
- [ ] Every folded-in entry is retired under Task 318, each either fixed with a test or
  shown already fixed, by name, in the retirement note; `prove -rQ t/` passes.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1 h · c Design: 1.5 h · d Implementation plan: 1 h
- e Testing plan: 0.75 h · f Implementation: 5 h · g Testing: 2 h · h Rollout: 0.25 h
- i Maintenance: 0.25 h · j Retrospective: 0.5 h · **Total**: 12.75 h
**Complexity**: High — the capture hook and closure gate are security-relevant, and the
marker lifetime is itself a security control.
**Dependencies**: none outside this repo.

## Major Milestones
1. **Plans reviewed**: b–e agreed by the owner before any exec (owner's instruction).
2. **Slow rounds survive**: a long-running reviewer's verdict is captured and preserved.
3. **Rounds stay their own**: summaries, pointers and verdict lines are bound to their
   round and refused or reported otherwise.
4. **Entries retired**: every folded entry retired with its evidence.

## Risk Assessment
### High Priority Risks
- **Lifting the expiry reopens what the lifetime closed**: Task 273 added the lifetime so
  a stale marker from a dead round cannot attribute a new reviewer's report to that round.
  - **Mitigation**: requirements restate the stale-marker threat as a standing NFR; the
    design must keep it closed (e.g. tie capture to the launch ledger, not to age alone)
    and the security plan review checks it.
- **A stricter gate refuses closure on already-committed phases**: binding pointers to
  their round, or reporting unparseable verdict lines, could re-judge old records.
  - **Mitigation**: vintage-scope any new refusal as `_lens_corroborated` already does;
    test against the committed record of recent tasks.

### Medium Priority Risks
- **Scope sprawl**: eleven entries across five files invites gold-plating.
  - **Mitigation**: each entry's fix is the smallest that closes its stated failure; an
    entry found to need more is put back to the owner, not silently widened.
- **Long review rounds again**: 317's round 2 took ~3 h.
  - **Mitigation**: none needed beyond this task's own fix; it is the case being fixed.

## Dependencies
- The launch ledger hook (`subagentstart-changeset-review-ledger`) is installed here.
- Owner availability for plan review before exec, and for any owner-route decisions.

## Constraints
- Surface security signals, never smooth them: no change may silence a tampering or
  refusal signal to make capture succeed.
- Hash-tracked files get their sha256 refreshed in the same commit.
- Perl core modules only; `use utf8;` in every Perl file.
- Closed tasks' phase files are not edited; a gap in a closed task's record is settled by
  current behaviour and stated in the retirement note.

## Open Decisions
- What, other than age, tells a live round's marker from a dead one, so a slow round
  keeps its verdict and a stale marker still cannot claim a new reviewer?
- How is a report pointer bound to its round: by matching the block's `Run key:`, by the
  writer being the only source of pointers, or both?
- What does a capture-absent lens's block carry instead of a summary?
- How does the record step know a capture is still in progress rather than absent: wait
  on a completion signal, or a distinct "in progress" state?
- What exit status or marker says `security-review-classify`'s output is incomplete,
  given exit 1 is taken by usage errors?
- Where does an unparseable verdict line get reported: closure gate, `cwf-manage
  validate`, a Stop hook, or the checkpoint commit?
- Which of the five remaining capture-hardening items are fixed here, and which are
  carried as a new entry?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No: ~13 active hours.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: capture lifetime,
  round attribution, record reliability.
- [ ] **Risk**: Are there high-risk components that need isolation? No: the risky part
  (the lifetime) is one concern, reviewed in every round anyway.
- [x] **Independence**: Can parts be worked on separately? Yes.

Two signals trigger. **Recommendation: keep one task.** The three concerns share the same
five files and test suites, and subtasks would each pay full review rounds over
overlapping changesets. The owner asked for one feature task; this is put to them at plan
review rather than decided here.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All four milestones met; eleven entries retired under 318.

## Lessons Learned
See j-retrospective.md.
