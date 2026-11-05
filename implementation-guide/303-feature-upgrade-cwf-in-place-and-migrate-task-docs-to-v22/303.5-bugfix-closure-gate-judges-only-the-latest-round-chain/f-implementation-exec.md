# Closure gate judges only the latest round chain - Implementation Execution
**Task**: 303.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.5-closure-gate-judges-only-the-latest-round-chain
- **Template Version**: 2.2
- **Review Anchor**: 013d61d9b792ea326d382b28645e41b0a1c51942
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

Steps 1–5 of `d-implementation-plan.md`; results below.

## Step Results

### Step 1: `latest_run` (D2)
- **Actual**: `latest_run(\@runs, \%migrated)` in `CWF::TaskState`, exported; `previous_round`
  uses it. `t/v22-rounds.t` "latest_run: the one ordering" (LC-14); the existing
  `previous_round` subtest passes unchanged.
- **Deviations**: none.

### Step 2: `latest_end` (D4–D6), pure
- **Actual**: `_letter_decide` (phase decline → latest chain → today's split and
  `_letter_tip`) and `_latest_chain` (L usable; walk back with a visited set; walk
  forward, a fork or revisit → `end-ambiguous`). Gate mode passes the mark call's reason
  as `prev_why` only when there is no mark; mark mode keeps `$prev` over a phase decline
  and clears `$prev_why` on a tip. `t/latest-end.t`: FR1 (LC-1–7), FR2 (LC-8–13),
  FR5/FR6 (LC-21, 22, 24, 26–28), FR7 (LC-30–35 and the D6 case), FR8 (LC-38); the
  existing subtests are untouched.
- **Deviations**: LC-7 expects kind `reviewed`, not the plan's draft: gate mode accepts
  a partial L, as D5 says.

### Step 3: the builders (D2, D3)
- **Actual**: `round_records` flags `latest`, returns `(\@records, $latest_key)`, and
  declines the whole letter (`phase => 1`) on an unreadable migrated record
  (`record-unreadable`) or an epoch-less non-migrated run (`record-field-invalid`, one
  `warning:` per key). `run-key-absent` gains `phase` only when a latest run exists.
  `waiver_records` flags the current waiver when it names the latest key or is declined.
  `t/security-review-changeset.t`: LC-15/29, 16/17, 18/19, 25, 37, 39, with a `key`
  option on `put_round` and helpers `rename_run_key`, `put_migrated`. `t/closure-gate.t`
  LC-40: a `warn` option on `stub_probe`; the stub's stderr reaches the gate's caller.
- **Deviations**:
  - **TC-4.9 edited** (owner-approved): deleting the latest round's file now refuses
    `round-end-unusable` (FR6: never fall back to an earlier round), was
    `post-round-change`; still exit 4. e- said no existing subtest changes.
  - `t/lib/CWFTest/IOExempt.pm`: a `t/closure-gate.t` entry for LC-40's three STDERR
    dup/reopen/restore opens, the `t/common.t` pattern; `t/test-suite-io.t` requires it.

### Step 4: Documentation
- **Actual**: `latest_end` POD: the `latest`/`phase` fields and the latest-chain rule,
  which supersedes 276 D6 for flagged letters. No `@DECLINE_REASONS` change.
- **Deviations**: none.

### Step 5: Validation
- **Actual**:
  - `prove -rQ t/`: 171 files, 3559 tests, PASS. `cwf-manage validate`: OK, with the
    `sha256` of `TaskState.pm` and `security-review-changeset` refreshed in this change.
  - 303 g- dry run, stash `59e60f39` applied in the main checkout over the uncommitted
    f- work, then restored path for path: `--probe --wf-step=testing-exec --task-num=303`
    prints `post-round files 17 worktree 17 index 0`, not `end-unusable end-ambiguous`;
    `closure_refusal` on 303's `g-testing-exec.md` closes.
- **Deviations**:
  - Not a scratch copy: in a linked worktree the helper resolves 303's task directory
    to the main checkout's, so the stash there is invisible and old and new code both
    give `end-unusable record-absent`.
  - `files 17`, not the plan's `0`: the probe compares against the round's reviewed end,
    and this change itself is post-round content for 303 g-. 303 g- closes on the
    owner's waiver of its latest round ("end-ambiguous bug; both g- Pass 2 rounds
    clean"), which the gate honours for post-round content but never for
    `end-unusable`. After the fast-forward that waiver also covers 303.5's commits,
    reviewed by 303.5's own rounds.

