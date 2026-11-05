# Route the tests' IO through CWF::IO - Testing Plan
**Task**: 303.1.4 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.4-route-the-tests-io-through-cwfio
- **Template Version**: 2.2
- **Review Anchor**: c998ae28166348a52fc0d30a9e18e420ede7bd05

## Goal
Define test strategy and validation approach for Route the tests' IO through CWF::IO.

## Test Strategy
### Test Levels
- **Unit**: the widened Perl check's seeds (`t/validate-perl-conventions.t`), the FR1
  check's seeded cases (`t/test-suite-io.t`), the helper contract and sink runner
  (`t/cwftest-fixtures.t`), `must_read_json`, `tap_utf8`.
- **Integration**: the FR1 check over the live tree with the `t/lib` table merged;
  the install-shaped tree through `validate_repo`; TC-16 through `cwf-manage update`.
- **System**: `prove -rQ t/` with `PERL5OPT` set and unset; `cwf-manage validate`.
- **Regression**: per-file TAP counts against `baseline-tap.tsv`.

### Test Coverage Targets
- Every b- acceptance criterion (AC1–AC12) has at least one test case below.
- Every check in `t/cwftest-fixtures.t` is seen failing (or not compiling) against the
  pre-Step-1b helpers before it passes.
- Every conversion pattern in d- Step 3 has one mutation shown failing (AC8).
- Every seeded failure in the FR1 check is seen to fail before its fix holds.

## Test Cases
### Functional Test Cases
- **TC-1 (AC1, FR1): the suite checks its own IO.**
  - **Given** the converted tree, **when** `t/test-suite-io.t` runs, **then** it passes
    and asserts `t` was among the roots walked.
  - **Given** a temp tree seeded with a raw `open` in `t/x.t`, a raw `open` in
    `t/lib/X.pm`, a `t/lib` file with neither shebang nor `package`, and a `chmod 000`
    `t/` file, and a `t/` file without `use utf8;` (or with it only in a comment),
    **when** the check runs on it, **then** each fails with its own violation
    (`io_boundary` ×2, not-Perl-shaped, `unreadable`, missing `use utf8;`; the
    unreadable case skipped when `$>` is 0).
  - **Given** an empty or failing `git ls-files`, **then** the check fails.
- **TC-2 (AC2, FR2): the product's result is unchanged.**
  - **When** `cwf-manage validate` runs after Step 2 and at the end, **then** its output
    equals `baseline-validate.txt`.
  - **Given** a `validate_repo` tree holding its own `t/x.t` with a raw `open`,
    **then** validate reports no violation on any `t/` path.
  - **Given** a shebang-less `package Foo::Bar;` with a raw `open` under `.cwf/lib`,
    **then** it reports `io_boundary` after the widening and nothing before it
    (recorded in f-); the same file with `read_text` passes.
  - **When** `git diff 69b7b67 -- .cwf/` is read, **then** no line names `t/`.
- **TC-3 (AC3, FR3): exemptions are named and honest.**
  - Every `IOExempt` entry has a reason comment (read in review).
  - **Given** a seeded entry whose call is deleted, **then** `exemption_unused`.
  - **Given** an entry keyed outside `t/`, **then** the check fails.
  - **Then** the product's own entries still tally as they do in validate.
- **TC-4 (AC4, FR4, NFR4): no shell strings.**
  - **Then** no `t/` violation of `no_shell_spawn`; no `_shell_quote` outside
    `CWFTest::Fixtures` (`git grep`); f- lists each deliberate `sh` use and generated
    stub with how its paths arrive (positional parameter or environment variable).
- **TC-5 (AC5, FR5): TAP output is UTF-8.**
  - **Then** every `t/*.t` calls `tap_utf8(` in code.
  - **Given** a seeded `.t` without the call, and one with it only in a comment,
    **then** each fails the check.
  - **Given** a scratch test printing `ok 1 - café` after `tap_utf8()`, **when** run
    with `PERL5OPT` unset, **then** the bytes are `caf\303\251`.
  - **Then** `t/cwf-markdown-reader.t` passes (the probe loads nothing new).
- **TC-6 (AC6, FR6): no `unparsed` in `t/`.**
- **TC-7 (AC7, FR7, NFR5): nothing lost.**
  - **Given** `baseline-tap.tsv`, **when** each `t/*.t` runs through `TAP::Parser` in
    the same environment, **then** per file passed non-skipped tests ≥ baseline and
    skips ≤ baseline. `t/test-output-format.pl` is outside `prove`'s set and its
    deletion is recorded, not counted.
