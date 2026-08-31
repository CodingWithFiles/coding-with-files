# Normalise copier phase filter, unique letters - Testing Execution
**Task**: 263 (hotfix)

## Task Reference
- **Task ID**: internal-263
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/263-normalise-copier-phase-filter-unique-letters
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

`prove -r t/` — **Files=94, Tests=1657, Result: PASS.** Every case below was run
under `prove -v` and its individual assertion lines read back, not inferred from
the file-level `ok`.

### Functional Tests

Unit — `t/workflowfiles-duplicate-phase-letters.t` (new file, 14 assertions):

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| U-1 | Empty input | Empty list | Empty list | PASS | |
| U-2 | Complete a–j set | No collisions | No collisions | PASS | The case that must never regress; makes AC4.2/AC-C true |
| U-3 | Names failing `phase_entry_name` | Ignored, not grouped | Ignored | PASS | Underscore, out-of-range `k`, bare `README` |
| U-4 | One letter claimed 3× | 1 pair, all 3 entries, sorted | As expected | PASS | Pins AC3.2's "every colliding entry", not two |
| U-5 | Two letters, hostile order | 2 pairs, `b` before `d`, inner sorted | As expected | PASS | A hash return would make this flaky |
| U-6 | Scalar context | `2` (letters, not entries) | `2` | PASS | Rewritten during review — see note below |
| U-7 | `undef` entries | Ignored, not grouped | Ignored | PASS | Added in exec; nothing pinned the guard |
| U-8 | Derived `.md` names | Ignored, **not fatal** | Ignored | PASS | Rewritten in `g-`: the `croak` it first asserted was a report-suppression primitive |
| U-9 | Wide character in a name | Ignored, not grouped | Ignored | PASS | Added in `g-` from a best-practice finding |

Integration, copier harness — `t/template-copier-symlink-refusal.t`
(`plan tests` 42 → 68):

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-9 | `README` in the type directory | **INVERTED**: rc 0, exactly one warning naming it, not copied | As expected | PASS | The copier and `validate` now agree on this entry (OD-1) |
| TC-13 | One extra valid `d-` symlink | rc≠0, one `[CWF] ERROR:` naming letter and both entries, no `$dest` | As expected | PASS | Also asserts no `ln -sfn` text |
| TC-14 | Extra `d-` and extra `b-` | Two error lines, `b` before `d`, no `$dest` | As expected | PASS | "One line per letter" is decided at the emit site |
| TC-15 | Valid `d-` symlink + regular file `d-alternate-plan.md.template` | Refused as a **collision** | As expected | PASS | Pins AC3.5's input set; unreachable from a unit test |
| TC-16 | Hostile name with **no** `.template` suffix | rc 0, one warning, `\x0a` escaped, no forged `[CWF] ERROR:` | As expected | PASS | Reaches the escaped path for the first time |
| TC-17 | `.DS_Store` + `sub/` directory | rc 0 (**creation still succeeds**), one refusal each | As expected | PASS | Pins OD-7 and that stray ≠ abort |
| TC-18 | Unmodified feature set | `**Next Action**: /cwf-requirements-plan` | As expected | PASS | Nothing pinned `nextAction` before. A **prospective guard** — it would have passed pre-263 too |
| TC-19 | `a-task-plan.md` (a derived name) in the type directory | Refused, rc 0, **not fatal** | As expected | PASS | Added in `g-`: the readdir-reachable path the removed `croak` would have made fatal |
| TC-20 | Wide-character entry name | rc 0, one legible warning, no wide-char warning | As expected | PASS | Added in `g-`; the refusal path this task widened, under `-CDSLA` |
| TC-1..TC-8, TC-10..TC-12 | Pre-existing | Pass **unchanged** | Pass unchanged | PASS | No assertion edited to fit the implementation |
| TC-4, TC-5 | Provisional-on-OD-1 comment | Comment deleted, assertions unchanged | As expected | PASS | OD-1 settled in favour of classifying every entry |

Integration, `validate` — `t/validate-templates.t`:

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-V13 | Two `d-` entries | `TEMPLATES`/`phase-letter` violation naming both, `file` = the directory, no `ln -sfn` | As expected | PASS | Planned as TC-19 |
| TC-V14 | Mixed valid+invalid | Collision **and** the per-entry `type` violation | As expected | PASS | Planned as TC-21; the divergence a wrong input set would hide |
| TC-V15 | The real repository | No `phase-letter` violation | None | PASS | Planned as TC-20; read-only against the actual tree |

Integration, the enumerator — `t/workflowfiles-v21.t`:

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-22 | Two `d-` entries in a type directory | One diagnostic **and the full set returned** | Full set returned, one warning | PASS | The subtask-gate regression test (AC5.1/AC5.2) |
| TC-23 | Missing type directory | Empty list + `carp`, unchanged | Unchanged | PASS | Pre-existing case, still green — no fourth empty-return path |
| — | Collision warning key | A repeat call for the same directory is silent | Silent | PASS | Added in exec: pins the distinct `%_warned_dirs` key |

