# Route the tests' IO through CWF::IO - Requirements
**Task**: 303.1.4 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.4-route-the-tests-io-through-cwfio
- **Template Version**: 2.2
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for Route the tests' IO through CWF::IO.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### Core Features
The baseline is a-'s measurement on `ab493b08`: walking `t/` adds 1048 violations in
169 files (`io_boundary` 720, `init_script` 169, `no_shell_spawn` 158, `unparsed` 1).
Of the `io_boundary` sites, 483 are `open` of a file handle, 114 are `open` of
`STDIN`/`STDOUT`/`STDERR` (fork children redirecting), and the rest are
`Encode`/`utf8::`/JSON conversions, `sysopen`, `pipe` and `binmode`. Of the spawns,
73 are `system`, 47 backticks or `qx`, 24 `exec` and 14 piped `open`. No committed file
under `t/fixtures` or `t/data` is Perl (40 `.md`, 2 `.json`); the seeded bad sources of
`validate-perl-conventions.t` are written to temp directories at run time. The six
`t/lib` modules declare `package CWFTest::…`/`CWFTestShim::…`, which the scanner's
"is this Perl" check (a perl shebang or `package CWF::`) does not match today.

**Owner decisions, 2026-10-17.** (1) The tests are checked from inside the tests: CwF
does not ship `t/`, so `.cwf/` gains no `t/`-specific code, data or roots; a-'s first
success criterion ("`cwf-manage validate` walks `t/`") is met by the suite's own check,
and a-'s validate time budget no longer applies. (2) `t/`-only exemptions live in
`t/lib`. (3) The scanner's "is this Perl" check widens from `package CWF::` to any
`package` line: a general rule, not a `t/` one. (4) The test helpers speak UTF-8 text
at their edges, bytes only through named variants (FR10); the same contract across
all CwF Perl is the backlog item "Make text-by-default the IO contract across CwF
Perl, and teach the reviewers it" (UID `tt7UQyAX3KJSeJo3_heV5Q`), not this task.

- **FR1 — The suite checks its own IO.** A test in `t/` runs the existing scanner over
  the live tree with `t` added to its walked roots and its `t/lib` exemptions merged in
  (the `local` override `t/validate-perl-conventions.t` already uses for the scanner's
  tables). It fails on every violation the scanner reports, with the scanner's
  messages, except `init_script` on a `t/` path (FR5), so a rule added to the scanner
  later applies to `t/` too. For a violation on a `t/` path it adds one line naming the
  `t/lib` table, since the scanner's hints name `PerlConventions.pm`. Which files:
  - every tracked file directly under `t/` and under `t/lib` must have a perl shebang
    or a `package` line, so the scanner checks it; the test fails on one that has
    neither;
  - every other file under `t/` is left to the scanner's content check. An untracked
    Perl file left under `t/` fails the test like a tracked one.
  The test asserts that `t` is among the roots it walked, and AC1's seeded violations
  show the check is live.
- **FR2 — The product's result is unchanged.** `cwf-manage validate` gives the same
  result as at `ab493b08` in this repository and in an install with its own `t/`. The
  `.cwf/` changes allowed are general scanner rules with seed tests: the widened
  "is this Perl" check (owner decision 3) and any FR6 fix. Neither names `t/`. The
  widened check changes an install's result only where a file under the product roots
  has a non-`CWF::` `package` line and no shebang; CwF ships none, so only a file a
  user added there would newly be checked.
- **FR3 — Deliberate raw IO is exempt by name, in `t/lib`.** A test site that must stay
  raw is exempted per call with a one-line reason, in a `t/lib` table with the shape and
  matching rules of `%IO_BYTES_EXEMPT`. Every key is a path under `t/`, and the test
  fails on one that is not. The table is added to the product's entries for the run,
  never replacing them, so `.cwf/` entries keep their own unused and ambiguous checks.
  An entry that matches nothing, or more calls than it names, fails the test (FR1 adds
  the line naming the `t/lib` table). Raw is
  required where the test's subject *is* the raw behaviour: tests of `CWF::IO` itself,
  writing invalid or non-UTF-8 bytes on purpose, permission, symlink and lock cases,
  and child setup `CWF::IO` cannot express. `CWFTest::Fixtures::run_cmd`'s own fork,
  pipe and `STDIN`/`STDOUT`/`STDERR` redirection stay raw as entries for that one
  module (it is the one helper with separate stderr capture and a stdin feed).
  `no_shell_spawn` has no exemption, in `.cwf/` or here; a test that needs a shell
  meets NFR4 instead.
