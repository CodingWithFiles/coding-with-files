# cwf-init fails on symlinked rules and base-path - Plan
**Task**: 310 (bugfix)

## Task Reference
- **Tracker ID**: internal-310
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/310-cwf-init-fails-on-symlinked-rules-and-base-path
- **Baseline Commit**: aa981283f14da2061525770d2a43fcaf70941d1c
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
A fresh install of CwF v2.0.308 cannot complete `/cwf-init`: the artefact step aborts on
the rules bundle, and it silently skips the task-tree `.gitattributes` entry.

**Why (intent):** `/cwf-init` is the first thing every new adopter runs. Today it aborts
part-way (after `.gitignore`, `CLAUDE.md` and git hooks are already changed), so no fresh
install of v1.1.307 or later can initialise. The two defects observed on the same run:

1. **Rules-bundle hash on an installed layout.** `cwf-apply-artefacts --bootstrap-init`
   uses the host repo as its own source, and in an installed project `.claude/rules/*`
   are symlinks into `.cwf-rules/`. Since Task 303 (`735b3f6c`) the source digest does
   not follow symlinks and returns empty, so the step reports
   `cwf-rules-bundle/cwf-owner-questions.md: source SHA mismatch (... file=)` and exits 3.
   The CwF repo's own tests never see it: here `.claude/rules/*` are regular files.
2. **`<base-path>` not derived.** The shipped `cwf-project.json` template has no
   `directory-structure.base-path`, so the `.gitattributes` entry for the task tree is
   never written on a fresh install, while every other consumer of base-path falls back
   to `implementation-guide`.

**Explicit request:** "create a bugfix task to fix both issues in one task" — both issues
fixed in this one task (no split into subtasks), plus the test the agent offered and the
owner accepted: one that exercises the bootstrap on an installed layout with symlinked
rules.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] On a freshly installed project (rules laid down as `.claude/rules/*` symlinks into
      `.cwf-rules/`), `/cwf-init`'s artefact step completes with exit 0 and the rules
      bundle in place.
- [ ] Re-running `/cwf-init` on a project left half-applied by the v2.0.308 failure
      completes without manual repair.
- [ ] A fresh install whose project config does not name a task-tree location still gets
      the task-tree `.gitattributes` entry, for the same location every other CwF helper
      assumes.
- [ ] A rules-bundle source whose content does not match the release manifest is still
      refused — the fix does not weaken the source pin.
- [ ] A test fails on the v2.0.308 code and passes on the fix, for each of the two
      defects, using an installed (symlinked) layout rather than this repo's layout.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.3 h · c Design: 0.3 h · d Implementation plan: 0.3 h
- e Testing plan: 0.3 h · f Implementation: 0.7 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.3 h · **Total**: 2.9 h
**Complexity**: Low
**Dependencies**: `cwf-apply-artefacts`, `CWF::ArtefactHelpers::compute_file_sha256`,
`CWF::IO::read_bytes`, `CWF::Versioning::base_path_checked`, the `cwf-project.json`
template, `t/cwf-apply-artefacts.t`.

## Major Milestones
1. **Root causes pinned**: both defects reproduced in a test on an installed layout.
2. **Fixes in**: bootstrap completes; `.gitattributes` entry written on a fresh config.
3. **Regression net**: the new tests run in `prove -rQ t/` and the source pin still refuses
   tampered content.

## Risk Assessment
### High Priority Risks
- **Following symlinks reopens what Task 303 closed.** 303 made the digest refuse
  symlinks deliberately; following them anywhere a caller did not ask for could let a
  planted link pull an arbitrary file into a laydown.
  - **Mitigation**: scope the change to the rules-bundle source read and keep the manifest
    SHA as the gate; the design phase reads 303's rationale before choosing.
- **Other callers share the defect.** `apply_replace` hashes its source the same way, and
  `cwf-manage update`'s laydown runs the same code with a different source root.
  - **Mitigation**: requirements enumerate every `compute_file_sha256` / `read_bytes` call
    on a laydown source and state which layouts each must accept.

### Medium Priority Risks
- **A base-path fallback writes the wrong entry.** The `.gitattributes` row is dropped on
  purpose when base-path is rejected (a bad value can anchor `/**` at repo root).
  - **Mitigation**: keep "rejected → no entry"; change only the *absent* case, and test
    that a rejected value still writes nothing.
- **Half-applied consumers.** The failure left `.gitignore`, `CLAUDE.md` and
  `core.hooksPath` already changed in at least one project.
  - **Mitigation**: success criterion 2; test the re-run on a half-applied tree.

## Dependencies
- None external. The affected consumer project is the field evidence; it is not changed by
  this task.

## Constraints
- Perl core modules only; `use utf8;`; recorded permissions are a ceiling; any changed
  hashed file is re-registered in `.cwf/security/script-hashes.json`.
- The rules-bundle source pin (manifest SHA per file) stays a hard refusal.

## Open Decisions
- Where should the symlink fix sit: the digest helper's default, the tree-replace caller's
  source read, or the bootstrap choosing a source that is not the host's symlinks?
- Should a symlinked source be accepted only when it resolves inside the repo (into
  `.cwf-rules/`), or whenever its content matches the manifest?
- Should `apply_replace` get the same treatment, or is its source never a symlink?
- Absent base-path: seed `directory-structure.base-path` in the template, give
  `derive_base_path` the shared `implementation-guide` fallback, or both?
- Does the installed-layout test extend `t/cwf-apply-artefacts.t` or need a new fixture
  built by `scripts/install.bash`?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — a few hours.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — two defects in one step.
- [ ] **Risk**: Are there high-risk components that need isolation? No — the symlink risk
      is contained by keeping the manifest pin.
- [ ] **Independence**: Can parts be worked on separately? Yes, but the owner asked for one
      task. 1 signal; no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
Captured in `j-retrospective.md` § Key Learnings.
