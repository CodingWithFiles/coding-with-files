# Retire the PERL5OPT rule, enforce the IO boundary - Testing Execution
**Task**: 303.1.3 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.3-retire-the-perl5opt-rule-enforce-the-io-boundary
- **Template Version**: 2.2
- **Review Anchor**: df8cddb565b9a6056985a71a8b0b86b4e8aa262b
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready (non-root, so TC-7's modes bind)
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results
All at `df8cddb5` (code last changed in `ec3e370c`).

### Functional Tests
| Test ID | Test Case | Actual | Status |
|---------|-----------|--------|--------|
| TC-1 | shell spawns fail, on their line | subtest 40, plus the review rounds' seeds | PASS |
| TC-2 | shell rule inside `CWF::IO` | subtest 41 | PASS |
| TC-3 | list forms and non-calls pass; live tree clean | subtest 42 | PASS |
| TC-4 | raw I/O forms fail, on their line | subtest 43 | PASS |
| TC-5 | non-I/O names pass | subtest 44 | PASS |
| TC-6 | per-call counted exemptions | subtest 45 (and 48, 51) | PASS |
| TC-7 | unreadable, fail closed | subtest 46 | PASS |
| TC-8 | `unparsed`, never a pass | subtest 47 | PASS |
| TC-9 | exemption covers only the condition | subtest 49 | PASS |
| TC-10 | row 7 gone | subtest 52; `git_capture_interpolation` only in task history, CHANGELOG and `t/capture-git-migration.t`'s history note | PASS |
| TC-11 | settings merge | `t/cwf-claude-settings-merge.t` | PASS |
| TC-12 | FR3 code | no `check_perl5opt`/`CANONICAL_PERL5OPT`; `t/common.t`, `t/install-bash-reinstall.t` | PASS |
| TC-13 | perl.md | rule stated once, module rule verbatim, § Enforcement lists both rules and no row 7 | PASS, wording deviation below |
| TC-14 | AC2 grep | left: `.claude/settings.json`, the merge helper's read-only check, INSTALL.md's upgrade note, `t/` comments and env shims, `-CDSLA` shebang seeds | PASS |
| TC-15 | FR7 patch | applied by the owner, in `b77af40e`; the one `cwf-init` `PERL5OPT` line is the relay-the-warning step | PASS |
| TC-16 | `cwf-manage:705` installer | update tests pass; a 0644 installer through the same `system { $installer } $installer` gives `install.bash could not be run: Permission denied` | PASS |

`prove -rQ t/`: 167 files, 3504 tests, PASS. `cwf-manage validate`: OK.

### Non-Functional Tests
- **NFR1 (AC8):** median of five 7782 ms against 7430 ms baseline, +4.7% (≤ 10%). PASS.
- **NFR2:** each `no_shell_spawn`/`io_boundary` violation carries `line N: <call>` and
  fix text naming the replacement (subtests 40, 43). PASS.
- **NFR4/NFR5:** TC-6, TC-7, TC-8. PASS.
- **Security:** TC-2, TC-1's shell forms, TC-11's `-MFoo`. PASS.

## Test Failures
None. One planned expectation changed: TC-13 said `init_script` "decodes STDIN,
STDOUT, STDERR and `@ARGV`". f- review round 2 found that untrue (it sets UTF-8
layers on STDOUT/STDERR and keeps STDIN and `@ARGV` as bytes); perl.md now says what
it does.

### Review round 1 fixes
Round `e49611ac7a8e-1792174798`: both lenses `findings`, all applied.
- **security-1:** the `do`/`eval` and control-word look-aheads skipped space but not
  comments. All three look-aheads now use `_ahead`, unbounded, with a shared `$GAP`
  (space and comments); seeds for `do # n` and `for my # c`.
- **best-practice-1/3:** `$NEAR_CHARS`; the flags are `$awaits_condition` and
  `$awaits_value_block`.
- **best-practice-2/4:** the `)` look-ahead no longer restates `_peek`'s 256; the
  repeated prefix is `$GAP`.
- `prove -rQ t/` (3504) and validate green; NFR1 median 7885 ms, +6.1%.

### Review round 2 fixes
Round `e9b8951e7605-1792175472`: both lenses `findings`, all applied.
- **security-1:** the declarator in the control-word look-ahead needed a space after
  it; `\b` now covers `for my$x (` and `for my($k, $v) (`, with seeds.
- **best-practice-1/2:** the ternary's columns and the continuation's indent re-padded
  after the rename.
- `prove -rQ t/` (3504) and validate green.

### Review round 3 fixes
Round `28bd5646fa5e-1792176046`: security `no findings`; best-practice-1 (the
ternary's first row one column short) applied. Validate green, the module's test
passes.

## Coverage Report
Every new field has fail and pass cases (subtest 53 checks emitted fields against
the known set). TC-16's non-executable case is a scratch probe, not a `t/` test:
`t/` changes are 303.1.4's.

## Review: testing-exec

Run key: `28bd5646fa5e-1792176046`

### Security Review

**State**: no findings

Summary: the loop look-ahead now uses a word boundary after my/our/state, so for my$x (...) and for my($k,$v) (...) are read as loop blocks and a later system() call can no longer be hidden from the shell-spawn check; manifest hash matches the file

### Best-Practice Review

**State**: findings

Summary: the block-or-value ternary in the Perl scanner is still one column off after the re-pad, with the first row's question mark and result one column left of the other three; the continuation indent and the declarator word-boundary fix are sound

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.3-chore-retire-the-perl5opt-rule-enforce-the-io-boundary/changeset-reviews/testing-exec/28bd5646fa5e-1792176046/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1–TC-16 and the NFRs pass; the full suite and validate are green.

## Lessons Learned
See j-retrospective.md § Key Learnings.

## Review: Owner Choice (Waived)

**State**: waived

Owner: round 3 security clean; the one best-practice finding (one space of alignment) applied in ebf57922; no fourth round.

```text
round 28bd5646fa5e-1792176046 digest-of-round 0a25fbac50f4
digest cc4e313511c7
```
