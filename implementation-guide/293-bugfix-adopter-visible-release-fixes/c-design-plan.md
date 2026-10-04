# Adopter-visible release fixes - Design
**Task**: 293 (bugfix)

## Task Reference
- **Tracker ID**: internal-293
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/293-adopter-visible-release-fixes
- **Template Version**: 2.1
- **Review Anchor**: ff611d9a9707e31177a586b35a97dc14df2b3852
- **Reviewers launched**: security,improvements,robustness,misalignment,best-practice

## Goal
Define architecture and design decisions for Adopter-visible release fixes.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Architecture Choice
- **Decision**: Five local fixes, each at the point that already owns the behaviour. No new
  helper, module, flag, config key or exported library function beyond FR2's one
  predicate.
- **Rationale**: Every requirement is a defect in an existing owner (`SectionRefs`,
  `TaskState`, the `status` trampoline, `workflow-manager control`, the installer/updater).
  Fixing in place is R3 and keeps the review surface small for a release.
- **Trade-offs**: FR2's warning keeps the number-based cutover (residual FR2.3 stays).
  FR5: the update's laydown runs the **target** release's `install.bash`, so its line
  reaches every update to this release; `cmd_update`'s own final line, and the
  mid-update suppression (D5), need the *driving* `cwf-manage` to be this release or later
  — an update driven by an older one prints the installer's line mid-run, as today.

### Decisions resolving `a-task-plan.md` § Open Decisions
- **D1 (FR1) — add the `.cwf-skills/` staging prefix, check coverage per skill link, and
  dedupe on realpath.** Rules and agents are per-file symlinks and are already scanned
  through `.claude/`; adding `.cwf-rules/` / `.cwf-agents/` would only create the
  double-scan FR1.1 forbids. The dedupe is kept anyway (one hash lookup) so FR1.1 holds
  regardless of layout.
  - **Skill-link classification is by the tracked entry, not the working tree**: any
    tracked `.claude/skills/cwf-<name>` with no `/` after the name is a link (git can
    only track a directory-level entry as a symlink or gitlink), so `core.symlinks=false`
    checkouts are covered without a `-l` test.
  - **Coverage is per link, matched by name**: link `cwf-<name>` is covered when a
    scanned path ends `cwf-<name>/SKILL.md`. A link with no covered body goes to
    `@UNSCANNED`, so the loss of one skill body is reported, not only the loss of all.
    In this repository skills are real directories, there are no bare link entries, and
    the check is a no-op.
- **D2 (FR2) — surface: `cwf-manage validate`, as a reported-not-a-violation note.** That
  is where an adopter reads health, and it already carries notes of exactly this class
  (off-set phase files, SECTION_REFS coverage). Not at checkpoint time: that fires every
  phase (noise, NFR5). "Unconfigured" = no value matching the existing validity rule
  (`/\A[0-9]+\z/a`), so absent and malformed are one case. "Highest task" = top-level
  `next_task_num() - 1`; `undef` (no task tree) = no tasks, which errs toward warning —
  acceptable for a warn-only note. The note is computed inside `_validate_tree`, under
  the broken-tree trap (`$CWF::TaskPath::TRAP_BROKEN_TREE`), because `next_task_num`
  exits 65 on a broken tree otherwise.
- **D3 (FR3) — fix the helper, in the `status` trampoline: append `--workflow`
  unconditionally when a task-id is present.** Both aggregators already apply
  `workflow && !no-workflow`, so an explicit `--no-workflow` still wins and a repeated
  `--workflow` is harmless; no second flag parser beside `CWF::Options`. One place covers
  both the v2.0 and v2.1 routes. The skill's no-argument claim ("auto-enables
  --sort=modified --limit=5") is also false; FR3.1 keeps no-argument output unchanged, so
  the **skill text** is corrected for that line, not the helper.
- **D4 (FR4) — `workflow-manager control` names the next skill; skills defer to it.**
  Every phase skill already calls `control` on finishing. Source is
  `CWF::TaskLayout::resolve` + `next_phase`, as `cwf-checkpoint-commit` uses them;
  `control` prints `"/cwf-" . $next->{stem}` directly. No shared helper is lifted for
  the `/cwf-` prefix: `next_phase` already returns the stem, and the copier's
  `name_to_action` is the only other Perl site (two, below the Rule of Three).
  - A skill is named only when the layout's `version` is `2.1`: v2.0 stems (`plan`,
    `design`, …) do not map to skills, so a v2.0 layout takes the "cannot name" line.
  - Each phase skill's next-step text says: use the skill `control` names; if it names
    none, report its line to the user and do not guess a successor.
