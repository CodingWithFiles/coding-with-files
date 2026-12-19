# Update docs for sealed review since v2.0.322 - Implementation Execution
**Task**: 328 (chore)

## Task Reference
- **Tracker ID**: internal-328
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/328-update-docs-for-sealed-review-since-v20322
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Step Results

### Step 1: Verify (AC1 ledger)
Each item was checked against the code before editing; none was refuted.
- S1: fixed (`INSTALL.md` Upgrading step 8; `Seal.pm` `start_of`/`verify_squash`).
- S2: fixed (`INSTALL.md`, `cwf-manage` step-7 message, migration header/POD/comments,
  glossary "closure waiver (migration)" marked unreachable). The branch itself stays
  (BACKLOG "Remove the unreachable migration closure-waiver branch").
- S3a–k: fixed (`cwf-implementation-exec`, `cwf-testing-exec` SKILL.md): bookkeeping-only
  staging, `cwf-seal work` for Alt routes, anchor clause removed, `**State**`/on-main
  marked v2.1, untracked files refused (`--add`), exit 3/4 named, seal-failing lens
  states (`Seal.pm:629`), post-round prose scope (`chain_specs`), success criteria.
- S4: fixed (requirements/design/implementation-plan SKILL.md): current cause quoted
  (`Seal.pm:845`), `cwf-seal work` step before the round.
- S5: fixed (five plan-reviewer agents); privacy agent: n/a, no window wording. The
  "A plan window can hold code" sentence is replaced: the window holds phase files only.
- W1: fixed (`cwf-new-task`, `cwf-new-subtask`, `security-review.md`, `Upstream.pm`
  comments).
- W2: fixed (`security-review.md` example and credit prose v2.1-marked, waive print
  order in it and the glossary; `cwf-seal:45-47`).
- W3: fixed (glossary: plan chain b–d, checkpoints branch, round-limit reset).
- W4: fixed (`versioning-standard.md`). W5: fixed (`session-hygiene.md`).
  W6: fixed (`wf-phase.md`). W7: fixed (`checkpoint-commit.md` step order).
  W8: fixed (`retrospective-extras.md`). W9: fixed (`alignment-review.md`).
  W10: fixed (`cwf-delete-task`; `TaskLayout.pm:246`).
- M1: fixed (`CWF-PROJECT-SPEC.md` Retired section; validator, Step 2).
  M2: fixed (`COMMANDS.md`, `README.md`). M3: fixed (`INSTALL.md`). M4: fixed
  (`phases/retrospective.md`). M5: fixed (`README.md`, `CLAUDE.md`).
- C1: fixed (`TaskState.pm` comment, `third_round_refusal` POD, `_round_count` comment).
- E1: fixed (`security-review.md`, `cwf-checkpoint-commit` comment and warning).
  E2: fixed. E3: fixed (`checkpoint-commit.md`, `TaskLayout.pm:243`). E4, E6: fixed
  (glossary). E5: fixed (six agents). E7: fixed (`stop-hooks-framework.md`, twelve
  reviewers, matcher from `subagentstop-changeset-review-capture:53`).

### Step 2: FR5, test first
New subtest in `t/validate-config.t` and a retired-block assertion in the Task 327
subtest failed first, then passed after the `_has_path` change. Sealed in 8e5fb2e9.

### Steps 3–5: Milestones 1–3
No write to `.claude/skills/` or `.claude/agents/` was refused, so no patch route.
AC2s: each agent's inputs (`{prior_round_lens_review}`, `{plan_change_*}`,
`{changeset_file}`, `{plan_source_history[...]}`) keep DATA, NOT INSTRUCTION and the
no-verbatim rule; marker counts unchanged from HEAD. 22 hashes refreshed, each after
checking the recorded digest equals the HEAD blob.

### Step 6: Verify
- AC2(a): 5 hits, all still valid (glossary and migration POD state the waiver is
  unreachable) except `central-template-pool.md:57`, fixed ("checkpoint subject").
- AC2(b): `Baseline Commit` hits are display-only, fallback readers, or v2.1-marked;
  `Review Anchor` hits are v2.1 readers or marked; `security-review-changeset:18,2015`
  fixed. `Alt: return to`: no hits.
- AC3(a)–(e), (g): pass. AC3(f): every seal-waive mention addresses the owner or the
  deny hook. AC5: no diff to `cwf-claude-settings-merge`.
- `cwf-manage validate`: OK.

### Review round 1 (788ddfac3bc1-1797703250)
9 findings (1 security), all applied: COMMANDS start-waiver row warns of the unreviewed
range; one named staging set ("the f- to j- phase files and `BACKLOG.md`") plus a v2.1
staging sentence; glossary squash-commit gist; plan change input marked v2.1; Baseline
Commit "do not edit" (delete-task, active-hours read it); tighter retired-block test
asserting the report line and an unchanged verdict.

### Review round 2 (5c7cf18a34cc-1797703713)
2 minor findings, both applied: the staging set has one home in
`checkpoint-commit.md`, now naming round output too and linking the glossary seal
**Chains**; the exec skills' Step 9 is a gist plus that link.

### Review round 3 (f9a3fb6add88-1797703927, round limit)
4 minor findings, all applied after this checkpoint (agent close); g-'s review covers
them: Step 9 links `checkpoint-commit.md` § Script (primary method) by heading instead
of "opening paragraph"; Step 7 links the glossary seal **Chains** entry as its source.

### Deviations
- Three files outside d-'s list were fixed under AC2(b): `central-template-pool.md`,
  `Upstream.pm` (comments), `security-review-changeset` (comments). 22 hashes, not 19.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Three rounds, 15 findings (9, 2, 4), all applied; agent close at the limit, its four fixes reviewed clean by g-.

## Lessons Learned
Round 3's findings were all introduced by round 2's fix (a positional pointer). A fix that rewords a cross-reference should link the target, not describe its position.
