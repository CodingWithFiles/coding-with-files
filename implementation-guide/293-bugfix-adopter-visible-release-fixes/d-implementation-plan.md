# Adopter-visible release fixes - Implementation Plan
**Task**: 293 (bugfix)

## Task Reference
- **Tracker ID**: internal-293
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/293-adopter-visible-release-fixes
- **Template Version**: 2.1
- **Review Anchor**: 8edfe91220bbfca690509e2c9a296f11e15b2b41
- **Reviewers launched**: security,improvements,robustness,misalignment,best-practice

## Goal
Implement Adopter-visible release fixes following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
Design: `c-design-plan.md` § Key Decisions D1–D5 and § System Design. Each step below is
one design decision; the design is not restated.

### Primary Changes
- `.cwf/lib/CWF/Validate/SectionRefs.pm` — FR1 (D1): pathspecs, partition, resolve-once
  containment + realpath dedupe, per-link coverage.
- `.cwf/lib/CWF/TaskState.pm` — FR2 (D2): `_configured_cutover()`, exported
  `preserve_cutover_unconfigured()`.
- `.cwf/scripts/cwf-manage` — FR2 note in `_validate_tree`; SECTION_REFS unscanned note
  wording; FR5 in `cmd_update` (`CWF_UPDATE`, final notice, staging-failure sentence).
- `.cwf/scripts/command-helpers/workflow-manager.d/status` — FR3 (D3).
- `.cwf/scripts/command-helpers/workflow-manager.d/control` — FR4 (D4).
- `scripts/install.bash` — FR5 final line, suppressed under `CWF_UPDATE`.

### Supporting Changes
- `.cwf/security/script-hashes.json` — sha256 refresh for the five hashed paths above
  (`SectionRefs.pm`, `TaskState.pm`, `cwf-manage`, `control`, `status`); recorded modes
  unchanged. `install.bash` and SKILL.md files are not recorded (checked).
- `.claude/skills/cwf-{task-plan,requirements-plan,design-plan,implementation-plan,testing-plan,implementation-exec,testing-exec,rollout,maintenance}/SKILL.md`
  — Primary next step defers to `control` (D4).
- `.claude/skills/cwf-status/SKILL.md` — lines 49–50 (D3).
- `INSTALL.md` — restart line for the update path (FR5.1).
- `BACKLOG.md` / `CHANGELOG.md` — retire the five entries via `backlog-manager`.
- Tests: `t/validate-section-refs.t`, `t/checkpoint-anchor.t`,
  `t/cwf-manage-section-refs-guard.t`, `t/versionrouter.t`, new
  `t/workflow-manager-control.t`, `t/install-bash-reinstall.t`,
  `t/cwf-manage-update-end-to-end.t`. Cases are specified in `e-testing-plan.md`.

## Implementation Steps
Order: each step is test-first (failing test on the baseline, then the change), and
leaves `prove -r t/` green. Hash refresh happens in the same commit as each hashed
edit (`hash-updates.md`), after `git log <last-hash-set>..HEAD -- <path>` shows no
foreign drift.

### Step 1: FR4 — `control` names the next skill
- [ ] New `t/workflow-manager-control.t`: fixture tasks per type; assert line 2 for
      `{name}`, `{last}`, `{unknown}`, `{undeterminable}`/v2.0.
- [ ] `control`: on `Finished`, `CWF::TaskLayout::resolve($task_dir, $task_info->{type})`,
      `next_phase($layout, $current_step)`; print per the design's table. Only
      `$next->{stem}` is interpolated, and only when `$layout->{version} eq '2.1'`.
- [ ] `control`: add `use CWF::TaskLayout ();` (empty import, as `cwf-checkpoint-commit`).
- [ ] Nine phase skills: replace the fixed `**Primary**` successor with "the skill
      `workflow-manager control` names on finishing; if it names none, report its line
      to the user — do not guess a successor".
- [ ] `**Alt**` lines naming a phase some types lack (`/cwf-design-plan` in
      `.claude/skills/cwf-implementation-exec/SKILL.md` and
      `.claude/skills/cwf-testing-exec/SKILL.md`): qualify with "if this task type has a
      design phase".

### Step 2: FR3 — single-task status shows phases
- [ ] `t/versionrouter.t`: a named task without flags prints per-phase lines;
      `--no-workflow` prints the summary only; no-argument output unchanged.
- [ ] `status` trampoline: `push @ARGV, '--workflow' if defined $id;` before
      `route_to_version`.
- [ ] `.claude/skills/cwf-status/SKILL.md` lines 49–50: with a task-num the per-phase view is the
      default; without one, all tasks in numeric order (override with `--sort`/`--limit`).

### Step 3: FR1 — section-citation scan covers adopter skills
- [ ] `t/validate-section-refs.t`: grow `git_fixture` to plant the adopter layout
      (`.cwf-skills/cwf-x/SKILL.md` + tracked `.claude/skills/cwf-x` symlink); cases per
      `e-testing-plan.md`.
