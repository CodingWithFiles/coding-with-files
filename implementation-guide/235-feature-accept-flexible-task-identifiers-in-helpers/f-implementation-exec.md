# Accept flexible task identifiers in helpers - Implementation Execution
**Task**: 235 (feature)

## Task Reference
- **Task ID**: internal-235
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/235-accept-flexible-task-identifiers-in-helpers
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [ ] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [ ] Verify all prerequisites met
- [ ] Execute implementation steps sequentially
- [ ] Update "Actual Results" for each step
- [ ] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

See d-implementation-plan.md for the plan; actual results per step below.

## Actual Results

### Step 1: Tests first (red)
- **Actual**: Added `t/taskpath.t` TIER B (fixture-based, no git — `resolve_any`/`resolve_arg`/`enumerate_tasks` take an explicit `$base_dir`): TC-1…TC-15 covering all four forms, full branch + filesystem path, subtask forms, wrong-tail, near-miss, ambiguous (duplicate slug), non-existent, malformed (input-free reason), zero-enumeration, same-num collision, basename-before-screen, `resolve_arg` single-source/must-agree/missing, list-context contract, and enumeration num+type+slug. Added `validate()` anchoring red-tests (trailing newline + Arabic-Indic digits) to `t/taskpath.t` and the matching `scratch_dir` anchoring test (`TC-14`) to `t/scratch.t`.
- **Deviations**: None material. TC-8 `../etc` reconciliation — see below.

### Step 2: Core resolver (green)
- **Actual**: Added to `CWF::TaskPath`: `enumerate_tasks` (promoted from `CWF::TaskContextInference::_enumerate_all_tasks`, enriching top-level entries with type/slug), `resolve_any` (basename → raw-`..` reject → ASCII/length screen → enumerate → `eq`-match, dedupe by `full_path`), `resolve_arg` (coalesce + must-agree across all supplied sources). Exported all three. Retargeted the two `_enumerate_all_tasks` callers in `TaskContextInference` and removed the private copy (and the now-unused `use File::Spec;`).
- **Deviations**: **Design step 1↔2 ordering refined to honour TC-8.** The design put the `..` check inside the post-basename screen; `basename('../etc')` → `etc`, which would pass. To keep TC-8's `../etc` → "invalid identifier" (and as defence-in-depth — no legitimate form contains `..`), `resolve_any` rejects `..` in the **raw** input *before* basename, then charset/length-screens the reduced atom. Both design properties still hold (long/upper-case paths reduce before the screen; the eq-match is the real guarantee).

### Step 3: Anchoring fixes
- **Actual**: `CWF::TaskPath::validate` and `CWF::Common::scratch_dir` changed `^…$` → `\A…\z` + `/aa`; both now reject a trailing newline and Unicode digits. Added inline safe-by-invariant notes to `resolve_num`/`parse_dirname` (they keep `^…$` because they are fed only enumerated on-disk data).

### Step 4: Migrate helpers
- **Actual**: Migrated the **8 direct-resolver** helpers to route their identifier through `resolve_arg` and derive all downstream values from the resolved hashref: `workflow-manager.d/{gate,control}`, `context-manager.d/hierarchy` (also removed its raw-input echo — FR6), `task-workflow.d/delete` (canonical num flows into the FR6 checkpoint-subject match), `best-practice-resolve` (canonical num names the scratch dir/.out — FR7; graceful task-not-found degradation preserved for bare nums), `plan-mechanical-check` (canonical num for scratch/report), `cwf-checkpoint-commit`, `task-stack` (stores `format_dirname`, not a bare num). Each Options-based helper gained a `--task-num` option; each hand-parser gained `--task-num`/`--task-path` recognition. Each helper preserves its own documented exit codes; failure reasons are the resolver's input-free strings.
- **Deviations / DEFERRAL**: The **version-router trampoline family** (`status-aggregator` + `workflow-manager.d/status`, `context-inheritance` + `context-manager.d/inheritance`, and their `-v2.0`/`-v2.1` targets) was **deferred** to a new Medium backlog task. `CWF::VersionRouter::detect_version` format-detects only a bare-num first argument, so accepting a flexible form there requires canonicalising *before* routing — a coordinated router/trampoline change that materially widens this changeset. The deferred set is read/report helpers; the migrated set covers the <sibling project E>-evidenced failure surfaces (`gate`/`control`) and the AC5 fixture (`best-practice-resolve`). Follow-up: BACKLOG "Extend flexible task identifiers to the version-router trampoline helpers".
- **Out of scope (confirmed, not deferred)**: `cwf-version-{bump,next,tag}` (version calc off a bare int, reject subtasks — no dir resolution), `cwf-set-status` (takes a wf-file path + status), `context-manager.d/version` (takes a dir + filename) — none resolve a task from a CLI identifier, so the inclusion rule excludes them.

