# Closure gate judges only the latest round chain - Implementation Plan
**Task**: 303.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.5-closure-gate-judges-only-the-latest-round-chain
- **Template Version**: 2.2
- **Review Anchor**: ab517ee1eb69ab29d7e821e95871ca31064a2ecc
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Implement c- D1–D7: the closure gate and the next window's mark judge only the latest
round's chain.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskState.pm`
  - new exported `latest_run(\@runs, \%migrated)` beside `previous_round` (D2);
    `previous_round` calls it in place of its own `grep`/`$runs->[-1]`;
  - `latest_end`: per letter, D4's three-way choice in a new private
    `_letter_decide(\@records, accept => …, marks => \@m, prev_why => $w)` (named
    arguments through `check_named_args`, as `latest_end`), used by both modes; D5 as a
    new private `_latest_chain`; D6's `$prev_why` in both the gate's mark call and the
    mark-mode letter loop. `_letter_tip` is kept, unchanged, for D4 step 2;
  - POD of `latest_end` (D7): the `latest`/`phase` fields, the latest-chain rule, and
    that it supersedes Task 276 D6's tip rule for letters with a latest round.
- `.cwf/scripts/command-helpers/security-review-changeset`
  - import `latest_run` and `migrated_run_keys`;
  - `round_records`: the one owner of the latest key. It already reads the runs; it
    calls `migrated_run_keys` and `latest_run` once, runs D3's phase-level checks
    (`phase => 1` declines, the `unordered` warning), sets `latest => 1` on the latest
    run's record, and returns `(\@records, $latest_key)`;
  - `waiver_records($abs, $letter, $latest_key)` / `round_waiver_record`: `latest => 1`
    on the current disposition's waiver per D2;
  - `resolve_anchor_end`: passes `round_records`' key to `waiver_records` (undef for a
    letter with no window family). Nothing else changes.

### Supporting Changes
- `.cwf/security/script-hashes.json`: refresh the `sha256` of both files above in the
  same commit. Recorded modes unchanged.
- `t/latest-end.t`: pure cases (Step 3).
- `t/v22-rounds.t`: `latest_run` cases beside `previous_round: the one selector`.
- `t/security-review-changeset.t`: builder and probe cases through `--probe`, and mark
  mode through the producer, with `put_round`/`probed_once`.
- `t/closure-gate.t`: a `warn` option on `stub_probe` (Step 3).

No shipped doc restates the tip rule (searched `.cwf/docs`, `.cwf/lib`,
`.cwf/scripts` for `tip rule`, `276 D6` and `end-ambiguous`: only the POD).

## Implementation Steps
### Step 1: `latest_run` (D2)
- [ ] Test first in `t/v22-rounds.t`: no runs → undef; every run migrated → undef;
  the last run migrated but an earlier one not → the last run (FR3: one ordering);
  otherwise the last run.
- [ ] Implement; switch `previous_round` to it. The existing `previous_round` subtest
  must pass unchanged.

