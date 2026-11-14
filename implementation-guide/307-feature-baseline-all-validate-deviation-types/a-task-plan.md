# Baseline all validate deviation types - Plan
**Task**: 307 (feature)

## Task Reference
- **Tracker ID**: internal-307
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/307-baseline-all-validate-deviation-types
- **Baseline Commit**: 91d66e777f376ecdd6420b17a676912d4df5b3f9
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Baseline all validate deviation types

**Why (intent):** a plain `cwf-manage validate` repeats the same report lines on every
run. The owner reads validate's output at every human stop (after planning, after exec,
after the retrospective). Lines that never change, such as
`[CWF] validate: WORKFLOW - 28 task(s) differ from history by owner approval: 1.1, 1.2, …`,
are static noise, and a new deviation is hard to spot among them. Each acknowledged
deviation should cost nothing to read. A new one (a delta) should stand out.

**Explicit request** (owner, verbatim): "we need to be able to baseline these history
waivers, so that baselining works for all deviation types and only prints a single line
summary of the number of baselines and the `--verbose-baseline` flag shows all the
baselining details". Clarified at planning: "deltas are printed but otherwise a single
line saying 'X number of items are baselined; view with --verbose-baseline' is the
preferred output so that we don't have multiple lines of noise printed for each
validate".

Named deliverables:
1. The history waivers (the owner-approved-difference line) can be baselined.
2. Baselining works for every deviation type in scope (see Owner Decisions).
3. A plain run prints one summary line for everything baselined, with the count.
4. `--verbose-baseline` shows all the baselining details.
5. Deltas (anything not baselined) still print.

## Owner Decisions (planning)
- **OD1 — Approved differences are baselinable.** This reverses Task 287 b- P1, which
  made the owner-approved-difference line never baselinable. Its reason was the Task 286
  D6 control "every applied approval is listed on every validate run". The owner's
  reason for overriding it: the owner reads that line at every human stop, it is static
  noise, and a 29th approval is lost in a list of 28. A baseline prints only an approval
  that is not baselined, so a new one stands out, and the count line still leaves a
  trace on every run. The other leg of the approvals control is unchanged: an approval
  counts only once committed, so it is in a reviewable changeset.
- **OD2 — Scope: per-task shape/history lines, plus CONFIG and SECTION_REFS.**
  Baselinable: what Task 287 already allowed (off-set phase files, `no-templates`,
  `root-commit`); approved differences (OD1); the unrecorded phase-set,
  malformed type-header and unmigrated-tree counts; widened tasks; retired and renamed
  CONFIG keys; SECTION_REFS coverage notes.
  **Never baselinable, and this task must not make them so:**
  - every SECURITY line, including below-recorded-permission drift;
  - every approvals-store and baseline-store integrity line (stale, unreadable,
    uncommitted, naming no task);
  - the repo-wide "history not checked" lines;
  - `not-committed` (transient: it names the in-flight task and clears on commit);
  - any violation, and the exit status.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] On this repository, once the owner has baselined the current warnings, a plain
  validate prints exactly one line about baselined items (the count), and none of the
  baselined lines themselves. The 28-task approved-difference line is gone from a plain
  run.
- [ ] A deviation in scope that is not baselined still prints in full on a plain run,
  next to the summary: for example a new approval, a new off-set file in a baselined
  task, or a new retired CONFIG key.
- [ ] `--verbose-baseline` shows every baselined item, by kind and task (or file/key),
  with enough detail to identify each one.
- [ ] No never-baselinable line (OD2) can be hidden whatever the store holds. Violations
  and the exit status are unchanged by any baseline.
- [ ] A fault in the baseline fails open: every warning prints, as today, with a line
  saying the baseline was not applied.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1 h · c Design: 1.5 h · d Implementation plan: 1 h
- e Testing plan: 0.5 h · f Implementation: 3 h · g Testing: 1 h · h Rollout: 0.25 h
- i Maintenance: 0.25 h · j Retrospective: 0.5 h · **Total**: 9.5 h
**Complexity**: Medium. The mechanism exists since Task 287; this widens what it covers,
moves report lines that today have no per-item identity onto it, and changes its
output.
**Dependencies**: Task 287's phase baseline (`CWF::PhaseBaseline`, `CWF::WarningBaseline`,
`CWF::CommittedStore`, `cwf-manage update-phase-baseline`); Task 286's approvals and
phase-set history check.

