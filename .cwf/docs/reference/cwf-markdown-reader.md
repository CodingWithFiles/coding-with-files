# cwf-markdown-reader

## Index Entry

- **Summary**: Provenance and divergence record for the vendored
  `.cwf/scripts/command-helpers/cwf-markdown-reader` helper.
- **Applies-to**: `.cwf/scripts/command-helpers/cwf-markdown-reader`
- **Applies-when**: changing, auditing or re-vendoring that helper.

(This is a **helper** reference doc, not an alignment source. `alignment-resolve` scans
`conventions/`, `abstractions/`, `system-metaphors/` and `glossary.md` only, so this
block is inert — it is here because the key shape is the house style for an indexable
doc, and an off-label block with a mistyped key is worse than none.)

## What this file is

`cwf-markdown-reader` reads Markdown by section, ignoring headings inside fenced
code blocks and YAML frontmatter. CwF instructions name it directly, so it has to
ship with CwF rather than be assumed present in a contributor's own tool set.

It began as a copy of a personally-installed `markdown-reader` skill script — an
unversioned, unsigned file outside this repository. That origin cannot authenticate
anything, so this record does not pretend otherwise: what makes the shipped bytes
trustworthy is the read-it-all audit below and the sha256 in
`.cwf/security/script-hashes.json`, not the pedigree of the copy.

**Usage text is not duplicated here.** It lives in the helper's POD and is rendered
by `--help`. This file is not hash-registered; a second copy of the interface would
be a published record CwF does not sign, drifting from the one it does.

## Baseline

| | |
|---|---|
| Vendored | 2026-08-21 |
| Pristine sha256 | `d681c68036085e95b554814f2c05c5804a5fb16dff058b13ddf6e0f1446b78d8` |
| Pristine size | 482 lines |

The pristine digest identifies the exact bytes the fork started from. It is
recorded for archaeology only — it is **not** a resync anchor.

## Fork, not mirror

This helper is **not** kept in sync with its origin, and no process exists to
resync it. Upstream is one person's working file; CwF's copy is a signed artefact
with tests. They will diverge, and that is the intended relationship. A change to
the origin is not a reason to change this file.

## Divergences from the pristine copy

Each is a deliberate fork point.

### Fenced code blocks

