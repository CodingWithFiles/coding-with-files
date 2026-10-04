# Adopter-visible release fixes - Plan
**Task**: 293 (bugfix)

## Task Reference
- **Tracker ID**: internal-293
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/293-adopter-visible-release-fixes
- **Baseline Commit**: 7eff1a89c8649ee96008ddcbd41ad7da5d7d2eb0
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Clear the small, adopter-visible defects that would embarrass the next release: places
where a project that installs CwF is told something false, or silently gets less than it
is told it gets.

**Why (intent):** A release is imminent. Task 292 cleared the install/upgrade blockers;
these five are what a new adopter meets next — a validator that reports OK over files it
never read, a gate that is off without saying so, a skill that documents behaviour the
helper lacks, a Next Action pointing at a phase that does not exist, and new
skills/agents that stay invisible until a restart nobody mentions.

**Explicit request:** "A bugfix task for the adopter-visible fixes" — the five BACKLOG
entries, by verbatim title:
1. Section-citation checker does not scan skills in an adopter repository
2. The preserved-evidence gate keys on CwF's task number but is tested against the
   consumer's — **warn-only** (the entry's option 3: the unconfigured case emits a
   diagnostic; the version-stamp fix is out of scope)
3. workflow-manager status <num> does not auto-enable --workflow as /cwf-status documents
4. Exec skills suggest a Next Action the task type has no phase for
5. Session-restart smoke-test helper for newly installed agents — **printed restart
   notice + doc line** (the entry's options (a)+(c); no auto re-exec)

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
- [ ] In a repository laid out as an adopter install (skills symlinked as directories),
      the section-citation check reads the shipped skill bodies, and a broken citation in
      one is reported.
- [ ] A project whose preserved-evidence gate is disengaged by the task-number cutover is
      told so, rather than running with the gate silently off.
- [ ] A single-task status query gives the per-phase view the `/cwf-status` skill
      documents; skill text and helper behaviour agree.
- [ ] No phase skill names a next phase that the current task's type does not have; a
      bugfix task finishing testing-exec is pointed at retrospective.
- [ ] After an install or update that adds skills, agents or hooks, the user is told a
      Claude Code restart is needed before they load, and the docs say so.
- [ ] `prove -r t/` and `cwf-manage validate` are green; each fix has a regression test
      where the behaviour is code.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.25 h · b Requirements: 0.5 h · c Design: 0.5 h · d Implementation plan: 0.5 h
- e Testing plan: 0.5 h · f Implementation: 2 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.25 h · **Total**: 5.5 h
**Complexity**: Low (five independent, small fixes)
**Dependencies**: Task 292's installer and `cwf-manage update` output paths (item 5);
`t/validate-section-refs.t` fixture (item 1)

## Major Milestones
1. **Plans reviewed**: b–e written and reviewed by the owner before any exec.
2. **Fixes landed**: all five behaviours corrected with tests.
3. **Gates green**: full test suite and `cwf-manage validate` pass; BACKLOG entries retired.

## Risk Assessment
### High Priority Risks
- **Item 1 widening double-scans or "tidies" the pathspecs**: the entry warns the pathspecs
  deliberately lack `:(glob)` magic (`*` crosses `/`, which is why the live scan covers 89
  citations); and adding `.cwf-rules/`/`.cwf-agents/` would double-scan per-file symlinks.
  - **Mitigation**: keep pathspec magic unchanged; regression-test the live citation count
    does not fall; decide skills-only vs realpath dedupe in design.
- **Item 4 fix in prose only drifts again**: a hand-maintained conditional in skill text is
  the same class of fixed-string assumption.
  - **Mitigation**: prefer deriving the next phase from the task's resolved phase set
    (deterministic → code), per the deterministic-vs-stochastic principle.

### Medium Priority Risks
- **Item 2 warning becomes noise**: CwF's own repo, and any project that has configured
  the cutover, must not be warned.
  - **Mitigation**: warn only when the cutover is unconfigured *and* it disengages the gate.
- **Item 3 behaviour change breaks a caller** relying on the one-line form for a single
  task.
  - **Mitigation**: grep callers of `workflow-manager status <num>` before changing; keep a
    way to get the summary line.
- **Edits to hashed scripts/skills**: hash manifest and recorded permissions must be
  updated through the proper path, never smoothed.
  - **Mitigation**: follow `hash-updates.md`; restore recorded modes.

## Dependencies
- None external. Single developer.

## Constraints
- Perl core modules only; `#!/usr/bin/env perl`, `use utf8;`.
- Item 2 is warn-only; the CwF-version stamp in wf files (a wf-format addition) is out of
  scope.
- Item 5 prints a notice and documents it; no automatic re-exec of `claude`.
- Session-cached skills/agents mean skill edits cannot be live-tested in this session.

## Open Decisions
- Item 1: add only the `.cwf-skills/` staging prefix, or also `.cwf-rules/` and
  `.cwf-agents/` with realpath dedupe?
- Item 2: where is the "gate not engaged" diagnostic surfaced — `cwf-manage validate`, the
  closure gate at checkpoint time, or both — and what exactly counts as "unconfigured"?
- Item 3: fix the helper (auto-enable per-phase view for a single task) or the skill text?
  The entry favours the helper's behaviour changing.
- Item 4: derive the next phase in code (a helper the skills call) or make skill prose
  conditional? Which skills besides `cwf-testing-exec` carry a fixed next-phase string?
- Item 5: which entry points print the notice (`install.bash`, `cwf-manage update`,
  both), is it printed unconditionally or only when skills/agents/hooks changed, and
  which doc carries the line?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — under a day.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — five, but each is small.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [x] **Independence**: Can parts be worked on separately? Yes.

Two signals trigger, but both stem from the task being a bundle of five small fixes
chosen together for the release. Subtasks would multiply eight phase files by five for
changes of a few lines each; kept as one task.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 293
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five fixes shipped; 0.9 active hours against 5.5 estimated (see j-).

## Lessons Learned
The plan review moved the next-step logic into code, reusing `next_phase`; see j-.
