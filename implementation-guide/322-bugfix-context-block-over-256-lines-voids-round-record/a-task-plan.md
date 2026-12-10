# context block over 256 lines voids round record - Plan
**Task**: 322 (bugfix)

## Task Reference
- **Tracker ID**: internal-322
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/322-context-block-over-256-lines-voids-round-record
- **Baseline Commit**: 6af715bbc0407793f2f44015e6bf51552a54643e
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
A review round in an upgrade task gets its record, however many vendored files the
upgrade lays down.

**Why (intent):** an adopter's CwF-upgrade task (sibling project, Task 35, upgrading to
v2.0.320) cannot close its f- phase. The changeset helper writes one
`# excluded 1 files (<pct>%) <path> derived-upstream` line in the context block for each
file the upgrade sets aside (Task 309). The block reader `read_context_block`
(`.cwf/lib/CWF/IO.pm:322`) refuses any block longer than 256 lines as `oversize`. The
round 2 block was 278 lines, 241 of them derived-upstream lines. Its reports were
preserved, but its round record was refused (`end-uncorroborated … oversize`), and
`cwf-checkpoint-commit` now refuses f- with `round 8966761e354d-1796827868 has an unusable
record (record-absent)`. The round cannot be redone: with no recorded round, the next run
falls back to the baseline anchor and breaches the review cap (71218 production lines).
So one CwF helper writes a block that another CwF helper refuses to read, and any upgrade
large enough hits it. Every adopter upgrading across many releases is exposed.

**Explicit request:** "we need a bugfix for this". The "this" is the f- closure refusal
quoted above, together with the sibling session's diagnosis of CwF defect 5:
"derived-upstream writes one context-block line per file, and the block reader caps at 256
lines (`CWF/IO.pm:322`), so the second round's record was refused".

**Useful?** Yes. Without it, a large upgrade task cannot close any exec phase through the
gate. Its only exits are discarding a reviewed round or an owner waiver, both of which
throw away review evidence that was produced correctly. The alternative is a workaround
in each adopter's task, which repeats on every large upgrade. The fix is small, and the
cost is mostly the tests.
- "we need a bugfix for this": the writer/reader mismatch is fixed at its source. Whether
  the task also repairs the sibling task already stuck on a record-absent round is a
  scope question for the owner (Open Decisions).

**Existing code touched:**
- `.cwf/scripts/command-helpers/security-review-changeset` (the context block writer,
  `upstream_rules` and the `excluded` records);
- `.cwf/lib/CWF/IO.pm` (`read_context_block` and its line bound);
- possibly `.cwf/lib/CWF/Common.pm` (`context_records_of`) and
  `.cwf/lib/CWF/ReportPreserve.pm`, which read the block;
- `.cwf/docs/skills/security-review.md` (Exclusions, which documents the per-path
  disclosure line);
- `.cwf/security/script-hashes.json`;
- `t/security-review-changeset.t` and the context-block reader tests.

## Success Criteria
- [ ] A round whose changeset sets aside any number of vendored files, including well over
      256, is preserved with a usable round record, and its phase can close through the
      gate.
- [ ] Nothing the changeset helper writes can be refused by the block reader for its
      size. If the two ever disagree, the round still gets a usable record, or the
      disagreement is reported when the changeset is built, not at closure.
- [ ] The reviewer is still told which files were set aside as derived-upstream, or at
      least how many and where to find the list, so the disclosure of Task 309 is not
      weakened without that being a decision.
- [ ] The reader still refuses a block that is not one the helper wrote (no header or
      no terminator) or that is unreasonably large. It is not made unbounded.
- [ ] A phase holding a round whose record is absent, such as one refused before this
      fix, has a supported route to closure that the owner takes. The route keeps that
      round's preserved reports and does not need the round to be reviewed again. Without
      the owner's act, it still refuses.
- [ ] `prove -rQ t/` passes, with a test that builds a block from more than 256 set-aside
      files and closes a round on it.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.3 h · c Design: 0.4 h · d Implementation plan: 0.3 h
- e Testing plan: 0.2 h · f Implementation: 0.7 h · g Testing: 0.4 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.2 h · **Total**: 2.7 h
**Complexity**: Low
**Dependencies**: the derived-upstream class (Task 309), the round record (Task 302.1),
and the context block reader (`read_context_block`).

## Major Milestones
1. **Reproduced**: a test builds a context block over the bound from a large upgrade and
   shows the round record refused.
2. **Fixed at the source**: the writer and the reader agree for any upgrade size.
3. **Adopter unblocked**: the owner has a supported route for the sibling task that is
   already stuck (see Open Decisions).

## Risk Assessment
### High Priority Risks
- **Risk 1: weakening the disclosure.** The per-path `excluded` lines exist so that a
  reviewer with no Bash can see what the upgrade set aside. Collapsing them to a count
  could hide a non-vendored file that was set aside by mistake.
  - **Mitigation**: the design keeps the reviewer able to see each set-aside path, or
    states and justifies the loss. The security reviewer judges it.
- **Risk 2: removing a bound that protects a reader.** The 256-line bound limits what is
  parsed from a file in a scratch directory. Raising it without limit, or removing it,
  reopens unbounded reads.
  - **Mitigation**: any new bound is finite, and is derived from what the writer can emit,
    not chosen by hand.

### Medium Priority Risks
- **Risk 3: other line-per-item records grow too.** `verdict`, `unrepresentable` and
  `note` lines are also one per item. A fix aimed only at derived-upstream leaves the same
  failure for the next large class.
  - **Mitigation**: the requirement is that the writer's output never exceeds the reader's
    bound, whatever the record type. Test it with the largest realistic count of each type.
- **Risk 4: stuck rounds stay stuck.** Fixing the writer does not repair a round that is
  already recorded as absent. The sibling task's round 2 artefact was overwritten by round
  3, so its record cannot simply be regenerated.
  - **Mitigation**: put the recovery route to the owner as a scope decision.

## Dependencies
- The derived-upstream comparison (`CWF::Upstream`) is unchanged. Only how its result is
  disclosed and read changes.
- Every reader of the context block goes through `read_context_block`.

## Constraints
- Perl, core modules only. `use utf8;` in every Perl file under `.cwf/`.
- Every hash-tracked file changed refreshes its `script-hashes.json` entry in the same
  commit.
- The context block stays data, never instruction. Every field stays scrubbed to its
  closed character set.

## Open Decisions
- **Where the fix lives:** shrink what the writer emits (one record for the whole
  derived-upstream class, with the paths elsewhere), raise the reader's bound to one
  derived from the writer, or both?
- **Disclosure form:** if the per-path lines go, where does the reviewer find the
  set-aside list? It could be inside the diff file but after the block, in a separate
  file, or as a count only.
- **Scope: decided by the owner (2026-12-09), "Also add recovery".** This task also gives
  a round whose record is absent a supported recovery route, so a reviewed round is not
  thrown away. The goal widens accordingly (success criterion added below). Still open
  for design: what the route is.
- **Bound unit:** keep a line bound, or bound the block in bytes as the other readers do
  (`CWF::IO` `max`)?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No, about 2.7 h.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No. There is one concern
  (the writer/reader size contract). The recovery route is a scope question, not yet a
  concern of this task.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? Only the recovery route, if
  the owner adds it.

No signals were triggered, so there are no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Met, by a different route for AC5. The block can no longer outgrow its reader; the sibling's stuck phase now has a route, but it closes on two owner choices (window waiver, then round waiver), not one. 6.2 active hours against 2.7.

## Lessons Learned
The record-less-round route, not the bound, was the work; "Complexity: Low" priced only the bound. See j-.
