# Review block write keeps the wf file's UTF-8 - Design
**Task**: 303.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.1-review-block-write-keeps-the-wf-files-utf-8
- **Template Version**: 2.2
- **Review Anchor**: b190c7507dab2c15fb2cd46ef9aeb07f94f57c44
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Design one module through which all CwF Perl does its I/O, so that text is decoded once on
the way in and encoded once on the way out, independent of the environment (b- FR1–FR12).

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility, under R1–R4.

## Architecture Preferences
Composition over inheritance, explicit over implicit.

## Key Decisions
### Architecture Choice
**D1. One module, `CWF::IO`, owns every I/O primitive.** It is the only code allowed to
call `open`, `sysopen`, `binmode`, pipe/fork-exec for output, backticks, `File::Temp`, or
`Encode`/`utf8::` encode and decode (FR11), apart from the named bytes sites (D11).
Existing helpers move into it, or are replaced by it and deleted (FR8); callers' imports
change and no forwarding stubs stay behind:

| Today | Becomes |
|---|---|
| `Common::read_regular`, `read_context_block` | `read_bytes`; `read_context_block` (moved) |
| `Common::_read_bounded_text` | `read_text(..., max =>)` |
| `Common::_append_line` (`append_record`, `append_diagnostic` stay as callers) | `append_text` |
| `Common::capture_cmd` (with its env scrub) | `capture_cmd` (moved, D9) |
| `Common::run_quiet` (fork, reopen std handles, `exec(@cmd)`) | `run_quiet`, moved; `exec { $cmd[0] } @cmd` so a one-element command never reaches the shell; shares `capture_cmd`'s child setup, git environment scrub included |
| `git_check` in `security-review-changeset` (fork, silence, exec git) | `run_quiet` |
| `_git_line` in `status-aggregator-v2.0`/`-v2.1`, `CWF::Validate::Consistency::_current_branch` (pipe-open + exec git) | `capture_git` |
| `ArtefactHelpers::atomic_write_text` | `write_bytes`; `write_text` encodes then calls it |
| `ArtefactHelpers::atomic_write_json`, `read_json_file` | `write_json`, `read_json` (D6) |
| `ArtefactHelpers::read_file_raw`, `_ledger_bytes` | `read_bytes`, `read_text` |
| `ArtefactHelpers::compute_file_sha256` | stays, reading via `read_bytes` |
| `TaskState::_read_lines`, `_read_normalised_for_write`/`_write_normalised` I/O | `read_text`, `write_text` |
| `Validate::PerlConventions::_slurp`, `Validate::TemplateRefs::_slurp` | `read_bytes` |
| local `read_file` in `plan-mechanical-check`, `cwf-markdown-reader` | `read_text` |
| local `capture_git` in `cwf-detect-merges` (own fork/pipe) | `CWF::Common::capture_git` |
| `security-review-changeset`'s `capture_git` wrapper (policy) | kept: it wraps `Common::capture_git` |
| `Backlog::_read_bytes` | `read_bytes` (deleted) |
| local `write_bytes` in `plan-round-resolve` (returns 0 on failure) | inlined as an `eval` around `CWF::IO::write_bytes`, so no name collides |
| `Common::read_free_text_file` (policy) | kept: reads via `read_text` |

The table lists helpers only; single-use read/write sites are listed per site in d- (D8).
The stale `SectionRefs::_slurp` mention in a `TaskState` comment goes. *Why a new module*:
`CWF::Common` is ~2,000 lines mixing I/O with git, paths and config; `ArtefactHelpers` is
artefact-specific. *Rejected*: keep PERL5OPT and add `use open` per module (owner
decision, b-); per-site fixes (the cause of five styles today).

**D2. Text is characters inside, UTF-8 bytes outside, converted only in `CWF::IO`.**
- `decode_text($bytes, $source)`: `Encode::decode('UTF-8', $b, FB_CROAK|LEAVE_SRC)`
  (strict encoding name, source left intact); dies `"<source>: not valid UTF-8"`.