- **FR4 — Everything else routes through `CWF::IO`.** Every non-exempt site reads,
  writes, encodes, decodes and spawns through `CWF::IO` or the existing
  `CWFTest::Fixtures` helpers (FR10's text helpers and their byte variants). A helper missing there is added to that module, not beside it,
  and an inline copy of one in a test is replaced by the call.
- **FR5 — Test output is UTF-8.** A helper in `CWFTest::Fixtures` puts
  `:encoding(UTF-8)` layers on Test::Builder's `output`, `failure_output` and
  `todo_output` handles, and every TAP test (a tracked `t/*.t`) calls it; the four
  inline copies (`t/task-state.t`, `t/agent-scope-lint.t`, `t/tool-check-compose.t`,
  `t/cwf-record-code-review-disposition.t`) become the call. The FR1 test requires the
  call in each TAP test, judged on code, not on comments, POD or strings, and does not
  count `init_script` against `t/`. Why not `init_script`: `Test::More` duplicates
  `STDOUT`/`STDERR` when it loads, so a later `binmode` (and so `init_script`) never
  reaches TAP; without `PERL5OPT`, a non-ASCII test name prints as Latin-1 (probed on
  `ab493b08`). The one Perl script in `t/` that is not a TAP test,
  `t/lib/reader-inc-probe` (it must load nothing the reader does not), falls outside
  that definition; `perl.md` records why (FR9). `t/test-output-format.pl`, dead since
  Task 59, is deleted (owner decision).
- **FR6 — Nothing in `t/` is `unparsed`.** The one site (`t/cwf-set-status.t:47`,
  `print $fh <<EOF` on a raw handle) goes when FR4 converts its write. The scanner
  still fails closed on that `<<` form; if the form appears again in f-, the scanner is
  fixed with a seed test, as `perl.md` requires, rather than the line rewritten.
- **FR7 — Conversions keep what each test asserts.** A converted test checks the same
  behaviour it did: the same literal input bytes where bytes matter, the same
  assertions, the same or more tests passing, and no test newly skipped or disabled.
  A converted site that used to leave the child's stderr on the terminal and now
  captures it shows it with `diag` when the test fails, so a failure reports no less
  than before.
- **FR8 — A non-executable installer fails loudly (TC-16).** A `t/` test copies the
  installer and the install target into a temp directory, removes execute permission
  from the copy, runs `cwf-manage update` against it, and checks a non-zero exit, a
  message naming the installer and "could not be run", and that nothing was installed.
  The tracked installer's mode is never changed.
- **FR9 — The convention says what is checked.** `docs/conventions/perl.md` drops
  "`t/` is not scanned" and states that the suite checks `t/` itself (FR1), where the
  `t/` exemptions live (FR3), the TAP rule and the non-TAP script (FR5), and the
  widened "is this Perl" check.
- **FR10 — The test helpers speak UTF-8 text.** At the edges of `CWFTest::Fixtures`,
  data is text unless the caller names bytes:
  - `run_cmd` reads the child's stdout and stderr separately and hands each to a sink:
    a code ref called once per chunk and once at end of stream (owner decision,
    2026-10-17). Closure factories cover the stateful cases: collect bytes, decode
    UTF-8 text across chunk boundaries, and split `"\n"` or `"\0"` records across
    chunk boundaries. A test may pass its own closure.
  - By default `run_cmd` takes `stdin` as text and returns stdout and stderr as text;
    it dies naming the command, the stream and the exit status when either is not
    valid UTF-8. `run_cmd_bytes` has the same options and return shape and carries
    bytes both ways.
  - `run_cmd`'s option names follow `CWF::IO::capture_cmd`'s, so moving the runner into
    the product renames nothing: `chdir`, `stdin`, and `stderr => 'merge'`, which sends
    stderr to the stdout stream in the order the child's writes reach the descriptor.
    Sinks take keys that do not collide (`stdout_sink`, `stderr_sink`). Existing
    callers' `cwd` becomes `chdir`.
  - `run_cmd` passes the child's environment through unchanged. The tests that check
    the product's own environment scrub depend on this: `t/plan-round-resolve.t`
    TC-12, TC-12b and TC-47, and `t/cwf-apply-artefacts-hooks.t` TC-I8 set the
    variables the product must strip.
    `CWF::IO::capture_cmd` (product code, unchanged by FR2) is called directly only by
    tests of `capture_cmd` itself; moving the runner into `CWF::IO` is the backlog
    item "Move the sink-based command runner into CWF::IO and migrate the product's
    spawns to it" (UID `yDIKIun7w6i5NxPg2oYgQA`).
  - `write_file` takes text and always encodes it; `write_file_bytes` writes its bytes
    as given. Neither looks at the string's UTF-8 flag.
  - `read_file` returns decoded text, undef only when the file is absent; it dies naming
    the path when the file is not valid UTF-8 or cannot be read. `must_read_text` and
    `must_read_bytes` are unchanged.
  - Nothing passed to a text helper is already encoded, and nothing a text helper
    returns is decoded again: each `encode_text`, `decode_text` or `Encode::` call
    wrapped around a helper call goes.
  - A byte variant is used only where the bytes are the test's subject (invalid UTF-8,
    a BOM, an exact byte count, a binary blob), with a one-line reason comment at the
    call. Such sites are found by search, not by judgement: every `\x80`–`\xFF` escape
    and `chr` of 0x80 or above in `t/` is traced to the helper it reaches. A test
    whose subject is invalid input still feeds invalid bytes after conversion.
  - No file in `t/` calls `utf8::is_utf8` to choose an encoding. A test asserting the
    flag on product output (`t/capture-git-migration.t`, `t/task-state.t`) keeps it.
  - Every Perl file in `t/` declares `use utf8;`, so a non-ASCII literal is text; a
    byte literal is written with `\x` escapes. (30 non-ASCII test files lack it today.)
    The FR1 test fails on a Perl file in `t/` without it, judged on code (owner
    decision, 2026-10-17).
  - In every file in `t/`, a negative assertion (`unlike`, `isnt`, `!~`) whose literal
    or pattern holds non-ASCII or a `\x80`–`\xFF` escape is checked against a stream of
    the same kind (text against text, bytes against bytes), so it cannot pass by
    comparing one to the other.

