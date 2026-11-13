# Settle phase vs workflow step terminology - Implementation Plan
**Task**: 306 (chore)

## Task Reference
- **Tracker ID**: internal-306
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/306-settle-phase-vs-workflow-step-terminology
- **Template Version**: 2.2
- **Review Anchor**: add605ff78ca25e227ccfbdc5759394d6dbf858d
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Carry out [b-requirements-plan.md](b-requirements-plan.md) FR1–FR13 (a chore has no c-, so the
few design choices are made and justified here). Binding restatements:
- **`implementation-guide/` task history, `BACKLOG.md` and `CHANGELOG.md` history are not
  rewritten** (b- Constraints). The one file under `implementation-guide/` this task edits
  is this repo's own `implementation-guide/cwf-project.json` (config, not history).
- **Old names keep working and warn**; aliases go next minor; the doc-path links are
  permanent (b- Owner Decisions 1, 3).
- **No public name beyond FR4's table** without the owner (b- Constraints).
- **Never recompute a hash to clear validate**; each recorded edited file is refreshed in
  the same commit as its edit (`hash-updates.md` § How).

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Decisions made here (no c- phase)
- **D1 — The grouping term is "phase group"** (FR1): a named set of phases that share one
  resolved alignment and best-practice set. Groups: `plan` (`requirements-plan`,
  `design-plan`, `implementation-plan`), `implementation-exec`, `testing-exec`. Not
  "family" (the review family), not "stage" (FR2 gives that to the rollout template).
