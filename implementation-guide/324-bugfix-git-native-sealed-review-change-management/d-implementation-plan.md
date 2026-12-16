# Git-native sealed review change management - Implementation Plan
**Task**: 324 (bugfix)

## Task Reference
- **Tracker ID**: internal-324
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/324-git-native-sealed-review-change-management
- **Template Version**: 2.2
- **Review Anchor**: 9e00714fef664f961f19d3a49c046a25d1f8ff28
- **Reviewers launched**: improvements,misalignment,robustness,security,privacy,best-practice

## Goal
Implement Git-native sealed review change management following the approved design and requirements.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: buys Simple and Efficient (≈4,000 production lines go); holds
  Correct (order and coverage checked by git); spends a little Useful (one owner
  waiver per in-flight phase, b- FR8; one waiver over the deletion slices, below).
- **Expected size**: 4500
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Review of f- (owner's decision, d- kickoff)
f- is ≈250 added and ≈4,000 deleted production edit-lines; this repo's cap is 2,000
(`security.review.max-lines`) and deletions count. The owner chose **review adds,
waive deletes**:
1. **Slice A** — new code, caller switch-over, every edit to code that stays (call
   removals in kept security or privacy code included), tests of switched or kept
   behaviour, the docs, and the owner-applied skill patch (Steps 1–3). Once
   committed, the new code governs; the exec chain has no seals, so f- round 1's
   window is `baseline..HEAD` and covers all of slice A. Fix rounds as usual. Slice D
   starts only once slice A's last round is resolved (`finding_resolution_refusal`
   clean): a waiver tip has nothing to resolve (c- D8).
2. **Slice D** — deletions only (Step 4): one commit, or a few grouped by file, each
   with `prove` green. A kept file may lose only whole subs, hash entries or patterns
   with no remaining caller. An edit that must add a line is a slice A fix with its
   own review round; the checks below then count from that newest review seal
   (`<R-seal>`). Closed by **one owner waiver** (`cwf-seal waive 324 f
   --end=<HEAD>`). Before it the owner runs, in plain git, every command in the
   c- D5 form, `git --no-pager -c core.fsmonitor= diff --no-ext-diff --no-textconv`
   (written `G` below), so no repo-configured driver, filter or pager runs:
   - `G --numstat <R-seal> <end> -- . ':!.cwf/security/script-hashes.json'`: 0 in
     the added column for every path;
   - `G --name-status <R-seal> <end>`: every `D` path is on the Deleted list;
   - `G -U0 <R-seal> <end> -- .cwf/security/script-hashes.json`: removes only the
     `D` paths' entries; adds only `"sha256"` lines of modified paths, or a comma
     change;
   - `G --quiet <R-seal> <end> -- .cwf/scripts/command-helpers/cwf-seal .cwf/lib/CWF/Seal.pm`: unchanged;
   - and reads `G <R-seal> <end>` for each kept file: deletions only.
   The agent's sandboxed `cwf-manage validate` at `<end>` (new hashes match) is
   recorded in f-. After slice D the exec range is empty, so f- closes on the probe.