## Major Milestones
1. **Scope and output settled**: which lines become baselinable, how each is identified
   per item, and what a plain run, `--verbose` and `--verbose-baseline` each print.
2. **Every in-scope kind baselinable**: the store records, matches and reports each kind,
   and stale entries are reported.
3. **One-line summary**: a plain run collapses every covered item into one line; deltas
   still print; `--verbose-baseline` lists everything.
4. **Owner baselines this repository**: the owner runs the update command and commits
   the store, and validate's plain output shrinks to deltas plus the summary.

## Risk Assessment
### High Priority Risks
- **Hiding a signal that must stay visible.** Widening the allowlist could reach a
  SECURITY or store-integrity line, or a new instance of a kind could be hidden because
  an older one was baselined.
  - **Mitigation**: keep the allowlist the single source; state the never-baselinable
    set (OD2) as a constraint and test that a store naming any of it is refused;
    match per item so a new item is a delta.
- **Conflict with `hash-updates.md` § "What NOT to build"**, which forbids a tool that
  silences validate output without first surfacing it to a human. Task 287 recorded why
  its baseline complies.
  - **Mitigation**: carry that argument forward for each new kind and amend the
    convention's record if the argument changes.

### Medium Priority Risks
- **Aggregate lines have no per-item identity.** The unrecorded, malformed and
  unmigrated counts, and the SECTION_REFS notes, print a number or a list with no
  stable key, so "baselined" and "new" cannot be told apart without one.
  - **Mitigation**: settle each kind's item identity in requirements. A kind with no
    usable identity stays as it is and is recorded as such, not forced in.
- **Printing store text verbatim** (prompt injection through validate output).
  - **Mitigation**: keep Task 287's rule: only values validate computed now, clamped,
    and stale entries named only when they resolve to an existing task or key.
- **`--verbose` and `--verbose-baseline` overlap.** Today `--verbose` disables the
  baseline and lists covered items; the summary line points at `--verbose`.
  - **Mitigation**: settle in requirements what each flag does.

## Dependencies
- The owner, to run the human-only update command and commit the store (acceptance on
  this repository).
- The owner, to fix the 5 `.claude/agents/*-changeset.md` permission violations the
  sandbox cannot (`cwf-manage fix-security`): validate is not green until then.

## Constraints
- Perl, core modules only, macOS system Perl.
- Violations and the exit status are never affected by a baseline.
- Security signals are surfaced, never smoothed: the never-baselinable set in OD2 is a
  prohibition, not a default.
- Writing the baseline is human-only and applies only once committed (Task 287 P2).
- Agents never write owner-approval or baseline stores.
- Store text is never printed verbatim.

## Open Decisions
- Is the store's existing name (`phase-baseline.json`) and command
  (`update-phase-baseline`) still right once it covers CONFIG and SECTION_REFS lines,
  or is it renamed (and how are existing entries carried over)?
- What identifies one baselined item for each new kind: task-path, config file and key,
  citing file and target?
- What does `--verbose` do once `--verbose-baseline` exists: still disable the baseline,
  or only add the non-baseline verbose detail?
- Does `--verbose-baseline` also show stale entries and what the store holds that
  matches nothing, or only covered items?
- Is the summary one line across every kind, worded as the owner gave it, and where in
  the output does it go?
- Does `update-phase-baseline` take in every in-scope kind at once, or can the owner
  choose kinds?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No, about 10 active hours.
- [ ] **People**: Does this need >2 people working on different parts? No, single
  developer.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No. One mechanism
  (baseline), widened, with an output change.
- [x] **Risk**: Are there high-risk components that need isolation? Partly: the
  never-baselinable boundary. Contained by the allowlist and tests, not a separate task.
- [ ] **Independence**: Can parts be worked on separately? No. The summary line and the
  new kinds share the store, the matcher and the report code.

One signal, partial: no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
The estimate was about four times the active hours; see j-.
