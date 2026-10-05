# plan-mechanical-check path:line false positives - Testing Plan
**Task**: 298 (bugfix)

## Task Reference
- **Tracker ID**: internal-298
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/298-plan-mechanical-check-pathline-false-positives
- **Template Version**: 2.1
- **Review Anchor**: 29bffff7546bb8f68ec733f4e61fd8ee1d2c4e08

## Goal
Define test strategy and validation approach for plan-mechanical-check path:line false positives.

## Test Strategy
### Test Levels
- **Unit**: `cited_path` is called directly. It lives in `t/plan-mechanical-check.t`, beside
  TC-40, which is where this module's path exports are already tested.
- **Integration**: `plan-mechanical-check` and `plan-round-resolve` run as subprocesses
  against throwaway synthetic repos, using the existing `new_repo`/`scan` and
  `new_repo`/`run_helper` harnesses. No test touches the working repository.
- **Regression**: the full `prove -r t/` run, plus the smoke check on this task's own plans.

### Test Coverage Targets
- Every FR acceptance criterion in `b-requirements-plan.md` maps to at least one TC below.
- The FR1, FR2 and FR4 regressions are run against the **pre-fix** helper first and shown
  failing (AC2).
- Existing TCs, including TC-40, pass unchanged.

TC ids carry a `298-` prefix to avoid colliding with the file's existing numbering.

## Test Cases
### Unit — `cited_path` (FR1 terms)
- **TC-298-1**: edge-case table.
  - **Given** the inputs below:

    | Input | Expected |
    |---|---|
    | `p:12#a` | `p` |
    | `p#a:12` | `p` |
    | `p:0` | `p` |
    | `p:30-12` | `p` |
    | `p:` | `p:` |
    | `p:12:3` | `p:12` |
    | `x/y.md:12-30` | `x/y.md` |
    | `x/y.md` | unchanged |
  - **Then** each returns the expected value.
- **TC-298-2**: input that is not a plain ASCII suffix.
  - **Given** `p:١٢` (Arabic-Indic digits), `"p:12\n"` and `undef`.
  - **Then** they return `p:١٢` (unchanged), `"p:12\n"` (unchanged: `\z` does not match
    before the newline), and `undef` in scalar context.
- **TC-298-3**: anchor-only token.
  - **Given** `#x/y`.
  - **Then** it returns `''`.

### Integration — `plan-mechanical-check` main pass
- **TC-298-10 (FR1, regression)**: line-suffixed citations of an existing file.
  - **Given** tracked `x/y.md` and a plan citing `x/y.md:12` and `x/y.md:12-30`.
  - **Then** there are no path findings. Pre-fix there are two `path-advisory` findings.
- **TC-298-11 (FR1 literal first)**: a filename that really ends in a line suffix.
  - **Given** tracked `a/b:7` and a plan citing `a/b:7`.
  - **Then** there is no finding.
- **TC-298-12 (FR1 dedup)**: two citations of the same missing file.
  - **Given** a plan citing missing `q/r.md:3` and `q/r.md:9`.
  - **Then** there is exactly one finding.
- **TC-298-13 (FR2, regression)**: missing path with a unique basename.
  - **Given** exactly one tracked `lib/TaskState.pm` and a plan citing
    `wrong/dir/TaskState.pm:99`.
  - **Then** there is one `path-high` finding naming `lib/TaskState.pm`. Pre-fix it is
    `path-advisory`.
- **TC-298-14 (FR2, regression)**: missing path with a shared basename.
  - **Given** tracked `s1/SKILL.md` and `s2/SKILL.md`, and a plan citing `nope/SKILL.md`.
  - **Then** there is one `path-advisory` finding that names neither tracked path. Pre-fix
    it is `path-high` naming one of them.
- **TC-298-15 (FR4, regression)**: `..` citation of a real file outside the repo.
  - **Given** a real file at `$tmp/outside.md`, the fixture repo at `$tmp/repo`, and a plan
    citing `../outside.md`.
  - **Then** there is one `path-advisory` finding with the out-of-tree text. Pre-fix it is
    silent, because the probe found the file. This also shows no probe was made.
- **TC-298-16 (FR4)**: other out-of-tree forms.
  - **Given** a plan citing `a/../../b.md`, `x#/../../outside.md` and `a//b.md`.
  - **Then** each gives the out-of-tree advisory.