- **TC-8 (AC8, FR7): conversions still test something.**
  - **Then** literal byte strings fed in are unchanged in the diff (`git diff -U0`
    over converted sites, read in review).
  - For each d- Step 3 pattern (spawn wrapper via `run_cmd`, merged `run_cmd` with
    `stderr => 'merge'`, read text/bytes, write text/bytes, one-line append, multi-line
    text append, byte append, JSON file read/write, JSON string, encode/decode), pick
    one converted test, break the behaviour it asserts in a scratch copy, and show it
    fails.
  - A negative stderr assertion in `t/phase-set-consumers.t` fails when the helper
    prints the forbidden text.
  - `t/v22-rounds.t`'s double-encode guard (`:479,483`), after the audit, fails when
    the file it reads is double-encoded in a scratch copy.
- **TC-9 (AC9, NFR5): green at every commit.**
  - **Then** f- records a `prove -rQ t/` pass for each commit, and the FR1 check is the
    last one.
- **TC-10 (AC10, FR8): non-executable installer.**
  - **Given** a temp upstream release whose `install.bash` is `100644` in `git ls-tree`,
    **when** the consumer updates to it, **then** non-zero exit, the merged output names
    `install.bash` and "could not be run", `.cwf/version` and `cwf_ref` are unchanged,
    and the resume marker is left.
  - **Then** the tracked `scripts/install.bash` mode is the same before and after.
  - **Given** the error check removed in a scratch copy of `cwf-manage`, **then** the
    subtest fails.
- **TC-11 (AC11, FR9): `perl.md` states the `t/` coverage, where the exemptions live,
  the TAP rule and why, `reader-inc-probe`, and the widened check (read in review).**
- **TC-12 (AC12, FR10): the helpers speak text; bytes only by name.**
  - **Given** `t/cwftest-fixtures.t`, **then** f- records which of its checks failed
    against the pre-Step-1b helpers, and every check passes after.
  - **Text edges**: non-ASCII stdin echoed on stdout and stderr comes back equal;
    `write_file` → `read_file` round-trips; `write_file_bytes` → `must_read_bytes`
    unchanged; `read_file` dies on an invalid file and gives undef on an absent one.
  - **Runner**: invalid UTF-8 on either stream dies naming the command, the stream and
    the exit status; `run_cmd_bytes` returns it unchanged; `stderr => 'merge'` with an
    unbuffered child keeps write order; a parent `%ENV` variable reaches the child
    unchanged; a custom `stdout_sink` is called and `$out` is `undef`; an unknown
    option, and `stderr => 'merge'` with `stderr_sink`, croak.
  - **Sinks**: `text_sink` and `record_sink` fed byte-at-a-time (splits mid-character
    and mid-record) equal the one-chunk result; an incomplete character at end of
    stream, or 4+ trailing invalid bytes, die; an unterminated final record is passed
    on; records come back as text, or bytes with `bytes => 1`.
  - **Failure paths**: a sink dying on its first chunk while the child writes, and an
    `alarm` dying around a silent `sleep` child, each return promptly with the exit
    status and leave no child (`waitpid(-1, WNOHANG)`); `"true; touch $dir/x"` as one
    argument runs no shell (exit 127, no `$dir/x`); `chdir` to a missing directory
    exits non-zero with the test process still alone.
  - **Sweeps** (read in review): `git grep is_utf8 -- t` shows only the two flag
    assertions and the scanner's seed strings; f- lists every `\x80`–`\xFF` escape or
    high `chr` hit with how it was settled, every negative assertion with non-ASCII or
    high-byte content with its stream kind, and every `encode_text`/`decode_text`/
    `Encode::` wrapper removed; every byte-variant call has a reason comment.
  - **Invalid-input proof**: in a scratch copy, the write guard's undecodable-config
    deny (`t/pretooluse-planning-write-guard.t:240-242`) with its payload sent through
    `write_file` instead of `write_file_bytes` fails.

### Non-Functional Test Cases
- **NFR4 (security)**: TC-4; TC-12's no-shell, environment and invalid-input cases.
- **NFR5 (reliability)**: TC-7, TC-9, and `prove -rQ t/` with `PERL5OPT` unset (d- Step 8).
- **Performance**: none (b- sets no budget; validate is unchanged, TC-2).

## Test Environment
### Setup Requirements
- This checkout, git, bash 4+ (the update end-to-end test skips without it), Perl core.
- Scratch copies for mutations under the task scratch directory, never in the checkout.

### Automation
- `prove -rQ t/` (all of it, including the new `t/test-suite-io.t`); `cwf-manage
  validate`; `TAP::Parser` for TC-7 via a scratch script.

## Validation Criteria
- [ ] TC-1 – TC-12 pass
- [ ] `prove -rQ t/` green with `PERL5OPT` set and unset
- [ ] `cwf-manage validate` output equals `baseline-validate.txt`
- [ ] Every mutation in TC-8, TC-10 and TC-12 seen failing

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-12 pass; TC-8's mutations added TC-18b.

## Lessons Learned
Mutation probes beyond one per pattern found the `decode_text` gap.
