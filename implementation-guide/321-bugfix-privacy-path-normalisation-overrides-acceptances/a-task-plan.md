# privacy path normalisation overrides acceptances - Plan
**Task**: 321 (bugfix)

## Task Reference
- **Tracker ID**: internal-321
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/321-privacy-path-normalisation-overrides-acceptances
- **Baseline Commit**: 47be110c5a9ba2f0b7446c65331d7bee68b48eb3
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
A consumer install's `.cwf/version` keeps a working `cwf_source` through a review round,
where today the round's privacy step rewrites it into a value `cwf-manage` cannot use.

**Why (intent):** a sibling project's upgrade task was blocked three times. Its
`.cwf/version` records `cwf_source=file://<home>/repo/coding-with-files`. Every review
round runs the privacy step (`CWF::Privacy::privacy_step`), which replaces the user's own
home directory with `~` in every text file of the window (`.cwf/lib/CWF/Privacy.pm:663`),
so the line becomes `file://~/repo/coding-with-files`. That value no longer names the
source, so `cwf-manage update` without `CWF_SOURCE` fails, and the review covers the
rewritten line rather than the one the owner committed. The owner's acceptance does not
help, and must not: since Task 317 the user's own location is a *clear* finding, which no
acceptance entry can silence (`cwf-privgrep` header, "a clear finding cannot be
accepted").

**Explicit request:** "please create a task to fix this" — "this" being the pasted report
that the privacy step's path normalisation runs before, and regardless of, the owner's
acceptances, and rewrites `.cwf/version`.

**Owner decision (route, 2026-12-09, question dialog):** fix it with a **home-free
`cwf_source`**, keeping the Task 317 rule. The two other routes put to the owner were
declined and are **not** in scope: (1) letting an owner acceptance exempt an own-location
finding, and (2) having the privacy step stop rewriting files other than preserved
reports. The plan title keeps the reported symptom; the fix is to the source record,
not to the ordering of normalisation and acceptance.

**Useful?** Yes: without it every consumer installed from a local clone under the home
directory has a `.cwf/version` that the review round corrupts, and the workarounds are
an owner-side symlink outside home or a broken `cwf_source` carried until fixed. The
alternative, reversing the unacceptable-clear rule, reopens a leak class Task 317 closed.
- "please create a task to fix this": the cost is one installer line and one reader in
  `cwf-manage`; the alternative is the per-project workarounds above, repeated in each
  sibling install.

**Existing code touched:** `scripts/install.bash` (writes `.cwf/version`, line 468);
`.cwf/scripts/cwf-manage` (`resolve_source`, which reads `cwf_source`); their tests
(`t/cwf-manage-update-end-to-end.t` asserts the recorded `file://` form). Not
`CWF::Privacy` or `CWF::ReportPreserve`: their behaviour is the owner-kept rule.

## Success Criteria
- [ ] An install from a source under the home directory records a `cwf_source` that holds
  no home-directory path, and a review round's privacy step leaves that line unchanged.
- [ ] `cwf-manage update` with `CWF_SOURCE` unset reaches the same source from that record
  as from the absolute path it replaces.
- [ ] An existing install whose `cwf_source` the privacy step already rewrote (the
  `file://~/…` form) works with `cwf-manage update` and `cwf-manage list` unchanged — no
  hand repair.
- [ ] A source outside the home directory (a URL, or a path elsewhere) is recorded and read
  exactly as today.
- [ ] The Task 317 rule stands: an own-location finding still cannot be accepted, and the
  privacy step still rewrites it everywhere it did before.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.3 h · c Design: 0.3 h · d Implementation plan: 0.3 h
- e Testing plan: 0.3 h · f Implementation: 0.5 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.2 h · **Total**: 2.7 h
**Complexity**: Low
**Dependencies**: none outside this repository

## Major Milestones
1. **Portable record**: the installer writes a home-free `cwf_source`.
2. **Portable read**: `cwf-manage` resolves the home-free form, including the form the
   privacy step already wrote into existing installs.
3. **Proven**: tests cover both directions and the unchanged non-home cases; full suite
   green.

## Risk Assessment
### High Priority Risks
- **Risk 1**: the expansion reads `~` in a value that came from a tampered or hostile
  `.cwf/version` (it is a committed, consumer-editable file, and `git clone` runs on it).
  - **Mitigation**: expand only a leading home marker to the running user's home; the
    security lens reviews it; the existing evil-source test (`t/cwf-manage-update-end-to-end.t:639`)
    keeps passing.

### Medium Priority Risks
- **Risk 2**: the recorded form diverges from what `CWF::ReportPreserve::normalise_paths`
  writes, so the privacy step still rewrites the line (for example `{homedir}` when the
  home is glued to more name, or a realpath'd home that differs from `$HOME`).
  - **Mitigation**: a test runs the recorded value through `normalise_paths` with the
    user's locations and asserts it is unchanged.
- **Risk 3**: `cwf_source` equal to a path under the consumer repo or the scratch parent
  normalises to `<repo>` / `<scratch>`, not `~`.
  - **Mitigation**: named in requirements; a source inside the consumer's own repo or the
    scratch dir is not a supported install source, so it is decided there, not assumed.

## Dependencies
- None external. Task 317 (the location rules and the unacceptable-clear rule) is the
  constraint this task works within.

## Constraints
- **Do not** make an own-location finding acceptable, and **do not** narrow which files the
  privacy step rewrites: both routes were declined by the owner.
- Perl core modules only; the installer stays Bash.
- `CWF_SOURCE` remains a transient override (Task 115 decision 2) — this task changes how
  the recorded value is written and read, not that precedence.

## Open Decisions
- Where does the home-free form get produced: at install-time write only, or also when
  `cwf-manage update` rewrites `.cwf/version`?
- Which spelling is recorded: the `~` form `normalise_paths` already produces, or another
  home-free spelling that `normalise_paths` provably leaves alone?
- Which value forms does the reader expand: `file://~/…` only, a bare `~/…` path too, and
  is a `{homedir}` form (home glued to more name) in scope?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — hours.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — one value, its writer and its reader.
- [ ] **Risk**: Are there high-risk components that need isolation? No — the reader's expansion is the one risk, reviewed in place.
- [ ] **Independence**: Can parts be worked on separately? No — writer and reader must agree.

0 of 5 signals: no decomposition. Reviewability: two scripts and their tests, well under
the changeset review cap.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