- [ ] `_scoped_files`: add the three pathspecs; return `(\@md, \@links, undef)`.
- [ ] `validate`: per-file `Cwd::abs_path` → `path_contained` → `-f $real` (regular
      file; a FIFO would block the slurp — same guard `_resolve` applies to targets) →
      seen-set → `_slurp($real)`; failures to `@UNSCANNED`; after the loop, per-link
      coverage by `<link-name>/SKILL.md` suffix.
      Accepted residual: a link redirected away from its own `.cwf-skills/cwf-<name>`
      still counts as covered when that body is tracked and scanned — the name match is
      chosen because a realpath match cannot work under `core.symlinks=false`.
- [ ] `cwf-manage` SECTION_REFS unscanned note wording.

### Step 4: FR2 — announce the disengaged evidence gate
- [ ] `t/checkpoint-anchor.t`: `preserve_cutover_unconfigured()` for unset, malformed
      leaf (`'abc'`, `-1`, `[]`), non-object `workflow` / `closure` (`true`, `[]`) and
      valid config; `_preserve_cutover` unchanged except that a non-object level no
      longer dies.
- [ ] `TaskState.pm`: `_configured_cutover()` holds the one validity rule and checks
      `ref eq 'HASH'` at `workflow` and `closure` (as the sibling read at
      `TaskState.pm:2828–2830` does); `_preserve_cutover` and the new export both call
      it. Fixes a latent die on the closure-gate path too.
- [ ] `t/cwf-manage-section-refs-guard.t` (its fixture already runs `cwf-manage
      validate`): note present with no tasks / tasks below the default and the key unset,
      malformed, or `closure` not an object (and validate completes); absent when the key
      is valid or the highest task reaches the default.
- [ ] `cwf-manage` `_validate_tree`: compute `next_task_num()` inside the trap; `log_msg`
      the design's note when the gate is disengaged.

### Step 5: FR5 — restart notice
- [ ] `t/install-bash-reinstall.t`: last line is the restart+`/cwf-init` line; absent
      with `CWF_UPDATE=1`; absent on the abort path.
- [ ] `t/cwf-manage-update-end-to-end.t`: a successful update ends with the restart
      line and its output carries no `/cwf-init` line; a failing laydown does not print it.
- [ ] `install.bash`: replace `log "Next: run /cwf-init …"` with the design's line, guarded
      by `[[ -z "${CWF_UPDATE:-}" ]]`.
- [ ] `cmd_update`: `CWF_UPDATE => '1'` in the laydown env; final `log_msg`; restart
      sentence appended to the staging-failure `die_msg`.
- [ ] `INSTALL.md`: one line in the update section.

### Step 6: Close-out
- [ ] Restore recorded modes on edited hashed scripts; `cwf-manage validate` OK.
- [ ] `prove -r t/` green.
- [ ] Retire the five BACKLOG entries with `backlog-manager` (CHANGELOG entry for 293).

## Code Changes
### `workflow-manager.d/control` (Finished branch)
Before:
```perl
if ($status eq 'Finished') {
    print "ask-user\n";
    print "Suggest next workflow step\n";
```
After:
```perl
if ($status eq 'Finished') {
    my $layout = CWF::TaskLayout::resolve($task_dir, $task_info->{type});
    my $next   = CWF::TaskLayout::next_phase($layout, $current_step);
    print "ask-user\n";
    print $next->{last}    ? "Task complete: no further workflow phase\n"
        : $next->{unknown} ? "Current step is not a phase of this task's type; cannot name the next step\n"
        : $next->{stem} && ($layout->{version} // '') eq '2.1'
                           ? "Next workflow step: /cwf-$next->{stem}\n"
        :                    "Phase set could not be determined; cannot name the next step\n";
```

### `workflow-manager.d/status`
```perl
my ($id) = grep { !/\A-/ } @ARGV;
push @ARGV, '--workflow' if defined $id;   # both aggregators: --no-workflow still wins
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation

Plan revision reviewed: `0144d9e3311a70add56322f5fd6381e52ac95cc9`
Run key: `0144d9e3311a-1791112715`

### Security Review

**State**: findings

Summary: the widened section-citation scan opens each contained citing file without a regular-file check, so a tracked symlink to an in-repo FIFO would hang cwf-manage validate; require -f on the resolved path and record failures as unscanned

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/plan-reviews/implementation/0144d9e3311a-1791112715/security.md`

### Best-Practice Review

**State**: no findings

Summary: implementation plan matches the Perl tabular-ternary and factoring guidance and the skill-smell guardrails; Go and Postgres sources not applicable

### Improvements Review

**State**: no findings

Summary: implementation plan is already minimal — local edits in existing owners, reuses existing test harnesses and next_phase, no new helper beyond the one config predicate; prior-phase simplification findings were carried through

### Robustness Review

**State**: findings

Summary: the new disengaged-gate note makes cwf-manage validate die, and lose its integrity report, when workflow.closure in the project config is not an object; the plan's tests only cover a malformed leaf value

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/plan-reviews/implementation/0144d9e3311a-1791112715/robustness.md`

### Misalignment Review

**State**: no findings

Summary: plan reuses TaskLayout next_phase, path_contained, the existing cutover validity rule, next_task_num and backlog-manager retire with no reinvention; only nit is that control should import CWF::TaskLayout with an empty list as cwf-checkpoint-commit does

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–6 executed in order; deviations recorded in f-.

## Lessons Learned
The plan did not foresee `next_task_num` dying on an unsearchable root; the full suite found it.
