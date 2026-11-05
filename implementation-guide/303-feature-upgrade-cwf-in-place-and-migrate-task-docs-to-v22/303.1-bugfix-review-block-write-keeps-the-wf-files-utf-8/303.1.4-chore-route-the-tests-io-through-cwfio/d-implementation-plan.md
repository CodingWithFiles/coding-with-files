# Route the tests' IO through CWF::IO - Implementation Plan
**Task**: 303.1.4 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.4-route-the-tests-io-through-cwfio
- **Template Version**: 2.2
- **Review Anchor**: 69b7b675fb758a186db73f8d24a5c59e3fb1522b
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Implement Route the tests' IO through CWF::IO following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Baseline (measured 2026-10-17 on `69b7b67`, same tree as `ab493b08` outside this task)
- `io_boundary` + `no_shell_spawn` sites in `t/`: 878 in 120 files (6 files ≥ 20 sites,
  34 with 8–19, 80 with < 8). A batching aid only; kept in f-, not committed as data.
- 60 test files define their own spawn helper (`run` ×15, `run_helper` ×13,
  `run_hook` ×7, `run_script` ×4, …); 36 fork. 50 already call `run_cmd`.
- 167 TAP tests (`t/*.t`); 4 already set Test::Builder layers inline.
- `t/test-output-format.pl` has not compiled since Task 59's rebrand
  (`use TaskContextInference` names a module that is now `CWF::TaskContextInference`);
  `t/taskcontextinference.t` covers `format_output` (13 references). Deleted (Step 6).
- Test::Builder duplicates `STDOUT`/`STDERR` when it loads: a later `binmode STDOUT`
  leaves `->output` without the layer, and without `PERL5OPT` a non-ASCII test name
  prints as Latin-1 (probed). `Test2::Plugin::UTF8` is not core (not installed here).
- The suite runs under the session's `PERL5OPT=-CDSLA`: a backtick returns a decoded
  string and `open '<'` gets a `:utf8` layer (probed by review). A converted site that
  read characters must still compare characters (Step 3).