- `display($bytes)`: decodes with substitution, then escapes, as `\x{..}`, every C0
  control, DEL and C1 (`\p{Cc}`), the line and paragraph separators (U+2028/2029), and
  the bidi controls (U+200E/200F, U+202A–202E, U+2066–2069). Other non-ASCII stays
  readable. An attacker-chosen filename or subject cannot inject terminal escapes or
  reorder what a reviewer sees. Its result is only ever printed for a person, never
  written to a file (FR6). The escape lives in `CWF::IO`, so `CWF::IO` depends on no
  other CwF module and `CWF::Common` → `CWF::IO` is one-way. The split with
  `Common::printable` (escapes all non-ASCII, plus `'` and `\`): a value quoted inside a
  refusal, error or warning keeps `printable` as today (its `'`/`\` escaping stops the
  value closing its quotes; ~45 callers, unchanged); content in normal output (listings,
  commit subjects, the D10 path lists) uses `display`.
- `encode_text($chars, $source)`: `Encode::encode('UTF-8', $c, FB_CROAK|LEAVE_SRC)`;
  dies `"<source>: cannot encode as UTF-8"` on a surrogate or a code point above
  U+10FFFF, rather than the default silent substitution.
These are the only encode/decode calls in CwF Perl.

**D3. Paths are bytes, end to end (b- Bytes term, FR4).** `@ARGV`, environment values,
`readdir`/`glob` and `git -z` output are never decoded when used as paths; every
`CWF::IO` function takes a path as bytes and compares in that form. A path is shown to a
person with `display`, and printed for a program with `print_bytes` (D4), unchanged. A
path that arrives as characters (a hook's JSON `file_path`) is `encode_text`-ed once,
where it enters.
- This refines b- FR2's "`@ARGV` decoded once at script entry": `@ARGV` is made bytes at
  entry, and an option that is text (a title, a reason) is decoded once, with
  `decode_text`, where it is parsed. Decoding all of `@ARGV` would make path arguments
  characters, which FR4 forbids.

**D4. `init_script()` sets the process's channels once, at script entry.** Every script
calls it first, after its `use` lines; modules never touch the standard handles or
`@ARGV` (FR2, FR5). It:
- sets STDOUT and STDERR to `:raw:encoding(UTF-8)` and STDIN to `:raw`, replacing
  whatever `-CS` or the locale gave them;
- returns `@ARGV` to byte form if perl decoded it (`-CA` under a UTF-8 locale, which the
  `PERL5OPT=-CDSLA` left in existing settings still does), by encoding each element
  that came in decoded.
Bytes for a program go to STDOUT only, through `print_bytes($bytes)`: it flushes STDOUT's
encoded buffer, then writes the bytes raw, leaving the layer as it was. Anything a person
reads (STDERR, or STDOUT for a person) goes through `display`. `pod2usage` needs nothing:
`Pod::Text` honours the handle's `:encoding` layer (podlators 5.01, `Pod/Text.pm:362`);
d- verifies this on the oldest supported Perl, and only if it fails adds a scoped
`raw_handle($fh, $code)` usable on STDOUT and STDERR. STDIN is read only through `read_stdin_bytes`, then decoded with `decode_text`.
Every JSON decode and encode in CwF Perl follows one rule: input is `decode_text`-ed and
then parsed with `JSON::PP->new` (no `->utf8`); output is serialised with `JSON::PP->new`
(no `->utf8`) and then `encode_text`-ed (or written with `write_json`). `JSON::PP`'s own
UTF-8 decode is not strict (4.16 accepts the surrogate `ED A0 80` and `F4 90 80 80`,
U+110000), so it is never the decode. This covers the hook payload, `read_json`, and the
existing `->utf8`/`decode_json`/`encode_json` sites (`PhaseSetHistory`, `WarningBaseline`,
`Versioning`, `WorkflowFiles`, `Validate/Security`, `Validate/Config`, `ActiveHours`,
`ArtefactHelpers`, `best-practice-resolve`, `alignment-resolve`, `tool-check-seed`,
`pretooluse-bash-tool-check`, `cwf-manage`); d- lists each, with the comments that argue
the old way.

**D5. Strictness follows the destination (FR6).** Text that reaches a file or decides a
gate or verdict goes through `decode_text`; text only shown uses `display`. The verdict
parse (`CWF::SecurityReview`, lenient today at :533/:608) becomes strict: a report that
does not decode classifies as `error` and its summary is not transcribed. Copied
repository content (the changeset diff body) is bytes, written with `write_bytes`, never
decoded.

**D6. Failure convention.** A function returns a reason where its callers branch on the
outcome; otherwise it dies:
- Reads return `($value, undef, \@stat)` or `(undef, $why, undef, $detail)`, today's
  four-slot `read_regular` shape, so slot 2 is always the stat and slot 3 the detail:
  `read_bytes`, `read_text`, `read_json`. `read_context_block` keeps its own contract,
  `(\@lines, undef, $ended, $task)` or `(undef, $why)` with `$why` adding `not-artefact`;
  slot 2 is the "block ended" flag, so a truncated block keeps reading as not ended. `$why` is `absent`, `unreadable`, `not-regular`, `symlink`, `oversize`,
  `invalid-utf8`, `invalid-json`. Gates branch on these (the `read_knob` pattern), so
  they must be values. `symlink` (ELOOP) and `not-regular` are never reported as
  `absent`: a symlinked or device config never reads as "not configured".
- `append_text` returns `(1)` or `(0, $why)`: its callers include hooks and diagnostics
  that must never die.
- `write_text`, `write_bytes`, `write_json`, `decode_text` die, naming the path.
- Every read above croaks when not called in list context, so a scalar call cannot read a
  failure reason, or `undef`, as content.
- `capture_cmd` (D9): in list context `($stdout, $code, $detail)` as today, `$code` `-1`
  on a spawn failure, so its `-1` handlers (`Common.pm:472`, `:1970`, `TaskState.pm:3035`,
  `cwf-manage:428`, all list context) are unchanged. In scalar context it returns
  `$stdout`, but dies on a spawn failure instead of returning `''`, which looked like
  "no output" (owner decision). d- lists its scalar callers and checks none relies on `''`.
`_read_lines`'s "`()` on any failure" goes; each of its five read-only callers maps the
reasons it can meet.

**D7. Writes: replace or append; locks stay as they are (FR3, FR9).**
- `write_bytes($path, $bytes, mode => N|'preserve')`: today's `atomic_write_text`
  (same-directory temp file, `fchmod` on the handle, checked close, rename; mode explicit
  or preserved, never the umask). `write_text` encodes, then calls it.
- `append_text($path, $chars, create => 0|1)`: today's `_append_line` (`O_APPEND`,
  `O_NOFOLLOW`, `O_NONBLOCK`, 0600, `-f` on the handle, one write, checked close).
