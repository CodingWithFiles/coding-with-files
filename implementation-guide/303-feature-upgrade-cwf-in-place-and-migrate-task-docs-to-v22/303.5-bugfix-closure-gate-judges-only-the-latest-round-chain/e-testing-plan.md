# Closure gate judges only the latest round chain - Testing Plan
**Task**: 303.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.5-closure-gate-judges-only-the-latest-round-chain
- **Template Version**: 2.2
- **Review Anchor**: 013d61d9b792ea326d382b28645e41b0a1c51942

## Goal
Prove every b- acceptance criterion with an automated test (b- AC1), keep the suite
green (AC2), and close 303 g- for real after the fast-forward (AC3).

## Test Strategy
### Test Levels
- **Unit (pure)**: `latest_end`/`_letter_decide`/`_latest_chain` with hand-built records
  in `t/latest-end.t`; `latest_run` in `t/v22-rounds.t`. Trees are literal hex ids; no
  git. Most ACs live here.
- **Integration (builders + probe)**: `t/security-review-changeset.t` with on-disk
  rounds (`put_round`, `probed_once`) and the real `--probe`; mark mode through the
  producer. Proves the builders set `latest`/`phase` from real records.
- **Integration (gate seam)**: `t/closure-gate.t` with `stub_probe` (a new `warn`
  option) for the stderr pass-through.
- **Acceptance**: a dry run on the real 303 g- records before the fast-forward; the real
  `cwf-checkpoint-commit 303 g` after it (b- AC3).

### Test Coverage Targets
- Every b- AC maps to at least one test case below; the map is the coverage target.
- Every D5 branch (L declined, L not accepted with/without/declined waiver, back walk
  reached/not, forward none/advance/fork/revisit) has a case.