- Existing helper callers (files outside `t/lib`): `write_file` 105, `run_cmd` 50,
  `read_file` 36, `capture_cmd` 2; 21 pass `stdin =>`. `utf8::is_utf8` chooses an
  encoding in `Fixtures::write_file` and 6 tests (`alignment-resolve`,
  `backlog-tree-{mutators,parse,validate}`, `migrate-v21-to-v22`,
  `plan-round-resolve`). 34 `t/*.t` lack `use utf8;`, 30 of them with non-ASCII source.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Validate/PerlConventions.pm` — `_check_file`: the "is this Perl" test
  becomes `is_script || src =~ /^package\s+[\w:]+/m` (owner decision 3), and the
  comment above it (which says only CWF modules are checked) says what it now checks.
  Nothing else; its `script-hashes.json` entry is refreshed in the same commit.
- `t/lib/CWFTest/Fixtures.pm` — add `tap_utf8()` (FR5) and `must_read_json`; the
  FR10 text contract and the sink runner (Step 1b).
- `t/cwftest-fixtures.t` (new) — AC12's checks of the helper contract.
- `t/lib/CWFTest/IOExempt.pm` (new) — `%EXEMPT`, the `t/` exemption table, same shape
  as `%IO_BYTES_EXEMPT` (`{ sub, call => qr/…/, count }` per file, a comment line of
  reason per entry); every key under `t/`.
- `t/test-suite-io.t` (new) — the FR1 check (Step 5).
- 120 `t/*.t` files with sites, plus every other `t/*.t` for the `tap_utf8()` call.
- `t/cwf-manage-update-end-to-end.t` — the TC-16 subtest (Step 4).

### Supporting Changes
- `t/validate-perl-conventions.t` — pass and fail seeds for the widened check.
- `docs/conventions/perl.md` — FR9 (Step 7).
- `.cwf/security/script-hashes.json` — `PerlConventions.pm`'s entry.
- `t/test-output-format.pl` — deleted (Step 6; owner decision).

- **Deletes**: _shell_quote

## Implementation Steps
### Step 0: Baselines (AC2, AC7)
- [ ] On `69b7b67`, run each `t/*.t` through `TAP::Parser` (core) with `PERL5OPT`
  as the session sets it, and record per file: passed non-skipped tests, skips,
  todo. Commit as `baseline-tap.tsv` in this task directory.
- [ ] Commit `cwf-manage validate`'s output on `69b7b67` as `baseline-validate.txt`,
  so "same output as before" (Steps 2, 8) compares against a record.

### Step 1: Test plumbing (FR4, FR5, FR7)
- [ ] `CWFTest::Fixtures::tap_utf8()`: `binmode $_, ':encoding(UTF-8)' for map {
  Test::More->builder->$_ } qw(output failure_output todo_output)`. No new `use`.
  Exported. (`todo_output` is the same handle as `output`; a second push of the layer
  was probed harmless, single-encoded.)
- [ ] `must_read_json($path)`: `CWF::IO::read_json` in list context, croak naming the
  path and why on failure, as `must_read_text` does.
- [ ] Replace the four inline copies (`t/task-state.t`, `t/agent-scope-lint.t`,
  `t/tool-check-compose.t`, `t/cwf-record-code-review-disposition.t`) with the call.
- [ ] `t/lib/CWFTest/IOExempt.pm` with `read_file`'s `follow => 1` entry and its
  reason. The runner's entries are written once, in Step 1b, against the new runner.
- [ ] Suite green; commit.

### Step 1b: Text at the helpers' edges (FR10) — one commit
The flip and its callers land together, so the suite is green at the commit (NFR5).
- [ ] **Tests first.** Write `t/cwftest-fixtures.t` (AC12) before any helper changes,
  run it against the current helpers, and record in f- which checks fail or do not
  compile. The cases, each child a list-form `perl -e`, seeds under a `tempdir`:
  - non-ASCII stdin echoed on stdout and stderr comes back equal (text and bytes forms);
  - `stderr => 'merge'`: a child that `syswrite`s to stdout and stderr in turn comes
    back in that order (unbuffered, so the check is stable);
  - a variable set in the parent's `%ENV` (e.g. a `GIT_CONFIG_*` one) reaches the
    child unchanged;
  - invalid UTF-8 on either stream dies naming the command, the stream and the exit
    status; `run_cmd_bytes` returns it unchanged;
  - `text_sink` and `record_sink` fed a stream split mid-character and mid-record (a
    test-written closure driving them a byte at a time) equal the one-chunk result,
    including a record whose split falls inside a character; an incomplete character
    at end of stream dies; 4 or more trailing invalid bytes into `text_sink` die;
    `record_sink` passes on a final record with no terminator;
  - a custom `stdout_sink` is called and `$out` is `undef`;
  - an unknown option croaks; `stderr => 'merge'` with `stderr_sink` croaks;
  - a sink that dies on its first chunk while the child is still writing: the error
    carries the exit status and no child is left (`waitpid(-1, WNOHANG)` finds none);
  - an `alarm` whose handler dies, set around a silent `sleep` child, returns promptly
    and leaves no child behind;
  - a single-argument command holding `;` (e.g. `"true; touch $dir/x"`) runs no
    shell: exit 127 and `$dir/x` absent;
  - `chdir` to a missing directory gives a non-zero exit, and the test process carries
    on as the only process (the child left through `POSIX::_exit`);
  - `write_file` → `read_file` round trip; `write_file_bytes` → `must_read_bytes`
    unchanged; `read_file` dies on an invalid file and gives undef on an absent one.
- [ ] **The sink runner.** `run_cmd(\%opt, @cmd)` → `($exit, $out, $err)`, no shell.
  Options: `stdin` (text, encoded; written to a tempfile as now, so the parent never
  writes and reads at once), `chdir`, `stderr => 'merge'` (the child dups fd 2 onto
  the stdout pipe; `$err` is `''`), `stdout_sink => $sink`, `stderr_sink => $sink`.
  The names follow `CWF::IO::capture_cmd`'s; an unknown option croaks, as there, and
  so does `stderr => 'merge'` with a `stderr_sink` (the sink would never be called).
  Every existing caller's `cwd` becomes `chdir` in this commit (found by `git grep`).
  - **Child:** keeps the current guarantees: `exec { $cmd[0] } @cmd` (never a shell,
    even for one string), and `POSIX::_exit` on every failure (`chdir`, each `open` or
    dup, `exec`), so a failed child never runs the test's code or its END blocks.
  - **Parent:** reads two pipes with core `IO::Select` and `sysread`, handing each
    chunk to its stream's sink, then `undef` at end of stream. An empty `can_read` or
    an `EINTR` from `sysread` is retried; any other `sysread` error dies, never reads as
    end of stream. Default sinks are `text_sink`s into the returned strings; a stream
    given its own sink returns `undef`. The environment passes through unchanged.
  - **Cleanup:** the whole read loop, the end-of-stream calls included, runs under one
    `eval`. On any die there (a sink, an `alarm` handler, a read error) the parent
    closes the pipes, sends the child TERM, then KILL if it is still alive after a
    short wait, reaps it, and rethrows with the exit status appended. So a test's
    timeout still ends a hung child, as it does today.
  - **Status:** `$exit` is the exit code; `-2` for a child that did not exit normally
    and `-1` for a failed fork, as in `CWF::IO::capture_cmd` and `run_quiet` (no test
    compares a `run_cmd` exit to `-1`). `waitpid` is checked.
- [ ] **Sink factories**, exported, each a closure over its own buffer:
  `collect_sink(\$buf)` (bytes); `text_sink(\$text, $label)` (decodes with
  `Encode::decode('UTF-8', $pending, Encode::FB_QUIET)`, keeping an incomplete tail;
  a tail over 3 bytes, or any tail at end of stream, dies naming `$label`);
  `record_sink($sep, \&each, %opt)` (splits the bytes on `$sep`, `"\n"` or `"\0"`,
  which never occurs inside a UTF-8 character, so a split is always safe; holds back a
  partial record, flushes a final unterminated one at end, and passes each whole
  record to `each` as text through `CWF::IO::decode_text`, or as bytes with
  `bytes => 1`).
- [ ] `run_cmd_bytes` is `run_cmd` with `collect_sink`s and byte `stdin`.
- [ ] `IOExempt` entries for the runner's raw IO (`pipe`×2, the child's
  `open STDIN/STDOUT/STDERR`, `sysread`, `tempfile`, `binmode`) and for `text_sink`'s
  `Encode::decode` (no chunked decoder in `CWF::IO` yet: the backlog item "Move the
  sink-based command runner into CWF::IO …", UID `yDIKIun7w6i5NxPg2oYgQA`), each with
  its reason.
- [ ] `write_file($p, $text, $mode)` is `CWF::IO::write_text`; `write_file_bytes` is
  `CWF::IO::write_bytes`, with no `is_utf8` sniff. `read_file` is `read_text` with
  `follow => 1`: undef when the file is absent, and a croak naming the path and why for
  any other failure (`invalid-utf8` included), so `read_file(…) // ''` (32 sites) can
  no longer read a corrupt file as empty.
- [ ] `use utf8;` added to every Perl file in `t/` that lacks it (34 `.t`), so
  non-ASCII literals are text. A literal meant as bytes becomes `\x` escapes.
- [ ] The 6 tests' `is_utf8` encoding choices go: they pass text to `write_file`.
  `t/capture-git-migration.t:245` and `t/task-state.t:1317` assert the flag on product
  output and stay.
- [ ] Every existing caller, found by `git grep` and not by the suite (a double encode
  or decode of non-ASCII is silent, and ASCII fixtures hide it):
  - each `encode_text`/`decode_text`/`Encode::`/`utf8::encode|decode` wrapped around a
    helper's argument or result (33 `encode_text`/`decode_text` uses in 22 files, e.g.
    `Fixtures.pm:347,405`, `t/template-copier-description-file.t:51`,
    `t/checkpoint-commit-message-file.t:63,120`) goes; f- lists each one removed;
  - each `stdin =>` site (21) passes text;
  - a site whose bytes are the subject (invalid UTF-8, BOM, byte count, binary blob)
    moves to the byte variant with a one-line reason comment at the call.
- [ ] **Byte-payload sweep.** `git grep` `t/` for `\x80`–`\xFF` escapes (braced or
  not, multi-byte runs such as `\xEF\xBB\xBF` and `\xED\xA0\x80` included) and `chr(`
  of 0x80 or above. Trace each hit to the helper it reaches, through any test-local
  wrapper (e.g. `run_guard`), and settle it: the byte variant with its reason comment,
  or text with why. f- lists every hit and how it was settled. Known byte-subject
  sites: `t/pretooluse-planning-write-guard.t:229-246`, `t/validate-security.t:431`,
  `t/v22-rounds.t:561,578`, `t/cwf-markdown-reader.t:323`; `t/io.t` tests `CWF::IO`
  and is exempt. The AC12 proof in g- uses the write guard's undecodable-config deny
  (`t/pretooluse-planning-write-guard.t:240-242`): with its payload sent through
  `write_file` instead of `write_file_bytes` in a scratch copy, the test must fail.
- [ ] **Negative-assertion audit, all of `t/`.** Every `unlike`, `isnt` or `!~` whose
  literal or pattern holds non-ASCII or a `\x80`–`\xFF` escape is checked against a
  stream of the same kind: a byte pattern runs against `must_read_bytes` or
  `run_cmd_bytes` output, or is rewritten as the character pattern. Known:
  `t/v22-rounds.t:479,483` (303.1's own double-encode guard),
  `t/checkpoints-branch-manager.t:348`, `t/fence-convergence.t:298`,
  `t/validate-workflow.t:645`. f- lists each with its stream.
- [ ] Each check in `t/cwftest-fixtures.t` now passes.
- [ ] Suite green with `PERL5OPT` set and unset; commit.

### Step 2: Widen the scanner's Perl check (owner decision 3, FR2)
- [ ] Seeds first, in `t/validate-perl-conventions.t`: a shebang-less
  `package Foo::Bar;` file with a raw `open` under `.cwf/lib` must report
  `io_boundary` (fail seed); the same file with `read_text` passes (pass seed). Run on
  the unchanged scanner and record in f- that the fail seed fails.
- [ ] `_check_file`: `package CWF::` → any `package` line; its comment updated.
- [ ] `cwf-manage validate` output equals `baseline-validate.txt`.
- [ ] A committed subtest in `t/validate-perl-conventions.t`, beside the seeds: an
  install-shaped tree (`CWFTest::Fixtures::validate_repo`, which builds the repo and
  runs `install_cwf` itself, as `t/validate-walker.t` uses it) holding its own
  `t/x.t` with a raw `open` validates with no violation on any `t/` path (AC2).
- [ ] Hash refresh; suite green; commit.

### Step 3: Convert the tests, in batches (FR3, FR4, FR6, FR7, NFR4)
Six batches by file name order, ~20 files each, heaviest file first in its batch.
Per batch: convert; add `tap_utf8()` after the `use` lines of every `.t` in it (with
the `use lib "$FindBin::Bin/lib"` and `CWFTest::Fixtures` import where the file lacks
them: 29 do); run the
uncommitted Step 5 check over the batch so every `IOExempt` entry is matched exactly
`count` times; run the batch then the full suite; commit (AC9: the result goes in f-
per commit). The seven files with no site still get `tap_utf8()` in the batch they fall
in.

**Text by default (FR10).** Every converted site uses the text helper. The byte
variants (`run_cmd_bytes`, `write_file_bytes`, `must_read_bytes`) are only for a site
whose subject is the bytes, each with a one-line reason comment at the call. Negative
assertions (`unlike`, `isnt`, `!~`) on converted output get the same check.

**Streams and status.** A helper that merged stderr into stdout (`2>&1`, or fd 2 dup'd
to fd 1: e.g. `run` in `t/cwf-manage-update-end-to-end.t`, `t/backlog-manager.t:124`,
`t/cwf-set-status.t:67`, `t/cwf-version-{next,tag,bump}.t`,
`t/cwf-manage-fix-security.t:71`, `t/subtask-gate.t:649`) calls
`run_cmd({ chdir => $dir, stderr => 'merge', … }, @cmd)` and keeps returning one
stream. A stdout-only capture (a backtick, `qx`, or a piped `open` that left stderr on
the terminal) calls `run_cmd` and `diag`s `$err` when its assertion fails (e.g.
`ok(…) or diag $err`), so a failure shows no less than before (FR7). The two
signal-decoding helpers
(`t/tool-check-seed.t:83`, `t/phase-set-consumers.t:90`) also capture stderr, which
their callers assert on separately (e.g. `unlike($err, …)`), so they go through
`run_cmd`, whose `-2` for any abnormal exit keeps "a crash never reads as success";
no caller asserts a signal number. `phase-set-consumers.t` sets the child's
`PERL5OPT` with `local $ENV{PERL5OPT}` around the call. `t/common.t:441` already
uses `run_quiet` and is not a site;
`t/security-review-changeset.t:4011` kills its child before reaping it, which no
blocking helper can do, so it gets an `IOExempt` entry. `run_cmd` passes the
environment through unchanged, so a test that arms a variable the product scrubs
(`t/plan-round-resolve.t` TC-12, TC-12b, TC-47; `t/cwf-apply-artefacts-hooks.t` TC-I8)
still delivers its payload. No test calls `CWF::IO::capture_cmd` except `t/io.t` and
`t/common.t`, which test it.

**Never join bytes to text.** A multi-line text append is
`write_file($p, must_read_text($p) . $text)` (e.g.
`t/cwf-record-code-review-disposition.t:656`, `t/phase-set-consumers.t:824`, which
append an em-dash heading to a UTF-8 wf file); a byte append joins two byte strings
through `write_file_bytes`. A child's `stdin` is text through `run_cmd` (e.g.
`run_hook` in `t/userpromptsubmit-context-inject.t:37`).

Conversion patterns (one per site kind; AC8 shows one mutation per pattern in g-):

| Site | Becomes |
|---|---|
| a test's own `run`/`run_helper`/`run_hook`/… (fork + `open STD*` + `exec`, or backticks, or string `system`) | the same sub, its body one `run_cmd(\%opt, @cmd)` call; callers unchanged |
| `` `cmd` ``, `qx`, `system("…")`, piped `open` | `run_cmd`, list form; `stderr => 'merge'` where the original merged stderr, else `diag $err` on failure |
| `open … '<'` + slurp | `must_read_text` / `read_file`; `must_read_bytes` where bytes are the subject |
| `open … '>'` + print | `write_file`; `write_file_bytes` where bytes are the subject |
| `open … '>>'` of one text line | `CWF::IO::append_text($p, $line, create => 1)`, its `($ok, $why)` checked (it adds the newline, refuses a symlink, never dies) |
| any other `'>>'` of text (several lines) | `write_file($p, must_read_text($p) . $text, $mode)` |
| any other `'>>'` of bytes (no trailing newline, bulk, e.g. `t/pretooluse-payload-capture.t:124`) | `write_file_bytes($p, must_read_bytes($p) . $bytes, $mode)`; or an `IOExempt` entry where the append itself is the subject |
| `Encode::encode/decode`, `utf8::encode/decode` on valid text | gone where the helper now does it; else `CWF::IO::encode_text` / `decode_text` |
| `decode_json` of a file | `must_read_json($p)`: a new `CWFTest::Fixtures` helper beside `must_read_text`, wrapping `CWF::IO::read_json` and croaking with the path and why (Step 1) |
| `encode_json` written to a file | `CWF::IO::write_json($p, $data)`, unless the test asserts the file's exact text (then `write_file($p, JSON::PP->new->canonical->encode($data))`) |
| `decode_json`/`encode_json` of a string (child output, payload) | `JSON::PP->new->decode($text)` / `JSON::PP->new->…->encode(…)` on text (no `->utf8`), since the helpers decode and encode at the edge |
| deliberate bad bytes, `utf8::upgrade/downgrade`, perms/symlink/lock, `pipe`, tests of `CWF::IO` | unchanged, with an `IOExempt` entry and its reason |

- [ ] A literal byte string a test feeds in stays byte-identical in the diff (AC8).
- [ ] No `sh -c` with an interpolated path: positional parameters or environment
  variables. Every deliberate shell use and generated shell stub is listed in f-
  with how its paths reach it (AC4).
- [ ] `run_bm` (`t/backlog-manager.t`) and its twin in
  `t/backlog-bootstrap-changelog.t` become `run_cmd({ chdir => $dir }, $SCRIPT,
  @args)`; both `_shell_quote` subs go (NFR4). This also fixes the unquoted `$dir` in
  `2>%s/.stderr`.
- [ ] `t/cwf-set-status.t:47` (`print $fh <<EOF`) becomes a `write_file` of the
  heredoc (FR6).
- [ ] `t/lib/reader-inc-probe` gains no `use`: its `print STDERR` lines are not
  flagged sites (checked in Step 5); if one is, it gets an `IOExempt` entry, not a
  helper.

### Step 4: TC-16 (FR8)
- [ ] In `t/cwf-manage-update-end-to-end.t`, beside "Task 156: laydown failure says to
  re-run", a subtest that tags a release in the temp upstream whose
  `scripts/install.bash` is made non-executable with `git update-index --chmod=-x`
  (independent of `core.fileMode`), asserts `git ls-tree` shows `100644`, runs the
  consumer's update to it through the file's merged-stream `run`, and checks: non-zero
  exit; the merged output names `install.bash`
  and "could not be run"; the consumer's `.cwf/version` and `cwf_ref` are unchanged;
  the resume marker is left in place, as for any laydown failure (the re-run hint).
  The upstream is `build_upstream`'s temp repo, so the tracked
  `scripts/install.bash` is never touched (AC10 also checks its mode before and
  after).

### Step 5: The suite's own check (FR1, FR3, FR5) — last f- commit
`t/test-suite-io.t`:
- [ ] `local @CWF::Validate::PerlConventions::IO_ROOTS = (@IO_ROOTS, 't')`;
  `local %…::IO_BYTES_EXEMPT = (%…::IO_BYTES_EXEMPT, %CWFTest::IOExempt::EXEMPT)` —
  the product entries stay, so their own tally still runs. Assert `t` is in the
  roots walked.
- [ ] Fail if an `IOExempt` key is not under `t/`.
- [ ] `validate($ROOT)`; fail on every violation except `init_script` on a `t/` path;
  for a `t/` violation, `diag` one line naming `t/lib/CWFTest/IOExempt.pm`.
- [ ] The file checks are subs taking a file list: (a) every file directly under `t/`
  or under `t/lib` has a perl shebang or a `package` line — the same test as
  `_check_file`'s, named in a comment as its source; (b) every `t/*.t` calls
  `tap_utf8(` in code, matched on `CWF::Validate::PerlConventions::_mask_literals(
  $src)->{scan}` — the text `_check_init_script` reads. The comment records this as a
  deliberate white-box dependency on scanner internals, like the `local` overrides;
  (c) every Perl file from (a) has `use utf8;` in code, matched on the same masked
  text (owner decision).
  On the live tree the list comes from `git ls-files -z -- t/`; a failing or empty
  listing fails the test.
- [ ] Seeded cases in a `tempdir` holding only `t/` seeds, with the product tables
  emptied for the run (as `validate-perl-conventions.t` does for fixtures), the file
  checks given the seed list directly: raw `open` in `t/x.t` and in `t/lib/X.pm` each
  fail; a `t/lib` file with neither shebang nor `package` fails; a `chmod 000` `t/`
  file fails `unreadable` (skipped when `$>` is 0); a `.t` without `tap_utf8(`, or with
  it only in a comment, fails; a `t/` file without `use utf8;`, or with it only in a
  comment, fails; an `IOExempt` entry naming a deleted call reports
  `exemption_unused`.

### Step 6: Remove the dead script
- [ ] Delete `t/test-output-format.pl` (dead since Task 59; covered by
  `t/taskcontextinference.t`). *Owner decision, 2026-10-17.* This supersedes b- FR5's
  note about it: `t/lib/reader-inc-probe` is then the only non-TAP script in `t/`.

### Step 7: Documentation (FR9)
- [ ] `docs/conventions/perl.md`: replace "`t/` is not scanned" with: the suite checks
  `t/` itself (`t/test-suite-io.t`), exemptions in `t/lib/CWFTest/IOExempt.pm`, every
  TAP test calls `tap_utf8()` in place of `init_script` and why,
  `t/lib/reader-inc-probe` is not a TAP test and why, and the widened Perl check.

### Step 8: Validation
- [ ] `prove -rQ t/` green with `PERL5OPT` as the session sets it, and again with
  `PERL5OPT` unset (no test may rely on implicit decoding).
- [ ] `cwf-manage validate` output equals `baseline-validate.txt`.

Step order for commits: 0, 1, 1b, 2, 3 (six commits), 4, 6, 7, then 5 last (AC9).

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

## Review: implementation

Run key: `69b7b675fb75-1792254071`

### Security Review

**State**: findings

Summary: the rewritten test command runner does not restate that the child execs without a shell even for a one-string command and exits via POSIX _exit on failure, and the promised check that a deliberately invalid-UTF-8 security test still fails through a text helper is in the requirements but not in the implementation or test plan

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.4-chore-route-the-tests-io-through-cwfio/plan-reviews/implementation/69b7b675fb75-1792254071/security.md`

### Best-Practice Review

**State**: findings

Summary: the new pipe-and-sink test runner promises to reap its child and rethrow when a sink dies mid-stream, but no test exercises that or its other failure paths, so a leaked child or a broken rethrow would go unnoticed

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.4-chore-route-the-tests-io-through-cwfio/plan-reviews/implementation/69b7b675fb75-1792254071/best-practice.md`

### Improvements Review

**State**: findings

Summary: the step that creates the tests' raw-IO exemption table writes entries for the old command runner that nothing checks and the next commit replaces; write the runner's entries once, against the new sink runner

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.4-chore-route-the-tests-io-through-cwfio/plan-reviews/implementation/69b7b675fb75-1792254071/improvements.md`

### Robustness Review

**State**: findings

Summary: the new pipe-based test runner cleans up only when a sink dies, so an alarm timeout during a silent hung child either leaks it or, if reaped without a kill, hangs the suite; the record sink leaves text-versus-bytes unstated, which reopens silent negative-assertion passes

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.4-chore-route-the-tests-io-through-cwfio/plan-reviews/implementation/69b7b675fb75-1792254071/robustness.md`

### Misalignment Review

**State**: findings

Summary: the rewritten test command runner keeps -1 for a signal-killed child, while CWF::IO's capture_cmd and run_quiet, which the same fixtures module already uses, mean fork failure by -1 and signal by -2; no test depends on -1, so matching costs nothing

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.4-chore-route-the-tests-io-through-cwfio/plan-reviews/implementation/69b7b675fb75-1792254071/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps executed as planned. The scanner's sigil rule needed three further fix rounds
in f-.

## Lessons Learned
Write a classifier's seed matrix into the plan, not per finding.

## Review: Owner Choice (Waived)

**State**: waived

Round 6 fixes harden the sink runner spec (exec block form, POSIX::_exit, kill-then-reap cleanup, EINTR, -2 status, record_sink text) and add error-path tests; f- changeset review covers the code.

```text
round 69b7b675fb75-1792254071 digest-of-round a6e7f62874c7
superseded re-review
superseded waived round 3e4008a09309-1792241649 digest-of-round 4a474d89c0a9
superseded re-review
superseded re-review
digest 9600f80c884c
```