### Step 2: `latest_end` (D4–D6), pure
- [ ] Tests first in `t/latest-end.t`, with records carrying `latest`/`phase` by hand.
  One subtest per b- AC, named by its FR (cases listed in e-). Existing subtests stay
  as they are: their records carry no `latest`, so they pin D4 step 2 (FR8). Also:
  - an earlier letter supplies a mark, the current chain reaches no mark →
    `start-not-the-mark` (never the mark's kind);
  - mark mode, a phase decline on the current letter only → its reason, no earlier tip;
  - gate mode, a phase decline beside a declined current waiver → the phase reason;
  - b declines, c yields a tip, d reaches no mark → `start-not-the-mark`;
  - gate mode, a declined L beside an older terminal round → L's reason;
  - mark mode, a partial L alone on the current letter, an earlier letter with a tip →
    `no-terminal-round`, never the earlier tip;
  - mark mode, an unflagged earlier letter with no accepted candidate keeps today's
    skip: the next letter is judged against the same mark as today;
  - mark mode, an earlier letter's phase decline, then (a) a current letter with no
    records → the decline's reason, never the stale older tip; (b) an item 3 letter
    whose chain starts at the older tip → closes, as today.
- [ ] `_letter_decide`, per letter:
  1. a record with `phase` → `(undef, its reason)`, **before** the decline/acceptance
     split and its empty-candidate exits (today's `unless (@c)` in mark mode, the
     `return (undef, $reason // …)` in gate mode), so neither a later declined waiver's
     reason nor an earlier letter's tip can stand in for it;
  2. a `reviewed` record flagged `latest`, looked for over the letter's **full** record
     list, before the split (L may be declined, or partial in mark mode, and must still
     decide the letter) → `_latest_chain` with the full list (D5's `@r`), which does
     its own L check and its own acceptance for the walks;
  3. otherwise the decline/acceptance split and its empty-candidate exits as today,
     then `_letter_tip`: same marks, same reasons.
- [ ] `_latest_chain`, as D5:
  - L usable: L declined → its reason; L not `_end_accepted` → accepted with kind
    `waived` only by a `waived` record flagged `latest` (declined → its reason; absent
    → `no-terminal-round`);
  - walk back: a work-list from `L.start` over accepted records `r != L` with
    `r.end eq` the current tree and `r.start ne r.end`, a visited set of trees; reached
    when a visited tree is in `@marks`; else `$prev_why // 'start-not-the-mark'`;
  - walk forward from `L.end`, excluding L, the back set, self-loops and records
    starting at a back tree; two distinct ends or a revisited end → `end-ambiguous`;
    the tip's kind is the last record's (L's own when none follows).
- [ ] D6, gate mode: `my ($mark, $x) = latest_end(...)`; `$prev_why` is `$x` only when
  `$mark` is undef. On success the second value is the mark's kind, never a reason.
- [ ] D6, mark-mode letter loop:
  - a phase decline on an earlier letter sets `@tip = (undef, reason)` and `$prev_why`,
    and keeps `$prev`, as today's skip of a wholly declined letter does. A following
    item 3 letter is therefore judged against the same mark as today (FR8);
  - a `_latest_chain` refusal is handled as a `_letter_tip` refusal is today:
    `@tip = (undef, reason)`, `$prev` cleared, `$prev_why` set;
  - an item 3 letter keeps today's handling exactly: no accepted candidate → skipped,
    `$prev` kept; a `_letter_tip` refusal → `$prev` cleared as today, and `$prev_why`
    set to its reason;
  - a letter that yields a tip clears `$prev_why`, so it is always the immediately
    previous letter's refusal;
  - a phase decline or a `_latest_chain` refusal on the current letter returns
    `(undef, reason)` (D3: the window keeps the steps 1–3 start).
- [ ] `$prev_why` replaces `start-not-the-mark` only in `_latest_chain`; item 3 letters
  (D4 step 2) keep today's reasons exactly (FR8).

### Step 3: the builders (D2, D3)
- [ ] Tests first in `t/security-review-changeset.t` through `--probe` (Validation list
  in c-; cases in e-).
- [ ] `round_records`: after `phase_round_records` and the wf read, call
  `migrated_run_keys` (failure → one `phase => 1` decline, `record-unreadable`); warn
  for **every** non-migrated run with no `CWF::Common::run_key_epoch` (called fully
  qualified, as the helper already calls `CWF::Common::preserved_rel`; never
  `$run->{epoch}`, which stores `// 0`), then return one `phase => 1` decline,
  `record-field-invalid`. The `--probe` warning case uses two such runs, so the owner
  sees every key to repair in one run; existing whole-letter declines gain `phase => 1`;
  set `latest => 1` on that run's record.
- [ ] The gate's `run-key-absent` condition is unchanged: still against the last listed
  run (`$runs->[-1]{key}`), whatever `latest_run` says. Only its flag changes:
  `phase => 1` when `latest_run` names a run; with every run migrated it still
  declines, without `phase`. A `--probe` case pins the all-migrated decline.
- [ ] Warning text, from `$PROG: warning:`: names the run key as `unordered`, says the
  gate cannot place it, and gives the repair (restore its directory from git history,
  or remove it), noting that naming it in the phase file is not enough here.
- [ ] `waiver_records($abs, $letter, $latest_key)`: with `$latest_key` defined, flag the
  current disposition's waiver when it names `$latest_key` or comes back declined
  (unverified, `record-absent`, `digest-unverified`); never a superseded one, never an
  over-cap one.
- [ ] The warning reaches the owner unchanged: `_probe_post_round` calls
  `CWF::IO::capture_cmd` with no `stderr` option (`TaskState.pm:3043`), and its default
  is `inherit` (`IO.pm:578`). Pinned in two halves that meet at one stderr line, each
  with an existing harness: the epoch-less warning through `--probe` in
  `t/security-review-changeset.t`, and a `warn` option on `stub_probe` in
  `t/closure-gate.t` asserting the stub's stderr line reaches the gate's caller. The
  stub runs in-process (`local $CWF::TaskState::PROBE_HELPER`, called through
  `closure_refusal`), so the test captures fd 2 with the dup/reopen/restore pattern in
  `t/common.t:655-659`, not the subprocess harness at `:375`. A later
  `stderr => 'discard'` fails the second.

### Step 4: Documentation
- [ ] `latest_end` POD (D7). No `@DECLINE_REASONS` change.

### Step 5: Validation
- [ ] `prove -rQ t/` green; `cwf-manage validate` OK after the hash refresh.
- [ ] 303 g- dry run: with stash commit `59e60f39354a26921ecf00b3898feb7fa1020dff`
  ("303 g- Pass 2 (pending 303.5)") applied on a scratch copy of the 303 branch plus
  this change, `security-review-changeset --probe --wf-step=testing-exec --task-num=303`
  prints `post-round files 0 …`, not `end-unusable end-ambiguous`. The real commit is
  b- AC3, after the fast-forward.

## Code Changes
Shapes only; the code is the documentation.

### Before
```perl
my ($mark) = %by ? latest_end([...], accept => 'mark', ...) : ();   # reason dropped
...
my ($tip, $why) = _letter_tip(\@c, [grep { defined } $mark, $marks{$phase}]);
```

### After
```perl
my ($mark, $x) = %by ? latest_end([...], accept => 'mark', ...) : ();
my $prev_why = defined $mark ? undef : $x;      # on success $x is the mark's kind
...
my ($tip, $why) = _letter_decide($cur, accept => 'gate',
                                 marks => [grep { defined } $mark, $marks{$phase}],
                                 prev_why => $prev_why);   # phase | _latest_chain | _letter_tip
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

## Review: implementation

Run key: `0d158dd92cba-1793527509`

### Security Review

**State**: no findings

Summary: the latest round is now found before declined or partial rounds are filtered out, so a declined latest round refuses closure instead of letting older rounds or an earlier letter's tip close it; the new refusal paths fail closed and the only new output, a warning, prints just a validated hex run key

### Best-Practice Review

**State**: no findings

Summary: the latest-round lookup now runs before declined and partial rounds are filtered out, and each new refusal case is a test written first that asserts its reason; the warning pass-through is pinned with existing test harnesses, and the per-letter helper takes checked named arguments

### Improvements Review

**State**: no findings

Summary: last round's simplification is applied (the stderr warning is checked by two existing test setups instead of a new end-to-end one); the later edits reorder the existing per-letter checks and add a few small tests, with no new parts

### Robustness Review

**State**: findings

Summary: the plan does not say what an earlier letter's phase-level refusal does to mark mode's result, and clearing the previous tip there changes how a following waiver-only or all-migrated letter closes; a phase with several unordered round keys warns about only the first

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.5-bugfix-closure-gate-judges-only-the-latest-round-chain/plan-reviews/implementation/0d158dd92cba-1793527509/robustness.md`

### Misalignment Review

**State**: findings

Summary: the closure-gate test for the probe warning cites a subprocess stderr capture that the in-process stub probe cannot use; it should reuse the existing in-process stderr dup-and-restore pattern in the common tests, and the helper's import list leaves out the existing run-key timestamp parser

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.5-bugfix-closure-gate-judges-only-the-latest-round-chain/plan-reviews/implementation/0d158dd92cba-1793527509/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–5 are done. The deviations are in f-: TC-4.9, LC-7, and the dry run in the main
checkout.

## Lessons Learned
See j-retrospective.md.

## Review: Owner Choice (Waived)

**State**: waived

round 3 fixes are FR8 edge wording, warn-all and test placement; security clean two rounds

```text
round 0d158dd92cba-1793527509 digest-of-round 80a2471d7349
digest 2aafa3eb8b3d
```