### Non-Functional Tests

- **Security** — TC-16 (a control byte in a newly-reachable name is escaped and
  forges no report line); TC-13 and TC-11 assert no `ln -sfn` or other
  copy-pasteable command text in either sink. A grep of the three changed source
  files for `rmtree`/`remove_tree` returns nothing (AC3.4). PASS.
- **Reliability** — TC-13/TC-14/TC-15 each assert `!-d $dest`; the pre-existing
  TC-3 and TC-7 no-partial-task paths still pass, so all three agree that a
  fatal path writes nothing. PASS.
- **Usability** — every new message names the offending entry; TC-13 asserts the
  letter *and* both names appear. Amended during the exec review: the message no
  longer delegates to `cwf-manage validate`, which cannot see a
  project-defined type. PASS.
- **Performance** — **not tested, by plan.** NFR1's claim is one extra
  `classify_entry` call per stray file over a ~10-entry directory plus one
  in-memory pass. A timing assertion here would measure the test host.

### System — AC-C

One task of each of the five supported types created from the current tree and
`diff -r`'d against the Step 0 pre-edit baseline: **empty**, for the file set,
the generated file *contents* and stderr. The only difference is the
destination path each run echoes on stdout, which is the probe directory's own
name. Re-run after the exec-review fixes and still empty.

### Gate checks

- `prove -r t/` — **PASS** (Files=94, Tests=1657).
- `cwf-manage validate` — **`[CWF] validate: OK`**, with all four re-recorded
  hashes and their permissions consistent.
- `plan tests =>` counts match actual (76 in the copier harness; the new unit
  file uses `done_testing` after a review finding).

## Test Failures

**None outstanding.** Two transient failure states were seen and both are
recorded rather than smoothed:

1. **Four `cwf-manage` test files failed mid-implementation** —
   `cwf-manage-fix-security.t`, `cwf-manage-update-end-to-end.t`,
   `cwf-manage-update-migrate.t`, `version-records-commit-sha.t`. Reproduction:
   edit any file listed in `.cwf/security/script-hashes.json` and run `prove -r
   t/` before refreshing its `sha256`. They resolve on the refresh. This is the
   integrity gate reporting correctly, not a flake — worth knowing, because
   during a multi-file change it looks like four unrelated regressions.
2. **`plan tests => 69` against 68 actual** — a miscount when the new cases were
   added, caught immediately by the plan count doing its job. Corrected to 68.
   This is the hazard `e-testing-plan.md` names ("a stale plan count is a silent
   pass") failing loud in the direction it is meant to.

## Coverage Report

- **Every AC in `b-requirements-plan.md` is named by at least one case above**,
  and no case is named by an AC that does not exist.
- **Critical paths, 100%**: the collision refusal (FR3 — TC-13/14/15), the
  enumerator's return-the-full-set behaviour (FR5 — TC-22, the gate-bypass
  regression), and the escaping of untrusted names in both new messages
  (NFR4 — TC-16, TC-13).
- **Regression**: the whole of `t/template-copier-symlink-refusal.t` is green
  apart from TC-9, whose assertion inverted by design. No pre-existing
  assertion was edited to fit the implementation.
- 34 new assertions in the copier harness, 15 in the new unit file, 3 new
  `validate` subtests, 2 new enumerator subtests.
- **Red-state provenance**, per a best-practice finding: TC-9 (inverted), TC-13,
  TC-14, TC-15, TC-16, TC-19 and TC-20 could not pass against pre-263 code —
  the collision check, the prefilter removal and the widened refusal path do
  not exist there. TC-18, U-2 and TC-V15 are **prospective guards or invariance
  assertions**, true in both states by design; TC-18 in particular would have
  passed against the old `name_to_action` too, and its value is guarding the
  `.md` leak the plan review caught, not demonstrating a defect.

### Deviations from e-testing-plan.md

Three, all recorded rather than silent:

1. **Case homes.** The `validate`-level cases went into `t/validate-templates.t`
   as TC-V13..TC-V15 rather than into `t/validate-templates-classify-entry.t` as
   TC-19..TC-21, and the enumerator cases into `t/workflowfiles-v21.t` rather
   than a new file. Both target files are scoped by their own headers to exactly
   these subjects; the classify-entry file exists for the one property
   `validate` *cannot* observe, which is not what a set-level collision is. Same
   coverage, correct homes.
2. **Cases added beyond the plan.** U-7 (`undef` entries), U-8 (derived `.md`
   names), U-9 (wide character), TC-19 (a derived name through `readdir`),
   TC-20 (a wide-character entry name) and the collision-warning-key subtest.
   All but the last came from the two exec-phase reviews; the last pins a
   deviation the exec made from the implementation plan's own wording.
3. **U-6 rewritten.** As planned and first written it used `my $n = () = ...`,
   which imposes *list* context and counts — so it passed without touching the
   scalar-context contract it claimed to pin. The best-practice reviewer caught
   it. It is now a true scalar-context call.
