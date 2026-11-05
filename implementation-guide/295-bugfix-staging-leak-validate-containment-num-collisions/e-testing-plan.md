# Staging leak, validate containment, num collisions - Testing Plan
**Task**: 295 (bugfix)

## Task Reference
- **Tracker ID**: internal-295
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/295-staging-leak-validate-containment-num-collisions
- **Template Version**: 2.2
- **Review Anchor**: 4c83e1d40ba646379e92c86913d6bd1c9225c886

## Goal
Show that every acceptance criterion in `b-requirements-plan.md` (AC1–AC10) holds, with
each new test failing on the baseline (`1890e2a9`) before its fix lands.

## Test Strategy
### Test Levels
- **Integration (primary)**: each helper runs as a subprocess against a temporary git
  repository, which is how adopters run it. All three fixes are about process-level
  behaviour (the index on disk, the exit code, stderr), so this is the level that proves
  them.
- **Regression**: the existing suites for the three helpers
  (`t/security-review-changeset*.t`, `t/cwf-manage-*.t`, `t/template-copier-*.t`) and the
  full `prove -r t/`.
- No unit level: the new subs are small and private, and their observable contract is
  the helper's output.

### Coverage Targets
- Every AC has at least one test case. Every new branch has one: copy failure, unlink
  failure, the stale private index, each containment path, each refusal rule and the
  re-run skip.
- **Fail-first**: each new test case is run against the unfixed script and recorded
  failing in `f-implementation-exec.md` before the fix lands.

## Test Cases
### A. `security-review-changeset` (FR1) — `t/security-review-changeset.t`
- **TC-A1 (AC1, normal exit)**
  - **Given** a repo with a committed file made stat-dirty (`touch`, mtime moved forward)
    and one untracked file.
  - **When** the helper runs for a wf step.
  - **Then** the sha256 of `.git/index` is identical before and after; `git status
    --porcelain` still shows the untracked file as `??`.
- **TC-A2 (AC1, exit 2)**
  - **Given** TC-A1's fixture with `--max-lines` set below the changeset size.
  - **When** the helper runs.
  - **Then** it exits 2 and `.git/index` is byte-identical.
- **TC-A3 (AC1, no live-index write possible)**
  - **Given** TC-A1's fixture with the repository's `.git` directory made read-only
    (`chmod 0500`, restored in cleanup). Git replaces the index by creating `index.lock`
    in `.git`, so this blocks every live-index write.
  - **When** the helper runs.
  - **Then** it exits 0 and produces its changeset. On the baseline it fails, because
    `git add -N` cannot write.
  - Skipped when running as root (the mode would not bind).
- **TC-A4 (AC2, output parity)**
  - **Given** a fixture with a modified tracked file, a new tracked (staged) file and an
    untracked file.
  - **When** the helper runs.
  - **Then** the changeset file lists all three, and the line counts and cap decision
    equal the values asserted by the existing parity subtests. The existing untracked-file
    subtests from Task 194 must keep passing unchanged.
- **TC-A5 (copy failure)**
  - **Given** the private-index path in scratch pre-created as a **directory**, so both the
    unlink and the copy fail.
  - **When** the helper runs.
  - **Then** it exits 1, stderr names the path, and `.git/index` is byte-identical.
- **TC-A6 (stale private index)**
  - **Given** a repo with no `.git/index` yet (fresh `git init` plus untracked files only)
    and a leftover private index from an earlier run that holds an extra path.
  - **When** the helper runs.
  - **Then** the changeset does not contain the leftover's extra path.
- **TC-A7 (fork child)**
  - **Given** a run whose `git_check` exec fails, with `PATH` set so `git` resolves for
    capture but not for the forked check. If this cannot be arranged portably, assert it
    by inspection in g- and record that instead.
  - **Then** no parent-owned temp file is removed. This is a regression guard for
    `POSIX::_exit`.

### B. `cwf-manage validate` containment (FR2, FR3, NFR4) — `t/cwf-manage-validator-containment.t`
Fixture: `CWFTest::Fixtures::install_cwf`/`validate_repo`, then one
`CWF/Validate/*.pm` replaced per case. Each case asserts the `internal-error` row for
the replaced validator, and that the rows or OK line of one untouched validator are still
present. A replaced module also yields its own SECURITY sha256 row, so the exit code alone
proves nothing.
- **TC-B1 (AC3, false/empty die)**: Templates' `validate` dies with a blessed object whose
  `""` returns `''` and whose `bool` is false → a `TEMPLATES` row with
  `internal-error: unknown`; exit non-zero.
- **TC-B2 (AC3, reference die)**: Agents dies with a hashref → an `AGENTS` internal-error
  row whose detail is one line.
- **TC-B3 (AC3, load failure)**: Hooks has a syntax error → a `HOOKS` internal-error row;
  the Security rows are present.
- **TC-B4 (AC4, rendering)**: TemplateRefs dies with `"a\x1b[31mb\nsecond line"` → the
  row's `Actual` is one line, contains `a?[31mb`, and contains no `second line` and no
  ESC byte.
