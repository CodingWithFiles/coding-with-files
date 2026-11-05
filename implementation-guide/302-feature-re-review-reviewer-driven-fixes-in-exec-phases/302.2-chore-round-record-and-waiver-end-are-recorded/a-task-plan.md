# Round record and waiver end are recorded - Plan
**Task**: 302.2 (chore)

## Task Reference
- **Tracker ID**: internal-302.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.2-round-record-and-waiver-end-are-recorded
- **Baseline Commit**: 8bdd9954c74744c46868dfbb29c96217e6a89eda
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Round record and waiver end are recorded

**Why (intent):** 302.1 made the producer emit the end of what reviewers were shown. Nothing
yet records, per round, *which* end was disposed of and *how* (read by a terminal round, or
accepted unread under a waiver). 302.3 (window start) and 302.4 (closure gate) read that
record; without it they have nothing trustworthy to compare against. This subtask writes the
record and its readers, for the exec rounds and for the `d-` plan round.

**Explicit request:** the parent's row for this subtask (parent `d-` § Subtasks): "302.2 —
Round record and waiver end are recorded", owning parent `b-` FR6, FR7, FR7a and parent `c-`
D-B, D-D. The parent `d-` § Files to Modify also assigns 302.2 the D-I producer side
(`masked=` in the plan run marker, the plan `round` file, `review_record_masked`,
`phase_round_records`), the `record_digest` move, and the exec skills' `Run key:` line
(moved here from 302.4). Test cases: parent `e-` § 302.2, TC-2.1–2.15.

Scope is fixed by the parent; a defect found in the parent `c-` goes back to the parent `c-`,
not into a local divergence.

**Not in this subtask** (restated, because a dropped exclusion reads as permission): no
window narrowing and no `latest_end` (302.3); no `closure_refusal` clause, probe,
`--re-review`, `--round`, finding-resolution flags or third-round stop (302.4); no sweep,
audit or glossary terms (302.5). **No route writes a waiver automatically** (FR7a). The
`# breach` grammar and its cross-check stay **unchanged** (owner decision, 302.1 `d-`); `end`
comes from `# window-record` only.

## Success Criteria
- [ ] Every review round, exec or `d-` plan, all-`no findings` included, leaves a durable
      record of what it disposed of and each launched lens's verdict, bound to its task and
      phase so a copy elsewhere or an edit does not verify (FR6, D-B, D-I, NFR4).
- [ ] A round whose recorded end cannot be corroborated against what the producer emitted
      leaves no record and names why; its lens reports are still kept (D-B).
- [ ] An exec wf file names its round, and a reader can tell a usable record from an unusable
      one (phase, lens states, report pointers, run key, symlinks, path escape) (D-B).
- [ ] A waiver records an end and says it was accepted unread, with its reason; the two
      dispositions are distinguishable from the record alone; no degraded path produces a
      waiver (FR6, FR7, FR7a, D-D).
- [ ] Existing records keep working: a pre-design waiver line still parses; existing
      disposition digests are unchanged; `prove -rQ t/` is green.
- [ ] Live: this subtask's own `f-` round leaves a verifying record found through the wf
      file's run key (parent `d-` Step 2 exit).

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.25 h · b Requirements: n/a (Skipped, parent `b-`) · c Design: n/a · d Implementation plan: 1 h
- e Testing plan: 0.25 h · f Implementation: 4 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 6.5 h
**Complexity**: Medium (wider than 302.1: two families, a reader, a waiver grammar change)
**Dependencies**: 302.1 (end, `# window-record`, marker `end=`) merged into the parent;
302.3 depends on this.

## Major Milestones
1. **Digest primitive shared**: `_disposition_digest`'s primitive lives where every record
   writer can reach it, with no behaviour change (its own green step).
2. **Exec round recorded and read**: every changeset round leaves a verifying record; the wf
   file names it; the reader judges it usable or not.
3. **Plan round recorded**: the `d-` plan round leaves a verifying masked-identity record.
4. **Waiver end**: the over-cap waiver records `end`, kind and reason.
5. **Live**: this subtask's own `f-` round verifies through its `Run key:`.

## Risk Assessment
### High Priority Risks
- **Risk 1 — A record attests to a round it does not describe.** Lens states copied from wf
  prose, or an `end` not corroborated, would let one round's verdict sit on another's end.
  - **Mitigation**: states only from the classification `review-report-preserve` already
    makes; `end` only from the marker, corroborated against `# window-record`; digest binds
    task and phase (TC-2.2–2.5).
- **Risk 2 — Module cycle.** `ReportPreserve` ← `SecurityReview` and `TaskState` →
  `ReportPreserve` already exist; a careless import closes a loop.
  - **Mitigation**: dependency directions fixed by the parent `d-` (states passed in; digest in
    `ArtefactHelpers`); checked at `d-` against the real `use` lines.

### Medium Priority Risks
- **Risk 3 — Masking hides real edits.** `review_record_masked` over-masking would let a plan
  change pass the `d-` gate later (302.4).
  - **Mitigation**: TC-2.13 negatives (new prose under a lens heading, `Next Action`,
    duplicated or fenced headings are not masked).
- **Risk 4 — Skill text is session-cached.** The `Run key:` instruction is not live in this
  session, so the live exit depends on it being followed by hand.
  - **Mitigation**: follow the new text by hand in this subtask's `f-` (parent `d-`, "Applies
    to every step").
- **Risk 5 — Existing preserved rounds have no record.** 302.1's and earlier run directories
  read as unusable.
  - **Mitigation**: accepted; unusable reads widen (302.3) or refuse (302.4), never narrow.

## Dependencies
- 302.1: producer `end`, `# window-record`, run marker `end=`.
- Parent `c-` D-B, D-D, D-I and Interface Design; parent `e-` § 302.2.

## Constraints
- Perl core only; `git … -z`; scratch via `CWF::Common::scratch_dir`.
- Forward-only: no migration of existing records.
- Hash-recorded files refresh in the commit that changes them.
- No new always-run route; the allowlist seed is unchanged (D-B).

## Open Decisions
None open — every mechanism is fixed by the parent `c-` (D-B, D-D, D-I) and `d-` § Files to
Modify; the one design question the parent left (`# breach` shape) was settled at 302.1's `d-`.

## Decomposition Check
- [ ] **Time**: no — about a day.
- [ ] **People**: no.
- [ ] **Complexity**: borderline — exec record, plan record, waiver grammar; they share one
      digest, one enumerator and one transcriber, so they are one concern seen from two
      families.
- [ ] **Risk**: no — isolation is already by family and by function.
- [ ] **Independence**: no — the plan record reuses the exec record's writer and enumerator.

No signals: no further decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan (mark Skipped, per parent `d-` § Subtasks)
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All six success criteria met; see `j-retrospective.md`. 5.7 active hours against 6.5 estimated.

## Lessons Learned
Scope held, but review volume did not: seven `f-` rounds and three `g-` passes. See `j-`.
