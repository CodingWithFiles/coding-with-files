# Adopter-visible release fixes - Testing Plan
**Task**: 293 (bugfix)

## Task Reference
- **Tracker ID**: internal-293
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/293-adopter-visible-release-fixes
- **Template Version**: 2.1
- **Review Anchor**: 1bd341b917050efc9996f8e30058972dea2e101c

## Goal
Define test strategy and validation approach for Adopter-visible release fixes.

## Test Strategy
### Test Levels
- **Unit**: `SectionRefs::validate` over git fixtures; `TaskState` cutover predicate
  with a stubbed `load_config` (the TC9d pattern).
- **Integration**: the real routed helpers (`workflow-manager status`, `workflow-manager
  control`) run as subprocesses against temp task trees; `cwf-manage validate` against
  the existing guard-test fixture.
- **System**: `install.bash` and `cwf-manage update` end-to-end in the existing
  upstream/consumer harnesses.
- **Acceptance**: AC1–AC6 of `b-requirements-plan.md`, mapped below.

### Test Coverage Targets
- Every AC has at least one case; every new branch (four `control` answers, each
  `@UNSCANNED` cause, each FR2 predicate arm, both FR5 entry points and their
  suppression/failure paths) has a case.
- Regression: each case that tests a defect fails on baseline `7eff1a89` (checked by
  running it before the change — test-first, per `d-` Steps 1–5).
- Full suite `prove -r t/` green.

## Test Cases
### FR1 — section-citation scan (`t/validate-section-refs.t`, AC1)
Fixtures extend `git_fixture` with an adopter layout: `.cwf-skills/cwf-x/SKILL.md`
tracked, `.claude/skills/cwf-x` a tracked symlink to `../../.cwf-skills/cwf-x`.
- **TC-1.1** broken citation in an adopter skill body is reported
  - **Given** adopter layout; `SKILL.md` cites `.cwf/docs/t.md` § "Missing"
  - **When** `validate($root)`
  - **Then** one SECTION_REFS violation naming `.cwf-skills/cwf-x/SKILL.md`
- **TC-1.2** one file reachable by two tracked paths is reported once
  - **Given** a tracked `.cwf/a.md` and a tracked `.cwf/b.md` symlink to it, with one
    broken citation
  - **Then** exactly one violation
- **TC-1.3** citing file resolving outside the repo is not read
  - **Given** tracked `.cwf/out.md` symlink to a file in a sibling temp dir with a broken
    citation
  - **Then** no violation from it; `unscanned_files` contains `.cwf/out.md`
- **TC-1.4** dangling citing symlink → `unscanned_files`, no die
- **TC-1.5** citing symlink to an in-repo FIFO → `unscanned_files`, returns within the
  test's `alarm` (no hang)
- **TC-1.6** skill link with no tracked body → link listed in `unscanned_files`
  - **Given** `.claude/skills/cwf-y` tracked symlink, `.cwf-skills/cwf-y/` untracked
- **TC-1.7** partial loss: links `cwf-x` (body tracked) and `cwf-y` (not) → only
  `.claude/skills/cwf-y` listed
- **TC-1.8** `core.symlinks=false`: fixture committed with symlinks, re-checked-out
  into a clone with `core.symlinks=false` → link still classified; coverage still
  checked (no `-l` dependency)
- **TC-1.9** this repo layout (real skill dirs): no skill-link entries, no new
  `unscanned_files`; the scanned set on the live repo ⊇ baseline set (baseline list
  captured from `_scoped_files` at `7eff1a89` into the test as a count + membership check
  of a sample of known paths)
- **Existing TC-1…TC-29** stay green (TC-25 live-repo clean in particular).

### FR2 — disengaged gate note (AC2)
`t/checkpoint-anchor.t` (unit, stubbed `load_config`, `_reset_cutover_cache` around each):
- **TC-2.1** unset key → `preserve_cutover_unconfigured()` returns the shipped default
- **TC-2.2** malformed leaf `'abc'`, `-1`, `[]` → returns the default
- **TC-2.3** `closure` = `true` / `[]`, `workflow` = `[]` → returns the default; no die;
  `_preserve_cutover()` returns the default, no die
- **TC-2.4** valid `30` → undef; `_preserve_cutover()` = 30 (TC9d unchanged)

`t/cwf-manage-section-refs-guard.t` (integration, real `cwf-manage validate`):
- **TC-2.5** no tasks, key unset → note present, naming
  `workflow.closure.preserve-cutover-task`
- **TC-2.6** task `40-…` only, key malformed → note present; suggests `41`
- **TC-2.7** `closure` not an object → note present **and** validate completes (its
  normal summary line prints; exit status as without the note)