- **TC-B5a/b/c (AC5)**: only `Security::validate` dies / only
  `validate_install_manifest` dies / both die, with the reader stub marker in place (the
  `cwf-manage-section-refs-guard.t` pattern). In every case the marker file is never
  created, the SECTION_REFS "checker skipped" row is present, and so is the SECURITY
  internal-error row.
- **TC-B6 (AC6, broken tree)**: Workflow's `validate` throws a broken tree
  (`CWF::TaskPath::broken_tree` under the trap) → exit 65; the Security report precedes the
  banner.
- **TC-B7 (AC6, Security failure on the exit-65 path)**: TC-B6 combined with
  `Security::validate` dying → exit 65, and the SECURITY internal-error row is printed.
- **TC-B8 (baseline gate)**: Workflow dies normally → stdout has the "phase baseline not
  applied" line and the phase-set history lines; no Workflow note lines.
- **TC-B9 (regression)**: an unmodified fixture still validates exactly as before
  (`t/cwf-manage-phase-set-history.t`, `t/cwf-manage-phase-baseline.t`,
  `t/cwf-manage-section-refs-guard.t` all green).

### C. Task creation collisions (FR4–FR8) — `t/template-copier-collision.t`
Fixture: the `t/template-copier-stack.t` pattern. Each refusal asserts exit 2, an
`[CWF] ERROR:` line naming the existing task, and the task tree unchanged (no new
directory).
- **TC-C1 (AC7, num)**: Given `5-chore-alpha`, when creating `--task-num=5
  --description=beta` → refused, naming `5-chore-alpha`.
- **TC-C2 (AC7, slug top level)**: Given `5-chore-alpha`, when creating `--task-num=6
  --description=alpha` → refused.
- **TC-C3 (AC7, slug vs subtask)**: Given `5-chore-alpha/5.1-bugfix-gamma`, when creating
  `--task-num=6 --description=gamma` → refused.
- **TC-C4 (AC7, subtask num)**: Given `5-chore-alpha/5.1-bugfix-gamma`, when creating
  `--task-num=5.1 --description=delta` → refused.
- **TC-C5 (AC8, unreadable descendant)**: Given `5-chore-alpha` at mode 0000, when
  creating `--task-num=6 --description=beta` → refused, naming the unreadable path.
  Skipped as root.
- **TC-C6a/b (AC8, unreadable root)**: Given `implementation-guide/` at mode 0000, when
  creating top-level `6` / subtask `5.1` → each refused on exit 2 with the path, never
  exit 255. Skipped as root.
- **TC-C7 (AC9, re-run)**: Given a task created once, when the identical create runs again
  → exit 0, the `Branch:` line is printed, and the existing files are reported as
  overwritten, as today.
- **TC-C8 (NFR2, rendering)**: a colliding existing directory whose slug portion holds a
  byte rendered visible by `diag_path` (if the dirname grammar permits none, use the
  unreadable-path case with a control byte in a non-task sibling path) → no raw control
  byte on stderr.
- **TC-C9 (regression)**: the existing `t/template-copier-*.t` suites stay green; the
  auto-numbered path (`next-num`) still creates.

### Non-Functional Test Cases
- **Performance (NFR1)**: no benchmark. By inspection in g-, the added git calls are one
  `rev-parse` in `security-review-changeset` (the owner-visible NFR1 relaxation) and none
  elsewhere.
- **Security (NFR4)**: TC-B5a/b/c (the reader gate), TC-B4 and TC-C8 (rendering).
- **Reliability (NFR5)**: all tests use temporary repositories (`isolate_git`, `tempdir`);
  none touches the live index, tree or scratch directory. No test uses `sleep` or other
  timing. TC-A1's mtime change is made with `utime`, not a wait.

## Test Environment
### Setup Requirements
- Core Perl and git with `--path-format` support (git ≥ 2.31, already required by
  `CWF/GitHooks.pm`).
- `t/lib/CWFTest/Fixtures.pm` helpers: `isolate_git`, `install_cwf`, `validate_repo`,
  `run_cmd`, `create_git_repo`.
- Mode-based cases skip when EUID is 0.

### Automation
- `prove -r t/` (bare; `PERL5OPT` comes from the settings env).

## Validation Criteria
- [ ] Every TC above recorded failing on the baseline, then passing, in f-/g-.
- [ ] `prove -r t/` green.
- [ ] `cwf-manage validate` clean on the task branch.
- [ ] No test writes outside its temporary directories.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes — three test files, one per fix.
- [ ] **Risk**: High-risk components needing isolation? No.
- [x] **Independence**: Can parts be worked on separately? Yes.

Unchanged from planning; one task.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every case passes; TC-A7 and TC-C8 by inspection, reasons recorded in g-testing-exec.md. TC-A8, A9, C10 and the error_line cases were added during f-.

## Lessons Learned
TC-C8's premise (a task name cannot hold a control byte) was wrong; the fix became a backlog item rather than a test.
