# fix context-manager inheritance path arg - Testing Execution
**Task**: 282 (bugfix)

## Task Reference
- **Task ID**: internal-282
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/282-fix-context-manager-inheritance-path-arg
- **Template Version**: 2.2
- **Review Anchor**: 517c1e08152744b9093328ca2916306f48de45c6
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready (gate exit 0; fixtures are File::Temp git repos)
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests

The Actual column gives where each case is automated or scripted. Scripted checks are
in the task-282 scratch leaf.

| Test ID | Test Case | Actual | Status |
|---------|-----------|--------|--------|
| TC-1 | inheritance accepts a v2.1 subtask's task-ids | `t/inheritance-task-id.t`: num, absolute path, full task-path, `--task-num=`, `--task-path=`; identical maps | PASS |
| TC-2 | v2.0 subtask routed to v2.0 backend | same file; num == abs path; v2.0 names in map | PASS |
| TC-3 | top-level keeps exit 3, text and JSON | same file; 3 forms × 2 formats | PASS |
| TC-4 | failures distinct from top-level, never echoed | same file; 10 inputs × 2 formats; no `PWNED` | PASS (see deviation) |
| TC-5 | backends refuse directly, no echo | same file; v2.0 and v2.1 | PASS |
| TC-6 | status accepts task-ids, still sweeps | same file; plus a shared task-num lists both directories, and an ambiguous slug is refused | PASS |
| TC-7 | `detect_version` routing | `t/versionrouter.t`, 8 inputs | PASS |
| TC-8 | ancestry check (unit) | `t/taskpath.t`: 8 accepted, 5 refused, non-ASCII digit | PASS |
| TC-9 | duplicate task-num keeps matched dir | `t/taskpath.t` | PASS |
| TC-10 | `reason_class` | `t/taskpath.t`; hierarchy/control/gate suites unchanged and green | PASS |
| TC-11 | hierarchy JSON `parent_num` | `t/inheritance-task-id.t` and `t/taskpath-parent-branch-ancestry.t`; also asserts the additive `branch` key | PASS |
| TC-12 | Tracker ID through the live copier | `t/template-copier-branch.t` | PASS |
| TC-13 | one branch producer, any depth, no `--destination`, no config block | same file; stdout `Branch:`, JSON `branch` | PASS |
| TC-14 | copier refusals write nothing, echo nothing | same file, 8 cases; plus: anchored at the task tree from a subdirectory, lands in a linked worktree, orphan subtask refused | PASS |
| TC-15 | `source-management` retired | `t/validate-config.t` and `t/cwf-project-template.t`; end to end, `tc-15.pl` adds a sentinel block to the live config, runs validate and restores from HEAD: exit 0, one `CONFIG -` obsolete line, sentinel absent, validate OK | PASS |
| TC-16 | dead copies gone | `tc-16-17.pl`: 3 files absent, 2 manifest entries gone, settings.json entry gone; the only live mention is the "removed in Task 282" comment; validate OK | PASS |
| TC-17 | docs, by recorded grep | `tc-16-17.pl`: glossary (4 entries, slug "refused, not truncated", no delegation); spec clean; preamble heading; tools.md; no live "no parent" merge; `SectionRefs` inside validate reports nothing stale | PASS |
| TC-18 | `cwf-status` screen (manual) | invoked `/cwf-status 282; ls`: refused before any Bash, offending word not repeated | PASS |
| TC-19 | the sweep | `sweep-compare.pl` against the committed record: 335 hits, 0 unmatched; the rename audit is recorded in f (S11) | PASS |
| TC-20 | external-interface inventory | 18 forms re-run: every exit code and first line identical | PASS |

TC-18 detail: `--sort=evil` fails the same exact-match flag rule. `282`,
`282 --workflow` and `--limit=3` pass the screen, and their helper calls are exercised
in TC-6 and TC-20.

TC-20 detail: stdout is byte-identical except in three places:
- `hierarchy --format=json` has `parent_num` (the owner-approved break) and the
  additive `branch` key;
- `status 282 --workflow` reflects this task's own phase statuses moving.

Stderr differs only in reason wording (no echo, and "task-path").

### Non-Functional Tests
- **Performance (NFR1, AC12)**: `nfr1-timing.pl`, median of 10 runs, against a
  disposable worktree of baseline `9ca7520c` (created and removed with
  `git worktree add/remove`). The measured `enumerate_tasks` bound is ~610 ms.
  - First run: `inheritance 275.2` went from 75.9 ms to 693.5 ms. That is within the
    bound, but 9× slower, because every inheritance call paid a whole-tree
    enumeration.
  - Fix: the inheritance backends resolve a single source with `resolve_num_first`, as
    status does.
  - Re-run: `inheritance 275.2` 76.2 → 76.8 ms (+0.6); `status 282` 72.4 → 73.1 ms
    (+0.7). **PASS.**
  - Final code, after the review fix below: `inheritance 275.2` 77.9 → 79.9 ms (+2.0);
    `status 282` 74.9 → 76.4 ms (+1.4). **PASS.**