- **TC-2.8** key valid → no note
- **TC-2.9** highest task ≥ default (fixture task numbered at the default) → no note
- **TC-2.10** exit status identical with and without the note (warn-only)

### FR3 — single-task status (`t/versionrouter.t`, AC3)
- **TC-3.1** `status 1` (v2.1 task) text output contains per-phase lines
- **TC-3.2** `status 1 --no-workflow` → summary line only
- **TC-3.3** `status` (no id) output byte-identical to `status --no-workflow` on the same
  tree (unchanged default)
- **TC-3.4** `status 1 --format=json` decodes and carries `workflow_files`
- **TC-3.5** v2.0-format task named → JSON still well-formed (existing residual subtest
  stays green)
- **TC-3.6** unknown task id → same exit code and stderr class as baseline

### FR4 — `control` next step (new `t/workflow-manager-control.t`, AC4)
Fixture: one task directory per type (`feature`, `bugfix`, `chore`, `hotfix`,
`discovery`), created with the real `task-workflow create` into a temp tree so the
recorded phase set is real.
- **TC-4.1** for every type and every phase in its set except the last: mark it
  `Finished`, run `control --current-step=<phase>` → line 1 `ask-user`, line 2
  `Next workflow step: /cwf-<next stem>` where next is the following file in that
  type's set
- **TC-4.2** spot checks named in AC4: bugfix after `g-testing-exec` →
  `/cwf-retrospective`; chore after `b-requirements-plan` → `/cwf-implementation-plan`
- **TC-4.3** last phase (`j-retrospective`) → `Task complete: no further workflow phase`
- **TC-4.4** a leftover `c-design-plan.md` in a chore task, finished → `Current step is
  not a phase …`
- **TC-4.5** v2.0-layout task (`a-plan.md` …) finished step → `Phase set could not be
  determined …` (no `/cwf-design`, `/cwf-testing`)
- **TC-4.6** no output line contains the task slug or the `--current-step` argument
  (use a distinctive slug and assert absence)
- **TC-4.7** non-Finished status → unchanged `continue` output; exit 0
- **TC-4.8** text check: none of the nine phase SKILL.md files' `**Primary**` lines
  contains a `/cwf-<phase>` literal (grep in the test); the two `**Alt**` design lines are
  qualified

### FR5 — restart notice (AC5)
`t/install-bash-reinstall.t`:
- **TC-5.1** successful install: last output line is the restart + `/cwf-init` line
- **TC-5.2** same install with `CWF_UPDATE=1` → no restart line, no `/cwf-init` line
- **TC-5.3** abort path (existing subtest) → no restart line

`t/cwf-manage-update-end-to-end.t`:
- **TC-5.4** successful update: last output line is the update restart line; no
  `/cwf-init` line anywhere in the output
- **TC-5.5** failing laydown (existing `failing_installer`) → no restart line
- **TC-5.6** staging failure (`git add` of `.cwf/version` made to fail, e.g. an
  `index.lock` planted after laydown via a wrapper installer) → the `die_msg` carries the
  restart sentence. If the failure cannot be injected without editing `cmd_update`, record
  it in `g-` as a code-read check rather than adding a test seam.

### Non-Functional Test Cases
- **Security**: TC-1.3/1.4/1.5 (containment, non-regular files), TC-4.6 (no echoed
  text), TC-2.3 (malformed config never turns the gate off — `_preserve_cutover` still the
  default).
- **Reliability**: TC-2.7 (validate never dies on config shape), TC-1.5 (no hang).
- **Usability**: TC-2.5/2.6 (note names the key and a value), TC-5.1/5.4 (notice text).
- **Performance**: none — NFR1 is "no measurable change"; not measured.

## Test Environment
### Setup Requirements
- Temp git repos via `File::Temp` (CLEANUP); no network; upstream/consumer harnesses
  already in `t/install-bash-reinstall.t` and `t/cwf-manage-update-end-to-end.t`.
- FIFO via `POSIX::mkfifo` (core).
- Tests never touch the live repo except read-only (TC-1.9, TC-4.8).

### Automation
- `prove -r t/` (bare; `PERL5OPT` comes from settings env).
- `cwf-manage validate` after hash refreshes.

## Validation Criteria
- [ ] All cases above pass; each defect case shown failing on the baseline first
- [ ] `prove -r t/` green
- [ ] `cwf-manage validate` OK
- [ ] AC1–AC6 each checked off with the case IDs that cover them

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All cases executed except TC-5.6 (code-read); results in g-.

## Lessons Learned
TC-2.12 first asserted only that a wrong string was absent; it now also asserts that validate completes.