### Round 1 fixes (`18ca67cc382b-1793779639`)
- **robustness-1**: the gate took its mark from the mark call's returned tip, which a
  phase decline blanks, while mark mode keeps `$prev`: d (tip A), e (phase decline), f
  from A credited in mark mode and refused at the gate. Both now run `_mark_walk`; the
  gate judges the current letter with the walk's `prev` and `prev_why`, as mark mode
  judges its next letter. Gate twins of LC-34b, unflagged and flagged.
- **best-practice-1/2**: LC-23, LC-36 and LC-39's superseded and over-cap cases added;
  LC-37 and LC-39 assert the exact reason. e- LC-37's "run-key-absent" is the builder's
  decline; the gate prints it as `record-absent` (`%DECLINE_OF`), today's output.
- **best-practice-3**: `_latest_chain` takes `_letter_decide`'s named arguments.
- **robustness-2** raised; owner decision: known limit. A latest round ending on its
  own back walk (self-loop, revert) drops an over-cap waiver written after it; fails
  closed, another round recovers. BACKLOG "Latest-chain forward walk drops an over-cap
  waiver after a self-loop or revert round" (`fJCoAA2UMDl8atzq4vKauA`).

### Round 2 fixes (`b4578b9d8a40-1793860507`)
- **best-practice-1**: `_mark_walk` takes named arguments.
- **best-practice-2 / robustness-1**: LC-39's over-cap case pins the credit
  (`none no-terminal-round`) and the window start, not just what it is not.
- **improvements-1**: `waived_window_of` replaces five inline copies in
  `t/security-review-changeset.t`.
- `prove -rQ t/`: 171 files, 3562 tests, PASS; `cwf-manage validate` OK, `TaskState.pm`
  sha256 refreshed.

### Round 3 (`b06e9b59aa68-1793861547`)
- best-practice-1 / improvements-1 (one issue): LC-39's over-cap half keeps an unused
  `round_record_read` and a `$wend` bound only as a die guard. Raised; owner waived
  round 3 and left them.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `b06e9b59aa68-1793861547`

### Security Review

**State**: no findings

Summary: the letter-walk helper switching to checked named arguments behaves the same at both callers (the map of earlier marks is always defined, so the new argument check cannot fail on it) and drops no refusal; no new spawn, input or environment path, and the refreshed module hash matches the file

### Best-Practice Review

**State**: findings

Summary: both earlier findings are fixed (the letter-walk helper now takes checked named arguments, the over-cap waiver test pins the exact credit and window start); the rewritten over-cap test leaves an unused round-record read and an unused end variable kept only as a die guard

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.5-bugfix-closure-gate-judges-only-the-latest-round-chain/changeset-reviews/implementation-exec/b06e9b59aa68-1793861547/best-practice.md`

### Improvements Review

**State**: findings

Summary: production change reuses the existing named-argument checker and the earlier waived-window helper suggestion is applied; one over-cap waiver test still re-reads a round record it no longer uses and assigns an unused end variable as a guard

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.5-bugfix-closure-gate-judges-only-the-latest-round-chain/changeset-reviews/implementation-exec/b06e9b59aa68-1793861547/improvements.md`

### Robustness Review

**State**: no findings

Summary: the walk helper's switch to named arguments cannot croak on any existing call because accept and ladder are always set, the shared test helper builds the same waiver window as the inline code it replaces, and the over-cap waiver test now pins the exact credit and dies if the probe wrote no window

### Misalignment Review

**State**: no findings

Summary: the letter-walk helper now takes validated named arguments like its neighbours, the new test helper replaces every inline copy of the waived-window string with the file's own idiom, and the changed module's hash is refreshed; one alignment entry's applies-when was truncated

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The gate judges a letter with a flagged latest round by that round's chain alone; 303
g-'s `end-ambiguous` is gone and it closes. Worktree finding recorded: BACKLOG
"security-review-changeset reads the main checkout's task directory from a linked
worktree" (`izgWZxT_eaWJEPhBG4f5cg`).

## Lessons Learned
See j-retrospective.md.

## Review: Owner Choice (Waived)

**State**: waived

two dead test lines, cosmetic

```text
round b06e9b59aa68-1793861547 digest-of-round 7e69f99b6e5e
superseded re-review
digest 630141b7ecea
```
