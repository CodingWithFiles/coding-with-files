# Exec size checked against stated trade-offs - Implementation Execution
**Task**: 312.4 (feature)

## Task Reference
- **Tracker ID**: internal-312.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.4-exec-size-checked-against-stated-trade-offs
- **Template Version**: 2.2
- **Review Anchor**: 6d9d2b841f5849792b9cc5a0ebddfc7e11f3709d
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute d-implementation-plan.md: `--measure`, `cwf-exec-size`, the g-/j- slots and
their phase-doc paragraphs.

## Step Results

### Step 0: Baseline
- **Actual**: both changeset suites green (173 tests) and validate clean before any edit.

### Step 1: Tests (`t/exec-size.t`)
- **Actual**: 9 subtests covering e- TC-1 to TC-8 and TC-10, on fixtures built with
  `CWFTest::Fixtures`. Measured size in the fixture is 15: `vendor/` (a declared
  `.review` rule) and the task markdown are left out.
- **Deviations**:
  - A `-`-leading Review Anchor gives `anchor missing`, not `anchor rejected`:
    `anchor_get` does not read such a value as an anchor at all. It is still refused
    before any git call, which is what AC5 asks.
  - No end-equals-start case. It cannot arise through `resolve_anchor_recorded`: a start
    commit that touches f-'s file is refused as `anchor-too-new`. The `$start eq $end`
    guard stays as a defence.
  - Every `no comparison` outcome line reads `no comparison: <cause>`, as b- FR2 gives
    it; the measure's two failures and `helper error` read
    `no comparison: measurement failed: <cause>`.

### Step 2: Refactor
- **Actual**: `assemble_rules($anchor, $end_tree, $match_end, \@untracked)` holds the
  `classify` call, the rule list, the floor and both spec lists. `rule_matches` takes an
  optional third `$end`; the normal run passes undef, so its matching is unchanged. The
  existing suites were green except the integrity case for the edited helper, which
  failed until Step 6 refreshed its hash.

### Step 3: `--measure`
- **Actual**: parsed beside `--probe`; fixes the stem to `implementation-exec`; refuses
  `--phase-stem`, `--wf-step`, `--probe` and a missing `--task-num`. `measure_and_exit`
  runs right after the phase file resolves, before the round stop and any write.

### Step 4: `cwf-exec-size`
- **Actual**: as planned. d- is read through `CWF::IO::read_text`, because
  `cwf-manage validate` refuses a raw `open` in a helper.

### Step 5: Templates and phase docs
- **Actual**: g- `### Size against plan` after `### Non-Functional Tests`; j-
  `### Overrides` last under `## Variance Analysis`; `**Size against plan**` in
  `testing-execution.md`; `**Overrides**` in `retrospective.md`, linking
  Applying the model and Step 6a.
- **Deviation**: the j- slot also carries a pointer comment to `retrospective.md`,
  matching the g- slot.

### Step 6: Hashes and gates
- **Actual**: pre-refresh check: no commit since `63d48270` touches the three hashed
  files. Refreshed `security-review-changeset`, `testing-execution.md` and
  `retrospective.md`; added `cwf-exec-size` at `0500`. Validate OK.

### Round-1 fixes
- `assemble_rules($anchor, $end_tree, \@untracked, match_end => …)` returns the cap
  exclude list with the doc pathspec added once.
- `cwf-exec-size`:
  - finds d- and f- by stem (`index_of`);
  - reads f- through `CWF::CommittedStore::load` from this worktree's top;
  - runs the measure from the caller's cwd;
  - names the 1.5 ratio as `$FACTOR_NUM`/`$FACTOR_DEN`;
  - gains `--help`.
- **Deviation:** one new token, `no comparison: phase set undeterminable`, beyond
  b- FR2's list. Without it an undeterminable phase set would read as `d- missing`.
- `t/unsupported-layout.t` now covers `cwf-exec-size`'s v2.0 refusal.

### Round-2 fixes
- Moving the f- read onto `CommittedStore` (round 1) dropped the git location-variable
  unset that the measure child kept. `cwf-exec-size` now deletes those variables once
  at start-up, as `CWF::Common::head_commit` does, so every read names the cwd's
  repository. TC-7b sets `GIT_DIR` to a decoy whose f- is Finished.
- `--help` uses a heredoc, and it and the header name exit 66.

### Live runs on this repo
- `cwf-exec-size --task-num=312.4` before this phase's commit: `no comparison: f- not
  closed`, which is correct until f- is committed Finished.
- The 312.1 data point (34bb5104..9a1c183d) cannot be re-measured: since the squash its
  anchor exists only on the checkpoints branch, so it is not an ancestor of HEAD and the
  measure gives `anchor rejected`. The measure is meant to run in g-, before the squash.

## Review: implementation-exec

Run key: `ea8eda9ead31-1795612114`

### Security Review

**State**: no findings

Summary: the size helper now drops the git location variables once at start-up, before any git read, so the closed check, the worktree lookup and the measure all read the cwd's repository; a decoy-GIT_DIR test covers it

### Best-Practice Review

**State**: no findings

Summary: both earlier points applied: help text, header and usage now name exit 66 and use a quoted heredoc; the git env delete is deliberately process-wide in a top-level script, and the test localises its GIT_DIR

### Improvements Review

**State**: no findings

Summary: the git-location fix is one start-up delete over the shared variable list, matching head_commit's pattern, and it replaces the now-redundant per-spawn unset; the help heredoc and the new test reuse existing idioms and helpers

### Robustness Review

**State**: no findings

Summary: the git location variables are now dropped once at start-up before any git call, so the closed check, the count and the measure subprocess all read the cwd's repository; the new GIT_DIR decoy test would fail if that regressed

### Misalignment Review

**State**: no findings

Summary: the round-2 fix scrubs the git location variables once at start-up using the shared exported list, as head_commit and the other callers do; the help heredoc and exit-66 text match the sibling helper, and the hash entry is refreshed

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Three review rounds; the last was clean. Round 2 found an env regression introduced by a round-1 fix.

## Lessons Learned
When swapping in a shared helper, list what the old call guaranteed.