- **Security (NFR4)**:
  - TC-4, TC-5 and TC-14 cover no-echo and metacharacters, and TC-8 the ASCII-only
    classifier.
  - `cwf-manage validate` is OK. Every sha256 refresh was pre-verified by
    `hash-check.pl` (HEAD blob == HEAD recorded digest, all OURS), and no foreign drift
    was found.
- **Usability (NFR2)**: reasons use the glossary terms, e.g. "no task matches identifier
  (expected a task-num, slug, branch, or task-path)", checked against the glossary.
- **Reliability (NFR5)**: `prove -r t/` reports 121 files and 2572 tests. One failure
  predates this task (below). `cwf-manage validate` is OK.

## Test Failures
- **`t/backlog-roundtrip-live.t` TC-ROUNDTRIP-LIVE-CHANGELOG**: not caused by this task.
  - It fails identically on a clean worktree of `c146efeb`.
  - It is already recorded in BACKLOG as "t/backlog-roundtrip-live.t CHANGELOG
    round-trip fails".
  - Reproduce: `prove -v t/backlog-roundtrip-live.t`.

## Deviations
- **TC-4 `'4'` (a shared top-level task-num)**: the e-plan expected a refusal. The final
  code keeps the baseline behaviour: the first directory, top-level, exit 3.
  - Detecting the collision needs a whole-tree enumeration, measured at ~0.6 s on
    every inheritance call, which is every phase.
  - The case is now `TC-4b`, which asserts the baseline behaviour. Refusing
    collisions belongs to the BACKLOG collision detector ("Task creation does not
    detect task-identifier collisions (task-num or slug)").
  - The TC-4 slot is taken by a leaf-matches-nothing input.
- **Changes made in this phase**: the NFR1 regression fix is code. Both
  context-inheritance backends changed and their hashes were refreshed (OURS). The
  changes are reviewed below.
- **Correction to f's record.** f says that the fixes it applied after round 2 would be
  covered by this phase's review. That is wrong: they were committed in f's own
  checkpoint (`517c1e08`), which is this phase's review anchor, so this changeset does
  not include them.
  - Those fixes are unreviewed by any lens: `resolve_num_first`, the worktree-anchored
    destination, single-quoted skill values, `Branch:` ordering and the control-char
    refusal, the inheritance flags, the `hierarchy` `branch` key, and the doc fixes.
  - "Their tests pass" was wrong for two of them: no test checked the control-char
    refusal or the `Branch:` ordering. Round 3 found this.
  - The owner had round 3 run over f + g together. It is recorded in f, and its fixes
    brought the missing tests.

## Review: testing-exec

Run key: `517c1e081527-1790202015` (changeset-context: present; run-attribution: ok)

### Security Review

**State**: no findings

Report: not preserved — `no findings` (review-report-preserve: nothing to preserve)

### Best-Practice Review

**State**: findings

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/changeset-reviews/testing-exec/517c1e081527-1790202015/best-practice.md`

Run key: `517c1e081527-1790202015` (changeset-context: present; run-attribution: ok)

**Applied after this round, not yet reviewed.** The finding was that a shared task-num
resolved differently depending on how many sources were given, with the fast path
copied into both backends.
- `resolve_num_first` now has `resolve_arg`'s signature and shares its body
  (`_coalesce`).
- Both backends make one call to it.
- TC-4b gains the multi-source, empty-flag, conflicting and agreeing cases.

## Coverage Report
Every AC has an automated or scripted TC; TC-18 is manual, as planned.
- New: `t/inheritance-task-id.t` (8 subtests) and `t/template-copier-branch.t`
  (3 subtests).
- Extended: `t/taskpath.t` (+3), `t/versionrouter.t` (+1), `t/validate-config.t`,
  `t/cwf-project-template.t` and `t/taskpath-parent-branch-ancestry.t`.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned TCs pass, and NFR1 passes at baseline speed after the fix made in this
phase. The one suite failure predates the task and is on the backlog.

## Lessons Learned
- The NFR1 baseline worktree was created with raw `git worktree add/remove`, not the
  guarded EnterWorktree/ExitWorktree process. No work was lost, but that is the class
  `worktree-process.md` exists to prevent.
- A checkpoint is a review boundary. Fixes committed in f's checkpoint fell outside g's
  window.