### User Stories
- **As a** CwF maintainer **I want** the IO rules to hold in the tests **so that** a
  test cannot pass by encoding or decoding text itself while the code under test does
  it wrong.
- **As a** CwF maintainer **I want** each raw-IO test site named with its reason **so
  that** a reviewer can tell a deliberate byte test from an oversight.
- **As a** CwF user **I want** nothing of CwF's test policy in what I install **so
  that** my own `t/` and my validate result are untouched.

## Non-Functional Requirements
### Security (NFR4)
- No test spawns through a shell string: a command is a list, and a temp path is an
  argument, never shell text.
- A test that runs a shell on purpose does so through `run_cmd` or `capture_cmd`, and
  passes paths to it only as positional parameters (`sh -c '… "$1" …' sh "$path"`) or
  environment variables. The scanner cannot see a shell named inside a helper's
  arguments, so the control is AC4's list in f-.
- A generated shell stub either takes no interpolated path or quotes it through one
  `CWFTest::Fixtures` helper; the two `_shell_quote` copies (`t/backlog-manager.t`,
  `t/backlog-bootstrap-changelog.t`) go, by conversion to list spawns or by becoming
  that helper.
- The scanner's fail-closed behaviour is unchanged: what it cannot read is a violation.

### Reliability (NFR5)
- The suite passes at every commit of f-.

## Constraints
- Perl core modules and internal modules only (`docs/conventions/perl.md`).
- A `.cwf/` change (FR2) refreshes its `script-hashes.json` entry in the same commit.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No (~10.6 h).
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one concern over three
  rules that share the sites.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [x] **Independence**: Can parts be worked on separately? Per file; batched commits.

## Acceptance Criteria
- [ ] AC1 (FR1): the FR1 test passes on the tree. Seeded in a temp copy of the tree,
  never the checkout: a raw `open` in a `t/*.t` file and in a `t/lib` module each fail
  it; a `t/lib` file with neither shebang nor `package` line fails it; an unreadable
  `t/` file fails it (skipped when the effective UID is 0).
- [ ] AC2 (FR2): `cwf-manage validate` output is the same as at `ab493b08`, here and in
  an install-shaped tree with its own `t/` holding a raw `open`; the `.cwf/` diff holds
  no `t/` reference; the widened check has a pass and a fail seed.
- [ ] AC3 (FR3): every `t/lib` exemption carries a reason; deleting the call one names
  fails the FR1 test with `exemption_unused`; a `t/lib` key outside `t/` fails it; the
  `.cwf/` entries still report as they do in validate.
- [ ] AC4 (FR4, NFR4): no `t/` site fails `no_shell_spawn`; every deliberate shell use
  and generated stub is listed in f- with how its paths reach it; no `_shell_quote`
  copy remains outside `CWFTest::Fixtures`.
- [ ] AC5 (FR5): every TAP test calls the helper; a TAP test without it, or with the
  call only in a comment, fails the FR1 test; a test printing a non-ASCII name emits UTF-8 with `PERL5OPT` unset;
  `t/cwf-markdown-reader.t` still passes.
- [ ] AC6 (FR6): no `unparsed` in `t/`.
- [ ] AC7 (FR7, NFR5): baseline recorded once on `ab493b08`, per test file, as passing
  non-skipped tests and skips, in the environment g- uses. At the end, passing
  non-skipped tests are not lower and skips not higher, per file.
- [ ] AC8 (FR7): converted byte-sensitive sites keep their literal input bytes in the
  diff; for each conversion pattern, one mutation shown in g- makes the converted test
  fail.