- The two lock sites (`TaskStack::with_lock`, `cwf-manage`'s update lock) hold no text
  and differ in blocking behaviour; they keep their own `sysopen`+`flock` code as named
  bytes sites in `%IO_BYTES_EXEMPT` (D11), unchanged.

**D8. Read protections are the default (FR9).** `read_bytes`/`read_text` are today's
`read_regular`: `O_NOFOLLOW|O_NONBLOCK`, `-f` on the handle, optional size bound from
`fstat`, short-read check. Sites that read without them today gain them. d- lists every
such site with its decision: keep the protection (and how it handles `symlink`/
`not-regular`), or pass `follow => 1`, which the guard matches (D11).

**D9. Subprocess output is bytes; text callers decode (FR4).** `capture_cmd` moves to
`CWF::IO` with its behaviour kept (bar the scalar spawn-failure die, D6), including its
unconditional git environment scrub
(`@GIT_ENV_SCRUB`, `GIT_CONFIG_KEY/VALUE_n`), which applies to every child, git or not;
`capture_git` stays the thin wrapper in `CWF::Common`. The 13 backtick sites become
`capture_git`/`capture_cmd` calls. A caller treating output as text calls `decode_text`
(or `display` for a commit subject it only shows).

**D10. Multi-file runs (FR7).** The review-round write (`review-report-preserve`) and
`migrate-v2.1-to-v2.2 --write` read and decode every input before the first write, and on
a failure after it print `wrote:` and `not written:` path lists (paths via `display`).

**D11. The guard is one `PerlConventions` rule (FR11).** A new `io_boundary` row in
`@SOURCE_RULES` matches the primitives in D1, `IO::File`, `IPC::Open2/3`, `readpipe`,
`sysread`/`syswrite`, `pipe(`, explicit `encode`/`decode` and `utf8::` forms, the
JSON shortcuts that decode or encode UTF-8 themselves (`->utf8` other than `->utf8(0)`,
`decode_json`, `encode_json`), and
`follow => 1`, exempting `.cwf/lib/CWF/IO.pm` and `%IO_BYTES_EXEMPT`, keyed on file and
call text with a reason per entry (the `%GIT_Z_CALL_EXEMPT` shape). `@SCAN_ROOTS` gains
`t`. No exemption, `IO.pm` included, admits a shell-interpreting form (backticks, `qx`,
`readpipe`, string-form or 2-arg pipe `open`, and any `system`/`exec` whose argument
count is not visible in the source): a separate `no_shell_spawn` row checks `.cwf/lib`
and `.cwf/scripts` with no exemption set, `IO.pm` included. It passes two shapes, both
shell-free by construction: the block form (`system { $p } @a`, `exec { $p } @a`), and a
list whose first element is a non-interpolating literal of one word with no shell
metacharacters (`[\w./+-]+`, single-quoted or double-quoted with no `$`/`@`), such as
`system('git', …)`. Even if the rest of that list is empty, the one argument has no
metacharacter, so Perl runs it directly. It flags everything else: a single argument, a
first argument that is a variable, an array or an interpolating literal (`exec(@cmd)`,
`system($helper)`, `exec("$dir/prog", @ARGV)`), or a literal with a metacharacter. Those
sites are converted in D16 step 6a. Two are live shell paths today, fixed there:
`cwf-manage:450` (`system($helper)`) and `task-workflow.d/create:20`
(`exec("$parent_dir/template-copier-v2.1", @ARGV)`, which with no arguments hands a
checkout path containing a space, `;` or `$` to the shell). `t/` is not
in this row (owner decision): its one-string `system` calls capture nothing and run
test-controlled paths; `t/` stays under `io_boundary`. ROW 7 `git_capture_interpolation` is retired in the same commit
(everything it catches, `no_shell_spawn` catches), with its tests and header-map line; the
header rule map gains both new rows. The scan is a regex heuristic, so a form it cannot see (a string
`eval`) is a review matter, as for the existing rules.

**D12. Tests use the same module.** `t/lib/CWFTest/Fixtures.pm`'s `write_file`/`read_file`
become thin calls to `write_bytes`/`read_bytes` (tests write exact bytes, including
invalid UTF-8 on purpose); the ~57 local `write_file`/`slurp` copies in `.t` files are
replaced by Fixtures imports. Child-process STD redirects in `run_cmd` are a named
`%IO_BYTES_EXEMPT` entry.

**D13. The old rule goes (FR12).** `check_perl5opt` and its 17 calls are removed
(replaced by `init_script`); `cwf-claude-settings-merge` stops adding `env.PERL5OPT` and
no longer warns about it; an existing `env.PERL5OPT` is left in place (harmless: D4
undoes its effects; whether an upgrade removes it is parent 303's decision). `perl.md`
states the new rule and drops "Runtime I/O flags" and its § Why; also updated:
`git-path-output.md:28`, `INSTALL.md` § 3, the `cwf-init` skill,
`security-review.md:656`, `cwf-markdown-reader.md:88`, `.cwf/docs/skills/alignment-review.md`
(the four `*-invalid-utf8` reason codes in its reason-code table, and
`applies-to-invalid-utf8` in its fail-open table; A6), and in `PerlConventions.pm` the
header rule map (lines 17–26) and the shebang fix message.

**D14. Hooks (FR10).** A gating hook is one that emits a deny/block decision; d- lists
them (today `pretooluse-planning-write-guard`). FR10 concerns malformed input, and that
is where the conversion acts: every new transform of hook input (the strict decode of
the STDIN payload, the JSON parse, the `encode_text` of `file_path` back to bytes, the
config read, any channel the hook reads) sits inside the hook's existing local handling
for that input, so an undecodable payload or config takes the same path a malformed one
takes today (the payload decode eval, `read_knob`'s fail-closed branches). A library or
load failure keeps today's behaviour exactly (owner decision, round 5): the hook keeps
`use`, has no catch-all, and such a failure exits non-2 as it does now. Making a library
failure honour the knob is recorded as BACKLOG `W1a1FMPxnpaN8vfvC1acKg`. This refines
b- AC6's "still denies" to "the outcome a malformed input takes today", which is a deny
under `enforce` (or an unreadable knob) for a crown-jewel target in a non-exec phase, and
a pass under `off`. One outcome does change, in the fail-closed direction: a config that
is not valid UTF-8 now reads `enforce` (unreadable), where today `read_knob` parses it as
Latin-1 and can read `off` or "no knob". A hook that is
fail-open by design (`pretooluse-bash-tool-check`, :806–808) stays so.

**D15. Integrity.** `.cwf/lib/CWF/IO.pm` is registered in `.cwf/security/script-hashes.json`
in the commit that adds it, with the same entry shape as the other lib modules; every
hashed file the moves change (`Common.pm`, `ArtefactHelpers.pm`, `TaskState.pm`, the
validators, each converted script) has its entry refreshed in the commit that changes it.

**D16. Order of work keeps every commit green.** (1) `CWF::IO` and its tests, registered;
(2) `review_block_set` on `read_text`/`write_text` (the reported defect, AC1); (3)
library callers; (4) scripts and hooks, with `init_script`; (5) `t/`; (6) docs and the
`check_perl5opt`/settings removal; (6a) every `system`/`exec` `no_shell_spawn` would flag
converted (onto `run_quiet`/`capture_cmd`/`capture_git` where the output handling
matches, else block form; d- lists each), `cwf-manage:450` included; (7) the
`io_boundary` and `no_shell_spawn` rules and ROW 7's retirement, last, when they pass.

### Amendments from the d- site inventory (2026-10-14)
The per-site inventory (`site-inventory.md`, this directory) found gaps in D1–D16. These
amendments take precedence over the decisions they name.

- **A1 (D11, live shell paths).** Six, not two: `cwf-manage:450`, `task-workflow.d/create:20`,
  the dispatchers `context-manager:18`, `task-workflow:17`, `workflow-manager:17`
  (`exec $commands{$sub}, @ARGV` with `@ARGV` empty after the shift), and
  `CWF::VersionRouter` `:74` (`exec($script_path, @args)`, reached with empty `@args`). All
  move to block form (`exec { $p } $p, @args`).
- **A2 (D14, gating hooks).** Three: `pretooluse-planning-write-guard`,
  `subagentstop-changeset-review-capture` (emits `decision: block`), and
  `pretooluse-bash-tool-check` (fail-open by design, kept so). In each, input transforms sit
  inside its existing malformed-input handling, as D14 says.
- **A3 (D1, forms `CWF::IO` lacked).**
  - The classifier child fed on STDIN (`CWF::SecurityReview::classify_message`):
    `capture_cmd` gains `stdin => $bytes` (default stays `/dev/null`). It writes all input
    before reading any output (safe because the classifier reads all its input first),
    ignores SIGPIPE for the duration of the write, and treats EPIPE as "the child did not
    read its input", not a failure.
  - `cwf-git-hook-dispatch` `run_part` keeps its own spawn as a named `%IO_BYTES_EXEMPT`
    entry: a hook part's stdout/stderr reach the terminal and its environment (git's
    `-c` overrides included) is inherited, which `capture_cmd` would change.
  - Temporary directories need no wrapper: `io_boundary` flags only the `File::Temp`
    forms that return a handle (`File::Temp->new`, `tempfile`), not `tempdir`/`newdir`,
    which create a directory and do no content I/O. The handle users
    (`cwf-apply-artefacts:908-909`, ~44 test sites; `cwf-manage:627` already uses
    `tempdir`) become `tempdir(CLEANUP => 1)` (mode 0700,
    under `File::Temp`'s default directory, process-private and self-cleaning) plus
    `write_bytes`/`read_bytes` inside it. Task scratch stays with `scratch_dir`
    (`.cwf/docs/conventions/tmp-paths.md`).
  - The one interactive prompt read (`cwf-apply-artefacts:382`): `read_stdin_line()`
    returns `undef` at EOF (the caller aborts, as today); an answer that does not decode
    is treated as an unrecognised choice and the prompt repeats.
  - The exclusive, link-based create in `tool-check-seed:265` keeps its own code as a
    named `%IO_BYTES_EXEMPT` entry: it must tell EEXIST (`EXIT_ALREADY`) from any other
    failure (`EXIT_REFUSED`), which a dying `write_bytes` cannot. Its non-exclusive branch
    uses `write_bytes`.
  - The in-memory `open '>', \$report` for `Pod::Checker` (`PerlConventions.pm:678`) does
    no file I/O: a named `%IO_BYTES_EXEMPT` entry.
- **A4 (D11, `utf8::`).** The rule flags only conversion forms (`utf8::encode`,
  `utf8::decode`, `utf8::upgrade`, `utf8::downgrade`); `utf8::is_utf8` is a test and is not
  flagged (`Common.pm:1752` keeps it).
- **A5 (D4, POD output).** Whether `Pod::Text` honours the output layer varies across the
  supported Perls (5.20 is the minimum, `INSTALL.md:150`; this was not verified for 3.x or
  4.x), so the design does not depend on it. `CWF::IO::pod_usage(%args)` replaces the 15
  `pod2usage` calls in 7 scripts: it renders the POD into a string (an in-memory handle
  inside `IO.pm`), asking the renderer positively for UTF-8 output through `Pod::Text`'s
  `utf8` option (present from the 2.x line, kept as an alias in 5.x), so the buffer is
  UTF-8 bytes on every supported version; decodes it once with `decode_text`; and prints
  it to the handle the call names (`-output`) or else the one `pod2usage` would choose
  (STDOUT for an exit value below 2, else STDERR), through its normal `:encoding(UTF-8)`
  layer, then exits as `pod2usage` does. It always renders in-process (`-noperldoc`), so
  `-verbose => 2` never hands off to `perldoc`. f- verifies the `utf8` option on the
  oldest `Pod::Text` it can run, and records any version it could not. The three `binmode
  ... ':raw'` lines before `pod2usage` go. D4's `raw_handle` is not added.
- **A6 (D5, more lenient decodes).** `CWF::ReviewCapture` `:377` is a verdict decode and
  becomes strict (a failure classifies `error`). In `alignment-resolve`, `:406`
  (`normalise`) and `:426` (`split_globs`) decode index-entry content that is written into
  the alignment set, so they decode with `decode_text` inside an `eval`. A failure is a
  per-entry defect through the existing channel, with field-scoped reason codes in the
  existing pattern and stated dispositions: `summary-invalid-utf8` and
  `applies-when-invalid-utf8` keep the entry with that field absent (as `*-unstated`
  does); `applies-to-invalid-utf8` keeps the entry unfiltered (the "fail open" rule);
  `source-name-invalid-utf8` (`:372` `sanitise_label`, a filename: matching uses its
  bytes) drops the entry, counted in `dropped`, and the defect line names it by position,
  never by the undecodable text. None writes `display` text into the file.
- **A7 (D3, paths in output).** A bytes path printed for a program goes through
  `print_bytes`; one shown to a person goes through `display`, including a hook's block
  reason (`ack_reason`). JSON output that carries an on-disk name (context-inheritance,
  hierarchy, status-aggregator v2.0/v2.1, template-copier, `cwf-markdown-reader --json`)
  decodes it with `decode_text`; a name that is not valid UTF-8 makes that output fail
  naming the path via `display`, rather than emit a substituted name a program would
  then use. Path arguments are no longer decoded (`cwf-markdown-reader:95`,
  `cwf-check-tree-symlinks:103`).
- **A8 (D4, JSON in `.claude/settings.json`).** `cwf-claude-settings-merge` keeps its
  `->latin1` round trip, as a named `%IO_BYTES_EXEMPT` entry: it treats the user-authored
  file as opaque bytes, so content CwF does not add (non-ASCII the user typed included)
  is written back byte-for-byte, as today. Neither `->ascii` (which would rewrite such
  characters as `\uXXXX`) nor the strict D4 route is used there.
- **A9 (D6, corrections).** `capture_cmd`'s `-1` handler is `TaskState.pm:3035`;
  `Common.pm:1970` is `run_quiet`'s and `cwf-manage:428` is `system`'s, both unchanged.
  The one scalar caller relying on `''` (`plan-mechanical-check:237`) moves to list
  context. `_read_lines` has six callers, `review_block_set` (`:1913`) among them.
- **A10 (D16, delivery).** f- is split into three sub-subtasks, each a green commit series
  (owner decision): **303.1.1** `CWF::IO` and its tests, registered, plus the
  `review_block_set` fix (D16 steps 1–2); **303.1.2** library, scripts and hooks with
  `init_script`, the shell-path fixes (A1), and `t/` (steps 3–5, 6a); **303.1.3** docs, the
  `check_perl5opt`/settings removal, and the `io_boundary`/`no_shell_spawn` rules (steps
  6–7). The edit to `.claude/skills/cwf-init/SKILL.md` is the owner's: that path is
  write-denied to the sandboxed shell.

### Technology Stack
Core Perl only: `Fcntl`, `Encode`, `File::Temp`, `POSIX`, `JSON::PP`.

## System Design
### Component Overview
| Component | Responsibility |
|---|---|
| `CWF::IO` (new) | Every primitive in D1; D2–D10 |
| Callers in `.cwf/lib`, `.cwf/scripts`, `t/` | Choose text or bytes; never touch a primitive |
| `CWF::Validate::PerlConventions` | `io_boundary`, `%IO_BYTES_EXEMPT`; ROW 7 retired (D11) |
| `docs/conventions/perl.md` | The one statement of the rule (D13) |

### Data Flow
```
file/pipe/STDIN --bytes--> CWF::IO read_* --decode_text--> characters --> caller
caller --characters--> CWF::IO write_text/append_text --encode_text--> bytes --> file
paths: @ARGV/env/readdir/git -z --bytes--> CWF::IO (never decoded; display to show,
       print_bytes to hand to a program)
STDOUT/STDERR: characters --(:encoding(UTF-8), set once by init_script)--> terminal
```

## Interface Design
### API Endpoints
`CWF::IO` exports, on request only:

| Function | Returns (list context required where a list is returned) |
|---|---|
| `init_script()` | — (scripts only) |
| `read_bytes($path, %o)` | `($bytes, undef, \@stat)` or `(undef, $why, undef, $detail)` |
| `read_text($path, %o)` | `($chars, undef, \@stat)` or `(undef, $why, undef, $detail)` |
| `read_json($path, %o)` | `($data, undef, \@stat)` or `(undef, $why, undef, $detail)` |
| `read_context_block($path)` | `(\@lines, undef, $ended, $task)` or `(undef, $why)`, list context required (D6) |
| `read_stdin_bytes()` | bytes |
| `run_quiet(@cmd)` | as today: scalar the exit code; list `($code, $status)`; `-1` on fork failure (block-form `exec`) |
| `write_bytes($path, $bytes, mode =>)`, `write_text(...)`, `write_json(...)` | 1, or dies |
| `append_text($path, $chars, create =>)` | `(1)` or `(0, $why)` |
| `capture_cmd(\%o, @argv)` | list: `($stdout_bytes, $code, $detail)`, `-1` on spawn failure; scalar: `$stdout`, dies on spawn failure (D6) |
| `print_bytes($bytes)` | — (STDOUT only, for a program) |
| `decode_text`, `display`, `encode_text` | D2 |

`%o` for reads: `max => N`, `follow => 1` (D8).

### Data Models
`$why` (reads): `absent`, `unreadable`, `not-regular`, `symlink`, `oversize`,
`invalid-utf8`, `invalid-json`. `%IO_BYTES_EXEMPT`: `{ $repo_rel_path => [ qr/<call
text>/, ... ] }`, a reason comment per entry.

## Constraints
- Core modules; macOS system Perl; hashes per D15.
- `read_json_file` today yields one Latin-1 character per octet on purpose; `read_json`
  decodes UTF-8 JSON strictly, which changes what its callers see for non-ASCII. d-
  checks each caller and any digest over the result; AC8 proves recorded digests verify.

## Decomposition Check
- [x] **Time**: Will this take >1 week? Likely: the inventory counts 161 shipped I/O
      sites, 47 JSON sites, 61 scripts and ~740 `t/` opens
- [ ] **People**: No
- [ ] **Complexity**: One concern (I/O), many sites
- [x] **Risk**: Yes: D5 (verdict parse), D7 (writers), D14 (hooks)
- [ ] **Independence**: Partly: `t/` (D12) could be its own step, but it shares D1

Two signals. Decomposed (owner decision, A10) into 303.1.1–303.1.3; D16 orders the work
inside them so each step is a green commit. d- records the subtasks.

## Validation
D1/D11 → AC7, AC10; D2/D5 → AC4, AC4b, AC5; D3/D4 → AC3, AC4a (environment matrix adds a
UTF-8 locale with `PERL5OPT=-CDSLA`, and a `--help` with non-ASCII POD; AC4a adds an
ESC-in-filename and a bidi-override-filename case); D6 → AC5, plus a scalar-context croak
test, a truncated context block reading as not ended, and a scalar `capture_cmd` spawn
failure dying; D11 → a seeded backtick in `IO.pm`, and a one-element `exec(@cmd)`, fail
`no_shell_spawn`, as do `system('a|b', @x)` and `exec("$x/prog", @ARGV)`, while
`system('git', …)` passes; D14 → AC6, with the fixture fixed at `enforce`, a crown-jewel
target and a non-exec phase: a payload that is not valid UTF-8, a payload whose
`file_path` holds a surrogate (`ED A0 80`), and an undecodable config that itself sets
`off` (and one with no knob) each deny; the same invalid payload under a valid `off`
config passes; D2 → `write_text` of a lone surrogate dies naming its source; D11 → a
seeded `decode_json` and `->utf8` outside `IO.pm` fail `io_boundary`; D3/AC4a → under `enforce` and a planning phase, an
Edit to `<non-ASCII root>/.cwf/x` is denied in each FR5 environment (a byte/character
mismatch there would classify it non-crown and pass silently);
D7/D8 → AC2, AC8; D9 → a test that neither a `capture_cmd` nor a `run_quiet` child
inherits a seeded `GIT_CONFIG_PARAMETERS`, and a signal-killed `run_quiet` child is not
read as exit 0; D10 → AC5a; D5 (diff body) → AC5b; D14 →
AC6; D16 step 2 → AC1; repair check → AC9. Amendments: A1 → seeded `no_shell_spawn` cases
for `exec $x, @a` (no parentheses) and `exec($v, @a)`, and each dispatcher run with no
arguments from a checkout whose path contains a space and a `;`; A2 →
`subagentstop-changeset-review-capture` given a payload that is not valid UTF-8 writes
nothing, does not block and exits 0, and `pretooluse-bash-tool-check` still fails open on
it; A3 → a `capture_cmd(stdin => …)` child that exits without reading its input is not a
failure, `read_stdin_line` returns `undef` at EOF and re-prompts on an undecodable answer,
and the `tool-check-seed` exclusive create still returns `EXIT_ALREADY` when the target
appears first; A5 → `pod_usage` with POD holding both `é` and `☺` prints them correctly on
its STDOUT path, its STDERR path and an explicit `-output`, and `-verbose => 2` does not
start `perldoc`; A6 → an undecodable report classifies `error`, and each of the four
`*-invalid-utf8` codes has its stated disposition (an undecodable Applies-to keeps the
entry unfiltered); A8 → a merge keeps the exact bytes of the user's non-ASCII values (the
file's layout may change, as the canonical re-serialisation does today).

## Review: design

Run key: `a3424a04dcb5-1791977131`

### Improvements Review

**State**: no findings

Summary: last round's three simplifications are applied (no temp-dir wrapper, exclusive create kept as an exempt site, POD output through one small single-purpose function); the remaining amendments reuse existing defect, exemption and spawn mechanisms, so nothing is left to remove

### Misalignment Review

**State**: findings

Summary: round 8's fixes reuse existing mechanisms, but the new undecodable-UTF-8 defect for alignment-set entries is one generic code that never says whether the entry is kept, dropped or left unfiltered, against the doc's per-field stable reason codes and its rule that an unusable applies-to keeps the entry

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/plan-reviews/design/a3424a04dcb5-1791977131/misalignment.md`

### Robustness Review

**State**: findings

Summary: the new help-text printer decides whether to decode by testing Perl's internal UTF-8 flag on an in-memory buffer, which is always bytes, so on a Perl whose POD renderer emits characters the help output still dies or garbles, and the test runs only on a Perl that never takes that path; the settings-encoding test demands whole-file byte identity the canonical re-serialisation cannot give

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/plan-reviews/design/a3424a04dcb5-1791977131/robustness.md`

### Security Review

**State**: no findings

Summary: all round-8 security gaps are closed: git hook parts keep their own spawn, so their output and git config env survive; the agent-scope seed keeps its already-exists versus refused distinction; temp files move into random self-cleaning 0700 directories; the two newly listed hooks and the shell-path fixes get regression tests; no new attack surface

### Best-Practice Review

**State**: no findings

Summary: keeping core File::Temp temp dirs, strict per-entry decode errors, a status-returning exclusive create, a layer-encoded POD wrapper and the settings file as opaque bytes all match the Perl I/O, error-handling and command-line guidance

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Built as designed: `CWF::IO` is the one reader, writer and spawner; the
`io_boundary`/`no_shell_spawn` rules enforce it over `.cwf/` and `t/`.

## Lessons Learned
Nine review rounds settled the design before any code; the sub-subtasks then needed no
c- of their own.

## Review: Owner Choice (Waived)

**State**: waived

converged: security clean two rounds; narrow test-pinned fixes; f- verifies Pod::Text utf8 option, code review sees pod_usage

```text
round a3424a04dcb5-1791977131 digest-of-round c099f7854110
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded waived round 23a7912d3dc7-1791969891 digest-of-round 9c80cb34c52e
superseded re-review
superseded re-review
digest bb17dc70c24c
```