### Step 5: Docs, backlog, hashes
- **Actual**: Updated `--help`/option wording in the migrated helpers to describe the accepted forms; no stale "hierarchical number" wording remained (grep clean). Refreshed `.cwf/security/script-hashes.json` sha256 for all 11 modified hashed files (same commit); clamped the 8 executables to recorded perms; `cwf-manage validate: OK`. Annotated the BACKLOG "Unify directory-scan helpers" item (Task 235 consolidated one scanner; item stays open) and confirmed the "Standardise on CWF::Options" Medium item.

### Verification
- `prove -r t/` — **1160 tests, all pass**. Updated `t/subtask-gate.t` TC-19/TC-20 to the new contract: a slug-shaped identifier (`abc`) that matches nothing is now exit 2 (not-found), not exit 1 (malformed); metacharacters/traversal still exit 1 and `/aa` still rejects Unicode digits (never reaches a shell). The pre-existing `cwf-manage-*` / `version-records` failures were hash-drift from the edited files and cleared once hashes were refreshed.
- End-to-end smoke (real repo): `gate --task-path=233-bugfix-…` and `gate --task-num=bugfix/233-…` → exit 0; `hierarchy 234-bugfix-…-hook --format=json` → `task_num 234`; `hierarchy --task-num=233 --task-path=234` → exit 1 "conflicting task identifiers (resolved to 233 and 234)"; `best-practice-resolve --task-path=234-bugfix-…` → wrote to `…/task-234/…` (FR7: canonical num from the dir-name form).

## Changeset Reviews (Step 8 — 5 reviewers, parallel MAP)

### Security Review
**State**: no findings — eq-match only; raw input never reaches shell/path/fs; error messages input-free; two anchoring holes closed. Net security improvement.

### Best-Practice Review
**State**: findings (all advisory). (1) exit code chosen by regex-matching the free-text reason (#179/#180) — **mitigated** with an in-code REASON-TOKEN CONTRACT comment on `resolve_arg` (interface change deferred as scope-inappropriate post-review; strings are stable, single-sourced, tested). (2) unused capture group in re-anchored `validate`/`scratch_dir` (#160) — **fixed** (`(?:…)`). (3) inconsistent `\A…\z` vs `^…$` across migrated arg-parsers (#149/150) — **fixed** (unified to `\A…\z/s`).

### Improvements Review
**State**: findings. (1) `resolve_any` inlined the dirname format instead of reusing `format_dirname` — **fixed** (now calls `format_dirname`, the single source of truth). (2) `enumerate_tasks` duplicates the top-level `*-*-*` scan in `find_siblings`/`find_first_free` — acknowledged, **deferred** (backlog "Unify directory-scan helpers", annotated this task).

### Robustness Review
**State**: no findings — defensively written (bounded/anchored input screen, exact-match, ambiguity surfaced over arbitrary pick, fail-closed gating, fail-safe scratch-name fallback, input-free diagnostics); all eight call sites use the required list context. Only advisory: the exit-code/reason coupling above (mitigated by the contract comment).

### Misalignment Review
**State**: findings (advisory) — same `enumerate_tasks` top-level-scan duplication; documented + backlog-tracked, deliberate deferral. Otherwise strong reuse, conventions honoured.

**Disposition**: no security findings; all lens/best-practice findings either fixed in-changeset or acknowledged/deferred with rationale. Post-review edits (format_dirname reuse, non-capturing groups, anchor consistency, contract comment) re-tested green; hashes re-refreshed; `cwf-manage validate: OK`.

## Blockers Encountered

None. Scope decision (trampoline-family deferral) documented above and surfaced for review.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed (resolver + anchoring + DRY promotion + 8 direct-resolver migrations)
- [x] All success criteria from a-task-plan.md met (four forms, exact-match, `--task-num` synonym, must-agree, no-echo, canonical-num downstream)
- [x] All requirements from b-requirements-plan.md addressed (FR1–FR7; NFRs)
- [x] All design guidance in c-design-plan.md followed (one refinement: raw-`..` pre-check — documented in Step 2)
- [x] Deferred work surfaced for owner review (not silent): the version-router trampoline family
- [x] If work deferred: Follow-up task created and linked (BACKLOG "Extend flexible task identifiers to the version-router trampoline helpers")

**Deferral rationale**: the trampoline family needs a coordinated `detect_version`/trampoline
canonicalisation change (materially wider changeset); the migrated set covers the highest-value
surfaces. Surfaced here + in the backlog for the review gate the user set before exec.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during retrospective*
