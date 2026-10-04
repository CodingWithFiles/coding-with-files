# Staging leak, validate containment, num collisions - Implementation Plan
**Task**: 295 (bugfix)

## Task Reference
- **Tracker ID**: internal-295
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/295-staging-leak-validate-containment-num-collisions
- **Template Version**: 2.1
- **Review Anchor**: c7969b33fc40d6323f69127d0ad9a14967ec96f0
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement `c-design-plan.md` D1–D3, plus D4 if the owner accepts it, with a failing test
first for each requirement.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/security-review-changeset` — D1: private index from the
  first index-reading git call. Remove the END block, the INT/TERM handlers and the
  live-index `git reset`.
- `.cwf/scripts/cwf-manage` — D2: `_run_validator`, fail-sticky `%validator_ok`, the
  reader-gate change, the baseline gate, note gating, and validator `use` → `require`.
- `.cwf/scripts/command-helpers/template-copier-v2.1` — D3:
  `refuse_identifier_collision`, called from `main`; `refuse_unreadable`, also used by
  `construct_destination`.

### Supporting Changes
- `.cwf/security/script-hashes.json` — refresh `sha256` for the three scripts above, in
  the same commit as each edit. The recorded permissions are unchanged: `cwf-manage`
  0700, `security-review-changeset` 0500, `template-copier-v2.1` 0700.
- `t/security-review-changeset.t` — new subtests for FR1 (AC1, AC2, copy failure).
- `t/cwf-manage-validator-containment.t` — **new**: FR2, FR3 and NFR4 (AC3–AC6).
- `t/template-copier-collision.t` — **new**: FR4–FR8 (AC7–AC9).
- `.claude/skills/cwf-new-task/SKILL.md` — D4 wording, **only if the owner accepts**.
- `BACKLOG.md`, `CHANGELOG.md` — retire the three entries via `backlog-manager retire
  --task=295`:
  - "security-review-changeset leaves intent-to-add entries staged when its restore hits
    index.lock";
  - "A die in any validator silences the whole cwf-manage report";
  - "Task creation does not detect task-identifier collisions (task-num or slug)".

- **Deletes**: @UNTRACKED_TO_RESET, $MAIN_PID

## Implementation Steps
### Step 1: D1 — `security-review-changeset` (FR1)
- [ ] Tests first (`t/security-review-changeset.t`). Confirm they fail on the current
  code:
  - (a) Live index bytes unchanged with a stat-dirty tracked file plus an untracked
    file, on a normal exit and on the over-cap `exit 2`.
  - (b) The run succeeds with the live index unwritable.
  - (c) Output parity: the same file list, numstat counts and cap decision as before,
    against a fixture with both tracked and untracked changes.
  - (d) A failed copy exits 1, names both paths, and leaves the live index unchanged.
  - (e) A stale private index from an earlier run, with no live index, is not reused.
- [ ] Move the `scratch_dir` resolution (now `:472-477`) above the first index-reading
  call (`list_changed_files`, called around `:418`).
- [ ] Add the private-index setup right after it, in this order:
  - resolve the live path with `capture_git('rev-parse', '--path-format=absolute',
    '--git-path', 'index')`;
  - `unlink` the private path. A failure other than ENOENT is fatal, exactly like a
    failed copy (robustness finding 5);
  - `File::Copy::copy` it if the live index exists, else skip. On a failed copy, `warn`
    naming both paths with `$!`, then `exit 1`;
  - set `$ENV{GIT_INDEX_FILE}` to the absolute private path.
- [ ] Delete the END block (`:284-293`) and `@UNTRACKED_TO_RESET`/`$MAIN_PID`, plus the
  `$SIG{INT}`/`$SIG{TERM}` handlers and their assignment (`:447-451`). Keep `git add -N`
  as is.
- [ ] `git_check`'s child (`:1540`): `exec(...) or exit 127` becomes
  `POSIX::_exit(127)`. Replace the guard comment (`:1536-1539`) with one line saying
  why: a forked child must not run inherited END blocks or `File::Temp` cleanup
  (security finding 2).
- [ ] Update the stale comments:
  - the header (`:38-39`) and the Task 194 block (`:266-283`): rewrite to describe the
    private index;
  - `:441-443`;
  - the run-boundary limitation (`:491-492`): extend it to name the private index.
- [ ] Refresh the hash; `chmod 0500`.

### Step 2: D2 — `cwf-manage` containment (FR2, FR3, NFR4)
- [ ] Tests first (`t/cwf-manage-validator-containment.t`). Build the fixture with
  `CWFTest::Fixtures::install_cwf`/`validate_repo` (`t/lib/CWFTest/Fixtures.pm:503-514`),
  which copies this checkout's `.cwf/` (so the script's own `use lib` picks up the
  fixture's lib) and fills in the manifest paths (misalignment finding 2). Then replace one
  `CWF/Validate/*.pm` per case.
  - A replaced module also raises its own SECURITY sha256 row, so "exit non-zero" proves
    nothing. Each case asserts the **`internal-error` row for that validator**, plus one
    other validator's output still present.
  - `CWFTestShim::BrokenTreeAt` does not fit case (f): it patches in `INIT`, and the
    runtime `require` would load over it. Case (f) uses a replaced module that throws a
    broken tree instead.

  The cases:
  - (a) A blessed object whose `""` overload returns `''` and whose `bool` returns false:
    expect `internal-error: unknown`. Plain `die ''` and `die 0` are not enough: Perl turns
    them into "Died at …" and "0 at …" (robustness finding 4).
  - (b) `die { ref => 1 }`.
  - (c) A module with a syntax error.
  - (d) `die "a\x1b[31mb\nsecond line"`: reported on one line, control byte replaced.
  - (e1) Only `Security::validate` dies, (e2) only `validate_install_manifest` dies, (e3)
    both die. In every one, a reader stub with a spawn marker (the
    `cwf-manage-section-refs-guard.t` pattern) is never spawned (security finding 1,
    robustness finding 1).
  - (f) A tree validator throws a broken tree: exit 65, and the Security report is printed.
  - (g) Workflow fails: the baseline prints "not applied", and the history/baseline line
    output still appears.
- [ ] Add `_run_validator($name, $code)` beside `_error_line`, with the `%VALIDATOR_CATEGORY`
  table: Agents→AGENTS, Config→CONFIG, Consistency→CONSISTENCY, Hooks→HOOKS,
  PerlConventions→CONVENTIONS, SectionRefs→SECTION_REFS, Security→SECURITY,
  TemplateRefs→TEMPLATE_REFS, Templates→TEMPLATES, Workflow→WORKFLOW. It works as
  follows:
  - `eval { @r = $code->(); 1 }` or: copy `$@`, then `rethrow_if_broken`;
  - an empty error becomes `unknown`;
  - the error is reported through `_error_line`;
  - it returns the rows, or the one internal-error row.
  - **`%validator_ok` is fail-sticky**: `$validator_ok{$name} = $ok && ($validator_ok{$name}
    // 1)`. The two Security calls are contained separately, so one failing never loses
    the other's rows, and either failure keeps the reader gate shut.
- [ ] **No `_run_note`** (improvements finding 1): every note accessor only returns a
  package variable, so the only way one can die is when its module did not run, and the
  `%validator_ok` gate covers that. Each note block is wrapped in `if ($validator_ok{X})`
  and nothing else. The existing gate-note `eval` (`:1033-1043`) is untouched; it guards
  `next_task_num`, which is not a validator (misalignment finding 1).
- [ ] Replace `use CWF::Validate::*` (`:31-33`, `:38-44`) with a `require` inside each
  `$code`. Add `require CWF::Validate::Security;` at the top of `_manifest_records`.
- [ ] Route the Security pair (`:834-837`), Consistency (`:894`), Workflow (`:898`) and the
  remaining list elements (`:977-989`) through `_run_validator`. Leave the phase-set block
  as is, and add a comment saying why (design D2).
- [ ] Reader gate (`:851-853`): wrap `_manifest_records` so that a die means unrecorded.
  `$reader_verified` also requires `$validator_ok{Security}`.
- [ ] Baseline (`:941`): skip `PhaseBaseline::report` and take the existing "not applied"
  branch when `!$validator_ok{Workflow}`.
- [ ] Gate these note blocks, and only these:
  - the SectionRefs counts (`:1013-1019`) on SectionRefs;
  - Workflow off-set (`:1063-1073`), unrecorded and malformed-header (`:1079-1089`) on
    Workflow;
  - Config obsolete keys (`:1100-1103`) on Config;
  - Security under-permissive (`:1111-1132`) on Security.

  The history and baseline line output (`:1091-1096`) stays unconditional (robustness
  finding 2).
- [ ] Refresh the hash; `chmod 0700`.

### Step 3: D3 — `template-copier-v2.1` (FR4–FR8)
- [ ] Tests first (`t/template-copier-collision.t`, using the `template-copier-stack.t`
  fixture pattern):
  - explicit-num collision;
  - slug collision at top level, and with an existing subtask;
  - a subtask-level num collision;
  - an unreadable descendant (FR6);
  - an unreadable task root, for a top-level **and** a subtask num (FR6);
  - a re-run (FR7);
  - a path with a control byte rendered via `diag_path`.

  Each refusal also asserts that no directory was created and that the exit code is 2.
- [ ] Add `refuse_identifier_collision(\%params)`:
  - one `eval` around `enumerate_tasks(undef, on_unreadable => sub { push @gaps, $_[0] })`;
  - on failure, `my $where = CWF::TaskPath::trap_unreadable($@)` (`TaskPath.pm:472`).
    It rethrows anything that is not Unreadable, unchanged, and returns the detail. A
    broken tree never arrives here: untrapped, it exits 65 inside `broken_tree`.
  - Refuse naming `$where` **as is**: `Unreadable->new` has already passed it through
    `diag_path`, so it is not rendered twice (improvements finding 2).
  - The `on_unreadable` descendant paths and the colliding task's path go through
    `diag_path`.
  - Then the per-record rules from design D3, in order.
  - Each refusal is `[CWF] ERROR: …`, then `exit 2`.
- [ ] Factor the refusal into one `refuse_unreadable($where)` used in two places: the
  collision check, and `construct_destination`'s `resolve_any` for a subtask's parent
  (`:316`). Today an unreadable root dies uncaught there (exit 255), before the collision
  check runs (robustness finding 3).
- [ ] Call it in `main` after `settle_destination` (`:877`).
- [ ] Update the stale comment at `:311-315` ("refusing it at creation is the BACKLOG
  collision detector's job").
- [ ] Refresh the hash; `chmod 0700`.

### Step 4: Documentation and backlog
- [ ] D4: SKILL.md line 47, only if the owner accepted it.
- [ ] Retire the three BACKLOG entries: one `backlog-manager retire --task=295
  --exact-title='<title>'` call each, using the titles under Supporting Changes
  (misalignment finding 3).

### Step 5: Validation
- [ ] `prove -r t/` green.
- [ ] `cwf-manage validate` clean; `fix-security` on sight for any permission drift.
- [ ] Every new test confirmed failing before its fix (recorded in f-).

## Code Changes
Line numbers above are against the baseline (`1890e2a9`). The shapes are fixed in
`c-design-plan.md` D1–D3, as amended above at implementation review: no `_run_note`;
`trap_unreadable` for D3; `POSIX::_exit` in `git_check`.

The one non-obvious idiom is the catch, which now exists once, in `_run_validator`:

```perl
my @r;
unless (eval { @r = $code->(); 1 }) {
    my $err = $@;                       # copied before anything can clobber it
    $err = 'unknown' unless defined $err && length "$err";
    CWF::TaskPath::rethrow_if_broken($err);
    ...                                 # _error_line($err) into the row / stderr line
}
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

## Plan Review — implementation

Plan revision reviewed: `21b79f38dab80ac8344346591172761a2488f20c`
Run key: `21b79f38dab8-1791129159`

Mechanical check: two `path-advisory` (the two new test files, expected) and two `symbol`
findings for `@UNTRACKED_TO_RESET`/`$MAIN_PID` (references are the script being edited,
historical task docs, and the BACKLOG entry this task retires).

### Security Review

**State**: findings

Summary: if the two Security integrity calls are wrapped separately under one ok-flag, a later success can mask an earlier failure and let validate execute an unverified markdown reader; and removing the fork-site guard comment leaves `exit 127` in a forked child where `POSIX::_exit` should be used

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/implementation/21b79f38dab8-1791129159/security.md`

### Best-Practice Review

**State**: findings

Summary: the error-catching block that keeps a dying validator from silencing the cwf-manage report is hand-copied into both new wrappers on top of existing copies that have already drifted; share it in one helper (advisory)

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/implementation/21b79f38dab8-1791129159/best-practice.md`

### Improvements Review

**State**: findings

Summary: the per-note containment wrapper guards accessors that only return package variables, which the validator-ran gate already protects, so the gate alone suffices; the collision check hand-rolls the existing trap_unreadable helper and would render its already-scrubbed path a second time

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/implementation/21b79f38dab8-1791129159/improvements.md`

### Robustness Review

**State**: findings

Summary: Security-pair success flag is overwritten by the second call so the reader gate can open after Security::validate died; note-gating range would suppress the baseline "not applied" line; subtask creation with an unreadable task root dies uncaught before the collision check; empty-error containment branch untested; private-index unlink failure unchecked allows stale reuse

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/implementation/21b79f38dab8-1791129159/robustness.md`

### Misalignment Review

**State**: findings

Summary: the new advisory-note wrapper in cwf-manage duplicates the existing gate-note catch without saying which survives, and its stated wrap range includes log lines with no validator to gate on; the new containment test hand-rolls a fixture that CWFTest::Fixtures::install_cwf already provides; the backlog retire call omits its required entry selector

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/implementation/21b79f38dab8-1791129159/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All steps done; deviations recorded in f-implementation-exec.md Step Results.

## Lessons Learned
The existing suites caught the missing `chomp` on the first private-index run; keep running them before the new cases.
