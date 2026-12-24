# Keep credentials out of preserved review reports - Testing Plan
**Task**: 341 (bugfix)

## Task Reference
- **Tracker ID**: internal-341
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/341-keep-credentials-out-of-preserved-review-reports
- **Template Version**: 2.2

## Goal
Define test strategy and validation approach for Keep credentials out of preserved review reports.

## Test Strategy
### Test Levels
- **Unit** (`t/credentials.t`): the replacement alone, octets in and out
- **Integration** (`t/privacy.t`): `fix_report` with the path and scanner steps
- **System** (`t/review-report-preserve.t`, `t/subagentstop-changeset-review-capture.t`): the
  hook and the preserve step as child processes in a fixture repository
- **Measured once, not shipped**: the 4501 baseline reports

### Test Coverage Targets
- Every row of the design's token table, and every private-key layout of the prototype
- Every failure branch of `fix_report`
- Both writers, each with a scanner configured and with none
- The existing suite stays green

## Test Cases
Every sample is assembled at run time from parts with a fixed seed. None is written whole in a
file, and a failure message names the sample, never its value.

### Functional Test Cases
- **TC-1** (AC1a): each token format is replaced
  - **Given**: one sample for each prefix in the design's table, in prose, in a code fence and
    in a verdict block's summary line
  - **When**: `redact_credentials` runs
  - **Then**: the output is the input with exactly the sample replaced by its placeholder

- **TC-2** (AC1a): each private-key layout is replaced
  - **Given**: the prototype's 23 layouts, each between a sentence and a finding with a verdict
    block
  - **When**: the report is cleaned
  - **Then**: no 8-character piece of any key line is left, the text before and after is
    unchanged, and a second pass changes nothing

- **TC-3** (AC2): near misses are unchanged
  - **Given**: a prefix alone, a pattern that matches tokens, ordinary hyphenated and
    underscored names that hold a prefix, a BEGIN line followed by prose or by a hex digest,
    and an END line after prose
  - **When**: `redact_credentials` runs
  - **Then**: the output equals the input. With the capital-or-digit test removed once by hand,
    the name cases fail

- **TC-4** (FR2a): the kinds are read back
  - **Given**: text with two kinds, one of them twice, and a placeholder whose kind is not in
    the table
  - **When**: `removed_kinds` runs
  - **Then**: it returns each kind once, and `unknown kind` for the last, never its text

- **TC-5** (AC1b): `fix_report` with the scanner
  - **Given**: a report with a credential, a private location and a listed term, and one where
    the listed term is an issuer's name
  - **When**: `fix_report` runs with a scanner configured, and with none
  - **Then**: the credential and the location are replaced both times and the term only with a
    scanner. A second run changes nothing. The altered placeholder still gives a notice

- **TC-6** (AC1b, AC3): end to end, with a scanner and without
  - **Given**: a changeset round whose report holds a token, a private key and a location
  - **When**: the hand-back hook places the report, the preserve step runs, then runs again
  - **Then**: the hook's file is unchanged by both runs, and the round seals. Both runs exit 0
    and print one warning for each kind, naming the reviewer. A lens with no credential gets
    none

- **TC-7** (AC4, AC3): the inspection fails
  - **Given**: no scanner, a report with a sample, and `redact_credentials` made to die with a
    message that holds the sample
  - **When**: each writer runs
  - **Then**: no report file is in the task directory. The hook logs `the credential inspection
    failed`; the preserve step prints it, refuses with `scanner-broken` and exits 3

- **TC-8** (design D1): a credential in the author's own text is refused
  - **Given**: a preserved report whose Author Response quotes a sample
  - **When**: the preserve step runs again
  - **Then**: it refuses with `copy-not-normalised`, says that it may be a credential, and
    leaves the file as it was

- **TC-9**: a report that does not settle is refused
  - **Given**: a `fix_clear` stand-in that puts a sample back on every pass
  - **When**: `fix_report` runs
  - **Then**: it returns no text, and the reason `the report did not settle`

- **TC-10** (AC2): the baseline reports
  - **Given**: every review report tracked at the baseline commit
  - **When**: a scratch script runs the shipped module over them
  - **Then**: 4501 are read and none changes; any that does is listed by file, line and kind

- **TC-11** (AC5): the documents
  - **Given**: the glossary, `security-review.md`, `plan-review.md` and the design
  - **When**: read against FR6 and FR7
  - **Then**: each statement they ask for is there, and only the glossary lists the kinds

### Non-Functional Test Cases
- **Security** (AC3): in TC-6 and TC-7, no 8-character piece of a sample's secret is in stdout,
  stderr, the hook's log or any file under the task directory. The check is first shown to
  find the sample in the raw report
- **Performance**: 70,000 key lines, and 100,000 repeats of a token prefix, each finish within
  10 seconds (0.62 s and 0.05 s in the prototype); the limit is wide so that a loaded machine
  does not fail it, while quadratic time does
- **Reliability**: a clean report causes one scanner run, counted with a stand-in
- **Usability**: the help names the changed causes, which the existing help test checks

## Test Environment
### Setup Requirements
- Fixture repositories in temporary directories, with the test privacy home
- `CWFTest::PrivacyFixtures::link_scanner` for the cases with a scanner
- `CWFTestShim::BrokenTreeAt` for TC-7, set only for the child under test and added to
  `PERL5OPT`, not replacing it

### Automation
- The four files run in the suite, `prove -rQ -j16 t/`. TC-10 and TC-11 are run by hand in g-

## Validation Criteria
- [x] TC-1 to TC-11 pass
- [x] The non-functional cases pass
- [x] The full suite passes
- [x] `cwf-manage validate` is clean

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All 11 cases pass, and the non-functional ones.

## Lessons Learned
Removing one rule at a time found two untested rules that the case list had not.