- **TC-298-17 (Owner Decision 2)**: `.` segments and trailing `/`.
  - **Given** tracked `t/x.sh` and `a/b.md`, and a plan citing `./t/x.sh`, `a/./b.md` and
    `a/`.
  - **Then** there are no findings.
- **TC-298-18 (empty cited path)**: anchor-only citation.
  - **Given** a plan citing `#x/y`.
  - **Then** there is no finding.

### Integration — `plan-mechanical-check` bare pass (FR3)
- **TC-298-20**: bare shorthand and missing bare file.
  - **Given** tracked `lib/TaskState.pm` and a plan citing `TaskState.pm:99` and
    `NoSuchFile.pm:3`.
  - **Then** there is exactly one `path-advisory` finding, naming `NoSuchFile.pm:3`.
- **TC-298-21**: non-path literals.
  - **Given** tracked `.pm` and `.md` files only, and a plan citing `example.com:443`,
    `localhost.localdomain:8080`, `v1.1:3`, `1.2:3` and `n/a`.
  - **Then** there are no findings.
- **TC-298-22**: dotfile has no extension.
  - **Given** `.gitignore` as the only tracked file containing "gitignore", and a plan
    citing `x.gitignore:3`.
  - **Then** there are no findings.
- **TC-298-23**: index unavailable.
  - **Given** the **fixture repo's** `.git/index` overwritten with garbage after the commit
    (never the working repository's), and a plan citing `NoSuchFile.pm:3` and missing
    `wrong/dir/TaskState.pm`.
  - **Then**:
    - exit 0;
    - no bare finding;
    - exactly one `path-advisory` finding for `wrong/dir/TaskState.pm`, naming no target.
    - Git's stderr is ignored.
- **TC-298-24 (dedup across passes)**: the same missing file in both forms.
  - **Given** a plan citing missing `README9.md#a/b` and `README9.md:2`, with some tracked
    `.md`.
  - **Then** there is exactly one finding.

### Integration — `plan-round-resolve` (FR5)
- **TC-298-30**: two citations of one tracked file share one history slot.
  - **Given** tracked `src/a.pl` with at least one commit, and a design plan citing
    `src/a.pl:3` and `src/a.pl:9`.
  - **Then** `plan_source_paths` reports `2 cited` collapsing to a single in-scope path.
    There is exactly one `plan_source_history[src/a.pl]` line and no
    `plan_source_history` line carrying a `:` suffix.

### Non-Functional Test Cases
- **Performance (NFR1)**: no test. The design keeps one `git ls-files` call, which code
  review confirms.
- **Security (NFR4)**:
  - TC-298-15 and TC-298-16 cover the guard.
  - `cwf-manage validate` checks the hashes and modes after the refresh.
- **Reliability (NFR5)**: TC-298-23 shows the scan stays fail-open, exiting 0, when the
  index is unavailable.
- **Usability (NFR2)**: TC-298-14 and TC-298-23 assert the weak wording names no target.

## Test Environment
### Setup Requirements
- Synthetic repos from `File::Temp` `tempdir(CLEANUP => 1)`. TC-298-15 places its outside
  file under the same tempdir, beside `repo/`.
- Core Perl only.
- `PERL5OPT` comes from the settings env, so nothing is set inline.

### Automation
- `prove -r t/`, run bare.
- The pre-fix runs for AC2 go into `f-implementation-exec.md`: the new TCs are run against
  the unmodified helper before each fix lands.

## Validation Criteria
- [ ] All TCs above pass; existing TCs (incl. TC-40) unchanged and passing
- [ ] AC2 pre-fix failures recorded for TC-298-10, -13, -14, -15
- [ ] `prove -r t/` green; `cwf-manage validate` clean
- [ ] AC3 smoke: `plan-mechanical-check --task-num=298` on design and implementation
      reports no finding for a citation of an existing file

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- Every planned TC passes. TC-298-19 (symlink walk) was added at f-.
- AC2 pre-fix failures are recorded for the FR1, FR2 and FR4 regressions, and for FR3 and
  FR5.

## Lessons Learned
`n/a` is a slash token, so it belongs to the main pass. TC-298-21 needed a tracked `n/a` to
isolate the bare-pass behaviour.
