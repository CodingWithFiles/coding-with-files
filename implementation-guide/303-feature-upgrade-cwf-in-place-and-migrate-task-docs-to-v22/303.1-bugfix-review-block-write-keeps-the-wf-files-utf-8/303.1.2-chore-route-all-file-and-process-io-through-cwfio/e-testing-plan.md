# Route all file and process IO through CWF::IO - Testing Plan
**Task**: 303.1.2 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.2-route-all-file-and-process-io-through-cwfio
- **Template Version**: 2.2
- **Review Anchor**: cd9221f591b27818ac44b4744421cf59fcc5e038

## Goal
Plan the tests that prove b- AC1–AC12, citing 303.1 e- TC-5 to TC-10 rather than
restating them, and adding the cases b- and d- introduced.

## Test Strategy
### Test Levels
- **Unit**: `t/io.t`, one subtest per `CWF::IO` function and failure reason; ported
  subtests keep their original names (b- AC5).
- **Integration**: the existing per-helper and per-hook `.t` files, each extended in the
  commit that converts its site.
- **System**: scripts run as child processes under each environment of the matrix
  below, from scratch checkouts whose paths hold non-ASCII, a space, `;` and `$`.

### Test Coverage Targets
- Every function and every `$why` reason in `CWF::IO`.
- Every kept protection (d- Step 0) passes before and after its site moves; every
  defect test fails on the baseline first (b- AC10). f- records both results.
- Every site in `site-inventory.md` §1b, §1c, §2 and §3 converted, ticked off in f-.

## Test Cases
### Functional Test Cases
303.1 e- **TC-5** (round trip), **TC-6** (channels), **TC-7** (git), **TC-8** (refusal
before write), **TC-9** (gating hooks) and **TC-10** (protections) apply as written
(b- AC1, AC2, AC4, AC6, AC7). In addition:

- **TC-A (AC3, FR4/FR5)**: prior-round summaries
  - **Given**: a prior phase file whose `Summary:` lines hold `—`; U+202E; CR; U+2028;
    invalid UTF-8; a code fence; a leading `#`; and a second file with an invalid byte
    outside any `Summary:` line
  - **When**: `security-review-changeset` builds the next round's context
  - **Then**: `—` arrives encoded once; U+202E, CR, U+2028, invalid UTF-8 and the fence
    give the report path with no summary; `#` is stripped; the second file's decodable
    verdicts arrive plus `# note wf-undecodable <path>`; a report that does not decode
    classifies `error`. The new behaviours fail on the baseline first.
- **TC-B (AC5)**: deleted helpers
  - **When**: `git grep -w` over `.cwf/` and `t/`, comments ignored, for each helper on
    d-'s Deletes line, plus `check_perl5opt` and `git_capture_interpolation`
  - **Then**: no hit outside the allowed places; every subtest name of a deleted
    helper's tests exists in `t/io.t` or its ported file; `CWF::Common` defines none of
    `capture_cmd`, `run_quiet`, `read_context_block`, and its own calls to them import
    from `CWF::IO`
- **TC-C (AC6, spawn)**: for `capture_cmd` and `run_quiet` alike: a seeded
  `GIT_CONFIG_PARAMETERS` and `GIT_CONFIG_KEY_0` do not reach the child; the child's STDIN
  is `/dev/null` unless `stdin =>` is passed; a failed redirect is reported; a
  `kill -TERM`ed child reads as a failure (list and scalar, and `md_section`'s list
  call); SIGPIPE handling is restored after a `stdin =>` write. The `run_quiet` additions
  fail on the baseline first.
- **TC-D (AC6, reads)**: each converted read caller named in 303.1 d- meets `symlink`,
  `not-regular`, `invalid-utf8` and (JSON) `invalid-json` and fails closed; each
  `cwf-apply-artefacts` dying caller dies with a message naming the file and reason;
  `read_json` on `null` and on a bare scalar returns `invalid-json`.
- **TC-E (AC8, FR10)**: each of the six A1 sites run with no arguments from a checkout
  whose path holds a space, `;` and `$` runs its program and no shell (a marker file
  the shell would create stays absent); fails on the baseline first. §3 ticked off;
  `git grep` finds no backtick, `qx` or `readpipe` in `.cwf/lib` or `.cwf/scripts`.
- **TC-F (AC7, `init_script`)**: each gating hook with a payload that is not valid
  UTF-8 and with a non-UTF-8 `@ARGV` element gives today's outcome; `init_script` itself
  raises nothing under any environment.
- **TC-G (AC11)**: c- Validation's D6 (scalar-context croak; a truncated context block
  reads as not ended; a scalar `capture_cmd` spawn failure dies), D2 (`write_text` of a
  lone surrogate dies naming its source), D14 (surrogate `file_path`; undecodable config
  that sets `off`, and one with no knob, both deny under `enforce`), A2, A3
  (`read_stdin_line` at EOF and on an undecodable answer; `tool-check-seed` still
  returns `EXIT_ALREADY`; a `stdin =>` child exiting unread is not a failure), A5
  (`pod_usage` with `é` and `☺` on STDOUT, STDERR and `-output`; `-verbose => 2` starts
  no `perldoc`), A6 (the four `*-invalid-utf8` dispositions), A8 (a settings merge keeps
  the user's non-ASCII bytes).
- **TC-H**: `classify_message` with a stub classifier that exits non-zero without
  reading its input returns `undef` and the review reads `error`; fails on the baseline.
- **TC-I (AC9)**: 303.1.1's AC1 test still passes.

### Non-Functional Test Cases
- **Performance (NFR1, AC12)**: start-up median of five runs of `workflow-manager`,
  `context-manager` and `cwf-manage validate`, before the first conversion commit and
  at the end; growth under 50 ms each.
- **Security (NFR4)**: TC-A, TC-C, TC-E, TC-F, TC-H; `cwf-manage validate` OK at every
  commit.
- **Usability (NFR2)**: TC-D's messages name the source and why.
- **Reliability (NFR5)**: `prove -rQ t/` and `validate` pass before each commit.

## Test Environment
### Setup Requirements
- Scratch task trees and git repos under `tempdir(CLEANUP => 1)`; no test writes this
  repo's tree.
- The environment matrix (`PERL5OPT=-CDSLA` with a UTF-8 locale, `PERL5OPT` unset,
  `LC_ALL=C`) is set by the tests themselves on the child processes they spawn, so
  `prove -rQ t/` covers it in one run.
- `pod_usage`: Perl 5.38 / Pod::Text 5.01 here; f- records that 5.20–5.36 were not run.

### Automation
- `prove -rQ t/` (Test::More, core only), locally before every commit.

## Validation Criteria
- [ ] TC-5 to TC-10 (303.1) and TC-A to TC-I pass
- [ ] Every baseline-first result recorded in f-
- [ ] NFR1 medians recorded and within bound
- [ ] `prove -rQ t/` and `cwf-manage validate` pass at every commit

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All test cases PASS; see g-testing-exec.md.

## Lessons Learned
None beyond j-.
