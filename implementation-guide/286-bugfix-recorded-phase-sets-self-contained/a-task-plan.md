# Recorded phase sets self-contained - Plan
**Task**: 286 (bugfix)

## Task Reference
- **Tracker ID**: internal-286
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/286-recorded-phase-sets-self-contained
- **Baseline Commit**: 683b96605ac283bba1e776a59e8151fe2c5fe2e6
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Make recorded phase sets self-contained: drop the current-template membership rule, add a
git-history check (BACKLOG, Very High, identified in Task 285 c- D-D and owner review
after exec).

**Why (intent):** Task 285 made each task record its phase set at creation so that a
later template change cannot change what an existing task is measured against. But its
well-formed rule (`CWF::TaskLayout::_record_well_formed`) still requires every recorded
name to be in the type's *current* template set. That re-ties the historical record to
today's templates: removing a phase from a type would make every record naming it
malformed, fall back to the templates, and never be rewritten. The clause refuses only
*widening* a record, which makes a task harder to finish (fail-closed); narrowing, the
dangerous direction, is allowed by design (285 b- D3). The dependency was moved, not
removed.

**Explicit request:** the BACKLOG entry's owner model, restated:
1. **Self-referentially correct** — quick check, no git, on every `resolve`: names
   phase-shaped, unique, in letter order, include the carrier plan file, `Template
   Version` equals the record's version, each name a real phase name for that version
   (the union across types), never the type's current set. Survives any later template
   change.
2. **Correct for its time in history** — historical check, git, in `cwf-manage
   validate` or a dedicated check, never the status path (285 NFR1): the record equals
   `.cwf/templates/<type>/` (`.cig/templates/` before Task 59) at the task's reference
   commit — the Baseline Commit when present, else the parent of the commit that first
   added the task directory. A difference is valid only when explicitly approved, by
   one of two kinds of approval: an **operator override** (the four early v2.0 tasks and
   Task 260's `b-`; a recorded marker written only by an operator-facing tool) and a
   **sanctioned migration rename** (tasks 26–29, renamed by `migrate-v2.1-file-order`,
   whose mapping the check must know rather than override per task).

Scope named in the entry: replace the membership clause and update b-/c- wording (285),
the glossary's `recorded phase set` entry, `central-template-pool.md` and the tests
(`t/tasklayout.t` TC-20b's off-set case); the historical check with its reference-commit
rule, override marker (format and writer) and rename mapping; how it reports and how it
treats a task with no reference commit; settle 285 c- D-D as moot; decide whether
`record-phase-sets` should use the historical set when disk and history disagree.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A recorded phase set that was well-formed when written stays in force after any
      later change to its type's templates, including removal of a phase it names.
- [ ] A record naming a non-phase file, a duplicate, out-of-order names, no carrier,
      or a version mismatch is still refused on every status call, with no git access
      on that path.
- [ ] The operator can learn, from one validation run, every task whose record
      differs from its type's templates at the task's reference commit, excluding
      those explicitly approved; every task in this repository is either in agreement
      or approved (0 unexplained differences), and the four v2.0 tasks, Task 260 and
      tasks 26–29 are approved.
- [ ] An approval cannot be created by editing a task's workflow files in the
      ordinary course of a phase; it takes a deliberate operator action.
- [ ] No task's status score changes from the Task 285 post-backfill census.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.25 h · b Requirements: 1 h · c Design: 1.5 h · d Implementation plan: 1 h
- e Testing plan: 0.75 h · f Implementation: 3 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 9 h
**Complexity**: Medium
**Dependencies**: Task 285's record, reader, `resolve` and `record-phase-sets`; its
scratch evidence scripts (`crosscheck.pl`, `firstadd.pl`, `census-all.pl`) in the
Task 285 scratch leaf.

## Major Milestones
1. **Self-referential rule**: membership clause replaced by the version's phase-name
   union; docs and tests follow.
2. **Historical check**: reference-commit resolution, template listing at that commit,
   comparison, reporting from validate.
3. **Approvals**: override marker and writer; migration rename mapping; this
   repository's 8+1 differing tasks approved; check reads 0 unexplained.
4. **Census**: every task's score unchanged.

## Risk Assessment
### High Priority Risks
- **Loosening opens a gate**: allowing any version phase name (e.g. `h-rollout.md` in a
  bugfix) widens what a task must finish. That is the fail-closed direction, but the
  plan reviewers in 285 round 2 asked for it to be refused.
  - **Mitigation**: state in b- which direction each rule refuses (285 retrospective
    learning); the historical check, not the hot path, catches a widened record.
- **The approval marker becomes a bypass**: if a model can write it as easily as the
  record, it approves any tampering.
  - **Mitigation**: decide its location and writer in design; treat under the security
    lens; the record and the marker must not be writable by the same routine edit.

### Medium Priority Risks
- **Git history reach**: shallow clones, installing projects with rewritten history,
  or a task directory added in a squash commit give no or a wrong reference commit.
  - **Mitigation**: define the no-reference-commit outcome explicitly; reported, not a
    violation, unless design shows otherwise.
- **Validate cost**: one git call per task over ~290 tasks.
  - **Mitigation**: measure; batch where possible; never on the status path.

## Dependencies
- Git available to `cwf-manage validate` (already required there).
- No other task in flight.

## Constraints
- Core Perl only; `#!/usr/bin/env perl`; `use utf8;`; git paths via `-z`.
- The status path stays git-free (285 NFR1).
- Security signals are surfaced, never smoothed: a historical difference is never
  auto-approved by tooling.

## Open Decisions
- Is the historical check part of `cwf-manage validate`, a dedicated check, or both?
- Does an unapproved historical difference count as a validate violation, or is it
  reported only?
- Where does an operator override live (task file, per-task sidecar, project-level
  registry), what is its format, and what tool writes it?
- How is the migration rename mapping known to the check — derived from
  `migrate-v2.1-file-order`, or a shared constant both use?
- How is a task with no reference commit (no Baseline Commit, directory never added in
  history, shallow clone) treated?
- Should `record-phase-sets` use the historical set when disk and history disagree?
- Is 285 c- D-D closed as moot, and do the 285 b-/c- files get a correction note or
  only the living docs?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Borderline — rule change,
      historical check, approvals. They share one record and one predicate.
- [ ] **Risk**: Are there high-risk components that need isolation? No; the approval
      marker is the riskiest part and is reviewed in-phase.
- [ ] **Independence**: Can parts be worked on separately? Partly (the rule change could
      ship alone), but shipping it alone removes the widened-record guard with nothing
      in its place.

One signal, borderline. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four milestones met. Milestone 3 changed shape: this repository needed one
approval (Task 260), not 8+1, once the cheap method stopped reading current
templates. 1.9 active hours against 9 h estimated.

## Lessons Learned
The estimate assumed one planning round; there were three (owner decisions D-A to
D-H). The planning rounds were still cheaper than the estimate.