- **D5 (FR5) — the notice is the final line of a successful run, in both entry points.**
  `install.bash`'s existing last line becomes "restart, then run /cwf-init", printed only
  when `CWF_UPDATE` is unset; `cmd_update` sets `CWF_UPDATE=1` in the laydown's
  environment (beside `CWF_FORCE` etc.) so the installer's line is not printed mid-update
  (where later steps can still fail, and where `/cwf-init` is wrong advice). `cmd_update`
  prints its own notice as its final `log_msg`. Printed unconditionally on success, no
  change-detection (a spurious "restart" after a no-op is harmless; detection is not
  free). **One stated exception to "success only"**: the staging-failure `die_msg`
  ("Updated to …, but staging .cwf/version failed") is reached after the laydown has
  changed skills on disk, so that message carries the restart sentence too. `INSTALL.md`
  update section gains one line.

## System Design
### Component Overview
- **`CWF::Validate::SectionRefs`** (FR1)
  - `_scoped_files`: add pathspecs `.cwf-skills/cwf-*/*.md`, `.cwf-skills/cwf-*.md` and
    `.claude/skills/cwf-*`. Partition: a path ending `.md` → scan list; a path matching
    `\A\.claude/skills/(cwf-[^/]+)\z` → skill-link list; anything else (non-md files
    under a real skill dir) → ignored. Pathspec magic unchanged (no `:(glob)`).
  - `validate`: resolve each scan-list path once with `Cwd::abs_path`; require
    `CWF::Common::path_contained` on it; if unresolvable or not contained →
    `@UNSCANNED`. Skip a realpath already seen (first path seen is the one reported).
    Read the **resolved** path, not `"$git_root/$rel"` (one resolution for the check,
    the dedupe key and the read). After the loop, each skill link with no scanned path
    ending `<link-name>/SKILL.md` → `@UNSCANNED`.
- **`CWF::TaskState`** (FR2): factor the config read out of `_preserve_cutover` into
  `_configured_cutover()` (valid value or undef — the one validity rule); export
  `preserve_cutover_unconfigured()` returning the shipped default when no valid value is
  configured, else undef. `_preserve_cutover` behaviour unchanged.
- **`.cwf/scripts/cwf-manage`** (FR1 message, FR2, FR5)
  - `_validate_tree`: the FR2 note (D2). The SECTION_REFS unscanned note's wording gains
    "outside the repository, or a skill link with no scanned body".
  - `cmd_update`: `CWF_UPDATE => '1'` in the laydown env; final restart `log_msg`;
    restart sentence appended to the staging-failure `die_msg`.
- **`.cwf/scripts/command-helpers/workflow-manager.d/status`** (FR3): append
  `--workflow` when a task-id is present.
- **`.cwf/scripts/command-helpers/workflow-manager.d/control`** (FR4): on `Finished`,
  `TaskLayout::resolve($task_dir, $task_info->{type})`, `next_phase`, print the message
  line (fixed strings; only the stem is interpolated). Action line stays `ask-user`;
  output stays two lines.
- **Phase skills a–i** (FR4): each `**Primary**` next-step line defers to `control` (D4).
  `j` has none.
- **`/cwf-status` skill** (FR3): lines 49–50 match the helper.
- **`scripts/install.bash`, `INSTALL.md`** (FR5).

### Data Flow
- FR4: skill finishes → `workflow-manager control --current-step=<step>` →
  `TaskLayout::resolve(task_dir, type)` → `next_phase(layout, step)` →
  `ask-user` + `Next workflow step: /cwf-<stem>`.
- FR2: `cwf-manage validate` → `_validate_tree` (trapped) →
  `TaskState::preserve_cutover_unconfigured()` and `TaskPath::next_task_num()` → note on
  stderr via `log_msg`.
- FR5 (update): `cmd_update` → target `install.bash` with `CWF_UPDATE=1` (no notice) →
  artefacts, settings, perms, version → final restart `log_msg`.