- **Regression**: every existing subtest in the three files passes unchanged; none is
  edited to pass (their records carry no `latest`, so they pin today's rule, FR8).

## Test Cases
IDs `LC-n`. "Records" are `{start → end}` with kind; `M` is the mark, `L` the record
flagged `latest`. Pure cases unless marked **(probe)**, **(mark)** or **(gate seam)**.

### FR1 — only the latest chain
- **LC-1** (303.1.4 d-): Given an older chain cut off from M and `L` M→X terminal, When
  the gate runs, Then tip X.
- **LC-2** (303 c-): Given K rounds M→Xᵢ, `L` M→Xₖ, When the gate runs, Then tip Xₖ, not
  `end-ambiguous`.
- **LC-3**: Given an older passing chain M→A and `L` M→B declined, When the gate runs,
  Then refuses with L's reason.
- **LC-4** (skew): Given `A` M→X terminal flagged `latest` (its epoch skewed later), an
  over-cap waiver X→Y, a round `B` Y→Z partial with open findings, When the gate runs,
  Then the tip is Z (pure). Known limit, accepted by the owner: the finding check
  (`finding_resolution_refusal`) reads the newest-epoch run (A), so B's open findings
  go unseen and the phase can close. Pre-existing (today's rule gives the same tip),
  needs a clock moved backwards between rounds, and is out of scope; b- FR1's "does
  not close" clause is not tested for this case.
- **LC-5** (TC-3.4): Given `L` M→X then an over-cap waiver X→Y, Then tip Y, kind
  `waived`.
- **LC-6**: Given `L` M→X and a superseded over-cap waiver Q→R on a side chain, Then tip
  X.
- **LC-7** (303 g- shape): Given Pass 1 round A→B, Pass 2 rounds C→D and `L` D→E, a round
  waiver of L (D→E, flagged `latest`), M = C, When the gate runs, Then tip E.

### FR2 — walk edge cases
- **LC-8**: Given `L` M→X and an unflagged record X→X, Then tip X. Given `L` X→X with
  M→X before it, Then tip X (L judged).
- **LC-9**: Given `L` P→X, records Q→P (Q not a mark) and M→P, Then tip X.
- **LC-10**: Given `L` M→X, records X→Y and X→Z, Then `end-ambiguous`.
- **LC-11** (revert): Given round 1 X→Y and `L` Y→X, M = X, Then tip X.
- **LC-12**: Given `L` M→X, records X→Y and Y→X (neither starts at a back tree), Then
  `end-ambiguous` (revisit of X).
- **LC-13**: Given an older partial M→B beside `L` M→M, Then tip M.

### FR3 — one selector
- **LC-14**: `latest_run`: no runs → empty; all migrated → empty; last run migrated with
  an earlier one not → the last run; otherwise the last run. `previous_round`'s existing
  subtest passes unchanged.
- **LC-15** (probe): Given three on-disk rounds, Then only the newest-epoch run's record
  carries `latest`, and the probe judges it.

### FR4 — unreadable epoch
- **LC-16** (probe): Given two non-migrated runs with epoch-less keys (one off the
  chain), When `--probe` runs, Then `end-unusable record-field-invalid`, and stderr has
  one `warning:` line per key, each naming it as `unordered` with the restore/remove
  repair.
- **LC-17** (probe): Given LC-16 with those runs restored to keyed names, Then the probe
  passes.
- **LC-18** (probe): an epoch-less run named in the migrated record is exempt (no
  warning, no refusal).
- **LC-19** (probe): an unreadable migrated-rounds record → `record-unreadable`.

### FR5 — existing refusals
- **LC-20**: existing `t/latest-end.t` and `t/closure-gate.t` subtests pass unchanged.
- **LC-21**: Given `L` P→X with P neither M nor the ladder, Then `start-not-the-mark`.
- **LC-22**: Given an earlier letter supplying a mark and `L` reaching no mark, Then
  `start-not-the-mark`, never the mark's kind.
- **LC-23** (probe): a change after L's end on the latest chain → `post-round files 1 …`.

### FR6 — the latest round must be usable
- **LC-24**: Given `L` declined beside an older terminal chain, Then L's reason.
- **LC-25** (probe): Given `L`'s end tree absent, Then `end-unusable tree-absent`.
- **LC-26**: Given an aborted older round (no record, declined) beside a passing `L`,
  Then tip of L.
- **LC-27**: Given `L` partial in mark mode, no waiver → `no-terminal-round`; with a
  `latest` waiver → accepted, kind `waived`; with a declined `latest` waiver → the
  waiver's reason.
- **LC-28**: mark mode, `L` partial alone on the current letter, an earlier letter with a
  tip → `no-terminal-round`, never the earlier tip.

### FR7 — window, gate and mark agree
- **LC-29** (probe + mark): Given one fixture repo with a cut-off older chain, When the
  producer takes its mark and `--probe` runs, Then both use the same end.
- **LC-30**: Given previous letter with its own cut-off chain, Then this letter's mark is
  that letter's latest-chain tip.
- **LC-31**: Given the previous letter refusing and `L` starting at this letter's
  ladder, Then closes.
- **LC-32**: Given b declines, c yields a tip, d's `L` reaches no mark, Then
  `start-not-the-mark` (not b's reason).
- **LC-33** (mark): a phase decline on the current letter declines the credit; the
  window keeps the steps 1–3 start.
- **LC-34**: mark mode, an earlier letter's phase decline, then (a) a current letter
  with no records → the decline's reason; (b) an unflagged letter whose chain starts at
  the older tip → closes, as today.
- **LC-35**: gate mode, a phase decline beside a declined current waiver → the phase
  reason.

### FR8 — today's rule when there is no latest round
- **LC-36** (probe): a waiver-only letter closes or refuses as today; with a not-found
  current round waiver it stays on today's rule (no `latest` flag).
- **LC-37** (probe): an all-migrated letter: no record flagged; closes as today; a wf
  naming no or an older key still refuses `run-key-absent` (without `phase`).
- **LC-38**: an unflagged earlier letter with no accepted candidate keeps today's skip:
  the next letter is judged against the same mark as today.

### Builders (D2, D3)
- **LC-39** (probe): a current round waiver of the latest run is flagged; a superseded
  one is not; an over-cap waiver is not; an unverified current waiver is flagged and its
  reason is the refusal.

### Non-Functional Test Cases
- **Usability (NFR2)**: every refusal asserted above is a token already in
  `@DECLINE_REASONS`; LC-16 checks the warning's wording names the key and the repair.
- **Maintainability (NFR3)**: g- reads the `latest_end` POD for the latest-chain rule
  and the 276 D6 reversal.
- **Security (NFR4)**: LC-21, LC-23 and LC-37 cover the mark-to-worktree guarantee
  and the gate's wf-named-round check; LC-16 covers the tamper signal.
- **Reliability**: **LC-40** (gate seam): `stub_probe` with `warn` prints a line;
  captured with the `t/common.t:655-659` fd-2 dup/reopen/restore around
  `closure_refusal`, it reaches the caller's stderr.
- **Performance (NFR1)**: not applicable.

## Test Environment
### Setup Requirements
- Perl core only; existing fixtures (`put_round`, `probed_once`, `e_repo`,
  `stub_probe`, `CWFTest::Fixtures`). Temporary git repos per subtest, as the files do
  today.
- Epoch-less fixture runs: a round directory named with a bare 12-hex key, written
  through `compose_round` with the key's epoch omitted.
- 303 g- dry run (acceptance): a scratch worktree of the 303 branch plus this branch's
  change, with stash commit `59e60f39354a26921ecf00b3898feb7fa1020dff` applied; never
  in the main checkout.

### Automation
- `prove -rQ t/` bare (no inline env); `cwf-manage validate`.

## Validation Criteria
- [ ] LC-1 to LC-40 pass.
- [ ] Every existing subtest passes unchanged (regression).
- [ ] `prove -rQ t/` green; `cwf-manage validate` OK after the hash refresh.
- [ ] 303 g- dry run: `--probe --wf-step=testing-exec --task-num=303` prints
  `post-round files 0 …`.
- [ ] After the fast-forward: `cwf-checkpoint-commit 303 g` succeeds (b- AC3; run in
  303's own g-, not here).

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
LC-1–40 pass. The dry run's expected `files 0` was not met as written; g- accepted it
on f-'s rationale.

## Lessons Learned
See j-retrospective.md.