- **D2 — FR13's single definition: derived stems, one pairing table.**
  - **The pairing tables move down.** `%PLAN_SHAPED` (b→requirements, c→design,
    d→implementation, "the one statement of that pairing") and `%ROUND_LETTER` move from
    `CWF::TaskState` (~1128–1134) into `CWF::WorkflowFiles` as private `my` lexicals.
    No variable is exported: `WorkflowFiles` exports copy-returning accessors,
    `plan_type_of_letter($letter)` and `round_table()` (the existing `_round_table`
    deep-copy shape), and `TaskState` reads through them. Safe direction: `TaskState`
    already uses `WorkflowFiles`, never the reverse. The `_round_table` contract test
    pins the accessor.
  - **The new subs live in `CWF::TaskLayout`**, beside `phase_names_union`, because they
    need `WorkflowFiles::V21` and `TaskLayout`'s own letter mapping, and
    `TaskLayout.pm` ~159–165 records that this derivation cannot sit in `WorkflowFiles`
    (circular import):
    - `known_phase_stems()` — **derived**: `phase_stem_of` over the V2.1 per-type phase
      sets, each checked against `\A[a-z]+(?:-[a-z]+)*\z`; no literal list. It **fails
      closed itself**, in the shape of its sibling `phase_names_union`: an **arrayref** of
      stems on success, `(undef, $reason)` when any supported type's set is undetermined
      (`V21::phase_set` never dies; it returns `determined => 0`), never a shrunken or
      flat list. Every caller unpacks `my ($stems, $why) = known_phase_stems();` and
      refuses with a usage error naming `$why` before any membership test. Its callers
      are only the allowlists that need the full set: both resolvers (FR6 globs), the
      changeset helper and classify. A test pins the result to the ten stems; another
      makes one type's set undetermined and asserts the refusal, with the reason in the
      message and the reason text not accepted as a stem.
    - `phase_group_of($stem)` — **pure**, over the `WorkflowFiles` accessors, no pool
      read: `plan` for `<type>-plan` with `<type>` a plan type, the stem itself for an
      exec round stem, else undef (an ordinary not-found).
    - `review_token_of($stem)` — **pure**, same tables: `<type>` for a plan-group stem,
      the stem for an exec stem, else undef. Its inverse `round_stem_of` is equally pure.
      This pair is the one statement of the `<type>-plan` rule. A test ties its image to
      the plan types and to `%RUN_MARKER`'s phase tokens, and pins the round-limit set
      as a subset of `known_phase_stems()`.
    - `resolve_phase_selector($value, $task_dir)` — FR6: group name, stem, letter
      (through the task's layout; refused when undetermined) or `*`/`?` glob, returning
      `(group)` or `(undef, $reason)`. The glob is matched by splitting on `*`/`?`,
      `quotemeta` on every literal piece and joining with `.*` / `.`, anchored `\A…\z`,
      against `known_phase_stems()` only. No other metacharacter has meaning.
  - **`%RUN_MARKER` in `CWF::Common` stays**: it lists review-family **tokens**
    (`requirements`, `implementation-exec`, …), the run-marker vocabulary, not stems or
    phase groups, and `Common` cannot load `TaskLayout`. It is therefore not a copy under
    FR13's grep; the test above keeps it in step with `review_token_of`.
  - `%WF_STEP` (changeset helper) and `%PHASE` (both resolvers) are deleted for these
    subs.
  - **The existing round helpers call these subs, not a parse of their own**: in
    `TaskState.pm`, `step_round` → `stem_round` takes its token from `review_token_of`
    (replacing its own `\A([a-z]+)-plan\z`); `_round_limit_steps` → `_round_limit_stems`
    is `('review', map { round_stem_of($_) } <round_table() tokens>)`, computed from the
    tables with no pool read, so round limits gain no new failure path;
    `round_step_of` → `round_stem_of` is the pure inverse of `review_token_of`. `TaskState` already loads `CWF::TaskLayout` (line 16). The existing
    round-limit and `_round_table` tests pin the results.
- **D3 — One alias helper, `CWF::Common::resolve_renamed_flag`** (five surfaces, so past
  the rule of three; NFR3 "one place per surface"): given the parsed old and new values,
  the two flag names and the program name, it returns `($value, $name_used)`, warns once on
  stderr when the old name was used ("`--wf-step` is renamed `--phase-stem`; use the new
  name"), and refuses a both-given conflict as a usage error naming both. Each caller then
  runs its allowlist on the returned value before any filesystem use (FR5), choosing the
  set by `$name_used` where the old and new flags take different kinds of value
  (classify). Argument matches are anchored `\A--name=(.+)\z`, never `^…$`; a helper
  that accepts the two-argument `--name <value>` form today keeps it for the old name and
  accepts it for the new one (classify: `--phase X` / `--phase=X` and
  `--phase-stem X` / `--phase-stem=X`). The removal
  next minor deletes the helper's callers' old-name lines.
- **D4 — One config resolver, `CWF::Versioning::phase_config($cfg)`** (FR7), returning
  `($merged, \%source_of_leaf, \@shape_problems)`: each key's shape checked first
  (non-object key or block contributes nothing and is listed), then a per-leaf merge with
  `phase_config` winning. `phase_setting` (renamed from `wf_step_setting`),
  `CWF::TaskState::round_limit` and `CWF::Validate::Config` all use it.
  `round_limit` checks `max_review_rounds` in every block of **both** keys before the
  merge (today's every-block rule), then looks up per-phase → `review` → default on the
  merged value, with `source` naming the key the winning leaf came from. Only validate
  warns (Owner Decision 4).
- **D5 — Compatibility links**: `git mv` the docs, then two relative same-directory
  symlinks, `.cwf/docs/workflow/workflow-steps -> phases` and
  `.cwf/docs/workflow/workflow-steps.md -> phases.md`. Both install methods already carry
  links as links (`git read-tree`; `cp -r`, as for the 41 template-pool links, checked by
  `t/install-bash-reinstall.t` TC-6). `CWF::Validate::Templates` gains a constant
  `%COMPAT_LINKS` and a check reusing its `classify_entry` lstat/readlink shape.
- **D6 — Output fields**: `CWF::TaskContextInference` returns `phase` / `phases` keys;
  `format_output` prints `phase:` then `workflow_step:` (and `phases:` / `workflow_steps:`)
  with the same value; the verbose label becomes `Phase:`. The hook and
  `CWF::PlanningGuard` read `$ctx->{phase}` in the same commit.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/WorkflowFiles.pm` — receives `%PLAN_SHAPED` / `%ROUND_LETTER` (D2).
- `.cwf/lib/CWF/TaskLayout.pm` — D2 subs (FR6, FR13).
- `.cwf/lib/CWF/ReportPreserve.pm` — its `round_step_of` call (~290) → `round_stem_of`.
- `.cwf/lib/CWF/Common.pm` — D3 `resolve_renamed_flag`.
- `.cwf/lib/CWF/Versioning.pm` — D4 `phase_config`; `wf_step_setting` → `phase_setting`.
- `.cwf/lib/CWF/TaskState.pm` — `round_limit` through D4; `round_step_of` →
  `round_stem_of`, `_round_limit_steps` → `_round_limit_stems`; its internal
  `security-review-changeset --wf-step` call → `--phase-stem` (~3318).
- `.cwf/lib/CWF/Validate/Config.pm` — `_validate_wf_step_config_block` →
  `_validate_phase_config_blocks` via D4: shape problems under either key, invalid leaves,
  the old-key deprecation warning naming `phase_config`, and the both-keys warning.
- `.cwf/lib/CWF/Validate/Templates.pm` — D5 link check (FR9).
- `.cwf/lib/CWF/TaskContextInference.pm` — D6; `_infer_workflow_step` → `_infer_phase`;
  POD output description (fields, line counts) (FR3, FR8).
- `.cwf/lib/CWF/PlanningGuard.pm`, `.cwf/scripts/hooks/pretooluse-planning-write-guard` —
  read `phase` (FR3).
- `.cwf/scripts/command-helpers/security-review-changeset` — `--phase-stem`, alias
  `--wf-step`; `%WF_STEP` → `known_phase_stems()`; its import of `step_round`
  follows the `TaskState.pm` rename to `stem_round`; `resolve_wf_step_file` →
  `resolve_phase_file`; help text.
- `.cwf/scripts/command-helpers/alignment-resolve`, `best-practice-resolve` —
  `--phase-stem` / `--phase-glob`, alias `--phase`; `%PHASE` → D2; output filename from
  the resolved group (FR6).
- `.cwf/scripts/command-helpers/security-review-classify` — `--phase-stem`, alias
  `--phase`. Order: D3 → if `--phase-stem`, the value must be in `known_phase_stems()`
  with a defined `review_token_of` (else usage error, exit 1, value not echoed) and is
  mapped to its token; if `--phase`, the value must be in `review_token_of`'s image (else
  the same refusal) → the existing `\A[a-z-]+\z` check runs on the **final token** →
  only then the `$dir/…-$token.out` paths are built. `--phase-stem=requirements` is
  refused. The `--dir`/`--phase` "given together" check (~160) runs on the D3-resolved
  value, so `--dir D --phase-stem S` pairs.
- `.cwf/scripts/command-helpers/workflow-manager.d/control` — `--current-phase`, alias
  `--current-step`; new allowlist from `CWF::TaskLayout::phase_names_union` (`.md`
  stripped), exit 1 without echo; exit 3 kept for a valid name with no file (FR5).
- `.cwf/scripts/command-helpers/task-context-inference` — header example.
- Docs rename: `.cwf/docs/workflow/workflow-steps/` (11 files) → `phases/`,
  `workflow-steps.md` → `phases.md`, plus the two links (FR4, FR9).

### Supporting Changes
- Callers converted to the new forms (FR4), from the caller census
  (`<scratch>/task-306/callers.txt`): 10 skills (`--current-phase`, `phases/` paths), the
  exec skills (`--phase-stem`, resolver and classify flags), `.cwf/docs/skills/`
  (`plan-review.md`, `security-review.md`, `best-practice-review.md`,
  `alignment-review.md`, `checkpoint-commit.md`, `workflow-preamble.md`),
  `.cwf/docs/context/state-tracking.md`, `.cwf/docs/abstractions/wf-phase.md`,
  `.cwf/docs/conventions/standing-requirements.md`, and the 52 templates
  (`workflow-steps.md#status-values` → `phases.md#status-values`).
- Prose and identifier conversion by sense (FR2, FR3) over the 136-file census
  (`<scratch>/task-306/census-files.txt`), including `.claude/agents/` (5),
  `CLAUDE.md`, `CWF-PROJECT-SPEC.md`, `version.yml`, `docs/conventions/` (2).
- Headings (FR2): `task-type-inference.md` `## Step Semantics` → `## Phase Semantics`,
  `## Always-Required Steps` → `## Always-Required Phases`; `workflow-overview.md`
  `## Ten Workflow Steps (v2.1)` → `## Ten Phases (v2.1)`; pin in
  `t/task-type-inference-rubric.t:131`. Rollout template `### Phase 1: Limited Release`
  → `### Stage 1: Limited Release` (and its siblings).
- `.cwf/docs/glossary.md` — `## phase group` (D1); `--phase-stem` / `--phase-glob` value
  domains under `## phase stem`; `## skill` and any other "workflow step(s)"/"step
  file(s)" entry converted (FR1).
- `.cwf/docs/workflow/versioning-standard.md` § Configuration — `phase_config`, old key
  deprecated.
- `docs/conventions/design-alignment.md` §2, §4 — FR10 amendment.
- `implementation-guide/cwf-project.json` — this repo's config moves to `phase_config`.
- `BACKLOG.md` — FR12 entry, through `backlog-manager`.
- `.cwf/security/script-hashes.json` — refresh each recorded edited file; record
  `phases/*.md` and `phases.md` under their new paths (NFR4).
- Tests: see e-; existing pins of old strings in the 17 census `t/` files are updated,
  never disabled (NFR3).

- **Deletes**: wf_step_setting, _infer_workflow_step, _validate_wf_step_config_block, resolve_wf_step_file, round_step_of, _round_limit_steps, step_round

## Implementation Steps
Every step ends green: `prove -rQ t/` and `cwf-manage validate`, with
`script-hashes.json` refreshed for each recorded file the step edited, in that step's
commit (`hash-updates.md` § How). A step that renames or deletes a symbol greps `.cwf/`,
`t/`, `.claude/` and `scripts/` for every old name before it is done, not only the census
list.

### Step 1: Shared definitions (FR13, FR6, D2, D3)
- [ ] Tests first: `known_phase_stems` (pinned to the ten), `phase_group_of`,
      `review_token_of` (tied to `%PLAN_SHAPED` and `%RUN_MARKER`),
      `resolve_phase_selector` (every FR6 AC case), `resolve_renamed_flag`.
- [ ] Move `%PLAN_SHAPED` / `%ROUND_LETTER` into `CWF::WorkflowFiles` behind accessors;
      subs in `CWF::TaskLayout`; rewrite `stem_round`, `_round_limit_stems`,
      `round_stem_of` onto them; helper in `CWF::Common`.

### Step 2: Flags (FR4, FR5, FR6)
- [ ] `security-review-changeset`, both resolvers, `security-review-classify`,
      `control` (with its new allowlist), each through D3 then its allowlist.
- [ ] In the same commit as each flag change: that helper's usage string, header
      synopsis and error messages name the new flag (and its value domain).
- [ ] Update the callers in skills, docs and `TaskState.pm`; rename `round_step_of` /
      `_round_limit_steps` with their `ReportPreserve.pm` caller.

### Step 3: Config (FR7, D4)
- [ ] `phase_config` resolver; `phase_setting`, `round_limit`, `Validate::Config` on it.
- [ ] This repo's `cwf-project.json` → `phase_config`; versioning-standard docs.

### Step 4: Output fields and hook (FR3, FR8, D6)
- [ ] TCI keys and dual fields; hook and `PlanningGuard` in the same commit; POD.

### Step 5: Doc rename and links (FR9, D5)
- [ ] `git mv`, two symlinks, `CWF::Validate::Templates` check; templates and callers to
      `phases`; record the renamed docs in `script-hashes.json`.

### Step 6: Prose, identifiers, glossary, conventions (FR1, FR2, FR3, FR10)
- [ ] Convert by sense over the census list; named headings and their pin; glossary;
      design-alignment §2/§4.

### Step 7: Completion (FR11, FR12, NFR4, NFR5)
- [ ] FR12 backlog entry.
- [ ] Check only: no recorded file left unrefreshed, `cwf-manage validate` clean,
      `prove -rQ t/` green; FR11 census classified (recorded in g-).

## Code Changes
### Before (`security-review-changeset`)
```perl
if    ($arg =~ /^--wf-step=(.+)$/)   { $opt{wf_step} = $1 }
...
unless (defined $opt{wf_step} && $WF_STEP{$opt{wf_step}}) {
```

### After
```perl
if    ($arg =~ /\A--phase-stem=(.+)\z/) { $opt{phase_stem} = $1 }
elsif ($arg =~ /\A--wf-step=(.+)\z/)    { $opt{old_wf_step} = $1 }   # alias, removed next minor
...
my ($stem) = resolve_renamed_flag(prog => $PROG, new => '--phase-stem', old => '--wf-step',
                                  new_value => $opt{phase_stem}, old_value => $opt{old_wf_step});
my ($stems, $why) = known_phase_stems();
usage_error("cannot list the phases ($why)") unless $stems;   # before any membership test
unless (defined $stem && grep { $_ eq $stem } @$stems) {
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Decomposition Check
Same two signals as a-/b- (complexity, independence); the owner kept one task
(2026-11-12). The steps above are ordered so each lands green on its own.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Review: implementation

Run key: `e162eba901c1-1794499946`

### Improvements Review

**State**: findings

Summary: the round-limit stem list now goes through the template-pool stem derivation, so an unreadable pool silently shrinks it and rejects valid per-phase round settings; derive it from the pairing tables instead

Report: `implementation-guide/306-chore-settle-phase-vs-workflow-step-terminology/plan-reviews/implementation/e162eba901c1-1794499946/improvements.md`

### Misalignment Review

**State**: findings

Summary: the known-stems function signals failure as an undef-plus-reason pair while its callers consume it as a flat stem list, so an unreadable template set still shrinks the round-limit stem list instead of refusing; return an arrayref like the sibling union function

Report: `implementation-guide/306-chore-settle-phase-vs-workflow-step-terminology/plan-reviews/implementation/e162eba901c1-1794499946/misalignment.md`

### Robustness Review

**State**: findings

Summary: when the derived stem list fails, callers that read it as a plain list drop the failure silently, so the round-limit stem list shrinks to just 'review' and per-phase round limits are rejected or ignored without an error

Report: `implementation-guide/306-chore-settle-phase-vs-workflow-step-terminology/plan-reviews/implementation/e162eba901c1-1794499946/robustness.md`

### Security Review

**State**: findings

Summary: the planned stem allowlist check reads the derived stem list in list context, so its failure return (undef plus a reason string) is matched as if it were stems; return an array ref and check the failure first

Report: `implementation-guide/306-chore-settle-phase-vs-workflow-step-terminology/plan-reviews/implementation/e162eba901c1-1794499946/security.md`

### Best-Practice Review

**State**: findings

Summary: the derived known-stems function signals an unreadable template set by returning undef plus a reason inside its normal list result, which the plan's own flag-check example ignores; a failure should throw rather than be a sentinel each caller must remember to check

Report: `implementation-guide/306-chore-settle-phase-vs-workflow-step-terminology/plan-reviews/implementation/e162eba901c1-1794499946/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
