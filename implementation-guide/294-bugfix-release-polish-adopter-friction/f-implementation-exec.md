# release polish adopter friction - Implementation Execution
**Task**: 294 (bugfix)

## Task Reference
- **Tracker ID**: internal-294
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/294-release-polish-adopter-friction
- **Template Version**: 2.2
- **Review Anchor**: 34222576e9d240a6cd367dad4152da35368b4c82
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

Steps 0–6 of `d-implementation-plan.md`, each test first: every new TC was run red before
its fix (D1 against the stashed old helper; D5's TC-S6 against the stashed old
aggregators), except the regression TCs (E3, E5, E7, S4), which are green both sides.

## Step Results

### Step 0: Baseline
- **Actual**: `prove -r t/` green (150 files, 3067 tests). Pre-refresh check: `git diff
  879ae074 HEAD -- .cwf` is empty, so this task's edits are the only drift.

### Step 1: D1 — attribution and wrap
- **Actual**: `cwf-checkpoint-commit` parses `--co-developed-by` with Getopt::Long
  (`prefix_pattern=--`), validates it against the allowlist before every gate, wraps the
  why-text per line at 72 characters, and ends the message with the trailer. New
  `t/checkpoint-commit-attribution.t` (TC-A1–A7). Docs: `checkpoint-commit.md` (script
  form, an **Attribution** rule, manual trailer), `retrospective-extras.md:93,167`,
  `TaskState.pm` POD. The six test files pass the option.
- **Deviations**:
  - The message is `Encode::encode('UTF-8', …)`d before `system('git', 'commit', …)`:
    `system` passes a string's internal bytes, which is not reliably UTF-8.
  - `wrap_why` splits with `split /^/`, not `split /\n/`: `cwf-manage validate`'s
    line-model convention flagged the bare-newline split.
  - The shipped example invocation uses the placeholder, not a concrete model: a
    concrete one goes stale exactly as the old trailer did.

### Step 2: D2 — template cell
- **Actual**: verdict-token block in `t/status-terminality.t`, red on
  `g-testing-exec.md.template`; the cell is now `...`.

### Step 3: D3 — shared rule
- **Actual**: three pairs added to the `%want` entry in `t/reviewer-report-contract.t`
  (red), then `## Files you may not create` in `cwf-agent-shared-rules.md` (green).

### Step 4: D4 — encoding contract
- **Actual**: contract comment and `utf8::downgrade` assertion in `atomic_write_text`;
  `atomic_write_json` gains `->utf8`; `best-practice-resolve` encodes at the call.
  TC-E1–E6 added (`t/artefacthelpers.t`, `t/best-practice-resolve.t`); TC-E4 also asserts
  no `Wide character` warning, because without that it passed on the old code.

### Step 5: D5 — one lookup
- **Actual**: `status_percent` returns undef for undef, empty and unrecognised;
  `state_done` replaced as a block; the three warning sites test `!defined $pct`; every
  output site has `// 0`. `status_to_percent`, its map, cache, export and tests deleted;
  `git grep status_to_percent -- .cwf t` is empty. TC-17 rewritten on a real `Gibberish`
  status, shim dropped. TC-S6 added to `t/status-aggregator-walker.t`.

### Step 6: Whole-task validation
- **Actual**: `prove -r t/` green (151 files, 3088 tests). 11 digests refreshed, exactly
  the planned set; `cwf-manage validate` OK. `status-aggregator-v2.0` came back at 0700
  after a `git stash pop` and was restored to its recorded 0500. TC-A7 (AC1 grep) clean.
  `git diff 879ae074 -- .claude/agents .claude/settings.json` is empty.

### Changeset review fixes
- 15 of 19 findings applied (Author Responses in the preserved reports). The code ones:
  - `cwf-checkpoint-commit` decodes `@ARGV` when `-CA` did not, so a non-UTF-8
    locale neither double-encodes nor wraps by bytes (TC-A8).
  - It sets `permute` explicitly, so `POSIXLY_CORRECT` still works (TC-A9).
  - The id token admits `[`, `]` and `@`, for ids like `claude-opus-4-8[1m]` (TC-A1b).
  - The aggregators do not warn on a terminal status (TC-S6 extended).
  - **New file in scope:** `cwf-claude-settings-merge` now encodes with `->latin1`. The
    new bytes check aborted the merge on a `\u` escape above U+00FF in `settings.json`,
    a case the old code had silently double-encoded (TC-U1b). Its hash is refreshed
    with the rest.
- Rejected: clamping `Core::aggregate`'s stderr (dead code; its deletion is
  backlogged), option-first usage order, and merging the attribution test into
  `checkpoint-commit-staging.t`.
- `prove -r t/` green after the fixes (151 files, 3092 tests); `cwf-manage validate` OK.
- TC-A1b, A8 and A9 were written with their fixes, not seen red first.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/changeset-reviews/implementation-exec/34222576e9d2-1791122221/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/changeset-reviews/implementation-exec/34222576e9d2-1791122221/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/changeset-reviews/implementation-exec/34222576e9d2-1791122221/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/changeset-reviews/implementation-exec/34222576e9d2-1791122221/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/changeset-reviews/implementation-exec/34222576e9d2-1791122221/misalignment.md`

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (backlog retires happen at j)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Committed `b7bca511`; suite green (151 files, 3092 tests); validate OK.

## Lessons Learned
`git stash pop` and mutation restores do not preserve recorded modes; re-run `cwf-manage validate` after either.
