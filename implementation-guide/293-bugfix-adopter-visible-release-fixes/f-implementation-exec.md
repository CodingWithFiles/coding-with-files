# Adopter-visible release fixes - Implementation Execution
**Task**: 293 (bugfix)

## Task Reference
- **Tracker ID**: internal-293
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/293-adopter-visible-release-fixes
- **Template Version**: 2.2
- **Review Anchor**: 1bd341b917050efc9996f8e30058972dea2e101c
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–6 of `d-implementation-plan.md`, in order, each test-first.

## Step Results

### Step 1: FR4 — `control` names the next skill
- **Planned**: `TaskLayout::resolve` + `next_phase` in `control`; four messages; nine skills defer.
- **Actual**: As planned. New `t/workflow-manager-control.t` (TC-4.1–4.8) failed on the
  baseline's `Suggest next workflow step`, passes now. Live: `control
  --current-step=e-testing-plan --task-num=293` → `Next workflow step: /cwf-implementation-exec`.
  The nine `**Primary**` lines now say "Run the skill `workflow-manager control` names …;
  if it names none, report its line to the user — do not guess a successor". Both
  `**Alt**` `/cwf-design-plan` lines carry "if this task type has a design phase".
- **Deviations**: TC fixtures are hand-built task dirs (no recorded phase set → the type's
  templates), not `task-workflow create`. Same phase set, no `.cwf/templates` copy needed.

### Step 2: FR3 — single-task status shows phases
- **Actual**: `push @ARGV, '--workflow' if defined $id;` in the trampoline. TC-3.1/3.4
  failed on baseline, pass now; TC-3.2/3.3/3.6 hold. `/cwf-status` lines 49–51 corrected
  (named task → per-phase view; no argument → all tasks, numeric order).
- **Deviations**: TC-3.5 covered by the existing v2.0 residual subtest (still green).

### Step 3: FR1 — section-citation scan covers adopter skills
- **Actual**: three pathspecs added; `_scoped_files` partitions into Markdown files and
  `.claude/skills/cwf-<name>` link entries. `validate` resolves each path once
  (`abs_path` → `path_contained` → `-f` → seen-set → `_slurp($real)`), then checks each
  link has a scanned `<name>/SKILL.md`. Note wording in `cwf-manage` extended. TC-1.1–1.9
  added; run against the baseline module, all but TC-1.4 fail (dangling links were
  already handled). TC-1.9 asserts every baseline-pathspec path is still scanned on this
  repository and that it yields no link entries and no unscanned files.
- **Deviations**: the module's header comment claimed `docs/` was scanned; corrected.

### Step 4: FR2 — announce the disengaged evidence gate
- **Actual**: `_configured_cutover()` (HASH check per level) shared by `_preserve_cutover`
  and new export `preserve_cutover_unconfigured()`. `cwf-manage` `_validate_tree` logs the
  note. TC-2.1–2.4 (checkpoint-anchor.t), TC-2.5–2.10 (guard test) pass.
- **Deviations**:
  - Full suite exposed a crash the plan did not foresee: on an unsearchable task root
    `next_task_num` dies (exit 13), which killed validate (`t/cwf-manage-phase-set-history.t`
    TC-S1). The `next_task_num` call is now in an `eval`; no note when it fails. Added
    TC-2.11 (unsearchable root, key unset → validate exits 1 and completes).
  - Three tests hold validate's output to literals (`t/validate-walker.t` golden,
    `t/cwf-manage-phase-set-history.t` block parser). Their fixtures now set
    `preserve-cutover-task` to 274, the shipped default: identical gate behaviour, no note.
    `t/lib/CWFTest/ValidateTree.pm` and the phase-set-history fixture changed accordingly.

### Step 5: FR5 — restart notice
- **Actual**: `install.bash` last line is the restart + `/cwf-init` line, guarded by
  `CWF_UPDATE`; `cmd_update` sets `CWF_UPDATE => '1'`, ends with the restart `log_msg`,
  and appends it to the staging-failure `die_msg`. `INSTALL.md` gains the update line.
  TC-5.1–5.5 pass.
- **Deviations**: TC-5.6 (staging-failure message) not automated: `git add` of
  `.cwf/version` cannot be made to fail without a seam in `cmd_update` (an `index.lock`
  would also break the earlier artefact steps). Recorded for a code-read check in g-.

### Step 6: Close-out
- **Actual**: five hashed files refreshed in `script-hashes.json` after `git log
  7eff1a89..HEAD -- <paths>` showed no foreign commits; recorded modes unchanged;
  `cwf-manage validate` OK. `prove -r t/`: 150 files, 3067 tests, PASS. All five BACKLOG
  entries retired to CHANGELOG Task 293 with notes. The cutover entry's version-stamp
  options (1/2) existed only inside that entry, so they are re-recorded as a new BACKLOG
  entry ("Preserved-evidence gate: replace the task-number cutover with a CwF version
  stamp") rather than lost.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval (TC-5.6 → code-read, as e- allowed)
- [x] If work deferred: Follow-up task created and linked (version stamp, BACKLOG)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/changeset-reviews/implementation-exec/1bd341b91705-1791114735/security.md`

Summary: one low pattern risk: the citation scan's "resolved once, nothing can be swapped" comment overstated it, since the type check and the read re-walked the path. Applied: citing files are now read with `CWF::Common::read_regular` (no-follow, non-blocking, `-f` on the handle) and the comment names the remaining directory-component window. Injection, env and prompt-surface checks clean; `control` echoes only a vocabulary-bounded stem.

Changeset-context: present; run-attribution: ok.

### Best-Practice Review

**State**: findings

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/changeset-reviews/implementation-exec/1bd341b91705-1791114735/best-practice.md`

Summary: the gate-note `eval` swallowed every error; applied — only `CWF::TaskPath::Unreadable` is trapped, the rest rethrown. Minor `grep`-as-boolean changed to `List::Util::any`.

### Improvements Review

**State**: findings

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/changeset-reviews/implementation-exec/1bd341b91705-1791114735/improvements.md`

Summary: test-only duplication (status/control runners, `write_file`, a stem mirror, hard-coded 274); all applied — `CWFTest::Fixtures::run_cmd`/`write_file`, `phase_stem_of`, `REVIEW_PRESERVE_CUTOVER()`. Production code: no findings.

### Robustness Review

**State**: findings

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/changeset-reviews/implementation-exec/1bd341b91705-1791114735/robustness.md`

Summary: three low findings, all applied: the note no longer suggests 1 when a task root exists but the scan failed (TC-2.12); it says "your cwf-project.json" since the loader takes the first of three paths; skill-link coverage is anchored to `.cwf-skills/` (stray-body case added to TC-1.7).

### Misalignment Review

**State**: findings

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/changeset-reviews/implementation-exec/1bd341b91705-1791114735/misalignment.md`

Summary: five low findings. Applied: `read_regular` reuse, Fixtures runners (no `exit` in forked children), `CWF_UPDATE` header line, uniform notice wording, note category `CONFIG`. Declined: moving the note's condition into a `CWF::Validate::*` module — one log line combining a TaskState and a TaskPath answer, no second caller.

## Review Follow-up

All findings above were acted on after the round (or declined with the reason given); the post-fix tree is `cwf-manage validate` OK and `prove -r t/` PASS (150 files, 3067 tests). The fixes were not re-reviewed; g-testing-exec's changeset review covers them.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Committed `8d54aa1b`; post-review fixes re-reviewed by hand and amended in `0757b291` (see g-).

## Lessons Learned
Review fixes applied after a round need their own review before the checkpoint (j-).
