# v2.2 migration fixes - Implementation Execution
**Task**: 313.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.2-v22-migration-fixes
- **Template Version**: 2.2
- **Review Anchor**: a649df162c3a7c73272a5a0e9e0a2822e1d81393
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: CWF::IO
- **Actual**: `_read_line` shared by `read_stdin_line` and the new `read_tty_line`
  (list context only; `no-terminal`, `write-failed`, `eof`; handle closed on every
  path). U+061C added to the display escape set. `t/io.t`: in-memory `_read_line`,
  the scalar-context croak, U+061C, `no-terminal` in a `setsid` child.
- **Deviations**: none.

### Step 2: D5 (reseal keeps lens detail)
- **Actual**: `lens_detail` passed as the third element in `migrate_round_record`.
  Test: three detail forms keep their lens line. It fails with the fix reverted.

### Step 3: migration script
- **Actual**: `%CAUSE` at file scope; `record_state` returns `present`, `why`,
  `text`; `record_text` split from `write_record`; `record_disposition` (D4);
  the committed-`writing` check and `stopped_elsewhere` (D3); `owner_confirms`
  tests stdin, then the display-safe name, then reads through `read_tty_line` (D2);
  `tree_line` on every per-tree line; `changed_paths` lists through `display` and
  returns the created `migrated`/`blank` paths.
- Tests: report-after-commit (unchanged, then `--write` with no restore),
  missing/undecodable/mode-000 working copy, a changed plan rewritten with commit
  advice, the stopped-elsewhere remedy and listing, a committed stopped run, an
  escaped hostile tree name; `run_write_at_tty` now pipes stdout to a file
  (FR1). Two existing assertions updated to the new wording.
- Revert check: with the original script restored, every new case and the pty
  cases fail (the pty ones because stdout is no longer a terminal).
- **Deviations**: the report-after-commit case uses the header-less item; a
  phase-open item stays open whatever its reason (existing rule).

### Step 4: hashes
- **Actual**: three sha256 entries refreshed; the script's mode stays 0500.

### Round 1 fixes
- An unreadable working record is refused in both modes; the stopped run's
  created-files listing cannot end the run; the tree name is decoded before the
  safety check; the commit advice compares texts already held.
- `t/lib/CWFTest/IOExempt.pm` updated for the new raw I/O in `t/`; the `setsid`
  child checks `setsid` and always leaves by `POSIX::_exit`.
- Tests added: piped-stdout prompt, end of input, HEAD-holds-a-record remedy,
  the unreadable-committed-record refusal.

### Round 2 fixes
- The stopped-run hint uses `CWF::TaskPath::error_line`; `owner_confirms` also
  refuses names holding default-ignorable or format characters (security).
- Tests: an unreadable working record under `--write`; the end-of-input case
  skips when script(1) does not pass end of input on.

### Round 3 fixes (owner chose re-review)
- The confirmation name must be printable ASCII; the decode and the
  character-class checks are gone. Test: a look-alike (Cyrillic) name is refused
  with no prompt.
- The end-of-input probe runs under a 10-second alarm.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (none deferred)

## Review: implementation-exec

Run key: `e2e264aa83e7-1795815411`

### Security Review

**State**: no findings

Summary: the waiver confirmation now accepts only printable-ASCII tree names, checked before any prompt, which closes the look-alike and invisible-character impersonation and keeps escape codes off the terminal; the test change adds no shell or input risk

### Best-Practice Review

**State**: findings

Summary: the new time-limited probe for whether script(1) passes end of input treats any error as "it does not", silently skipping that test, and a non-timeout error leaves the 10-second alarm pending to kill the test run

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.2-bugfix-v22-migration-fixes/changeset-reviews/implementation-exec/e2e264aa83e7-1795815411/best-practice.md`

### Improvements Review

**State**: findings

Summary: the waiver prompt's new plain-ASCII check on the tree name hand-writes its own allowlist instead of reusing the task-name clamp the task-layout library already exports for this purpose and the migration already uses

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.2-bugfix-v22-migration-fixes/changeset-reviews/implementation-exec/e2e264aa83e7-1795815411/improvements.md`

### Robustness Review

**State**: no findings

Summary: the end-of-input probe is now bounded by an alarm that the test runner's reader handles, so a host whose script(1) never passes end of input skips instead of hanging; the plain-ASCII check on the tree name before the confirmation prompt fails closed on any non-ASCII or space-containing name and is tested

### Misalignment Review

**State**: findings

Summary: the waiver prompt's new printable-ASCII name check is written by hand instead of using the shared filesystem-name clamp the script already uses elsewhere; it admits quote and shell characters, including the quote the prompt uses around the answer

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.2-bugfix-v22-migration-fixes/changeset-reviews/implementation-exec/e2e264aa83e7-1795815411/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
D1–D6 implemented; `t/io.t` and `t/migrate-v21-to-v22.t` pass.

## Lessons Learned
*To be captured during retrospective*

## Review: Owner Choice (Waived)

**State**: waived

minimal changes

```text
round e2e264aa83e7-1795815411 digest-of-round d05c1f057973
superseded re-review
digest 3418a44f2503
```
