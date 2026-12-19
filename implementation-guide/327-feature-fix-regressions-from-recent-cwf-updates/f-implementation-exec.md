# Fix regressions from recent CwF updates - Implementation Execution
**Task**: 327 (feature)

## Task Reference
- **Tracker ID**: internal-327
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/327-fix-regressions-from-recent-cwf-updates
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Baseline
- **Actual**: the baseline run overlapped the first edits, so its failures (hash
  mismatches on edited files) are this task's, not the baseline's. `cwf-manage validate`
  was OK at `d313a891`.

### Step 2–3: Tests and core implementation (D7 → D5 → D3 → D4 → D1 → D2)
- **D7**: `CWF::TaskLayout::checkpoint_subject` / `checkpoint_stem`; used by
  `cwf-checkpoint-commit`, `ActiveHours::parse_boundaries` (legacy retro form kept
  local) and `task-workflow delete`.
- **D5**: `CWF::Seal::phase_closed($task, $letter)` as planned. Smoke run on this repo:
  327's a–e closed by their checkpoint commits, f–j not; 326's phases all closed by its
  squash `ed6d6073`.
- **D3**: `cwf-checkpoint-commit` refuses an already-closed phase (exit 4, "is already
  closed by <sha7>") before `privacy_fix`; commits with `--allow-empty`.
- **D4**: `control` runs `phase_closed` for a Finished phase; closed → `continue` /
  `Next phase:` (no-successor lines stay `ask-user`); not closed → `continue` / "commit
  the phase (cwf-checkpoint-commit)"; a failure → `ask-user`.
- **D1**: g- at the limit: any `applied` flag → owner `flags` "<lens>-<n> is flagged
  applied in g-; no later phase reviews the fix"; `closed_under_old_rule` (validate)
  keeps the security-only rule. `owner_question`'s agent-close line names the next-phase
  route.
- **D2**: `--measure` reads the f- seals on the passing exec walk; the start is derived
  only when an f- seal exists, so an unsealed task keeps the Review Anchor path.
- **FR4b**: cutover block, export and POD reference deleted from TaskState.pm; the gate
  note loop and its `use CWF::TaskState` deleted from `cwf-manage`.
- **Tests**: new `t/phase-closed.t` (D7 round trip; D5 cases incl. hand-made first
  commit, g- subject with no own seal, waiver alone, newer own seal, side branch,
  squashed, v2.1); `t/retrospective-round.t` (D1 g- cases); `t/workflow-manager-control.t`
  (D4, and every Finished case now commits the phase first); `t/taskstack-end.t` (D3
  empty close and second-close refusal); `t/exec-size.t` (D2 window from seals);
  FR4c in `t/cwf-manage-section-refs-guard.t`; cutover fixtures removed.

### Step 4: Documentation
- FR1 texts: glossary (round limit, agent close, security finding),
  checkpoint-commit.md, plan-review.md (step 7, weighing), wf-phase.md, the five
  reviewed-phase skills. FR4a: security-review.md § "The vintage rule".
- D6: a third bullet in `.claude/rules/cwf-owner-questions.md`.
- Hashes refreshed in `script-hashes.json`, and the rules file's entry in
  `.cwf/install-manifest.json` (and that file's own hash).
- FR6: five items retired under Task 327.

### Deviations
- **D5 counts passing own seals only**: a failing seal (e.g. unsigned under required
  signing) cannot make a hand-made subject close a phase.
- **D6 is a bullet, not a paragraph**: `t/owner-question-rule.t` caps the rules file at
  15 lines; the two existing bullets were joined onto single lines to make room, wording
  unchanged.
- **D2 derives the start only with an f- seal present**: `task_context` with the start
  derived refuses on a task with no previous squash, which would have turned the
  existing Review Anchor cases into exit 1.
- **The install manifest** holds a second hash of the rules file; not in d-'s list.
- **`task-workflow-delete-merged.t`** got no new case: the legacy-retrospective subject
  is covered by `checkpoint_stem`'s unit test, which `delete` now calls.
- **`t/taskstack-end.t` C8** rewords C7's checkpoint commit first: re-closing a closed
  phase is now refused.
- **Size**: production lines added (raw `--numstat` over `.cwf/lib` and
  `.cwf/scripts`, comments included) are 163, deleted 146, against NFR3's 80 and d-'s
  estimate of 65. g- measures it with `cwf-exec-size`.

### Round 1 fixes (run key `ed6d60732bad-1797688836`)
- **security-1 / robustness-1**: the squash arm (`_closed_by_squash`) also needs the
  origin's `j-retrospective.md` to read Finished, so a hand-made `Task N: <title>` first
  commit of a task in progress no longer reads as a squash.
- **security-2**: `control` runs the round checks for a closed phase too; only a settled
  agent close is not repeated. A hand-made checkpoint subject over an own seal with an
  open finding now gets the finding route, not `Next phase:`.
- **robustness-2**: `cwf-checkpoint-commit` exits 1 when HEAD's subject is not the
  checkpoint subject (a rewriting hook), instead of looping through `control`.
- **misalignment-1/2**: "the next reviewed phase" in every agent-close text; the
  glossary `flag` entry and the recorder's POD state the D1 g- rule.
- **misalignment-3 / improvements-1**: `phase_closed($task, $file)` takes the phase file
  name its callers hold; no directory listing.
- **misalignment-4**: the exec-size error keeps the refusal's route.
- **misalignment-5 / improvements-4**: the vintage section is gone; the dead
  `_lens_corroborated` reference is fixed.
- **improvements-5**: "Preserved-evidence gate: replace the task-number cutover with a
  CwF version stamp" retired under 327 as moot.
- **best-practice-1**: tests for the failure paths (`control` `ask-user`,
  checkpoint-commit exit 4, `--measure` exit 1) and the rewriting hook.
- **best-practice-2/3/4**: POD for `closed_under_old_rule`; the `//` form in
  `parse_boundaries`; `_closed_by_squash` named.
- Declined: improvements-2 (find_squash adds a second log walk), improvements-6
  (FR1 chose agreement over consolidation).

### Round 2 fixes (run key `aade6e6a16c4-1797689810`; security and privacy clean)
- `_closed_by_squash` reads the retrospective's status with `status_of_lines` (the
  shared at-commit reader: section-scoped, CRLF-safe) and states its rejections with
  `List::Util::any`.
- `cwf-checkpoint-commit` builds the subject once; its post-commit check reads git's
  exit code, runs after the message-file cleanup, and prints a route.
- `parse_boundaries`: `//=` then a stand-alone `next unless`.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed (deviations above)
- [x] No planned work deferred without user approval

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

### Round 3 (run key `a00efac3b824-1797690266`; security, robustness, privacy clean)
Agent close at the round limit. Three minor findings flagged applied, made as g-'s work:
the subject read-back uses `CWF::Common::git_failed`; `_closed_by_squash` gets a local
`require CWF::TaskState`.

## Actual Results
All of d-'s steps done; FR1–FR6 implemented with tests; `prove -rQ -j16 t/` passes and
`cwf-manage validate` is clean. Three review rounds; f- closed by agent close.

## Lessons Learned
Rounds 2 and 3 each found small robustness gaps in the new subject read-back and squash
detection; checking a helper's own failure path before the round would have saved one.