3. **No settings merge in this task** — the slice A skills patch removes the five
   dead grants (`cwf-record-reviewers`, `cwf-mark-off-record-evidence`, the
   recorder's `--halt`, `--dialog`, `--question`) as data beside the `cwf-seal work`
   entry, reviewed in round 1. The merger does not run; `.claude/settings.json`
   stays out of the waived range. The merger's `%ROUTE_SCOPED_GRANT` change stays,
   for other installs.
4. **Plan waiver** — the last act before f- closes, with HEAD at the slice D waiver
   seal: `cwf-seal waive 324 e --end=<HEAD>`; the owner's pre-waiver check runs
   against that seal. b–e closed under the old code and have no seals. This
   amends c- Constraints, which put it at g-: exec closure runs plan-chain closure
   (c- D9), so f- needs it first. Results are recorded in f- and g- only; a later
   edit to a–e (e.g. at j-) reopens the plan range and needs another plan waiver
   before the squash.

## Files to Modify
Every entry is slice A unless marked. Slice D holds only whole-file deletions and the
removal of whole subs, hash entries or patterns with no remaining caller.

### Primary Changes
- `.cwf/lib/CWF/Seal.pm` (new, ≈200) — pure `parse`, `tip_of`; git layer `records`,
  `closure`, `seal_review`, `seal_waiver`, `level`, `verify` (c- D2–D9).
- `.cwf/scripts/command-helpers/cwf-seal` (new, ≈50) — `work`, `waive`.
- `.cwf/lib/CWF/Common.pm` — from `cwf-checkpoint-commit`: the `--co-developed-by`
  allowlist, the two-call `cwf-privacy-check` run with its exit-code reading (finding
  → 5; broken, signal, unrunnable → 1), and the message temp-file writer. Callers:
  checkpoint, `cwf-seal work`, `seal_review`. The run marker (`%MARKER_ARGS`,
  `run_marker_text`, `parse_run_marker`) drops `masked`/`end`/`head`.
- `.cwf/scripts/command-helpers/cwf-claude-settings-merge` — `%ROUTE_SCOPED_GRANT`
  gains `cwf-seal => [qw(work)]`, so `waive` gets no grant; the recorder's entry is
  deleted in slice D with the helper.
- `.cwf/scripts/command-helpers/security-review-changeset` — window from
  `Seal::tip`; refuses `uncommitted`; writes `# end <sha>`; `probe_measure` drops
  the masked compare and `backlog_differs`/`backlog_flagged_uids`; D1 paths with
  `BACKLOG.md` outside exec work; anchor steps 0–3 and record readers, once
  unreached, deleted in slice D.
- `.cwf/scripts/command-helpers/review-report-preserve`, `.cwf/lib/CWF/ReportPreserve.pm`
  — round file = lens lines + `limit`; no `## Review:` block; re-run regenerates and
  refuses on disagreement; calls `Seal::seal_review`; `masked-absent` refusal goes.
  Preserve takes `--skipped=<lens>:<reason>` (`no-applicable`, `resolve-failed`),
  parsed by `CWF::Common::parse_skipped` (its `skip_admitted` keeps security
  unskippable), refusal class reported, and writes the skip into the round file: the
  phase-file reviewers line it read is gone with `cwf-record-reviewers`. The
  `Common.pm` comment naming `cwf-record-reviewers` as the grammar's user is updated.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — closure via `Seal::closure`;
  `record_review_anchor` and the waiver-cover branch of `privacy_fix` go.
- `.cwf/scripts/command-helpers/cwf-set-status` — closure via `Seal::closure`.
- `.cwf/lib/CWF/TaskState.pm` — `_round_count` counts review seals since the newest
  waiver (passing or not); `finding_resolution_refusal` takes the tip seal's round
  (round file and reports from the seal's commit, resolutions from the tree);
  `previous_round` from the chain; deletions in slice D.
- `.cwf/scripts/command-helpers/checkpoints-branch-manager` — `create` runs exec-chain
  closure (which runs plan-chain closure first); `review_runs_unaccounted` call goes.
- `.cwf/scripts/command-helpers/plan-round-resolve` — v2.2 path from the chain.
- `.cwf/scripts/command-helpers/plan-mechanical-check` — masked hash goes;
  `closure_refusal_explain` call goes.
- `.cwf/scripts/command-helpers/cwf-review-round-discard` — deletes the unsealed round
  directory; discarded-rounds record goes.
- `.cwf/scripts/command-helpers/workflow-manager.d/control` — owner text names
  `cwf-seal waive`.
- `.cwf/lib/CWF/ToolCheck/Plugin/TrustFiles.pm` — one `cwf-seal waive` match is
  added, its message naming the printed `!` route; `$OWNER_ROUTE_RE`,
  `$OWNER_SCRIPT_RE` and their message (for the recorder's `--owner-route`) are
  deleted in slice D with the recorder.
- `.cwf/lib/CWF/IO.pm` — comments naming `OwnerDialog` and the recorder.
- `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` — `closure_refusal` call goes.
- `.cwf/scripts/command-helpers/status-aggregator-v2.1`, `.cwf/lib/CWF/Validate/Workflow.pm`,
  `.cwf/scripts/command-helpers/cwf-history-scrub`, `.cwf/lib/CWF/Privacy.pm`,
  `.cwf/lib/CWF/ArtefactHelpers.pm` — drop disposition, anchor and closure-gate calls.

### Deleted (slice D)
- `.cwf/lib/CWF/OwnerDialog.pm`, `.cwf/scripts/command-helpers/cwf-record-code-review-disposition`,
  `.cwf/scripts/command-helpers/cwf-record-reviewers`,
  `.cwf/scripts/command-helpers/cwf-mark-off-record-evidence`.
- Tests: `t/latest-end.t`, `t/waiver-cover.t`, `t/owner-dialog.t`,
  `t/cwf-record-code-review-disposition.t`, `t/checkpoint-anchor.t`,
  `t/review-runs-unaccounted.t`.
- TaskState clusters G, H (except migration), J (except `finding_resolution_refusal`),
  L, O, P, Q, Q' (c- Existing code), including the reviewers-skipped getter and setter.
- `CWF::Common` record helpers left without callers: `window_prefix_text`,
  `$WINDOW_PREFIX_RE`, `masked_report_ok`.
- **Deletes**: latest_end, waiver_cover, record_deleted_text, anchor_get, anchor_set, review_block_set, _wf_named_keys, review_runs_unaccounted, closure_refusal, closure_refusal_explain, owner_round_record, _plan_round_refusal, review_record_masked_hash, backlog_differs, backlog_flagged_uids, window_prefix_text, masked_report_ok

### Supporting Changes
- Skills (slice A, owner-applied): `.claude/skills/cwf-implementation-exec/SKILL.md`,
  `.claude/skills/cwf-testing-exec/SKILL.md` — `cwf-seal work` replaces
  `cwf-record-reviewers` and the `--halt` recorder. `.claude/` is outside the agent's
  write sandbox: the agent writes
  `<scratch>/task-324/skills.patch`, which also carries, as plain text for
  `.claude/settings.json`, the one `cwf-seal work` allow entry and the removal of the
  five dead grants (Review of f-, item 3). The owner applies it as data (no
  agent-edited code runs) and starts a fresh session so the patched skills load. The
  agent commits the result before f- round 1.
- Docs (slice A): `.cwf/docs/skills/security-review.md`,
  `.cwf/docs/skills/checkpoint-commit.md`, `.cwf/docs/skills/plan-review.md`,
  `.cwf/docs/glossary.md` (c- FR11 map), the FR7e signing doc (levels, residual risks
  incl. the plain-git check before waiving).
- `.cwf/security/script-hashes.json` — in the same commit as each addition, change or
  deletion of a tracked file.
- Tests: new `t/seal.t`, `t/seal-closure.t` (c- D10; cases in e-). Edited in slice A
  (switched or kept behaviour): `t/closure-gate.t`, `t/security-review-changeset.t`,
  `t/task-state.t`, `t/status-aggregator-walker.t`, `t/workflow-manager-control.t`,
  `t/history-scrub.t`, `t/fence-convergence.t`, `t/review-report-preserve.t`,
  `t/plan-round-resolve.t`, `t/limit-decision-agreement.t`, `t/phase-set-consumers.t`,
  `t/plan-mechanical-check.t`, `t/privacy-round.t`, `t/review-round-headings.t`,
  `t/round-limit.t`, `t/v22-rounds.t`, `t/trust-files.t`,
  `t/cwf-claude-settings-merge.t`, `t/run-marker-contract.t`,
  `t/migrate-v21-to-v22.t`, `t/exec-changeset-reviewers.t` (each checked; a hit on the
  word `masked` alone may need no edit). Deleted in slice D, with their code: the
  test files on the Deleted list, and cases that only call a deleted symbol.

## Implementation Steps
### Step 1: `CWF::Seal` pure layer (test first)
- [ ] `t/seal.t` pure cases: chain, superseded, rewrite inside the walk, unknown or
      repeated `CwF-*` trailer, foreign trailer ignored, review seal adding 0 or 2
      round dirs fails, tip = baseline when nothing passes.
- [ ] `parse`, `tip_of` until green.

### Step 2: `CWF::Seal` git layer and `cwf-seal`
- [ ] `t/seal.t` git cases from c- D10 (temporary repos; an ssh test key for the
      required level).
- [ ] `records`, `level`, `verify`, `seal_review` (stage via `ArtefactHelpers::stage`,
      privacy check, hooks live), `seal_waiver` (`commit-tree` + `update-ref` with
      hooks off), `closure` (plan chain first for f/g).
- [ ] Privacy run, message temp file and allowlist moved to `CWF::Common`;
      `cwf-seal work|waive`; TrustFiles; settings-merge route-scoped grant.

### Step 3: Switch callers (slice A ends)
- [ ] `t/seal-closure.t` first (b- FR3 a–f, FR4, FR5, FR8), failing against the
      unswitched callers.
- [ ] Producer, preserve, checkpoint, `cwf-set-status`, `checkpoints-branch-manager`,
      `plan-round-resolve`, `_round_count`, `finding_resolution_refusal`,
      `previous_round`, `cwf-review-round-discard`, control text, and the
      call-removal edits to kept files; edit the tests of switched behaviour.
      `prove -rQ -j16 t/` green with the old code present but unreached.
- [ ] **Stop check**: `git diff --numstat <Baseline> HEAD -- .cwf/lib .cwf/scripts`
      (tests and docs excluded) ≤300 added; over → stop and put it to the owner
      (b- NFR3).
- [ ] Docs per the c- FR11 map; signing doc; `cwf-manage validate` clean.
- [ ] Skill patch written; the owner applies it as data and starts a fresh session;
      the agent commits it.
- [ ] `cwf-seal work 324 f`; f- round 1 (new producer, window `baseline..HEAD`); fix
      rounds until resolved.

### Step 4: Delete (slice D)
- [ ] Entry gate: slice A's last round resolved, and the ≤300-added stop check
      repeated (fix rounds may have added lines).
- [ ] One commit, or a few grouped by file. Rule for each: `grep` across `.cwf/`,
      `.claude/`, `t/` finds no live caller outside the code being deleted (any found
      goes back to slice A for review); the commit adds no line; `prove` passes.
- [ ] **Stop check**: net deleted ≥2,000 (b- NFR3); short → stop and put it to the
      owner.
- [ ] Owner's pre-waiver checks, then the owner's waiver over the slice; f- closes on
      the empty probe after the plan waiver (item 4).
- [ ] Record the NFR3 figures in f-.

## Code Changes
None illustrated: c- D2–D9 specify the behaviour; the tests in e- specify the cases.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Decomposition Check
- Time, people, independence: no. Complexity: one module and its callers. Risk: the
  closure path, isolated by the slice order (switch, review, then delete). No subtasks.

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

Run key: `2335a21f14f7-1797251914`

### Improvements Review

**State**: findings

Summary: preserve's new skipped-lens option needs the existing skipped-lens parser the plan lists for deletion; the after-deletion settings-merge run can go by having the owner-applied skill patch remove the five dead grants directly

Report: `implementation-guide/324-bugfix-git-native-sealed-review-change-management/plan-reviews/implementation/2335a21f14f7-1797251914/improvements.md`

### Misalignment Review

**State**: findings

Summary: preserve's new skipped-lens option needs the existing skip parser that keeps the security lens unskippable, yet the plan deletes that parser as caller-less, inviting a hand-rolled copy without the check

Report: `implementation-guide/324-bugfix-git-native-sealed-review-change-management/plan-reviews/implementation/2335a21f14f7-1797251914/misalignment.md`

### Robustness Review

**State**: findings

Summary: the owner's pre-waiver zero-added-lines and hash-manifest checks cannot pass because kept files' changed hash lines and a JSON trailing comma count as added lines; the post-deletion settings merge is unneeded and runs outside the sandbox before the checks over its own code, when the slice A skill patch could drop the five dead grants as data

Report: `implementation-guide/324-bugfix-git-native-sealed-review-change-management/plan-reviews/implementation/2335a21f14f7-1797251914/robustness.md`

### Security Review

**State**: findings

Summary: the owner's pre-waiver checks drop the design's no-external-diff and no-fsmonitor form and add a patch read that runs repository-configured diff drivers, textconv and pager outside the sandbox; the zero-added and manifest checks always fail because kept files' hash lines change; the owner runs the settings merger with an unchecked waived deletion that could give the agent a blanket grant to the waiver

Report: `implementation-guide/324-bugfix-git-native-sealed-review-change-management/plan-reviews/implementation/2335a21f14f7-1797251914/security.md`

### Privacy Review

**State**: no findings

Summary: implementation plan and its changeset name no person, host, account, private service or internal URL; paths are repo-relative or a scratch placeholder, and the line cap is project config

### Best-Practice Review

**State**: findings

Summary: the owner runs the permission-writing settings merger after the waived deletions changed it but before reading that change, so unreviewed code writes persistent permissions; the slice D scope is stated two ways and the narrower one would move guard removals ahead of the helper they guard

Report: `implementation-guide/324-bugfix-git-native-sealed-review-change-management/plan-reviews/implementation/2335a21f14f7-1797251914/best-practice.md`

## Status
**Status**: Finished
**Next Action**: plan review
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Steps 1–4 ran in slice order: A was reviewed, D was waived. The size estimate was 4,500 and the measured size was 7,208, partly because `--measure` starts from a stale anchor.

## Lessons Learned
The deletion step should have searched for constants and exports as well as subs. g- removed eleven constants it missed.