## Interface Design
### `workflow-manager control` on `Finished` (stdout, two lines)
| condition | line 2 |
|---|---|
| `{name}` and layout version `2.1` | `Next workflow step: /cwf-<stem>` |
| `{last}` | `Task complete: no further workflow phase` |
| `{unknown}` | `Current step is not a phase of this task's type; cannot name the next step` |
| `{undeterminable}`, or a non-2.1 layout | `Phase set could not be determined; cannot name the next step` |

No caller-supplied text (the `--current-step` value, slug, title) is echoed (FR4.2).
Exit status unchanged (0).

### `cwf-manage validate` note (FR2)
`validate: WORKFLOW - the review-evidence preservation gate is OFF for tasks numbered below
<N> (CwF's shipped default; workflow.closure.preserve-cutover-task is unset or invalid). Set
it to <next-task-num> in implementation-guide/cwf-project.json to engage it from your next
task (reported, not a violation)`

### Restart notice (FR5)
- install: `Next: restart Claude Code (or start a new session) so it loads CWF's skills,
  agents and hooks, then run /cwf-init`
- update: `Restart Claude Code (or start a new session) to load the updated skills, agents,
  hooks and rules`

### Data Models
None changed. Single-task `--format=json` gains the existing `workflow_files` array
(additive; same shape `--workflow` already produces). In-repo JSON callers either pass
`--workflow` already (`plan-review.md` 0d) or only check well-formedness
(`t/versionrouter.t`).

## Constraints
- Hashed files edited (`SectionRefs.pm`, `TaskState.pm`, `cwf-manage`, `control`,
  `status`): re-register per `hash-updates.md`; restore recorded modes.
  `scripts/install.bash` and SKILL.md files are not in the manifest.
- Skill text changes are session-cached; tested via the helpers they defer to.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ concerns? Yes — five small, independent fixes.
- [ ] **Risk**: High-risk components needing isolation? No.
- [x] **Independence**: Separable? Yes.

Kept as one task, as in `a-`/`b-`.

## Validation
- [x] Design review completed (plan review below)
- [ ] Owner review of plans before exec (owner's instruction)
- [x] Integration points verified against code on `7eff1a89`: `next_phase` accepts a
      stem without `.md` (`$PHASE_NAME_RE` makes `.md` optional); `control` already gets
      `type` from `resolve_arg`'s task record; `resolve` reports `version`; skills and
      `install.bash` are not in the hash manifest

## Plan Review — design

Plan revision reviewed: `93e320416c1fbbff442724f2123e92a0bb8318aa`
Run key: `93e320416c1f-1791112394`

### Security Review

**State**: findings

Summary: the repository-boundary check and the read of each scanned file resolve the path separately, so a swapped symlink could get past the check; reading the already-resolved path closes it at no cost

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/plan-reviews/design/93e320416c1f-1791112394/security.md`

### Best-Practice Review

**State**: no findings

Summary: design follows the applicable Claude Code skill-design and Perl practices; moving next-step naming into a script is the recommended pattern

### Improvements Review

**State**: findings

Summary: lifting the /cwf- prefix into a new shared WorkflowFiles function edits two extra hashed files for a one-line concatenation next_phase's stem already supports; the citation check's "no skill body scanned" detection could be one test on the scan list instead of a new pathspec, a partition and symlink tests

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/plan-reviews/design/93e320416c1f-1791112394/improvements.md`

### Robustness Review

**State**: findings

Summary: the skill-coverage check passes when some skill bodies go unscanned; the link test depends on how the checkout stores symlinks; the installer's restart line is printed mid-update even when the update then fails; next-step output can name nonexistent skills for v2.0 tasks; phase skills are not told what to do when no next skill is named

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/plan-reviews/design/93e320416c1f-1791112394/robustness.md`

### Misalignment Review

**State**: findings

Summary: status trampoline would add a raw-argv flag scan beside CWF::Options when the aggregators' existing no-workflow-wins rule makes an unconditional --workflow append enough; install.bash is listed as possibly hashed but is not in the manifest

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/plan-reviews/design/93e320416c1f-1791112394/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Design followed. One addition: the note handles an unreadable or failed task-root scan (TC-2.11/2.12).

## Lessons Learned
Reading through `read_regular` closed the check-then-read window the design review raised.
