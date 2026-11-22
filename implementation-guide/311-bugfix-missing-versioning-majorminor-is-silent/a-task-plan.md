# Missing versioning major_minor is silent - Plan
**Task**: 311 (bugfix)

## Task Reference
- **Tracker ID**: internal-311
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/311-missing-versioning-majorminor-is-silent
- **Baseline Commit**: b5c0d2b382c75090589346800329cc2e25fec657
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
A missing `versioning.major_minor` is silent: `read_config` dies and its callers swallow
the error (backlog entry, UID `Zm6tubxPQ4VMDB-fUiJXnQ`, High). Fix it before the next
release.

**Why (intent):** `CWF::Versioning::read_config` dies when `versioning.major_minor` is
absent, and the callers that read settings unrelated to versioning wrap it in `eval` and
fall back to defaults with no message. An upgraded install's declared review exclusions
and `directory-structure.base-path` were ignored without any message until the key was set, and
`validate` said nothing. `.cwf/templates/cwf-project.json.template` has no `versioning`
block, so every fresh install starts in this state. A setting that is silently ignored
leaves the owner trusting configuration that has no effect.

**Explicit request:** from the backlog entry, verbatim:
1. "`validate` reports a missing or malformed `versioning.major_minor`".
2. "callers that swallow the error either name it or stop relying on `read_config` for
   keys it does not own".
3. "Audit every `eval { read_config() }` caller."

**Owner widening (2026-11-22):** 4. Fresh installs start with `versioning.major_minor`
set. The config template and `cwf-init` seed it. (OD3 below.)

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] SC1: With `versioning.major_minor` absent, `cwf-manage validate` reports it,
  naming the key and the fix. With the key malformed, it still reports it (it does today).
- [ ] SC2: With `versioning.major_minor` absent and every other key valid, declared
  review exclusions, `security.review.max-lines` and `directory-structure.base-path` take
  effect, or the run says on stderr that they were not applied and why. A case that is
  both silent and ignored does not remain.
- [ ] SC3: The audit's result is recorded. Every caller that reads the project config and
  swallows a read failure is listed, with its outcome: fixed, or left as is with a reason.
- [ ] SC4: The versioning helpers that need `major_minor` (`cwf-version-bump`, `-tag`,
  `-next`) still refuse when it is missing or malformed, with a message that names the key.
- [ ] SC6: A fresh `cwf-init` install has a valid `versioning.major_minor`, and
  `validate` reports no violation for it.
- [ ] SC5: A regression test covers each fixed caller with the key absent. `prove -rQ t/`
  passes.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 0.5 h · c Design: 0.5 h · d Implementation plan: 0.5 h
- e Testing plan: 0.5 h · f Implementation: 1.5 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 5.5 h
**Complexity**: Low
**Dependencies**: `CWF::Versioning`, `CWF::Validate::Config`, `security-review-changeset`,
`CWF::ReportPreserve`; both modules and the script are hash-registered.

## Major Milestones
1. **Audit done**: every config-reading caller that swallows a failure is listed, each
   with the keys it needs.
2. **Validate reports the missing key**.
3. **Callers fixed**: each audited caller either applies its settings or says why not.
4. **Regression tests pass** under the full suite.

## Risk Assessment
### High Priority Risks
- **Risk 1: changing what the review cap counts.** `security-review-changeset` reads
  exclusions, the cap and base-path from this config. Today a missing key makes it count
  more, which errs towards reviewing. A fix that lets a config with exclusions declared take
  effect counts less, so it moves the review boundary.
  - **Mitigation**: the committed-config invariant (`security-review-changeset:1980`)
    stays: no local overlay. Tests cover the read with the key both absent and present.
    Any change in the excluded set is stated in g- and the changelog.

### Medium Priority Risks
- **Risk 2: warning noise.** A warning on every review helper run, on every install
  without the key, is noise that gets ignored.
  - **Mitigation**: validate is the main place it is reported. Where a warning is
    chosen, emit it at most once per run.
- **Risk 3: making `major_minor` mandatory breaks projects without versioning.** Today
  validate treats the `versioning` block as optional.
  - **Mitigation**: the owner chose a violation (OD2). Fresh installs get the key seeded
    (OD3), and validate's fix line names the key and an example value.

## Dependencies
- Task 310's `base_path_checked` behaviour (passing `$cfg` through) is the baseline.
- No external dependencies.

## Constraints
- Perl core modules only. `use utf8;` in every Perl file.
- Hash-registered files get `script-hashes.json` refreshed through the project's own
  tooling, never by hand.
- The committed-config invariant: `security.review` is read only from the committed
  `implementation-guide/cwf-project.json`.

## Open Decisions
The owner settled OD1–OD3 on 2026-11-22.
- **OD1 (settled, owner)**: callers that need no versioning keys read the config through
  a reader that does not demand `major_minor`. Only the versioning helpers demand it. A
  failure to read the file itself is still reported.
- **OD2 (settled, owner)**: an absent `versioning.major_minor` is a validate
  **violation**, the same severity as a malformed one.
- **OD3 (settled, owner)**: the config template and `cwf-init` seed
  `versioning.major_minor`. This widens the goal (item 4 above).
- **OD4 (open, b-)**: what value does a fresh install seed, and does `cwf-init` take it
  from the owner or a fixed default?
- **OD5 (open, b-/c-)**: how far does the audit reach? The entry names
  `eval { read_config() }` callers. Do reads that already avoid `read_config`
  (`trunk_ref`, `cwf-apply-artefacts`) count as "already fixed", or are they reviewed
  for the same silence too?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No, about 5.5 h.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No. There are two: the
  validate report and the caller reads.
- [ ] **Risk**: Are there high-risk components that need isolation? No. The review-boundary
  change is a single read path, and Risk 1 covers it.
- [ ] **Independence**: Can parts be worked on separately? Partly, but both parts share
  one audit and one test fixture.

No signals triggered, so no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See j-retrospective.md (Executive Summary, Variance Analysis).

## Lessons Learned
See j-retrospective.md (Key Learnings).