The pristine parser tracked the fence *character* but not its *length*, so a
three-backtick run closed a four-backtick fence and every heading in the nested
example leaked out as a real heading. **The rule this fork adopted is stated once,
in [The fence-rule roster](#the-fence-rule-roster)** — enumerating it a second
time here would make this hash-registered doc a rival source of truth, which is
the same reasoning that deleted `Backlog.pm`'s private copy.

What is specific to *this* helper: fence and heading patterns carry `/a` and
anchor with `\z` rather than `$`. Without `/a`, `\s` is Unicode-aware on decoded
input, so a fence line padded with U+00A0 would close a block CommonMark says
stays open.

The heading scan skips a leading YAML frontmatter block, so a `#` comment inside
frontmatter is not a heading. (It was the fork's `parse_headings`; since Task 275.3
it is `CWF::MarkdownParser::headings` from the frontmatter boundary, with the fence
map started there too.)

### Failure is never emptiness

The pristine `read_file` checked only `open`. A **directory** path therefore opened
cleanly, read zero lines and printed nothing — indistinguishable from "nothing
matched". The fork checks `$!` after the read loop and after `close`, and any
open/read/decode/close failure is exit 2 with a diagnostic on stderr.

Input is read as bytes and decoded in **one strict pass** —
`decode('UTF-8', $bytes, Encode::FB_CROAK)` — rather than through a
`:encoding(UTF-8)` layer. The layer has two failure modes and the fork needs neither:
it warns and substitutes U+FFFD once per malformed sequence (a screenful of warnings
and a successful exit), and it drops an **incomplete trailing sequence silently**, so a
file ending mid-character lost its last byte at exit 0. That second one is content
corruption of exactly the kind this section exists to prevent, and it is not detectable
by counting warnings, because no warning fires. `FB_CROAK` makes both cases one
exception, so "one diagnostic, exit 2" is structural rather than a count that has to be
kept in step. STDIN is read `:raw` and decoded the same way: a `:utf8` layer, whether from a
`-C` flag or `PERL5OPT`, does not validate, and would otherwise let malformed input
through. Invalid UTF-8 via `-` behaves identically to invalid UTF-8 in a file.

**All three input doors are strict, including `@ARGV`.** The fork originally kept
upstream's plain `decode_utf8` for arguments, which has no CHECK and so substitutes
U+FFFD without complaint. A non-UTF-8 `title` therefore became a *different string*,
matched nothing, and was reported as exit 1 — "nothing matched". That is the same
failure-disguised-as-absence shape the rest of this section exists to close, so
arguments now decode with `FB_CROAK` too: an argument the environment cannot decode is
exit 2 with a diagnostic, never an empty result. (Found by the second-pass review
below, not at vendoring time.)

**Line endings are normalised at that same choke point.** A bare `chomp` strips `\n`
only, leaving a trailing `\r` on every line of a CRLF file — and the fence rule is
asymmetric about it, because the opener's info-string class absorbs the `\r` while the
closer's `[ \t]*\z` cannot. A CRLF fence therefore opened and could never close, and
since an unclosed fence runs to EOF, **every heading after the first fenced block
disappeared**. It disappeared as exit 1, "nothing matched" — the one non-zero status
callers are told they may read as absence — so the failure arrived disguised as a
correct answer. Frontmatter detection and `--exact` failed the same way. Input is now
split on `\r\n|\n|\r`, which fixes all three together.

**Writes are checked too.** Content goes to stdout through one `emit`, and every exit
runs through `finish`, which does an explicit `close STDOUT` and reports failure as
exit 2. An implicit close at exit discards its return value, so an EPIPE or ENOSPC flush
failure would otherwise hand the caller a truncated section at exit 0 — the same
corruption class as the decode case, arriving through the other door.

**`--json` output is escaped to the standard, not to the common cases.** Upstream's
`json_string` escaped `"`, `\`, `\n`, `\t` and `\r`; RFC 8259 requires *every* character
below U+0020. A heading containing ESC, BEL or backspace produced a document that core
`JSON::PP` rejects outright. The fork adds `\b` and `\f` and sweeps anything remaining
to `\u00XX`. Two things ride on this beyond format correctness: the input to that
routine is heading text and filenames — content from the file being read, so
attacker-influenceable — and a raw ESC reaching a terminal is an escape-sequence
injection through a channel that advertises itself as emitting data. (Also a
second-pass finding.)

**Partial output is never emitted.** When any file fails, stdout is suppressed
entirely and the exit is 2. The pristine copy emitted the successful groups and
exited 2, so stdout could hold partial-but-well-formed output. Suppressing it makes
the caller rule ("never read a failure as an empty section") true by construction
rather than by the caller remembering to check the status first.

`sections` now returns 1 when no file yielded a heading, matching `section` and
`frontmatter`. The pristine copy returned 0, which made "nothing matched"
indistinguishable from success at the exit-code level.

### Option parsing

Three hand-rolled option loops are replaced by one `Getopt::Long` parser. The
hand-rolled loops compared whole argv strings, so the GNU equals form was rejected
outright: `--level=2` was an unknown option while `--level 2` worked.

`Getopt::Long::Configure` is set explicitly, because the defaults are not a stable
contract and this CLI is asserted by `t/cwf-markdown-reader.t` and sealed by a
sha256:

| Setting | Why |
|---|---|
| `no_auto_abbrev` | `--exac` stays an error. Left on, it resolves today and turns ambiguous the day a `--level-max` is added — a behaviour change with no code change. |
| `no_ignore_case` | `--Exact` is not `--exact`. |
| `permute` | Options may follow the title and the files, which is what the documented usage promises. |
| `no_getopt_compat` | `+foo` is a filename, as it was before the fork. |

`bundling` is deliberately **not** set, and the position is recorded rather than left to
the default: there is no short boolean to bundle (`-h` is the only short flag, and `-n`
takes a value), so it would buy nothing while changing how single-dash long forms parse.

**`permute`, where the implementation plan said `require_order`.** This is a
deliberate deviation, and the plan was wrong: `section` takes its title as the
first positional argument, so `require_order` would stop option parsing at the
title and silently demote every later option to a filename — breaking the
documented `section <title> <file>... [options]` form. `permute` is also the
setting that pins `$ENV{POSIXLY_CORRECT}` out of reach, which was the security
purpose the plan wanted `Configure` for; `require_order` would have pinned the
parser into the broken mode instead.

Behaviours the pristine copy already got right are preserved and guarded by tests
rather than assumed: unknown option → exit 2; `--` terminates options; a bare `-`
means stdin; a file literally named `-n` is reachable after `--`.

`--version` is new: a static vendored-fork string plus a pointer to this file. The
helper takes no `.cwf/lib` dependency, so there is no `CWF::Versioning` to ask.

### Help text

The `usage()` heredoc moved verbatim into POD, and `usage()` calls `CWF::IO::pod_usage`
with `-exitval => 'NOEXIT'` so the exit still runs through the checked `finish`.
`pod_usage` passes `-noperldoc => 1` to `pod2usage` on **every** call and renders into
memory before writing the encoded text — see the audit below.

`--help`, `-h`, `--usage` and `--version` are accepted. There is deliberately **no
`--man`**: `Pod::Usage`'s perldoc/pager spawn is the thing `-noperldoc` disables, and
adding the one option whose entire purpose is to reach it would put the surface back.
This is a divergence from the design's D7, which listed all four of the conventional
meta-options; three of four ship, and the fourth is refused on the security ground
above rather than overlooked.

### Preamble

`use utf8;` added (unconditional in CwF, absent upstream). The shebang stays
`#!/usr/bin/env perl`; a `-C` switch on a shebang is rejected as "Too late". No
`use v5.x` bundle — that would set a version floor, and macOS system-perl
portability is a hard constraint.

The `$LC_ALL`/`LC_CTYPE`/`LANG` block is kept, so the tool works outside a
CwF-configured session, but the three stream layers moved out of it and are now
applied unconditionally: input files are always decoded, and printing decoded text
through a byte handle would emit "Wide character" warnings.

The `@ARGV` decode stays **locale-gated**, as it was — argv carries no layer to inspect,
and decoding bytes the environment says are not UTF-8 would be a guess. What changed is
what happens inside the gate: the decode is now **strict** rather than lenient (see
"All three input doors are strict" above). The gate answers *whether* to decode; it was
never a licence to decode badly.

## Security audit of the shipped bytes

Run against the **post-fork** file, by reading it end to end, on 2026-08-21.

- **No process execution.** No `system`, `exec`, `qx//`, `readpipe`, or pipe-mode
  `open`. Five lines contain a literal backtick — two in comments, one in a comment
  describing fence syntax, two inside regex literals. None is the backtick
  *operator*, which requires a matched pair delimiting a command in expression
  position.
- **No writes.** No write-mode `open` (`>`, `>>`, `+<`), no `unlink`, `chmod`,
  `rename`, `mkdir`, `rmdir`, `truncate`. It is a read-only tool.
- **No network.** No `Socket`, `IO::Socket`, `LWP`, `HTTP::*`, `connect`, `inet_*`, or
  any other network token, in this file or reachable through the four modules it `use`s
  (see the table below — none of them opens a socket). AC7 enumerates network as one of
  the audit surfaces; the first draft of this record covered every other item on that
  list and silently omitted this one, so the tick was against a shorter list than the
  criterion. Stated explicitly now, with how it was established.
- **Paths.** Every argv-derived path goes through three-argument `open` with an
  explicit mode. No two-argument `open` anywhere.
- **No `eval` of file content**, no `use re 'eval'`. The single `eval` is a *block*
  eval compiling the user's own `--title-pcre` pattern; without `use re 'eval'`,
  `(?{...})` in that pattern is rejected at compile time.

  **`--title-pcre` carries an accepted, bounded ReDoS risk, and the bound is a rule
  about callers.** The pattern is compiled only when the flag is given; the default
  path uses a literal needle. There is no runtime bound on matching, so a pathological
  pattern hangs the invoking agent's Bash call. The design accepted this "because the
  pattern author is the caller" — but here the caller is an LLM agent, so the rule that
  actually holds the risk in place is: **no agent-facing instruction may construct
  `--title-pcre` from `{arguments}`, task descriptions, file content, or any other
  project-supplied string.** No CwF instruction uses the flag at all today. Re-open the
  disposition the moment one does, not only if a pattern is ever derived from file
  content.
- **`%ENV`, the helper's own reads**: `LC_ALL`, `LC_CTYPE`, `LANG` only, steering
  decode alone — never a path, never a spawn.
- **One `@INC` entry, derived from `__FILE__`, and no `FindBin`.** Since Task 275.3
  the helper `use`s `CWF::MarkdownParser`, the single home of the heading grammar and
  the extent rule. `use lib` prepends `<dir of __FILE__>/../../lib`, so a planted
  `CWF/MarkdownParser.pm` on `PERL5LIB` or in the cwd is never the one loaded. The
  helper never `chdir`s, so a relative `__FILE__` resolves against the invocation
  cwd. `FindBin`, the idiom in other helpers, is refused here: when `getcwd()` fails
  it falls back to `Cwd::cwd()`, which on Unix runs `/bin/pwd`
  (`FindBin.pm:101-106,138`, `Cwd.pm:187-215`), and this helper executes no
  processes. `t/cwf-markdown-reader.t` asserts the decoy case and pins the loaded
  module set through `t/lib/reader-inc-probe`. No `$0` manipulation.

  **The helper no longer runs outside a CwF checkout.** It needs
  `.cwf/lib/CWF/MarkdownParser.pm` at `../../lib` relative to itself; copied on its own,
  it fails at compile time with exit 2 — a read failure, never exit 1 "nothing
  matched". The second pass below predates this and describes a self-contained file.
- **Backtracking.** No nested unbounded quantifiers. The heading title is captured
  with a greedy negated class and trimmed in code, rather than a lazy `(.+?)`
  followed by `\s*\z`, which backtracks quadratically on a long run of trailing
  spaces. `t/cwf-markdown-reader.t` TC-33 feeds a fixture engineered against the
  title and fence patterns and asserts it completes promptly. An audit that only
  looks for code execution passes a tool that hangs.

### Transitive: what the modules can do

A file grep is blind to module-mediated execution, so every `use`d module was
checked in its installed source.

| Module | Can spawn? | Reads `%ENV`? |
|---|---|---|
| `Encode` | no | `PERL_ENCODE_DEBUG` (a debug flag; `Encode.pm`, `Encode/Alias.pm`, `Encode/Encoding.pm`) |
| `List::Util` | no | no |
| `Getopt::Long` | no | `POSIXLY_CORRECT` (`Getopt/Long.pm:80`) — **present and pinned**, not absent; the explicit `Configure` sets the mode so the variable cannot reach the parser |
| `Pod::Usage` | **yes** | `PAGER`, `PATH` |
| `lib` | no | no |
| `CWF::MarkdownParser` | no | no — `use`s `Carp`, `Exporter` and `CWF::IO` |
| `CWF::IO` | its `capture_cmd`/`run_quiet` can; this helper calls neither | only to build a spawned child's environment, which this helper never does |
| `Errno`, `Fcntl` | no | no — `CWF::IO`'s open flags and reasons |
| `PerlIO`, `PerlIO::encoding` | no | no — the `:encoding(UTF-8)` layer `init_script` sets on STDOUT/STDERR |
| `Carp` | no | no |
| `Exporter` | no | no |

The full loaded set on the reference build (Perl 5.38) is all core apart from
`CWF/*`, and `t/cwf-markdown-reader.t` pins it: `CWF/*` exactly
`CWF/IO.pm` and `CWF/MarkdownParser.pm`,
`CWF/Common.pm` and `FindBin.pm` absent by name, everything else within a literal
superset. `Cwd` is in that set, loaded by `File::Spec`/`Pod::Usage` as it was before
this dependency; nothing calls its `cwd()`. A module outside the superset is a new
transitive dependency, and the test fails until this table covers it.

`Pod::Usage` is the one real surface. At `-verbose >= 2` it runs
`system(@perldoc_cmd)` (`Pod/Usage.pm:161`), searching `$ENV{PATH}` (`:102`), and
on failure falls back to `$ENV{PAGER}` interpolated raw into a **shell-parsed**
`system($cmd)` (`:165-168`). The whole branch is gated on
`!$opts{'-noperldoc'} and $opts{'-verbose'} >= 2 ...` (`:143-146`), so passing
`-noperldoc => 1` disables it regardless of verbosity. That is why there is no
`--man`: adding one would import FR4(a) shell-command construction and FR4(d)
env-driven execution into a tool whose whole security argument is that it has
neither.

This is asserted at runtime, not just in prose: TC-32 puts a marker-dropping
`perldoc`, `pod2text`, `more`, `less` and `cat` first on `PATH`, sets
`PAGER=perldoc`, runs every help path, and fails if any marker appears.

**Outcome of the first pass (static, at vendoring time): no findings.**

### Second pass — line-by-line review of the shipped bytes

The changeset review breached its size cap at **both** exec phases, so the code half
reached no reviewer and the audit above was the only thing standing behind the
registration. A full read of the shipped file was done afterwards to close that. It
found two defects the static pass had missed, both now fixed:

- **`json_string` emitted invalid JSON.** It escaped `"`, `\`, `\n`, `\t` and `\r` — but
  RFC 8259 requires *every* character below U+0020 to be escaped. A heading containing
  ESC, BEL or backspace was emitted raw, and core `JSON::PP` rejects the result
  (`invalid character 0x1B encountered while parsing JSON string`). The bytes reaching
  that routine are heading text and filenames — content from the file being read — so
  this also pushed terminal escape sequences through a channel that claims to emit
  data. Now escapes `\b`, `\f`, and sweeps the rest to `\u00XX`. TC-40/41.
- **`@ARGV` was decoded leniently while files were decoded strictly.** `decode_utf8`
  with no CHECK substitutes U+FFFD silently, so a non-UTF-8 `title` argument became a
  different string, matched nothing, and was reported as exit 1, *"nothing matched"* —
  the failure-disguised-as-absence class this whole tool is built against, in the one
  place the tool still had it. Now strict, matching `read_file`: an undecodable
  argument is exit 2 with a diagnostic. TC-42.

Three claims were probed and held:

- **`--title-pcre` cannot execute code.** `(?{ system(...) })` and the deferred
  `(??{ ... })` form are both refused at compile time — *"Eval-group not allowed at
  runtime, use re 'eval'"* — caught by the surrounding block `eval` and reported as
  exit 2. No marker file was created by either. This is the load-bearing claim behind
  accepting the flag at all, so it is measured rather than reasoned.
- **No false "cannot read".** The `$!`-after-readline check is the classic Perl footgun
  (errno is only meaningful immediately after a failed call), so it was run across every
  tracked `.md` in the repo: 1.5 MB of output, **zero** spurious read or decode errors.
  Theoretical, not observed; the precise idiom would be `IO::Handle::error`.
- The static findings above — no exec, no writes, no network, three-argument opens
  only, no `$0`/`@INC` manipulation — were re-confirmed against the current bytes.

**This second pass is not an independent review.** It was performed by the same author
as the code, which is exactly the property the deferred changeset review would have
supplied and this does not. It is a stronger record than none, and weaker than the one
that was skipped.

### This file is hash-registered, deliberately

It carries two things nothing else does: CwF's **vouching statement** for the vendored
bytes (the audit above), and a rule that **bounds an accepted risk** (the `--title-pcre`
constraint). Registration under `.cwf/docs/` is selective — the conventions,
abstractions, glossary and `cwf-agent-shared-rules.md` are registered; procedural docs
like `security-review.md` are not — and the line falls between "states a rule agents
must obey" and "describes a procedure". The `--title-pcre` sentence puts this file on
the first side, so it has an entry in `.cwf/security/script-hashes.json`. Unregistered,
that sentence could be deleted with no integrity signal at all, because
`cwf-manage validate` is allowlist-based and simply does not look at files it has no
entry for.

**Policy for the class**: a helper reference doc is registered when it carries a
security disposition, and may be left unregistered when it is purely descriptive.

## Two things nothing else records

### The fence-rule roster

**This section is the roster.** Every in-tree answer to "which lines are inside a
fence" is listed here with its disposition, and the in-code annotations at each
site are one-line pointers back to this heading rather than restatements of the
rule.

The roster has **two axes**, because Task 266 converged two rules rather than one:
the **fence** rule, and **section scoping** — "where does this `##` section start
and end". They are separate questions and a site can be dispositioned differently
on each.

| Site | Fence rule | Section scoping |
|---|---|---|
| `.cwf/lib/CWF/MarkdownParser.pm` | **converged home** — `fence_map`; char + length + indent ≤ 3 + tildes + `/a`, both delimiters inside | **converged home** — `heading_of`, `headings`, `heading_extent`; `section_bounds` over them |
| `.cwf/scripts/command-helpers/cwf-markdown-reader` | **converged** (Task 275.3) — `fence_map` from the frontmatter boundary | **converged** — `headings` + `heading_extent`; only blank-line trimming is its own |
| `.cwf/lib/CWF/Validate/SectionRefs.pm` | **converged** — `_blank_fenced_lines` donated its body and became a caller | n/a |
| `.cwf/lib/CWF/Backlog.pm` | **converged** — private `_build_fence_map` deleted | **converged** (Task 275.3) — `_parse_tree` recognises headings with `heading_of`; a non-entry `#`/`##` after the first entry ends the entry and is an error (`BACKLOG-008`/`CHANGELOG-006`) where it used to be absorbed; an unclosed fence or a fenced entry heading is `BACKLOG-009`/`CHANGELOG-007`; `write_tree` refuses either, and any tree that does not round-trip |
| `.cwf/lib/CWF/TaskState.pm` | **converged** — six loops, one map each (three of them share one) | **converged** (Task 275.3): the Task Reference locator (was `_task_reference_key_scan` + `_task_reference_insert_point`; since Task 285 `CWF::WorkflowFiles::task_reference_locate`, shared with `recorded_phase_set`) and `_last_plan_review_range` take their extent from `section_bounds` / `heading_extent`; `find_field_line_lines` as before. The lens sub-record in `_collect_review_states` is **not an extent**: any heading ends it, deliberately wider than `heading_of`, and a State it strands is `orphan-state` (below) |
| `.cwf/lib/CWF/WorkflowFiles.pm` (`template_version`), `.cwf/lib/CWF/TaskPath.pm` (`detect_format`), `.cwf/scripts/migrations/migrate-v2.1-file-order` | **converged** (Task 275.3) — were not fence-aware | **converged** — one helper, `find_field_line` over `## Task Reference`; each stopped at the first `## ` before |
| `.cwf/scripts/command-helpers/context-manager.d/version` (`:79-81`) | **unchanged, with reason** — presence lint, not a reader of content | **n/a** — asks whether `## Task Reference` / `## Status` exist, never where they end. Runs on every file (ungated in Task 292); it cannot misfire on Task Reference in a way that changes the outcome, because a file whose version `get_template_version` did not find inside `## Task Reference` already exits 3 on the version mismatch; the Status check is advisory (found by the Task 275.3 census) |
| `.cwf/lib/CWF/Common.pm` (`md_section`) | **unchanged by delegation** — shells out to the reader | **unchanged, with reason** (below) |
| `.cwf/lib/CWF/SecurityReview.pm` (`_read_verdict`, `_findings_list`; was in `security-review-classify`) | **unchanged, with reason** — deliberately independent; since Task 305 the count check skips any backtick or tilde fence by the same length rule | **its own, with reason** (Task 305) — `## Findings` runs from that level-2 heading to the next heading of level 2 or above, outside fences; only its top-level `<n>. **` lines are counted. Independent of `heading_extent` for the same trust-boundary reason |
| `.cwf/scripts/command-helpers/security-review-changeset` (`read_verdicts`) | **unchanged, with reason** (below) | **lens terminator widened** (Task 275.3) to any heading, `\A[ ]{0,3}#{1,6}(?:[ \t]\|\z)`, matching `_collect_review_states`; not converged, for the independence reason below |
| `.cwf/lib/CWF/SubtaskGate.pm` (`planned_subtasks`) | **converged** (Task 344) — `fence_map`; a heading found only inside a fence, closed or not, is an error, never "no section" | **converged** — `headings` + `heading_extent` |
| `.cwf/lib/CWF/ContextInheritance/Core.pm` and the two script copies | **converged** (Task 275.3) — the scripts' copies deleted; Core is an adapter over `headings` | **converged** — `heading_extent` |

`cwf-markdown-reader` was the **oracle** until Task 275.3, and stayed unconverged
for that reason: an oracle that shares an implementation with its subject checks
nothing. The oracle is now data. Before the reader moved, its `sections --json`
output for every file in `t/fixtures/markdown-headings/` was captured beside the
fixture, in a commit of its own, and `t/markdownparser.t` compares
`CWF::MarkdownParser::headings` against those files. The fixtures, not a second
implementation, are what the rule is checked against. The reader's own conversion
was checked over the 2918 tracked Markdown files at the baseline: `sections --json`
and `section ""` output was byte-identical before and after.

`security-review-classify`'s copy is a **carve-out, not drift**. It sits at a trust
boundary, classifying subagent output, and a verifier that shares an implementation
with the thing it verifies stops being independent evidence. It covers only the
length half (backticks only, `^\s*`, no char tracking) and that is acceptable for
its input.

`security-review-changeset::read_verdicts` keeps its own fence toggle and line
model, and **its failure direction and its mechanism both matter**. Only its lens
terminator moved (Task 275.3): a `# x`, `##### x` or bare `####` above a
`**State**:` line used to credit that State to the lens, and now ends the lens so
the State is not trusted — the same direction the reader already fails in. It reads verdicts at the same trust
boundary, so it fails toward *not* trusting a verdict. Its line model is
`open '<:encoding(UTF-8)'` plus `while (my $line = <$fh>)` under the default `$/`
with `chomp` — a **`readline`** model, not a `split /\n/`. Both enforcement paths
Task 266 built are split-keyed (the `PerlConventions` `line_model` row, and the
`git grep 'split /\n/'` check), so a `readline`-based model at the verdict trust
boundary is invisible to the row *and* to the row's own test. This row is the only
place that records it.

**A heading inserted inside a section is not "absent".** Since Task 275.3 every
converged reader ends a section at the next heading of the same or higher level,
so a `# x` typed inside `## Task Reference` or inside the last `## Plan Review`
block ends it early. Where that would read as absence and widen or close
something, it is named instead: `<cut-short Task Reference>` (Task Reference
readers refuse); `level1-in-block` and
`orphan-state` (the review round reads undecidable and closure is refused).

`CWF::Common::md_section` answers "where does this section end" too, so it is on
the section-scoping axis as well. Its own comment objects to re-deriving section
boundaries by scanning `/^## /` on the grounds that doing so "would be
fence-unaware — a second markdown parser". **That objection is satisfied, not
superseded**: `section_bounds` takes the fence map as an argument and cannot run
without one, so the property the comment protects holds by construction. They stay
separate because `md_section`'s **subprocess boundary is load-bearing** — its
correctness comes from using the same rule the citation *fetch* uses. Collapsing
them would either put a subprocess on the write path or break that guarantee.

**The rule, stated once, here.** A fenced block opens on a run of three or more
backticks or tildes indented by at most three spaces, and closes on a run of the
same character at least as long as the opener with nothing but whitespace after
it. Four spaces is an indented code block, not a fence. A backtick fence's info
string may not contain a backtick; a tilde fence's may. **Both delimiters count as
inside the fence.** The prose that used to enumerate these rules separately
elsewhere in this document has been folded in here, because a hash-registered doc
restating the rule is a rival source of truth on exactly the reasoning already
applied to `Backlog.pm`'s deleted private copy.

The defect that produced this convergence: `CWF::MarkdownParser`'s copy was the
naive `if (/^```/) { toggle }`, which reads a decoy `**Status**:` out of a nested
fenced example. Fixing it also surfaced twelve historical workflow documents whose
fences were genuinely malformed — an outer ``` block quoting a document that
itself contained a ```lang block — whose `**Status**` lines had silently become
unreachable under the correct rule.

### The derived `Bash(...:*)` allowlist entry is a decision

`cwf-claude-settings-merge` walks `script-hashes.json` and emits
`Bash(<path>:*)` for every top-level command-helper (`:181-183`). Registering this
helper therefore grants every Bash-holding agent
`Bash(.cwf/scripts/command-helpers/cwf-markdown-reader:*)` automatically.

Unlike its narrow siblings, this helper reads **arbitrary argv-supplied paths**. So
`:*` lets any Bash-holding agent read any user-readable file without a prompt and
outside the `Read` tool's gate. That is almost certainly acceptable — those agents
already hold Bash — but it is a surface expansion, and it should read as a choice
rather than as a side-effect of adding a hash entry.

Two consequences worth stating plainly, because they are easy to lose:

- **The "confers no capability its caller lacks" argument does not survive intact.**
  It held because every caller CwF steers at this tool also holds `Read`. What the
  derived entry adds is a caller that holds `Read` *under a narrower gate than its Bash
  grant* — so the honest claim is the narrower one: the helper confers no capability the
  caller's **Bash grant** lacks. The decision not to confine the paths it may read
  follows from that narrower claim, and should be re-derived from it rather than from
  the original.
- **The entry is repo-relative, not repo-anchored**, matching every sibling
  (`cwf-claude-settings-merge:211` records that as a deliberate prior choice, and the
  matcher supports no anchored form). A relative entry auto-approves whatever script
  occupies that path in whatever tree the agent is working in, including a substituted
  one. Safe here, and the reason is specific: a tree an attacker can substitute already
  implies control of all ~20 sibling helpers, so this entry adds no marginal exposure.
  Audit any future entry whose safety depends on the *specific* script at that path,
  because that argument will not carry over.

### Two couplings the `agent-scope` permit creates

`agent-scope` (Task 253) bounds reviewer subagents to a read-only Bash allowlist,
and this helper is in the shipped set. Two couplings follow, recorded here because
this is where the helper's decisions already live.

- **The permit is derived from the POD-single-sourced usage, so a CLI change must
  move the permit.** The shipped patterns are built from `sections FILE` and
  `section 'Title' FILE` / `section "Title" FILE`, both quoting branches, and from
  the statement that several files may be passed at once. Change the CLI — rename a
  subcommand, require a flag, alter the argument order — and every bounded
  reviewer's call to this helper denies at once.

  The permit is coupled to the **invocation form written into agent-facing
  instructions** as much as to the CLI:
  `.cwf/docs/skills/cwf-agent-shared-rules.md` § "Tool-tier preference" authors
  that form, and the working-directory rule it
  depends on is *advisory* ("confirm your cwd is the working-tree root"), not
  enforced. Reword those instructions to an absolute path, or have one flow fan out
  from a subdirectory, and the same thing happens. **The observable symptom is a
  fleet of reviewers reporting "check not performed"** — which reads as reviewer
  misbehaviour, not as a broken permit. That misdiagnosis is why this is written
  down. `t/agent-scope-lint.t` pins the instructed form against the shipped pattern.

  `--title-pcre` is **excluded from the permit deliberately**, and the reason is
  about audit correctness rather than a dramatic threat. AC2's claim is that the
  pattern **is** the audited argument space; an argument class that admits any
  non-whitespace token admits every option the program has, so the claim would be
  false. The permit says "a file path" and must not quietly mean "a file path, or
  any flag". `--title-pcre` is the instance that made it visible — the helper
  compiles that argument as a regex, so the *bounded agent* would be choosing a
  pattern the helper runs — but the same argument covers every option, including
  ones added later that nobody re-audits. The argument class therefore refuses a
  leading `-` structurally, which is the same treatment `git log` gets one entry
  below, and for the same stated reason: an option is not a shell construct, so
  neither the anchoring nor the command pre-filter touches it.

  **The permit is NARROWER than the CLI in one known way, and the difference is
  carried by an instruction.** The `section` rules admit a **quoted** title only;
  the helper itself accepts an unquoted one, so `section Goal FILE` runs fine by
  hand and is refused for a bounded agent. This was found by an adversarial
  exercise in Task 253 rather than by derivation. The owner's ruling is to keep
  the permit narrow and tighten the instruction:
  `.cwf/docs/skills/cwf-agent-shared-rules.md` now says to quote the title even
  when it is a single word, and `t/reviewer-report-contract.t` asserts that
  clause. Revisit if it produces refusals in practice — the alternative is an
  unquoted-title branch, which fixes the denial but widens the audited argument
  space from "a quoted title plus files" to "any two-or-more non-option tokens".

- **The generated `Bash(<helper>:*)` grant and the `agent-scope` permitted set are
  separate surfaces.** Adding a command-helper to `script-hashes.json` adds a
  harness grant automatically, per the section above — and adds an `agent-scope`
  permit **never**. Do not assume the two track each other in either direction: a
  helper can be prompt-free for the main agent and denied for a bounded reviewer,
  which is the intended shape rather than an inconsistency. A per-helper table would
  have been a snapshot that said nothing about the helper added next year; this
  sentence is the durable form.