4. **U-8 inverted between phases.** Written in `f-` to assert a `croak`; the
   `g-` security review showed the `croak` was itself a defect, so U-8 now
   asserts the opposite — the input is ignored, not fatal. Recorded because a
   case that flips its expectation is exactly the kind of change that should be
   argued rather than quietly made.

## Changeset Reviews

Two reviewers (this phase's MAP is two by design, not a shortfall — see
`%PHASE_LENS_OVERRIDE` in `CWF::TaskState`) against a 3129-line changeset, 425
production, anchor `0559af7`. Both returned `findings`; `changeset-context:
present`. **One is a genuine defect this task introduced and it is fixed**; the
rest are applied or answered below. Re-verified after the fixes: `prove -r t/`
**PASS** (Files=94, Tests=1657), `cwf-manage validate` **OK**, AC-C diff
**empty**.

### Security Review

**State**: findings

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/changeset-reviews/testing-exec/security.md`

1. **The `croak` guard added in `f-` was a report-suppression primitive.**
   Correct, and it is my defect. The `f-` phase added a `croak` to
   `duplicate_phase_letters` for the derived-`.md` input shape, treating it as
   a caller-contract violation. It is not: **all three callers pass raw
   `readdir` output**, so the guarded argument is *filesystem content*. One
   regular file named `a-task-plan.md` in a template directory — the exact
   shape CwF itself generates, so a stray copy is plausible — would die inside
   `cwf-manage`'s single `my @all_violations = (...)` expression, which has no
   `eval` on that path, abandoning the **entire** violation report: the sha256
   results, the permission results and the deliberately un-silenceable
   section-refs check included. A guard hostile content can trip is worse than
   the mistake it guards against.
   **Fixed**: the `croak` is removed and replaced by a note at the sub stating
   why it is *not* enforced. Verified against the real module in a temp tree —
   the planted file now yields `entry-name: a-task-plan.md`, one ordinary
   violation, and `validate` completes. Test coverage moved with it: U-8 now
   asserts the input is ignored rather than fatal, and **TC-19** covers the
   readdir-reachable path the reviewer correctly noted nothing exercised
   (U-8 tested only a direct call).
   The *underlying* fragility — a die in any validator silences the whole
   report — predates this task and is now **recorded in `BACKLOG.md`** as
   High. There is no live trigger after this fix; the next one is one edit
   away.
2. **`Templates.pm` claimed the escape defends the `", "` separator.** It does
   not — `_escape` substitutes only `[\x00-\x1f\x7f]`, so a literal comma-space
   survives it in either order. The real defence is the name bound. **Applied**:
   the comment now says which invariant is load-bearing, so a reader who widens
   the input does not inherit a promise that was never implemented.
3. **The `$type_dir` bound claim was overstated.** `validate_task_type` bounds
   `$type`; `$base` is the checkout path and is bounded by nothing. **Applied**:
   the comment is narrowed to the one component it is true of.

### Best-Practice Review

**State**: findings

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/changeset-reviews/testing-exec/best-practice.md`

1. **`$@` read after an intervening `Test::More` call in U-8.** Correct — `$@`
   is a global any nested `eval` (including one in a destructor during
   unwinding) can reset, so the assertion passed for a reason adjacent to the
   one it names. **Resolved by the security fix**: U-8 no longer uses `eval` at
   all, because the behaviour it asserts is no longer a throw.
2. **`plan tests =>` versus `done_testing` — two conventions in one
   changeset.** The reviewer is right about my justification and I withdraw it:
   what the count caught was a defect *the count itself introduced*, not one in
   the code under test, so it is not a meaningful assertion here. **Not
   changed**, and deliberately: `t/template-copier-symlink-refusal.t` carried
   `plan tests =>` before this task, and converting a pre-existing file's
   convention is scope this hotfix should not take. The count is updated to 76.
   Recorded so the choice is visible rather than inherited by accident.
3. **No red state recorded, and the cases are not all alike.** A fair catch.
   Stated explicitly: **TC-13, TC-14, TC-15, TC-16, TC-19, TC-20 and the
   inverted TC-9 could not pass against pre-263 code** — the collision check,
   the prefilter removal and the widened refusal path do not exist there.
   **TC-18, U-2 and TC-V15 are prospective guards, not demonstrations**: TC-18
   would have passed against the old `name_to_action` too (it stripped
   `.md.template` and produced the same string), and its whole value is
   guarding the `.md` leak the plan review caught; U-2 and TC-V15 are
   invariance assertions true in both states by design.
4. **No wide-character case in a file declaring `use utf8;`.** Live rather than
   theoretical: `phase_entry_name`'s `[a-z-]` class rejects a UTF-8 entry name,
   so it lands on the refusal path *this task widened*, under
   `PERL5OPT=-CDSLA`. **Applied**: **TC-20** asserts the refusal renders it as
   one legible line with no wide-character warning and creation still succeeds;
   **U-9** asserts the predicate ignores rather than groups it.
5. **New test file was `100644` with a shebang.** **Applied** — `0755`, matching
   the two sibling files edited alongside it.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