- [ ] AC9 (NFR5): `prove -rQ t/` passes at every f- commit, recorded per commit in f-.
  The FR1 test is added in the last f- commit, so the suite is green at every commit.
- [ ] AC10 (FR8): the TC-16 test passes, the tracked installer's mode is unchanged
  after it, and removing its error check makes it fail (shown once in g-).
- [ ] AC11 (FR9): `perl.md` states that the suite checks `t/`, where its exemptions
  live, and the widened check.
- [ ] AC12 (FR10): `is_utf8` in `t/` appears only in the two flag assertions and the
  scanner's seed strings; every Perl file in `t/` has `use utf8;`, and a seeded `t/`
  file without it, or with it only in a comment, fails the FR1 test.
  - Each check below is written first and seen failing (or not yet compiling) against
    the current helpers, recorded in f-.
  - Non-ASCII text fed to `run_cmd`'s stdin comes back equal on stdout and stderr; with
    `stderr => 'merge'`, a child that writes unbuffered (`syswrite`) to both streams in
    turn comes back in that order; the child's environment arrives unchanged.
  - A child printing invalid UTF-8 makes `run_cmd` die naming the command, the stream
    and the exit status; `run_cmd_bytes` returns those bytes unchanged.
  - The text and record sinks, fed a stream split mid-character and mid-record, give the
    same result as one chunk; a text sink left holding an incomplete character at end of
    stream dies.
  - Every `\x80`–`\xFF` escape or high `chr` in `t/` is listed in f- with the helper it
    reaches and how it was settled; one fail-closed invalid-input test is shown in g- to
    fail when its payload goes through a text helper.
  - A non-ASCII string through `write_file` reads back equal through `read_file` and as
    its UTF-8 bytes through `must_read_bytes`; an invalid-UTF-8 file makes `read_file`
    die naming it, and an absent one gives undef.
  - No `encode_text`, `decode_text` or `Encode::` call wraps a text helper's argument or
    result (`git grep`, read in review); f- lists each one removed.
  - Every byte-variant call in `t/` has a reason comment on it or the line above.
  - f- lists each negative assertion in `t/` whose literal or pattern holds non-ASCII or
    a `\x80`–`\xFF` escape, and the kind of stream it checks.

## Review: requirements

Run key: `49877ac637bf-1792252955`

### Security Review

**State**: findings

Summary: the scrub tests only work because the test command runner passes hostile env vars through, a rule missing from the requirements and undone by the new backlog item that moves the runner onto the scrubbing product runner

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.4-chore-route-the-tests-io-through-cwfio/plan-reviews/requirements/49877ac637bf-1792252955/security.md`

### Best-Practice Review

**State**: no findings

Summary: the sink-based command runner, the loud failure on invalid UTF-8 and the tests-first checks match Perl practice for text and byte IO; requiring use utf8 in every test file follows the project's unconditional rule, which outranks the external guide's add-it-only-when-needed advice

### Improvements Review

**State**: findings

Summary: the test command runner's incremental UTF-8 decoder and record-splitting sink have no caller in the tests, since every test reads command output whole; decoding once at end of stream with CWF::IO decode_text gives the same result with no exemption and leaves those factories to the backlog item that moves the runner into the product

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.4-chore-route-the-tests-io-through-cwfio/plan-reviews/requirements/49877ac637bf-1792252955/improvements.md`

### Robustness Review

**State**: findings

Summary: merging stderr into stdout only keeps the order of the child's write calls, not its print statements, so the ordering acceptance check is flaky unless the seeded child flushes each write; converted stdout-only test sites may swallow the child's stderr on failure where it used to reach the terminal

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.4-chore-route-the-tests-io-through-cwfio/plan-reviews/requirements/49877ac637bf-1792252955/robustness.md`

### Misalignment Review

**State**: findings

Summary: the new test command runner leaves its option names open, and the implementation plan already uses merge and cwd keys where the product runner it is meant to merge into uses stderr merge and chdir, so the planned merge would mean rewriting every converted call site

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.4-chore-route-the-tests-io-through-cwfio/plan-reviews/requirements/49877ac637bf-1792252955/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every FR and AC met (g- TC-1 to TC-12). TC-2's "no `.cwf/` line names `t/`" has one
comment exception, left in.

## Lessons Learned
The owner's call to build the sink runner here kept tests from hand-rolling pipes.

## Review: Owner Choice (Waived)

**State**: waived

Round 6 fixes pin run_cmd option names to capture_cmd, state env pass-through, unbuffered merge check, diag stderr on failure; improvements-1 decided by the owner (build the sink factories here).

```text
round 49877ac637bf-1792252955 digest-of-round 061e5badcd77
superseded re-review
superseded waived round 2f351e175c48-1792240035 digest-of-round f9a5843a393d
superseded re-review
superseded re-review
digest b495ddf5c3a7
```
