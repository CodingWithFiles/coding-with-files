# Own markdown fence and section scanning - Design
**Task**: 266 (feature)

## Task Reference
- **Task ID**: internal-266
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/266-own-markdown-fence-and-section-scanning
- **Template Version**: 2.1
- **Review Anchor**: aa07c031f266dd5129df22602dbf815ba736891b
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Choose where the one fence rule lives, what shape it presents to its callers, and how
the behaviour change is measured without putting anything temporary in the tree.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1 — The rule lives in `CWF::MarkdownParser`. No new module.
- **Decision**: add one exported function, `fence_map`, to the module whose own header
  already describes it as "code-block-aware markdown field extraction". No new file, no
  new `script-hashes.json` entry to create, no new name for other artefacts to learn.
- **Rationale**: the alternative — a fresh `CWF::Markdown::Fence` — buys separation this
  task does not need and costs a manifest entry, a doc entry and a name audit. The
  module has exactly one dependency (`Exporter`), so nothing that would consume
  `fence_map` (`CWF::TaskState`, `CWF::Backlog`, `CWF::Validate::SectionRefs`) can form
  a cycle through it. `CWF::TaskState` already does
  `use CWF::MarkdownParser qw(find_field_line)`.
- **Trade-offs**: `MarkdownParser` grows a second responsibility — per-line fence state
  alongside field extraction. Accepted: they are the same subject, and the file is under
  100 lines. If it later grows a third, the split is a rename away (Reversibility).

### D2 — The shared unit is fence state over a line list, and nothing else.
- **Decision**:

  ```
  ($state, $unclosed) = CWF::MarkdownParser::fence_map(\@lines)    # list context
  $state              = CWF::MarkdownParser::fence_map(\@lines)    # scalar context
  ```

  `$state` is an arrayref of one boolean per input line — true when that line is inside
  a fenced block, with the opening and closing delimiter lines themselves counted as
  inside. `$unclosed` is true when a fence was still open at end of input. A pure
  function of its argument: no path, no file handle, no cache, no state between calls.
- **Scalar context is defined, not incidental.** Most callers want only the map, and the
  natural abbreviation `my $fence = fence_map(\@lines)` would otherwise bind
  `$unclosed` — a boolean where an arrayref is expected, failing at the deref rather
  than at the call. `wantarray` decides: the state arrayref in scalar context, the pair
  in list context. **This is a house idiom, not a novel shape**: `CWF::Common::run_quiet`
  (`Common.pm:282`, `:291`) already returns the primary value in scalar context and the
  pair in list. Naming it matters because the *contrasting* idiom is also in the tree —
  `md_section` puts `$errkind` first (`Common.pm:527`) — so a reader who meets that one
  first would otherwise read this as inconsistent.
- **Rationale for the shape**: it is the one `CWF::Backlog::_build_fence_map` already
  has ("single source of fence truth — never rebuild per-rule"), and the one
  `SectionRefs::_blank_fenced_lines` already has bar the blanking. Both are in the tree
  and working; the design keeps that shape and corrects the rule inside it.
- **Section scoping is deliberately absent** (b-plan FR4). Each converged caller's
  section logic differs — in-section *and* out-of-section indices, a last field line,
  block bounds at two heading depths, bare presence — so a shared section facility is a
  flag matrix under another name. The callers keep their own loops; they lose only the
  lines that decide fencing.
- **The delimiter-line convention is the existing one, restated because it is easy to
  get wrong**: a delimiter line is *inside*. `_build_fence_map` marks it, `parse_headings`
  skips it, `_blank_fenced_lines` blanks it. Anything else changes behaviour at every
  site at once.

### D3 — Port from `SectionRefs::_blank_fenced_lines`, verbatim, then change one thing.
- **Decision**: the rule body moves from `.cwf/lib/CWF/Validate/SectionRefs.pm:223-249`
  into `fence_map`. Two changes, and no others: the **four** pushes become state (the
  three `push @out, ''` become `push @state, 1`, the one `push @out, $line` becomes
  `push @state, 0` — the count is four, not two; `SectionRefs.pm:228/238/242/245`), and
  the two closing patterns end `\R?\z` (D4). `SectionRefs` then blanks from the map it
  gets back, keeping its own function as a two-line caller — and its `split /\n/, -1`
  becomes `split /^/` under D4, which is a change to the *donor site*, not to the rule.
- **Rationale**: it is already module-resident (so this is a move, not a transcription),
  already lines-in/state-out, already index-preserving, and already returns the
  `unclosed` flag. Choosing the other correct copy —
  `cwf-markdown-reader::parse_headings` — would mean hand-copying a script's inner loop,
  which is the "re-derive it" the user's constraint forbids.
- **`cwf-markdown-reader` remains the conformance oracle**, not the source; see D8 for
  the domain over which the two are required to agree.

### D4 — One line model: `split /^/` for strings, `\R` in the patterns. Both are language constructs; neither is ours.
- **Decision**: two documented Perl constructs replace the hand-rolled line handling.
  1. **String sources split with `split /^/`**, never `split /\n/, -1`. perlfunc: *"If
     PATTERN is `/^/`, then it is treated as if it used the multiline modifier (`/^/m`),
     since it isn't much use otherwise."* It yields **terminator-preserving** lines —
     that is, exactly the list `readline` yields for the same bytes.
  2. **The two closing patterns end `[ \t]*\R?\z`** — not the ported `[ \t]*\z`, and not
     the hand-rolled `[ \t]*\r?\n?\z` an earlier draft of this decision used. `\R` is
     Perl's generic linebreak, documented as `(?>\x0D\x0A|\v)`, since 5.10.

  Nothing else changes: no PerlIO layer, no `chomp`, no strip, no normalising helper, no
  per-line copy. `fence_map` reads its input and never writes to it. It does **not** skip
  YAML frontmatter.
- **This is the one consistent model — and it is now one model in fact, not by
  tolerance.** The previous draft made the *patterns* accept two different line shapes.
  This makes the two shapes **the same shape**: a line is the bytes the caller holds,
  whether it arrived from a filehandle or from a string, because `readline` and
  `split /^/` produce identical lists. There is no conversion boundary for a caller to
  skip and no second representation to hold in mind.
- **Rationale — the codebase already ran two line models, and that is the real defect.**
  `git grep` finds ~20 sites reading lines with `readline` (terminators kept) against 10
  splitting with `split /\n/` (terminators destroyed). `backlog-manager:334` shows the
  seam bare: it splits on `\n`, then maps `"$_\n"` back on to undo it. The measured
  `SectionRefs` CRLF defect is what happens where the two models meet. Converging the
  **split** is the smaller change and the only one that removes the class rather than
  patching an instance of it.

  Measured, `split /^/` against `readline` over the same bytes:

  | input | `split /^/` | `readline` | agree | rejoin |
  |---|---|---|---|---|
  | LF / CRLF / mixed / lone-CR | 2 / 2 / 2 / 1 | same | YES | byte-exact |
  | leading blank line (LF and CRLF) | 2 | 2 | YES | byte-exact |
  | no final terminator | 2 | 2 | YES | byte-exact |
  | blank runs, frontmatter, empty | 4 / 5 / 0 | same | YES | byte-exact |
  | `\x{feff}café —\r\n` (wide chars) | 2 | 2 | YES | byte-exact |

- **Cost: none.** Over the real repo corpus — 2069 markdown files, 24.7M characters, 20
  iterations — `split /^/` runs 0.67–0.72 s against today's `split /\n/, -1` at 0.71 s.
  Indistinguishable. (A `split /(?<=\n)/` lookbehind reaches the same result in 8.8 s,
  12× worse; it is named only so it is not proposed as the terminator-preserving idiom.)
- **One deliberate behavioural difference.** `split /\n/, -1` invents a trailing empty
  field for any string ending in a newline — 369,830 parts against `readline`'s 369,829
  over the corpus. `split /^/` does not. That phantom was never a line, and dropping it
  makes the list length the file's real line count.
- **Implementation obligation, widened after review: a conversion is a split *and* its
  reassembly.** An earlier form asked only that each site be checked for "a loop bound or
  index that depended on the phantom". That is too narrow, and two reviewers found the
  same gap independently: the real hazard is anything downstream that **re-adds or relies
  on the absence of** a terminator. `cwf-apply-artefacts` rejoins with `join "\n"` three
  times in code that rewrites a user's `CLAUDE.md`; `PerlConventions` rejoins the same way
  over `''`-blanked lines, where the effect is not a doubled newline but a **deleted line
  and a shifted `line N`** in the validator whose whole output is line numbers. Each is
  recorded per site in the disposition table, not asserted once here.
- **The considered alternative — narrow the conversion to the two sites the fence rule
  reaches — and why it is not taken.** Reviewers recommended converting only
  `SectionRefs.pm:226` (required by D3 anyway) and `backlog-manager:334` (the worked
  example, and covered by axis 4), leaving the rest on `split /\n/, -1` with only the
  discriminator and the forward-binding rule landing. The argument for it was sound and is
  the reason axis 5 now exists: those sites are reached by no fence code and were, as
  originally planned, **invisible to the design's own measurement rig**. The narrowing was
  rejected in favour of *fixing the measurement gap instead of shrinking the work*,
  because the standing direction on this task is to remove the two-line-model split once
  rather than leave a maintainer copying an unconverted neighbour's idiom — and because
  D13 turns that from a hope into a validator row. The cost is one more axis; the
  alternative cost was leaving the tree running two line models with a rule saying it
  shouldn't.
- **`\R` over the hand-rolled `\r?\n?`.** Measured on `` ``` `` plus each terminator:

  | terminator | `\R?\z` | `\R?\z` under `/a` | `\r?\n?\z` under `/a` |
  |---|---|---|---|
  | LF, CRLF, CR, none | matches | matches | matches |
  | U+2028 line separator | matches | matches | **no** |
  | U+0085 next line | matches | matches | **no** |

  `/a` does **not** restrict `\R` — measured, and consistent with perlrebackslash, which
  lists `/a` as restricting `\d \w \s \b` and the POSIX classes and says nothing of `\R`.
  So the ASCII invariant of D5 is unaffected in the direction that matters: nothing
  non-ASCII can *pad* or *open* a fence, because the padding class stays `[ \t]`.

  **The Unicode-separator rows are not a benefit this design collects, and are not
  offered as one.** Under D4's own line model a line only ever breaks on `\n`, so a line
  can carry a bare U+2028 or U+0085 as its *terminator* only at end of file with no final
  newline; anywhere else the separator sits mid-line followed by `\n`, and `[ \t]*\R?\z`
  correctly does not match `` ```\x{2028}\n ``. The table records what the two constructs
  do, not what this design gains. `\R` is chosen because it is **the documented construct
  for the job** and because it absorbs `\r\n` and `\r` correctly — not for a Unicode reach
  the line model puts out of range. A later reader deciding whether the pattern is
  load-bearing should weigh the first reason, not the third row.

  `\R` cannot appear in a bracketed character class; nothing here needs it to.
- **`split /^/` is already house idiom, not a novel import.** `template-copier-v2.1:626`
  uses it (`my @lines = split /^/, $content;`), as do `t/checkpoint-anchor.t:559` and
  `:610`. Naming them matters for the same reason D2 names `run_quiet`: an idiom with an
  in-tree precedent is a convention being applied, and one without is a convention being
  invented by a single task.
- Both openers already tolerate a terminator — `` [^`]* `` accepts one and the tilde
  opener is unanchored at the end — so **only the closers change**.
- **This also closes a live defect.** The donor rule cannot close a fence on a CRLF file
  today. Measured against `SectionRefs::_blank_fenced_lines` as it stands, and again
  with the amended closers:

  | input | `unclosed` today | line 4 today | under D4 |
  |---|---|---|---|
  | LF | 0 | `after` | `after` |
  | CRLF | **1** | `''` — blanked to EOF | `after`, `unclosed=0` |

  Its `split /\n/` leaves a `\r` that `[ \t]*\z` cannot match, so the file is silently
  blanked from the opening fence onward. Note that **either half of D4 fixes this one
  instance** — the closer would now match the stray `\r`, and the split would no longer
  produce it. They are kept together because they fix different things: the pattern
  makes the rule correct on whatever it is handed, the split makes what it is handed the
  same everywhere. Only the second removes the class.
- **`\r` is tolerated, deliberately.** An earlier draft refused it so that a missed
  normalisation would surface as an unclosed fence. That is backwards: an unclosed fence
  is precisely the data-destroying outcome (`SectionRefs` blanks to EOF, `find_field_line`
  loses the tail including `## Status`), so it routes a caller's omission into the worst
  available failure rather than absorbing it harmlessly. Tolerating `\r` costs one
  character and cannot change any classification — the padding class stays `[ \t]`.

#### Two off-the-shelf mechanisms were tried before `split /^/` and measured out.
Recorded in full because both are the obvious idea, and because the standing direction on
this task is to use an existing construct rather than hand-roll one — these are the two
that look like they qualify and do not.

**Rejected wheel 1: `open my $fh, '<', \$scalar` (in-memory filehandle).** The most
attractive candidate by far, because it makes the string path *literally the same code*
as the file path — one `readline` loop, no second idiom at all. It cannot be used here:

```
Strings with code points over 0xFF may not be mapped into in-memory file handles
open: Invalid argument
```

`SectionRefs::_slurp` pins `:encoding(UTF-8)` (`:204`), so its string holds **decoded
characters**. One em dash — and this repo's documentation is full of them — makes the
open die. Measured: identical on all six ASCII inputs, dies on `"\x{feff}café —\r\n"`.
Re-encoding the string to bytes to feed the handle would reintroduce exactly the
conversion boundary D4 exists to remove, so the failure is not routable around. This is
why `split /^/` is the answer and not this: it is the same *semantics* without the
byte-domain restriction.

**Rejected wheel 2: the `:crlf` PerlIO layer.**
An earlier form of this decision pushed `binmode($fh, ':crlf')` at every markdown read
and required it on every matching write, on the reasoning that Perl has handled line
endings at the IO boundary for decades and hand-rolling it one layer up is
re-implementing a solved problem. That reasoning is sound and the mechanism is still
wrong here, for a reason worth recording so it is not re-proposed:

**`:crlf` is a translation layer, not a preservation one.** It is bidirectional and
unconditional — it strips CR on input and *adds* CR on output on every platform,
including Unix. Measured over both families:

| variant | LF file | CRLF file |
|---|---|---|
| `:crlf` on read **and** write | **rewritten to CRLF** | byte-identical |
| `:crlf` on read only | byte-identical | normalised to LF |
| no layer (this decision) | byte-identical | byte-identical |

No single fixed layer round-trips both families, because the layer imposes an ending
rather than preserving the file's own. And the corpus is not mixed: `git grep -lI $'\r'
-- '*.md'` returns **zero** tracked files, so the paired form would have rewritten every
workflow file in the tree to CRLF on the first `/cwf-set-status` — breaking the very
byte-identity contract it was added to protect, at the site it named as its principal
one. The read-only form fails the other family instead. Only "no layer" satisfies FR4
and AC3 for both.

Two further reasons, each independently sufficient:
- **It would disagree with the conformance oracle.** `cwf-markdown-reader:303-311`
  already diagnoses this exact defect in an in-tree comment and already fixes it, with
  `split /\r\n|\n|\r/a` — which treats a **lone CR** as a line break. `:crlf` maps only
  CRLF→LF. Adopting the layer would create a second normalisation that disagrees with
  the oracle inside D8's conformance domain. See the lone-CR carve-out in D8.
- **Its stated justification misread the tree.** The layer was preferred in the spelling
  `binmode` over `'<:crlf:encoding(UTF-8)'` on the grounds that an explicit encoding
  layer would make `CWF::MarkdownParser` the only `.cwf/lib` module pinning its own.
  That is false: `SectionRefs.pm:204`/`:289`, `Common.pm:458`/`:555` and
  `SecurityReview.pm:74`/`:77` all pin one, and `SectionRefs::_slurp` pins it with a
  comment explaining why. A prohibition on explicit layer lists would have condemned a
  site this design converges.

What survives from that exploration is one measured fact, recorded because it bears on
D12 and on the six `CWF::TaskState` loops: **`chomp` on a CRLF line leaves the `0d`
behind**, so their `chomp(my $t = ...)` idiom is half-correct on CRLF input. This design
does not change that — it is the status quo at every one of those sites, no requirement
depends on it, and the fence rule no longer consults the chomped value. It is named in
the roster (D11) rather than silently fixed.

- **This supersedes two earlier forms of D4** — one that stripped `\r?\n` from each line,
  and one that pushed the `:crlf` layer. The strip was not merely C-shaped, it was
  unsafe: `for my $line (@$lines)` aliases the caller's elements and `find_field_line`
  returns that same array to `CWF::TaskState`, which prints it back to disk, so an
  in-place strip would collapse every workflow file the tooling writes into one physical
  line. Adjusting the pattern removes that hazard rather than guarding it, which is why
  the round-trip and immutability assertions in `e-testing-plan.md` (TC-5, TC-6) still
  stand: they assert a property the design makes structural.
- **The ASCII invariant is unaffected**: `\r` and `\n` are ASCII, and the padding class
  stays `[ \t]`, so a non-breaking space still cannot close a fence (verified alongside
  the tables above).
- **Rationale against frontmatter**: `---` is not a fence. The reader suppresses
  frontmatter because a `#` inside YAML would otherwise read as a *heading* — a
  heading-parsing concern, not a fence one. Putting it in `fence_map` would be a mode,
  and would silently change `has_section` on any file with frontmatter. It stays with
  the reader, which keeps it, and is documented as such.

### D5 — The rule is ASCII-only; that invariant is what makes it layer-agnostic, and
`/a` is the guard that keeps it so.
- **Decision**: `fence_map` gives the same answer whether its input is decoded text or
  raw bytes, and a test asserts it on the same fixture read both ways.
- **What actually does the work**: every pattern in the rule matches only ASCII —
  backtick, tilde, space, tab — using literal characters and explicit classes. There is
  no `\s`, no `\w`, no `\d`, no POSIX class, no `.`, no case folding, no `/i`. A
  non-ASCII character therefore cannot open, close or pad a fence in either
  representation: as decoded text U+00A0 is not in `[ \t]`, and as bytes its UTF-8 form
  `\xC2\xA0` is two non-space bytes.
- **What `/a` does**: nothing today, and that is the point. `/a` restricts `\d \w \s \b`
  and the POSIX classes to their ASCII sense; the ported patterns contain none of them,
  so the flag is currently inert. It is retained as the **guard**: the moment a
  maintainer reaches for `\s` in this rule, `/a` is what stops the invariant breaking
  silently. The comment beside the code says exactly that, and does **not** claim `/a`
  is what excludes U+00A0 from `[ \t]` — it is not, and a comment saying so would teach
  the next maintainer the wrong thing.
- **Why this settles b-plan FR4's "one input contract"**: the converged callers genuinely
  differ — `CWF::TaskState` needs `find_field_line`'s lines to survive a write-back
  byte-for-byte, while `alignment-resolve` states decoding is the caller's job. Forcing
  them to agree would change the write path for no gain. Demonstrating the rule is
  insensitive to the difference discharges the requirement without touching a caller,
  and D4's no-layer decision is what keeps the difference invisible to the rule.
- **What "layer-less" does and does not mean.** An earlier draft called
  `find_field_line`'s `@all_lines` layer-less. Measured, that was never accurate: under
  `PERL5OPT=-CDSLA` the ambient stack is `:utf8|:utf8` (`${^OPEN}`), so the existing
  plain `open` already decodes. What actually holds is byte-identity across a
  read-modify-write, and it holds because **neither** side converts. Also measured, and
  recorded because the best-practice lens raised it: `-CD` supplies the *lax* `:utf8`,
  not the validating `:encoding(UTF-8)`, so a malformed sequence decodes with a warning
  rather than croaking — and still round-trips byte-identically, because the same lax
  layer re-encodes what it produced. The warning is the only signal; that is accepted
  here (this task neither adds nor removes it) and named so the next reader does not
  assume validation.

### D6 — Existing signatures are unchanged; the unclosed signal reaches its one consumer
by an error-path-only call, and it is three-valued.
- **Decision**: `has_section` and `find_field_line` keep their signatures and their
  return shapes exactly. On the failure path, and only there, the caller calls
  `CWF::MarkdownParser::fence_unclosed($file_path)` — **fully qualified** because it has
  exactly one call site, and **exported**, because a cross-module caller makes it public
  by construction and `@EXPORT_OK` then records what is already true rather than granting
  anything. (An earlier form of this decision said "not exported" and left the reversal to
  `d-implementation-plan.md`. It is settled here; Interface Design carries the argument and
  the category-6 consequence.) This is the one place the dead-code audit's
  plan-time **single-callsite abstraction** heuristic fires, so it is argued rather than
  waved past: the alternative is inlining a slurp plus a `fence_map` call at
  `TaskState.pm:322`, which puts file-opening and the fence rule inside a status-setter
  in a different module. The function is justified by *where the knowledge belongs*, not
  by reuse count, and the Rule of Three does not apply to a boundary that already exists.
  (An earlier draft cited D11 here; D11 is the roster decision and contains no such
  argument.)
- **Three-valued, deliberately**: `undef` when the file cannot be opened, 1 when a fence
  is open at EOF, 0 when it is not. A two-valued version would return the same 0 for
  "the file is fine, there is no such field" and "I could not read the file" — which is
  the three-state conflation `MarkdownParser`'s own header comment already flags, being
  reintroduced by the function added to remove it. The `has_section` precedent does not
  transfer: `has_section` answers a question whose caller has probed readability first;
  this explains a failure whose caller has not.
- **The consumer, corrected**: the misleading message is
  `die "No **Status**: field found in $file_path\n"` at
  `.cwf/lib/CWF/TaskState.pm:322`, inside `status_set` — not in `cwf-set-status`. So
  this is one `die` line in a module, not a script edit, and `status_set` **already**
  dies on a missing field, so b-plan NFR5's write-path clause needs no new mechanism:
  only the message gains a third case ("unclosed fence", "cannot read", "no such field").
- **The message names the class and never echoes the line**, and carries no line number.
  No line number because `fence_unclosed` returns a boolean, not an index — a message
  promising one the return cannot supply is a contract the interface does not hold. No
  echo because the text would be model-written markdown from the artefact under review,
  and this `die` string is read by an agent;
  [The **Reviewers launched** roster](../../.cwf/docs/skills/security-review.md#the-reviewers-launched-roster)
  already fixes that rule for this class of sink.
- **The other side of the unclosed choice, recorded because it cuts both ways**: an
  unclosed fence swallows the tail of a wf file, and the review-record sections live in
  that tail alongside `## Status`. Losing them makes `review_complete` return 0, which
  **stalls** the review anchor — the fail-wide direction. Losing the status is the
  fail-narrow one. Run-to-EOF is chosen knowing both; it is not favourable by accident.

### D7 — One capture, one corpus, one fixture set: the delta measurement and FR7's
before/after are the same run.
- **Decision**: a single driver produces one record per tracked `.md`, run twice — once
  against the baseline code, once against the working tree — and the two runs are
  diffed. This capture **is** b-plan FR7's before/after measurement; there is no second
  rig.
- **Obtaining the baseline**: `git archive <baseline> -- .cwf/lib .cwf/scripts` extracted
  into scratch, not a per-file `git show` list. A curated file list goes stale as the
  implementation's edit set changes, and a partial extraction gives a *mixed* baseline —
  baseline `TaskState.pm` loading working-tree `CWF::Common`. Whole subtree, one command,
  no list to maintain. `use lib` names the extracted `.cwf/lib` only, ordered ahead of
  everything else; `.` and relative entries are never added to `@INC`.
- **Where scratch is**: the canonical per-task leaf from
  `.cwf/docs/conventions/tmp-paths.md`, derived with `CWF::Common::scratch_dir(266)`
  rather than an ad-hoc `mktemp`. This matters beyond tidiness: `use lib` on that
  directory makes it an **executable-code source**, so a predictable world-writable path
  would let a local user plant a `CWF/MarkdownParser.pm` that the driver then loads with
  the author's privileges.
- **`scratch_dir` does not give the guarantee an earlier draft claimed here, and the
  driver must supply it.** That draft rested the mitigation on "created mode 0700". Read
  the source (`Common.pm:142-159`): the symlink rejection
  (`return (undef, 'symlink_parent') if -l $dir`) is applied in a loop over
  `$SCRATCH_BASE` and `$parent` **only** — the `task-<num>` leaf is never lstat'd — and
  the leaf's `mkdir($scratch, 0700)` sits behind `unless (-d $scratch)`, so it is a
  *creation* argument, subject to umask, that a **pre-existing leaf never reaches**. This
  task's leaf has existed since task creation, so it takes exactly that path. The
  guarantee is real for every current caller, which writes *data* there; it is not the
  guarantee needed by the first caller to put the path on `@INC`, and this design is that
  caller.
- **Therefore the driver extracts into a fresh, uniquely-named subdirectory beneath the
  leaf, and verifies it before `use lib`**: the `mkdir` must **succeed** (not find the
  directory already present), then `lstat` it and assert both `! -l` and
  `(stat)[2] & 0077 == 0`. Failing any of the three aborts rather than loads. Creating it
  fresh is what makes the mode assertion meaningful — on a directory that already existed,
  a passing check says nothing about who wrote what into it beforehand.
- **The leaf-guard asymmetry is a documented decision, not a gap, and the earlier framing
  here was wrong.** `.cwf/docs/conventions/tmp-paths.md:164-165` states it outright: *"The
  leaf is intentionally left to the fail-closed write (no redundant leaf check)"* — no
  TOCTOU stat masquerading as the boundary. An earlier form of this bullet called it "a
  real gap in a shared helper" and proposed filing it. That is reading intent as damage,
  and it would also have duplicated an existing entry: BACKLOG already carries *"Correct
  D7's run-marker threat model — `scratch_dir` asserts 0700 only on creation"* from Task
  239, which is the same subject correctly framed. **Nothing is filed by this task**, and
  the widening is not proposed.
- **What *is* a deviation is this design putting code on `@INC` under scratch, and it is
  named as one.** The same convention rules the case out in terms:
  `tmp-paths.md:172-186` — *"Never site an executable the harness invokes under the
  scratch root"* — and closes with the disposition this design must engage: *"the
  difference decides whether a predictable path is a place to keep a diff or a place to
  keep an executable. **It is the former.**"* `use lib` on the extracted baseline makes
  the leaf a code source, which is the far side of that line. The fresh-subdirectory
  `mkdir` + `lstat` + mode triad above is a **local mitigation for a stated deviation**,
  not a novel derivation that happens to land somewhere safe — and recording it that way
  is the difference between a reviewer checking the guard and a reviewer assuming the
  convention was never read.
- **The alternative that removes the deviation instead of guarding it, and the condition
  it turns on.** b-plan FR6 names the mechanism: if the baseline tree is a second
  checkout, `worktree-process.md` binds and it goes through guarded
  `EnterWorktree`/`ExitWorktree`. A worktree at the baseline commit would put the baseline
  code under a git-managed checkout the user owns rather than under a world-writable
  `/tmp` base — and the three assertions, the Constraints bullet and the Validation
  checkbox would all go with it. **This design does not take it, and the reason is a
  constraint rather than a preference**: `worktree.baseRef` is recorded as `head` at
  project scope, so the guarded path is not known to create a worktree at an arbitrary
  historical commit, which is exactly what a baseline comparison needs. **Open item for
  `d-`**: confirm that against the worktree tooling before implementing. If it *can*
  target the baseline commit, take the worktree and delete the guard machinery; the
  extraction is only justified while it cannot.
- **`git archive` extraction is not a checkout, so `worktree-process.md` does not bind to
  it.** Stated because FR6 requires the mechanism be named and an unstated one defaults to
  the prohibited raw `git worktree`. An archive extraction has no `.git` and no working
  tree — it is a file dump — so the convention's subject is absent rather than evaded.
- **Corpus**: `git ls-files -z -- '*.md'`, split on NUL, with the count of files compared
  recorded so an under-enumeration is visible rather than reading as "no delta".
- **Axes** — four, each with a named consumer:
  1. **field extraction** — `**Status**`, `**Task**`, `**Branch**`, `**Reviewers
     launched**`;
  2. **section presence** — the index-entry pattern (alignment set), the review-record
     headings and `**State**:` lines;
  3. **`review_complete(<file>, <phase>)` itself** — the *verdict*, not only its inputs.
     It composes a deferred check, a shape check, a phase lens set and a roster union,
     so input deltas can cancel or compound; and it is the value that gates whether the
     review anchor advances;
  4. **backlog entry enumeration** — `CWF::Backlog`'s parse of `BACKLOG.md`, whose old
     rule is a *different* naive rule (it also marks the delimiter line), and which no
     other axis reaches;
  5. **the line-model conversions** (D4's second half) — added because three reviewers
     found, independently, that the design mandated edits its own rig could not see. Axes
     1–4 all run through `fence_map`; `PerlConventions`, `TemplateRefs` and
     `cwf-apply-artefacts` are reached by none of them, so a regression in a validator's
     `line N` numbering or in a rewritten `CLAUDE.md` would produce an **empty delta on
     every axis and read as "no change"**. Building an adjudication gate and then
     mandating four edits outside it is the defect this axis closes. Per site:
     - `PerlConventions::validate` — the full violation set over the scan roots: rule,
       path **and `line N`**. A shifted line number is the specific failure its `join`
       makes reachable, so the number is part of the compared value, not context.
     - `TemplateRefs::validate` — same shape; its `line $lineno` counter is the value.
     - `cwf-apply-artefacts` — `--dry-run` output over a fixture set containing both a
       legacy blockquote block and a already-wrapped one, compared **byte for byte**. This
       is the site that writes a user's `CLAUDE.md`; a doubled newline is invisible to a
       line-count check and obvious to a byte compare.
     - `backlog-manager add` — a body with and without a final newline, asserting the
       trailing-terminator property the deleted `map` used to supply.

     **Blocking classes for this axis**: any change to a violation's `line N`; any byte
     difference in `cwf-apply-artefacts` output; any change to the *set* of violations
     (a guard that stops firing is the same class as `review_complete` 0 → 1).
  6. **reported line numbers under a lone-CR input** — required by b-plan FR6, and stated
     here with a **narrower justification than the requirement gives it**, because the
     requirement's own framing does not survive checking.

     b-plan FR4a says the lone-CR widening "reaches files CwF never writes" and renumbers
     `SectionRefs`' `"line $lineno"` reports on host markdown. **`SectionRefs` does not
     scan host markdown.** `_scoped_files` (`SectionRefs.pm:157-186`) enumerates
     `.cwf/*.md`, `.cwf/*.md.template` and `.claude/**/cwf-*.md` only, and the source
     records the reason for the narrowness: not `docs/**`, because "downstream it is
     entirely the adopter's prose", and not all of `.claude/**`, because "scoping wider
     would fail an adopter's `cwf-manage validate` on text this convention never bound,
     and a chronically red integrity gate is how sha256 and permission signals get trained
     into noise". Every path it does scan is LF by construction under D14. This is a
     deliberate scope boundary, not a gap — reading it as one would have had this design
     defend an exposure that does not exist.

     **The axis is kept anyway, for the reason that does hold.** A reported line number is
     a *compared value* on axis 5 already, and the conversions D4 mandates can shift one —
     `PerlConventions`' `join` over `''`-blanked lines is the worked case. Adding lone-CR
     inputs to the fixture side of that comparison costs one fixture and pins the property
     the requirement wanted, without asserting a reach the code does not have. Where the
     widening genuinely does reach host content is the arbitrary-path callers
     (`cwf-markdown-reader` and anything taking a caller-supplied file), and those are
     covered by the conformance domain in D8 rather than by a corpus axis.

  No heading-set axis: D8 keeps the reader unconverged, so that axis would compare it
  with itself.
- **Adjudication is part of the design, not left to the run.** A non-empty diff is the
  *success* signal in the rule-difference categories and a defect signal elsewhere, so
  "diff the two captures" alone cannot tell a fix from a regression. Every recorded
  difference is adjudicated against `cwf-markdown-reader`'s classification of the lines
  involved; a difference that cannot be adjudicated that way **blocks**.
- **Two regions the oracle cannot rule on, with their adjudication rule stated here** so
  the gate has a decision procedure rather than a category it can only refuse:
  - **Inside YAML frontmatter** the reader classifies nothing at all (D8), so
    `fence_map`'s own classification is authoritative and a delta there is adjudicated
    against this design's rule that it classifies every line.
  - **In a lone-CR file** the reader and `fence_map` disagree on where lines *are*, so
    per-line comparison is undefined. A delta there is recorded as the expected
    divergence D8 pins, not adjudicated.
- **NFR1's before/after is an output of these same two runs.** The driver already runs
  once against the baseline tree and once against the working tree over every tracked
  `.md`; recording elapsed time for each is a line, not a rig. This is where the
  Component Overview's warning about `has_section` becoming a slurp gets measured
  instead of merely accepted — NFR1 stays advisory, but an advisory budget with no
  number is not a budget.
- **One difference class is a regression by definition**: any `review_complete` delta
  from 0 → 1. See D10.
- **Fixtures**: one generator, serving both consumers — `prove` asserts `fence_map`'s
  classification over it, and the driver runs the capture over the same files. Writing
  this list twice, once as "the rule's suite" and once as "adversarial fixtures", is how
  two corpora that are meant to be identical drift apart. The categories are nested
  fence, tilde fence, indented opening (and four-space non-opening), info string, **plain
  LF**, CRLF, **lone CR**, no final newline, **leading BOM**, empty file, unclosed fence,
  and a fence-like line inside YAML frontmatter.
  - Plain LF is listed **first** and explicitly, because it is the whole corpus
    (`git grep -lI $'\r' -- '*.md'` → 0 files) and because omitting it from a byte-identity
    fixture list is what let D4's superseded `:crlf` form measure as correct.
  - BOM is listed because b-plan FR4 and the Validation checklist both require it; it was
    previously named in those two places and missing here, which under this decision's own
    one-list rule left it with nowhere to live.
  - Lone CR and the frontmatter case are **expected divergences** from the oracle, not
    failures — see D8.
- **A generator, not a committed `t/fixtures/` tree.** `t/cwf-markdown-reader.t:6` records
  the repository's position ("every fixture is built in-test in a `File::Temp` dir; there
  is no `t/fixtures/` tree in this repo"), and three of these categories — CRLF, lone CR,
  no-final-newline, BOM — are *byte* properties that no committed file can pin without a
  `.gitattributes` this repo does not have. The generator lives in `t/lib/CWFTest/` so
  both consumers call it.
- **The generator serves the new suite and the D7 driver. `t/cwf-markdown-reader.t` is
  left untouched.** An earlier form of this decision factored the oracle's own seven
  fixture cases (nested `:117`, tilde `:134`, unclosed `:148`, indented `:160`,
  frontmatter `:172`, length `:185`, NBSP `:192`, CRLF `:211`) out into the shared
  generator so both suites called it. **Reversed**, on D8's own argument: D8 leaves the
  reader unconverged because *an oracle that shares an implementation with the thing it
  checks is not an oracle* — and a shared **fixture** generator is one edit away from
  making both suites wrong in the same direction at once, silently, with the conformance
  check still green. That is the independence D8 exists to protect, given up for a
  smaller prize.
- **This deliberately chooses duplication over an abstraction, so the reason is stated
  rather than assumed.** The duplicated thing is roughly seven short fixture strings, in a
  file this task otherwise does not touch — and D8 names that file as out of bounds, so
  factoring it would add a churn edit there for no correctness gain. A divergence between
  the two corpora surfaces as a **conformance failure**, which is the signal wanted;
  making divergence impossible by construction removes the signal along with the risk.
  Weighed against the Rule of Three, seven strings at two sites is under the threshold in
  any case.
- **The fail-narrow case gets a fixture, not only a corpus axis.** D10 names
  `_has_deferred_code_review` as the one site that can silently advance an anchor past
  unreviewed code, and the entire mitigation is axis 3 plus the prohibition — both of
  which are *corpus* checks that fire only if some tracked `.md` happens to carry the
  shape today. A corpus scan that returns empty reads as "no risk", which is the wrong
  reading for the case the design itself calls the sharp edge. So: **one deterministic
  fixture** — a wf file carrying a fenced `## Changeset Review … Deferred` heading and a
  live one — asserting the function's verdict directly under `prove`, with the corpus
  delta as corroboration rather than as the sole evidence. Note the fixture must use the
  **heading**, per D10's corrected trigger line; a `**State**: deferred` fixture would
  assert nothing, because the function never reads that line.
- **The capture records booleans, indices and hashes — never verbatim extracted text.**
  It is committed under the task directory, so it enters later changesets and reviewers'
  read range; a concatenation of markdown quoted from every tracked file would be an
  untrusted-content carrier with no per-line provenance. Recording only derived values
  removes the carrier rather than labelling it.

### D8 — `cwf-markdown-reader` does not converge, and that is a property, not an omission.
- **Decision**: leave it alone. Its row in the roster (D11) records why.
- **Rationale**: its own header states it is "deliberately self-contained: no FindBin,
  no `use lib`, no `.cwf/lib` dependency, so it works outside a CwF-configured session".
  Making it `use CWF::MarkdownParser` would delete that property to remove a duplication
  the roster makes visible. It is also the conformance oracle, and an oracle that shares
  an implementation with the thing it checks is not an oracle.
- **The conformance domain is bounded**: `parse_headings` starts at
  `frontmatter_end($lines)`, so it never classifies lines inside frontmatter at all,
  while `fence_map` (D4) classifies every line. The two are required to agree over
  `frontmatter_end($lines) .. $#$lines` and are *expected* to differ before it. The
  frontmatter fixture in D7 exists to pin that expected divergence, so the conformance
  check does not fire on a difference this design deliberately chose.
- **A second bounded divergence: lone CR.** The reader splits on `/\r\n|\n|\r/a`
  (`cwf-markdown-reader:303-311`, whose comment diagnoses the same CRLF fence defect D4
  measures), so it treats a bare `\r` as a line break. `fence_map` does not — it receives
  a line list its caller produced and treats `\r` as an ordinary character. On a CR-only
  file the two therefore disagree about how many lines exist, before any fence question
  is asked. The domain is bounded accordingly: they are required to agree on files whose
  line breaks are LF or CRLF, and the lone-CR fixture pins the divergence rather than
  leaving it to surface as a conformance failure. Converging on the reader's split is
  **not** available: it would rejoin differently and break `find_field_line`'s
  byte-identity contract.
- **End state**: three correct implementations remain — the converged one, the reader
  (portability), `security-review-classify` (trust boundary) — each with a roster row
  giving its reason. One rule *governs*; each exception argues itself.

### D9 — `security-review-changeset::read_verdicts` stays naive, with a security
annotation naming the failure direction.
- **Decision**: out of scope for convergence, per the b-plan. Its roster row records
  (a) that it is a second reader at the same trust boundary as
  `security-review-classify`, (b) that this task widens the divergence by making the
  rest of the tree strict, and (c) the direction it must fail — a record it cannot
  confidently read is treated as absent, never as a live verdict.
- **Rationale**: converging it is a different defect with a different fix and its own
  backlog entry. Leaving it *unannotated* while the tree moves around it is what turns a
  known boundary into a silent one.

### D10 — Per-site failure direction, and the one converged site that can fail narrow.
Convergence removes lines from consideration. That is not uniformly safe, and the design
records the direction for each site whose output feeds a gate:

**An earlier form of this table was wrong, and the correction is the substance of D10.**
It assumed the correct rule is always *more* exclusive than the naive `/^```/` toggle — so
that convergence only ever removes lines from consideration. That is false. The naive rule
ignores `~~~` entirely and ignores fence length, so on any document where its `^``` ` count
is odd relative to the real fences — a backtick fence nested inside a tilde block, or a
four-backtick-opened block closed by a three-backtick line — **it gets stuck *inside* and
hides the entire tail of the file**. `fence_map` correctly classifies that tail as live.
Every
converged site therefore moves in **both** directions, and three rows previously recorded
only one:

| Converged site | Delta when the naive rule was too *inclusive* | Delta when the naive rule was **stuck inside** | Disposition |
|---|---|---|---|
| `_collect_review_states` | a fenced example record stops counting as live → phase reads *incomplete* → anchor **stalls** | a hidden real `**State**:` line becomes visible → `review_complete` **0 → 1** | **both**; the second is fail-narrow |
| `_task_reference_key_scan` (roster) | a fenced example roster stops being read as live → denominator narrows to the real one | a roster hidden by a stuck-in region becomes the live roster → denominator **widens** | **both** |
| `_has_deferred_code_review` | the deferral heading is correctly fenced out → `review_complete` **0 → 1** → anchor **advances past code that was never reviewed** | a heading hidden in a stuck-in tail becomes visible → 1 → 0 | **fails narrow** |
| `has_section` / `find_field_line` | a decoy field inside a fence stops being read | a real field hidden in a stuck-in tail becomes readable — **the common case for `## Status`, which is the last section** | **both** |
| `CWF::Backlog` | delimiter/parity corrections in entry enumeration | same, in the other direction | neutral; adjudicated per delta |

**The prohibition, restated as the general predicate it needs to be.** Scoping it to
`review_complete` was an artefact of axis 3 being the only place that composed verdict is
visible — but the hazard is not the verdict, it is the reclassification beneath it:

> **Any delta that makes a previously-fenced line *live* is fail-narrow, at every site,
> and is a regression to classify — never an intended fix.** It blocks on a
> **disposition**, not on an explanation: either the site or the emitting document is
> fixed. An explanation cannot discharge something that can never be an intended fix.

`_has_deferred_code_review` remains the sharp edge, but **the trigger line recorded here
was wrong and is corrected**: the function matches the **heading**, not a state line —
`/^## Changeset Review\b.*\bDeferred\b/i` at `TaskState.pm:857`, and the comment at
`:845-849` states why (a heading present with no state still counts, since a section
existing at all means the deferral happened). An implementer adjudicating
`**State**: deferred` lines under D7 would be examining lines the function never reads.
`security-review.md:350-356` prints that **heading** fenced inside a documentation
template, and it reaches a wf file unfenced — which is what makes the case reachable.

**This design triggered the defect on itself while being written, which is the best
evidence in the plan.** Writing the paragraph above required prose containing a
four-backtick run, and one such run began at column 0. The naive `/^```/` matched it as a
fence delimiter, taking this file to **nine** naive toggles — odd — so the naive parser
ended inside a fence and hid the whole tail. `cwf-checkpoint-commit` then failed with
`No **Status**: field found`, because `find_field_line` could not see `## Status`, while
`cwf-markdown-reader` — the correct rule — listed it without difficulty. That is the
stuck-inside direction, on the real toolchain, on this very file, and it is exactly the
case the superseded form of this table said could not happen. Recorded rather than quietly
reworded: a hazard that reproduces itself during its own design phase does not need a
constructed fixture to justify D7 axis 3 or the runtime guard below.

**A runtime guard, not only a pre-landing measurement.** D7 and the axes are a one-shot
gate over *this* repository's corpus at *this* moment; CwF is installed elsewhere, and
every file written after this task lands gets the new semantics with nothing watching. The
input for a cheap structural guard is already computed and currently discarded:
**`review_complete` must refuse to return 1 when `fence_map` reports `$unclosed` for the
file it is judging.** An unclosed fence means the classification of the tail is not
trustworthy, which is exactly when advancing an anchor is unsafe. This converts the
fail-narrow direction from "measured once" to "checked every time".

**The refusal must be distinguishable from a genuine "no verdicts", and a bare 0 is not.**
`review_complete` returns a boolean, so refusing by returning 0 produces a value that
*reads as an answer* — the conflation NFR5's first bullet forbids, landing on the site
this design itself calls the sharp edge. The precedent is one this design already cites
for a neighbouring case: `SectionRefs.pm:100-103` routes its own `$unclosed` into
`@UNSCANNED` rather than folding it into the verdict. **The guard therefore emits a STDERR
warning naming the file and the reason alongside the 0**, so an unparseable file is
visible in the run that skipped it rather than only in a corpus diff nobody re-runs. This
is the same "surface, never smooth" direction the hash and permission rules take: the
cheap wrong move is to make the signal quiet.

### D11 — One roster, in the file that already holds it.
- **Decision**:
  [The fence rule is triplicated](../../.cwf/docs/reference/cwf-markdown-reader.md#the-fence-rule-is-triplicated)
  becomes **the** roster of fence implementations and their dispositions.
  **The edit set is the roster section alone. No in-code annotation is added or changed,
  at any of the three sites.**

  An earlier form of this bullet said annotations at `parse_headings`,
  `security-review-classify` and `read_verdicts` were "reduced to a one-line pointer",
  which was wrong three ways and each way is checkable. (a) There is nothing to reduce:
  only `cwf-markdown-reader` carries a pointer today (`:6`, `:97`); the other two carry
  **no** annotation, so "reduced to" described an *addition*. (b) The Site Disposition
  table marks `security-review-classify:192-214` and `read_verdicts` **unchanged**, and D9
  puts its security annotation in the roster row — three statements, two edit sets. (c)
  The line-model disposition refuses to touch `security-review-classify` on the ground
  that "editing it costs a hash refresh plus a re-review of a security-critical parser to
  buy nothing" — and a pointer comment costs exactly that, so the clause contradicted the
  rule without arguing against it.

  The roster carries D8's and D9's content by this decision's own rationale, so the
  in-code clause bought nothing and cost a hash refresh on two security helpers. Dropped:
  both stay genuinely unchanged.
- **Rationale**: that section already carries exactly D8's and D9's content — a table of
  copies, the `security-review-classify` carve-out rationale — and it is registered in
  `script-hashes.json`. Writing per-site annotation prose beside four sites while that
  section exists is FR1's own defect one layer up, and D9's security annotation is
  precisely the one that must not exist in two versions.
- **The roster carries one line-ending fact this task establishes but does not fix**:
  `chomp` on a CRLF line leaves the `0d`, making the six `CWF::TaskState` idioms
  half-correct on CRLF input. Pre-existing and not reachable from the current all-LF
  corpus.

  (An earlier form of this bullet also listed `TaskState.pm:325`'s literal
  `"**Status**: $new_status\n"` as unfixed-and-filed, on the reasoning that fixing it
  needed the file's own terminator *preserved*. Under FR4a it needs the opposite, and
  **D15a fixes it outright**: every line is LF, so a mixed terminator cannot be produced.
  The stale entry is removed rather than left contradicting the decision three sections
  above.)
- **It is stale the moment D3 lands** and must be edited in this task: its
  `CWF::MarkdownParser` row says "known-wrong; converged by the filed backlog bugfix",
  its prose says that copy "is the naive `if (/^```/) { toggle }`", and its count of
  three omits `SectionRefs` entirely. The edit repoints the rule statement at
  `fence_map`, corrects the count, and adds rows for `read_verdicts` and `SectionRefs`
  (converged).

  **`read_verdicts`' row must name its *mechanism*, not just its disposition.** It reads
  with `while (my $line = <$fh>)` (`security-review-changeset:1128-1132`) under the default
  `$/`, **not** a `split /\n/` — so calling it "naive" describes only its fence handling
  and leaves its lone-CR blindness recorded for one carve-out (`security-review-classify:199`,
  cited by line) and not the other, which is the exact miss b-plan NFR4 added its
  both-verifiers clause to prevent. D13 sharpens the need: the new `PerlConventions` row
  and the `git grep 'split /\n/'` check both key on the **split**, so a `readline`-based
  line model at a trust boundary is invisible to the enforcement *and* to its test. The
  roster row is the only place a later reader will look, and it carries the mechanism plus
  the failure direction.
- **Name audit**: [Rename audit checklist](../../docs/conventions/design-alignment.md#3-rename-audit-checklist) runs for the two added names
  (`fence_map`, `fence_unclosed`) and the one removed (`CWF::Backlog::_build_fence_map`)
  — a repo-wide grep for each, not a spot check. Editing a hash-recorded doc pulls in
  `.cwf/docs/conventions/hash-updates.md`: the manifest entry is refreshed in the same
  commit.

### D12 — Who owns a map, stated rather than left to the implementer.
- **Within `_collect_review_states`**: **one** map serves all three of its loops. They
  scan one `$lines` inside one sub; three maps there would contradict the very comment
  D2 quotes.
- **Across subs**: per-sub maps. `review_complete` reads `@lines` once and passes the
  same list to `_has_deferred_code_review` and `_collect_review_states`; `TaskState`
  does likewise for `_task_reference_key_scan` and `_task_reference_insert_point`.
  Threading a `$fence` argument through four private signatures to save three passes
  over a few hundred lines buys efficiency (R4, last) at the cost of clarity (R2) and
  wider signatures. **Decision: do not thread it.** Recorded so the choice is visible
  rather than rediscovered.
- **A third site shape exists**, beyond the two the Data Flow sketch shows: the two
  sub-range loops in `_collect_review_states` (`TaskState.pm:892`, `:912`) each begin
  with `$in_code = 0`, so today their parity is independent of everything before
  `$from`. Under one whole-file map they inherit it. The effect is null, but **not** for
  the reason an earlier draft gave: `$from` is `$last_plan_block + 1`, and that line
  *can* be a fence **opening** delimiter, which D2 defines as inside — so "`$from` is
  never inside a fence" is false. The argument that actually holds: the whole-file map's
  parity at `$from` is 0 whenever `$last_plan_block` is classified outside a fence, and
  in the delimiter case today's local loop toggles on that same line and `next`s, giving
  an identical skip. Either way it is a semantic change, not a mechanical substitution,
  and the implementation plan must treat it as one — which is why it is given the real
  argument here rather than a plausible one.
- **`CWF::Backlog` caches a fence map on its tree, and that cache survives this task.**
  This is the one fence map the repo actually persists, and D12 previously omitted it —
  the Site Disposition row reduces all of `CWF::Backlog` to "deleted; callers use
  `fence_map`", but one of those call sites is a **cache fill**, not a query.
  `Backlog.pm:198-199` stores the map at parse and `_file_lines_and_fence` (`:537-543`)
  returns it in preference to rebuilding; neither `_source_lines` nor `_source_fence` is
  ever invalidated. **Decision: the tree cache stays, and its lifetime is stated —
  parse-to-mutation.** A tree mutated with `_source_lines` still set returns a stale map.
  That is the status quo and this task does not change it, but leaving it unstated while
  deleting the only other map in the module would read as "no cached map remains", which
  is the reading that makes a staleness bug invisible.
- **One consequence for the implementation, named because it is easy to miss**: the
  invariant asserted at `Backlog.pm:394-413` — "BACKLOG content does not introduce new
  fence boundaries during canonicalisation" — was reasoned under the *naive* rule. Under
  tilde, indent and length awareness it needs re-deriving, and D7 axis 4 does **not**
  cover it: that axis measures entry *enumeration*, not the file-wide validator that
  consumes the cached map.

### D13 — The line model is a convention with a validator row, not prose plus a one-off grep.
- **Decision**: the line-model rule and its discriminator are recorded in
  `docs/conventions/perl.md`, and `CWF::Validate::PerlConventions` gains a rule row
  enforcing it over its existing `@SCAN_ROOTS` (`.cwf/scripts`, `.cwf/lib/CWF`) — a
  `split /\n/` on file contents is a violation. The three command-output sites are named
  in a hard-coded exemption list beside `@GRANDFATHERED` and `%PHASE_SET_EXEMPT`.
- **Rationale**: three reviewers reached this independently, and the argument is the same
  one this repo already applies to every other Perl convention. D4 states a rule that
  binds *future* code — "new text-splitting code uses `split /^/` or `readline`" — and a
  constraint in a task plan stops binding the day the task closes. The Validation
  checklist's `git grep 'split /\n/'` is a point-in-time sweep of *this* changeset; it
  says nothing about the next one, which is exactly when the defect gets rebuilt by a
  maintainer copying the idiom from an unconverted neighbour.
- **The mechanism already exists and this task already opens the file.**
  `PerlConventions` is a convention checker that walks these roots on every
  `cwf-manage validate`, already asserts `use utf8;`, the shebang form and the git `-z`
  rule, and already carries the hard-coded-exemption idiom with its rationale stated in
  place: *"adding entries requires editing this file and is therefore visible in code
  review"* (`:30-33`). This is a row, not a new mechanism.
- **The exemption list is the discriminator made executable.** D4 states the
  owes/owes-nothing test in prose; a reviewer applies it by hand. Named exemptions make
  each judgement a reviewable source edit rather than a re-derivation, which is the same
  reason `%PHASE_SET_EXEMPT` exists.
- **Ordering note**: this row must land *after* the five conversions, or it fires on the
  code the same commit is fixing. It is the last of the `.cwf/` edits, and its own test is
  the `git grep` the Validation checklist already specifies — the grep becomes the row's
  unit test rather than the enforcement.
- **Not a blanket ban.** The row checks `split /\n/` on *file contents* within the scan
  roots. It cannot see intent, so a genuinely new command-output split is expected to be
  added to the exemption list with a one-line reason — visible, cheap, and the point.

### D14 — CwF owns the on-disk form of the files it authors, and declares the same form to git.
**This decision was reversed by the owner, and the superseded form is recorded below
rather than deleted**, because its argument was internally sound and will be re-proposed
by anyone who reasons from portability alone.

Git solves line endings with the same shape D4 arrives at: **one canonical form in
storage, conversion only at a declared boundary.** The superseded reading concluded from
this that CwF must own *no* normalisation, because two normalisers competing for one
boundary is worse than one. The owner's position is different and narrower: for files
**CwF itself authors**, CwF *is* the boundary, so it declares the form. Both propositions
are about avoiding two uncoordinated normalisers; they differ on which one is authoritative
for CwF's own output.

**Owner directive, taken**: CwF-generated files take git `input` semantics implemented in
the tools — accept LF, CRLF and lone CR on read, **smash to LF on write**. Preservation
survives as a single named carve-out (`CLAUDE.md`), per b-plan FR4b.

- **Why the reversal does not reintroduce the `:crlf` defect.** The measured objection to
  `:crlf` was that it *translates in both directions at a layer*, so on this repo
  (`autocrlf=false`) it writes real CRLF into files git stores verbatim — manufacturing the
  mixed-ending repository `autocrlf` exists to prevent. Normalising to LF at the writer has
  the opposite sign: it converges on the one form git stores under every `autocrlf`
  setting. A layer that can emit CRLF and a writer that only ever emits LF are not the same
  mechanism pointed different ways.
- **What the reversal costs, stated plainly.** The superseded table below is still
  accurate: on an `autocrlf=true` checkout, a Windows contributor's working tree is CRLF,
  and a CwF write now rewrites the whole file to LF. Git converts it back on commit, so the
  **committed** diff stays minimal — but the working-tree file is rewritten, and a tool
  that diffs the working tree will show it. This is the cost the owner accepted, and
  b-plan FR4a states it as a requirement ("one whole-file diff, once") rather than leaving
  it to be discovered.
- **Superseded argument, retained.** The portability table that motivated preservation:

  | contributor's `core.autocrlf` | working tree | CwF read | CwF write, **under this decision** |
  |---|---|---|---|
  | `false` (Unix default; this repo) | LF | LF | LF — no change |
  | `input` | LF | LF | LF — no change |
  | `true` (Windows default) | **CRLF** | CRLF, accepted | **LF — the file is rewritten** |

  Only the third row changes, and only in the working tree. The read column is why the
  widening to accept all three terminators is load-bearing rather than decorative: without
  it, row three is a *parse* failure, not a diff.

- **Measured posture of this repo today**: `core.autocrlf` unset (so `false` on Unix),
  `core.eol` unset, `core.safecrlf` unset, **no `.gitattributes` at any level**, and
  `git check-attr text eol` reports `unspecified` for `.md` and `.pm` alike. Git therefore
  performs **no conversion in either direction**: the working tree and the object store are
  byte-identical, and `git grep -lI $'\r' -- '*.md'` returning zero is a fact about the
  files, not about a normalisation hiding them.
- **A PerlIO layer is still rejected, and for the reason that survived the reversal.** The
  boundary belongs at `git checkout` / `git add` **or** at CwF's writer — not at a layer
  that translates every handle in both directions. `:crlf` fails because it can *emit*
  CRLF; the writer-level smash cannot. D4's measurement stands unchanged and the
  prohibition in Constraints is unaffected.
- **What this repo relies on empirically and does not yet declare.** With no
  `.gitattributes` and `autocrlf` unset, the tree is uniformly LF by *accident of the
  contributors' platforms*, not by policy — a contributor on Windows with
  `autocrlf=false` would commit genuine CRLF and git would accept it silently. D4's
  "the corpus is not mixed" argument currently rests on a measurement, not an invariant.

  **Owner decision, taken: `input` semantics — LF in the repository, no conversion on
  checkout.** For this repository's own root, expressed as a committed `.gitattributes`:

  ```
  * text=auto eol=lf
  ```

  **Why the attribute and not the config.** `core.autocrlf=input` is the setting that
  names this behaviour, but it is **per-clone and cannot be shipped** — it lives in the
  contributor's own config, so a repository can request it and never enforce it.
  `.gitattributes` is committed, applies to every clone, and **overrides `autocrlf`
  entirely**. So the attribute form is what actually delivers the owner's choice:
  `text=auto` normalises to LF on the way in (the `input` half), and `eol=lf` pins the
  working tree to LF on the way out — which is stricter than `autocrlf=input` and is the
  half that stops a Windows contributor's `autocrlf=true` from reintroducing CRLF locally.

  | | `autocrlf=input` (config) | `* text=auto eol=lf` (attribute) |
  |---|---|---|
  | stored form | LF | LF |
  | working tree on Windows | as authored | **LF, enforced** |
  | travels with the repo | **no** | **yes** |
  | overridden by a contributor's config | n/a | no — attributes win |

  It is close to a no-op on today's tree: every tracked text file is already LF, so there
  is nothing to renormalise. What it buys is the upgrade of D4's premise from **observed**
  ("`git grep` finds no CR today") to **enforced**.

  **⚠ OWNER DECISION NEEDED — this repo-root `*` attribute is not in the requirements, and
  its stated benefit no longer exists.** Surfaced rather than cut, because it sits under a
  heading that says "owner decision, taken" and part of that heading demonstrably *is* one.
  What was directed: `input` semantics, and a **host-scoped** `<base-path>/** text eol=lf`
  entry (b-plan FR4a bullet 4, AC3a-attr). `text=auto` appears nowhere in `b-`. The
  repo-wide `*` attribute on CwF's own root is an addition elected in the design.

  Trace its benefit after this revision and it is gone: the premise it enforces (D4's "the
  corpus is not mixed") supported the `:crlf` rejection, which is now settled independently
  and prohibited outright in Constraints; FR1/FR4a make the reader accept all three
  terminators; D15a makes the writers emit LF regardless. A contributor committing genuine
  CRLF would be read correctly and normalised on the next write.

  It is not free, and this design records the cost itself: under `* text=auto` a committed
  CRLF fixture is normalised away, which is the second reason D7's fixtures must be
  generated. **The task's own change acquires a constraint from a policy file the task does
  not need.**

  Recommendation: **drop it from this task**, keep the host-scoped inventory row (the
  actual directive), and take the repo-root policy as a one-line change of its own that
  reviews better without a fence rewrite attached. Reversible either way — say the word and
  it stays.
- **Shipping it into a host repository: scoped to the configured task-doc path, and
  applied through the existing artefact mechanism.** The superseded form of this bullet
  concluded "detect and advise, never write". The owner directed otherwise — inside the
  git root, the task-doc path is declared to git — so what survives from the superseded
  reasoning is the *scoping*, which was its strongest part and which the directive already
  agrees with.
  - **Still not `*.md text eol=lf` at the host root.** Three reasons, any one sufficient,
    and none of them touched by the reversal. (a) The root `.gitattributes` is the **host
    project's** policy surface; `*.md` reaches their README and every doc CwF never
    touches. (b) It can trigger a **renormalisation event**: a repository with committed
    CRLF markdown and `autocrlf=false` gets every markdown file rewritten on next touch —
    whole-file diffs, damaged blame, conflicts in open PRs, caused by installing a
    workflow tool. (c) The entry CwF needs is about **CwF's own tree**, so a repo-wide
    pattern claims authority the requirement never asked for.
  - **The entry is therefore `<base-path>/** text eol=lf`**, with `<base-path>` read from
    `directory-structure.base-path` — the same configured value the writers normalise, so
    tool and git name one path rather than two. A consumer whose base path is `docs/tasks`
    gets the declaration on `docs/tasks`, not on `implementation-guide` and not on `*.md`.
  - **The base-path value is screened by the existing validator, not a new one.**
    `security-review-changeset:1500-1524` already derives from this key behind an
    allowlist (`\A[A-Za-z0-9._/-]+\z`) plus an eight-clause rejection ladder — `.`, leading
    `./`, trailing `/`, `//`, `..`, absolute, and `.cwf`-rooted — each naming its reason.
    That ladder is what stops a `base-path` carrying a newline or an `[attr]` line from
    injecting arbitrary directives into a file **git reads as control**. A second copy of a
    security validator is FR1's own defect one layer up, so this design **shares** it: the
    derivation moves to a named point both callers use. Which module hosts it is an
    implementation choice; that there is exactly one is not.
  - **Applied as a `cwf-apply-artefacts` inventory row, strategy `line-additive`.** The
    precedent is close: `gitignore-entries` (`cwf-apply-artefacts:82-83`) is CwF-managed
    lines merged into a host-root dotfile, against an install-manifest baseline, through
    the tool's existing diff-and-prompt path. Reusing it answers *who writes it and when*
    with the same answer as every other host-root artefact, and inherits the
    newline-injection guard at `:309-314` — a genuine second layer over the base-path
    ladder — plus the redaction and confirmation handling a bespoke writer would re-derive.
  - **`line-additive` IS a bare append, and `.gitattributes` is not `.gitignore`. This is
    the sharp edge of reusing it, and an earlier form of this decision denied it existed.**
    That form said "merging is unsafe as a bare append, which is why it is not one" — and
    then adopted a strategy that is one. `apply_line_additive:339-342` computes
    `$current . join('', map { "$_\n" } @to_add)`: an append to end of file, with
    exact-string `%seen` dedupe.

    For `.gitignore`, appending is order-insensitive in practice. **For `.gitattributes`
    it is not**: the file is last-match-wins, so an appended entry does not co-exist with a
    host rule covering the same paths — it **beats** it.

  - **Winning is the intended effect. Owner decision, taken.** An earlier form of this
    decision treated last-match-wins as a hazard and proposed refusing to add the entry
    when an existing attribute already resolved `text`/`eol` under `<base-path>`. That is
    **rejected**: the entry exists in order to have an effect, and an entry that yields to
    whatever the host declared would be a no-op dressed as a policy. Appending last is
    what makes the declaration authoritative for CwF's own tree, which is the point of
    declaring it.

    The blast radius is what keeps this proportionate, and it is why reason (a) above
    still stands: the entry names `<base-path>/**` and nothing else, so it can only
    override a host rule **about CwF's own task-doc tree** — a tree CwF creates, writes and
    is being made authoritative over by FR4a in the same breath. It asserts nothing about
    the host's README, their source, or any path CwF does not author. Reason (b)'s
    renormalisation concern was about `*.md` reaching a whole repository; scoped to the
    task-doc path it reaches files that are LF by construction anyway.
  - **The re-append behaviour follows from the same decision.** `%seen` is exact-string, so
    a host that edits CwF's line gets CwF's original re-appended on the next run, winning
    again. Under a refuse-on-conflict rule that would have been an unterminating loop; under
    this decision it is the mechanism working — `cwf-apply-artefacts` restores the declared
    state, and its existing diff-and-prompt path is where a host sees it happening and can
    decline.
  - **The acceptance asserts the *effective* attribute, not the surviving text** — kept
    even though the entry is now meant to win, because it is the only assertion that says
    anything. A checkbox reading "the host's `*.md -text` line is still present" passes
    **unconditionally**: `apply_line_additive` never removes a line, so it would pass
    against a no-op, against a correct entry, and against a wrong one alike. The assertion
    is `git check-attr text eol -- <base-path>/x.md` on a fixture carrying a conflicting
    host rule, before and after, expecting the CwF entry to **win** — which under this
    decision is the property being bought, and under the superseded one would have been
    the failure.
  - **Where `<base-path>` is interpolated must be stated, because it crosses a trust
    boundary.** `lines` is manifest data (`$src->{artefacts}`), which the apply path treats
    as trusted-by-position; `<base-path>` comes from host-editable `cwf-project.json`. The
    derivation therefore runs **at apply time, through the shared ladder**, not baked into
    the manifest at generation time — otherwise a host config value inherits manifest
    trust without ever meeting the validator.
  - **`.gitattributes` must be added to `@ALLOWED_DEST_PREFIXES` (`:64-69`)**, which today
    holds `.cwf-rules/`, `.claude/rules/`, `CLAUDE.md` and `.gitignore`. That is a
    deliberate allowlist extension, not an incidental one, and it goes through the
    `docs/conventions/design-alignment.md` audit FR9 already invokes.
  - **This write is on the *preserving* side of D14's own partition.** It merges into a
    host-owned file. Naming the side is required by the Constraints' "a site that cannot
    tell is a design defect", and this is the naming.
  - **The fail-safe's consequence is the reverse of its source's, and is accepted
    knowingly.** In `security-review-changeset` an omitted derivation fails towards *more*
    review. Here, omitting the entry on a host with `core.autocrlf=true` means checkout
    re-introduces CRLF and every subsequent write re-smashes it — so FR4a's "one
    whole-file diff, once" becomes *recurring* for exactly the configuration that most
    needs the declaration. No entry still beats a wrong entry in a git control file, so the
    fail-safe direction is kept; what changes is that the cost is stated rather than
    inherited unexamined.
  - **Scope**: the installer's own behaviour remains **not** this task. What this task owns
    is the inventory row, the allowlist entry and the shared derivation; when and how the
    installer runs `cwf-apply-artefacts` is unchanged by it.
- **The declaration does not replace the writer, and neither replaces the reader.** Three
  distinct mechanisms, deliberately not collapsed:
  - the **reader** accepts LF, CRLF and lone CR — this is what makes CwF work at all on a
    host whose files are not LF, and it is unconditional;
  - the **writer** emits LF for files CwF authors — this is the owner's directive, and it
    is what makes the on-disk form predictable;
  - the **declaration** tells git the same thing for the configured path — this covers the
    one case the writer cannot reach, a file whose CRLF came from a user's editor and that
    CwF never subsequently writes.

  CwF is **installed into other people's repositories and reads their files**, under
  whatever policy — or absence of one — those repositories have. The CRLF and lone-CR read
  paths therefore remain live code exercised by generated fixtures, not legacy tolerated
  for one migration.
- **This is a second, independent reason D7's fixtures must be generated, not committed.**
  Under `* text=auto` a committed CRLF fixture is normalised to LF on the way in and back
  out again, so the byte property the fixture exists to pin is destroyed by the very
  policy above — unless each is marked `-text`, which is a second thing to keep in step.
  A generator writes the bytes at test time and is immune to every `autocrlf` and
  `.gitattributes` setting, which is exactly the property a line-ending fixture needs.
  Recorded here because the reason is git's, and D7's reason was the repo's lack of a
  `.gitattributes` — the two now point the same way for different causes.

### D15 — The normalising writers become atomic and checked, by reusing the contract the tree already has.
- **Decision**: `status_set` (`TaskState.pm:312-332`) and `_task_reference_set`
  (`:745-784`) write through the `atomic_write_text` contract —
  **same-directory temp file, checked `print`, checked `close`, `rename` into place**
  (`CWF::ArtefactHelpers:54-87`). This replaces the bare `open my $wfh, '>', $file_path`
  at `:327` and `:776`.
- **Why this is now required rather than optional.** Under FR4a the write is no longer an
  edit of one line; it re-emits **every line of the file**. The failure mode changes shape
  with it: `open '>'` truncates immediately, so a `print` or `close` failure after
  truncation leaves a partial or empty workflow file. Before FR4a that lost content nearly
  identical to what was on disk; after it, it loses the document.
- **The argument is already in this codebase, applied to one of the two writers.**
  `_task_reference_set:776-782` checks both returns, with the reason in a comment beside
  it: *"`open '>'` truncates immediately, so an unchecked write can leave a truncated or
  empty wf file while this sub still returns success. It is the one path in this mechanism
  where failure destroys the artefact rather than widening the window; everything else
  here fails wide."* `status_set:327-329` — the sibling, in the same module, on the same
  file type — discards both. This design does not introduce a rule; it finishes applying
  one, which is why it is a small change rather than a new posture.
- **`atomic_write_text` takes BYTES, and this design must encode. Stated because omitting
  it corrupts real files silently.** The helper does `binmode($tmp, ':raw')`
  (`ArtefactHelpers.pm:71`) and both existing callers encode first —
  `Backlog.pm:380` (`encode('UTF-8', …)`) and `plan-mechanical-check:144`
  (`Encode::encode('UTF-8', …)`). `status_set`'s `@lines` arrive from a plain `open`,
  which D5 measures as the ambient **lax `:utf8`** — decoded characters. Printing a
  decoded string to a `:raw` handle writes each U+0080–U+00FF codepoint as **one byte**,
  producing invalid UTF-8 **with no warning**; only codepoints above U+00FF raise `Wide
  character in print`. So the failure is silent exactly where it is most likely: a `±`
  (U+00B1) or an en-dash's neighbours on an otherwise-ASCII line, which occur in tracked
  workflow files today.

  **Measured**, `"caf\x{e9} \x{b1}\n"` written to a `:raw` handle and read back:

  | | bytes | valid UTF-8? |
  |---|---|---|
  | decoded string → `:raw` | `63 61 66 **e9** 20 **b1** 0a` (7) | **NO** — `UTF-8 "\xE9" does not map to Unicode` |
  | `encode('UTF-8', …)` → `:raw` | `63 61 66 **c3 a9** 20 **c2 b1** 0a` (9) | yes |

  This is not a subtlety about which codepoints are "valid": it is Latin-1 being written
  where UTF-8 is expected. U+00E9 needs two bytes in UTF-8; emitting the codepoint as one
  produces a lead byte with no continuation. The reason it is *silent* in this band and
  loud above it is that above U+00FF the codepoint no longer fits in a byte, so Perl warns
  `Wide character in print` — which is exactly the wrong way round for finding it.

  **Therefore the write is `atomic_write_text($path, encode('UTF-8', $text), …)`**, and
  AC3's non-ASCII round trip is asserted on a **workflow-file** fixture, not only on the
  parser's own fixtures. This is the conversion boundary the Constraints' "neither side
  converts" sentence used to deny existed; that sentence is amended below.
- **The symlink outcome changes, and it is a change rather than a defence.** An earlier
  form of this bullet claimed `rename` "closes the symlink question". That overreaches.
  `rename` replaces the **named entry**, so a symlinked target is destroyed and replaced
  by a regular file — the link's target is left untouched. Against a hostile link that is
  safer than today's write-through; against a legitimate one it silently discards the
  user's link. Either way it is a different outcome, not a guarded one.

  **The in-tree precedent reached the opposite conclusion and is adopted**:
  `backlog-manager:455-460` refuses outright — `die_user("refusing symlink at $path") if
  -l $path` — with the comment *"atomic_write_text would otherwise rename through"* and
  the residual TOCTOU window recorded as pending `O_NOFOLLOW` in the helper. The two
  writers take the same `-l` refusal, with the same residual stated rather than implied.
  A design that had claimed the question closed would have removed the one signal a
  reviewer needs to see that it is not.
- **Non-goal: a general write-path refactor.** Only the two writers FR4a binds change;
  `atomic_write_text`'s existing callers are untouched.
- **Mode is read, not defaulted, and a failed read aborts.** `atomic_write_text`'s
  `mode => 0644` default is **wider than a workflow file under this project's `umask
  0077`**, which is 0600 — so falling back to it is a silent permission widening, against
  the Constraints' own "no recorded permission is widened". The target's mode is taken by
  `stat` **before** the write and passed explicitly; if that `stat` fails the write aborts
  rather than proceeding on the default. `stat` follows symlinks, which is a second reason
  the `-l` refusal above comes first: without it the mode copied onto the replacement
  would be the link *target's*, not the entry's.
- **Trade-off, stated.** `rename` needs write permission on the *directory*, not just the
  file, and it breaks a hard link rather than writing through it. Neither applies to
  workflow files, which live in a task directory CwF created and are not hard-linked; the
  cost is recorded so a future caller with different constraints does not inherit the
  choice unexamined.

### D15a — The normalisation is a text transform on the writer's own input, before parsing. Not a line model, and not `fence_map`'s business.
- **Decision**: the two normalising writers **slurp, apply `s/\R/\n/g` to the text, and
  parse the result**. The transform is `\R` → `\n` over the whole blob, applied once, at
  the top of the writer path. `fence_map`'s contract, the input contract's two line
  producers, and every shared reader are untouched.
- **This decision was missing, and its absence made a requirement unsatisfiable.** D14
  stated the policy and D15 stated the durability, and nothing named the code that rewrites
  the terminators. Worse, the gap was not neutral: FR4a requires reads to **accept lone
  CR** and AC3a requires a lone-CR fixture to come back uniformly LF — but the Interface
  Design declares lone CR *out of domain*, and the input contract says lines come from
  `readline` or `split /^/`, **neither of which breaks on CR**. A CR-only workflow file is
  therefore one line to the writer, its interior `\r` survive, and the uniformly-LF
  checkbox cannot pass. An implementer following the design would have had to fail the
  requirement, or vice versa.
- **Why a blob transform rather than a CR-aware split.** Adding a third line producer
  would contradict the input contract and push CR-awareness into `fence_map`'s domain,
  where D8 deliberately keeps it out. A blob transform has no line model at all: it runs
  **before** anything splits, so by the time `find_field_line` sees the text, a lone-CR
  file has already become an ordinary LF file with *n* lines and its `**Status**:` line is
  findable. `fence_map` continues to treat `\r` as an ordinary character, correctly,
  because on this path it never meets one. b-plan FR4a named `s/\R/\n/g` as the mechanism;
  this decision is where that lands in the code.
- **Order is load-bearing**: transform → parse → modify → encode → atomic write. Parsing
  first and normalising after would leave the writer choosing terminators per line, which
  is the mixed-terminator defect FR4a exists to close.
- **`\R` matches `\r\n` before `\r`** (it is `(?>\x0D\x0A|\v)`), so a CRLF file yields one
  `\n` per line and not two. This is the property the whole transform rests on and it is
  the documented behaviour of the construct, not an ordering this design imposes.
- **The transform does not add a missing final terminator** — it rewrites the terminators
  present. A file ending without one still ends without one, per the Constraints.
- **`fence_unclosed`'s read is on this path and normalises too**, so the fence question is
  asked about the same bytes the write will produce. Asking it of the un-normalised text
  would let a CRLF file's answer differ from its own post-write state.

### D15b — The idempotent early return is a normalisation hole, and it is closed explicitly.
- **Decision**: `status_set`'s `return 0 if $current eq $new_status` (`TaskState.pm:323`)
  additionally writes when the on-disk terminators are not already LF.
- **Why this is not left to the implementer.** As it stands the early return fires
  *before* any write, so a CRLF workflow file whose status is already `Finished` is never
  normalised — no matter how many times it is set. FR4a's "every CwF-authored file is LF
  on disk" would then hold only for files that happen to change status, which is not what
  it says. AC3a tests read-modify-**write**, so the case is structurally invisible to it:
  **both readings pass the acceptance criteria**, which is exactly when a design must
  choose rather than describe.
- **The chosen shape**: the branch stays idempotent *in content* — it still never rewrites
  the status line — but is no longer idempotent in *bytes* when the file is not LF. One
  normalising write, then the early return holds forever after.
- **The alternative, and why not**: declare FR4a's guarantee "eventual" — files converge as
  they are touched. Cheaper, and honest if stated, but it makes the invariant untestable
  and leaves a class of file permanently un-normalised for no reason a user could predict.
- **AC3a gains the fixture that distinguishes them**: a CRLF workflow file set to the
  status it already has, asserted LF afterwards.

### D16 — The writers' partition is a content guard. Naming it correctly is the decision.
- **Decision**: state, in the contract and in the code's own comment, that these writers
  are confined by **what the target contains**, not by where it lives — and accept that.
- **The superseded claim, and why it was wrong.** An earlier form of this design (and of
  b-plan FR4a) asserted the partition was structural: writers "only reachable from workflow
  files", with "no path to canonicalise, no `..` or symlink boundary to defend". That is
  false. `cwf-set-status` (`:11-20`) checks `@ARGV == 2` and passes both straight to
  `status_set`; `status_set` performs no path check at all and proceeds on finding a
  `**Status**:` line (`:322`). The recorded helper behaviour is that such a path resolves
  against the caller's cwd, which is an observed failure mode, not a hypothetical.
- **Owner position: accepted, because the content guard is the only definition CwF has.**
  A file carrying a `**Status**:` line *is* a workflow file by CwF's own reckoning; there
  is no registry to consult and inventing one would be the path-classification mechanism
  five reviewers already removed from this task. What changes is that the claim is now
  accurate, so the next reader does not build on a guarantee that was never there.
- **The residual risk is bounded by D15, not by this decision.** A mistargeted write still
  rewrites the terminators of whatever it hit — but it is all-or-nothing, it reports
  failure, and it does not follow a symlink. That is the mitigation; the partition is not.
- **Rejected: a workflow-file path allowlist at the writer.**
  `CWF::ArtefactHelpers::validate_write_path_allowlist` (`:93-106`) exists and is the
  obvious candidate. It refuses absolute paths, which is exactly what the recorded
  guidance tells callers of `cwf-set-status` to pass, so adopting it would break the
  documented invocation. Making it work would mean a second, path-shaped resolution of
  "which tree is this task in" alongside `TaskPath::find_base_dir` — two answers to one
  question, which is the defect class this whole task exists to remove.

### Technology Stack
Not applicable — no frontend, backend or database. Perl core only, in the existing
`.cwf/lib` and `.cwf/scripts` layout.

## System Design

### Component Overview
- **`CWF::MarkdownParser::fence_map`** — the single fence rule. Lines in, per-line
  boolean state plus an unclosed flag out. Knows nothing about sections, fields, files
  or CwF.
- **`CWF::MarkdownParser::fence_unclosed`** — error-path diagnostic, **exported** (D6,
  settled), three-valued. Exists so D6 needs no signature change. (An earlier line here
  said "unexported", contradicting D6's settled decision two sections above; corrected,
  and named as corrected so the stale form is not restored from this section.)
- **`CWF::MarkdownParser::has_section` / `find_field_line`** — unchanged signatures;
  their `/^```/` toggles are replaced by a `fence_map` lookup. Their handles are
  unchanged — D4 adds no layer. `find_field_line` continues to return `@all_lines`
  unmodified, so it round-trips byte-for-byte **relative to what it was handed** (on the
  writer path that is post-D15a text, which is the point). **`has_section` changes
  from an early-exit stream read to a whole-file slurp** — required by **D2's batch
  signature**, not by the rule. The correction matters: fence state at line *i* depends
  only on lines 0..*i*, so the rule is a forward scan and could stream; what cannot is a
  function that returns the whole state list at once, plus `$unclosed`, which
  `has_section` does not even consume. Recording it as a necessity of the rule would stop
  a later reader reconsidering D2's shape if the measurement comes back badly — the same
  disclosure this design already makes for `fence_unclosed` ("the file is slurped, so it
  is unsuitable for unbounded input"). It is called across whole rosters
  (`alignment-resolve`, `SectionRefs`), so this is where NFR1's budget is most likely
  spent. Accepted under R4-last: correctness wins, and NFR1 is advisory.
- **`CWF::Validate::SectionRefs::_blank_fenced_lines`** — keeps its name and its
  blanking behaviour; its body becomes a `fence_map` call plus the blank-or-keep choice.
  Its `:encoding(UTF-8)` slurp at `SectionRefs.pm:204` is **kept as it is** — the pin is
  deliberate and commented there — and the amended closing patterns are what fix its
  measured CRLF defect (D4).
- **`CWF::Backlog::_build_fence_map`** — removed; its call sites call `fence_map`.
- **`CWF::TaskState`** — six loops lose their toggle and gain an index lookup; their
  `chomp` is left alone (D4 records why it is half-correct on CRLF and why this task does
  not change it). `status_set` gains a third failure message. **The reader at `:312` keeps
  its posture; the writer at `:327` does not** — D15 replaces it with the encode +
  `atomic_write_text` route and D15a adds the `\R` → `\n` transform ahead of the parse.
  (An earlier form of this bullet read "**No handle changes**: the reader at `:312` and
  the writer at `:327` keep their current posture", which was true under the superseded
  preservation contract and is the opposite of FR4a. NFR4's non-regression clause still
  binds — no defence is removed — but it is satisfied by D15's strictly stronger write,
  not by leaving the handle alone.)
- **`.cwf/docs/reference/cwf-markdown-reader.md`** — edited: the roster section (D11).
- **Comparison driver and fixtures** — the driver lives in scratch and is not shipped;
  fixtures come from a **generator**, not a committed `t/fixtures/` tree (D7, D14). This
  bullet previously said the opposite — "the fixture directory is committed and shared
  with the test suite" — which D7 had already replaced. Two statements of one decision, in
  a plan whose own FR1 is about not leaving a second reachable statement of a rule; the
  stale one is corrected rather than left for the implementer to choose between.
- **`t/lib/CWFTest/Fixtures.pm`** — extended, not mirrored: the generator
  (`create_fence_fixtures`) joins the existing shared test-helper module, whose header
  states its own delegate-don't-mirror principle. Naming the home in the design rather
  than leaving it to the implementer, since a sibling module would be a second helper of
  the same kind.

### Data Flow
0. **Writer path only** (D15a): the writer slurps the file and applies `s/\R/\n/g` to the
   text before anything else looks at it. Read-only callers skip this step entirely, which
   is what keeps normalisation write-triggered (AC3a-ro).
1. A caller reads a file into `@lines` — via `readline`, or via `split /^/` over a
   slurped string. **D4 changes no handle**: no layer is added, removed or altered
   anywhere. What changes at a string site is the *split*, which is not I/O.
2. `fence_map(\@lines)` returns `($state, $unclosed)` in one pass.
3. The caller walks its own lines, skipping index *i* when `$state->[$i]` is true, and
   applies its own section/field/heading logic to what is left.
4. A caller that writes back writes `@lines` — untouched by steps 2 and 3 — as
   `encode('UTF-8', join '', @lines)` through `atomic_write_text` (D15). Because step 0
   already normalised the text, every terminator in the result is `\n`. **This step
   previously read "written through the handle it already used, so the file's own endings
   survive"** — the superseded preservation contract, and the opposite of FR4a.

The change at most converged sites is the same:

```
-        if ($t =~ /^```/) { $in_code = !$in_code; next }
-        next if $in_code;
+        next if $fence->[$i];
```

Three site shapes, not one: index loops (substitution as above); value loops
(`_has_deferred_code_review`, `SectionRefs`) that gain a `for my $i (0 .. $#$lines)`;
and the sub-range loops of D12, which additionally change fence-parity semantics.

## Interface Design

### `fence_map(\@lines) → (\@state, $unclosed)` / `→ \@state` in scalar context
- **`@lines`**: any list of strings. One trailing `\R` is tolerated and ignored for
  matching, so a filehandle's lines and a `split /^/`'s lines are equally valid input —
  and under D4 those two are the *same* list for the same bytes. Never modified.
- **Callers produce that list one of two ways, and only two**: `readline` for a
  filehandle, `split /^/` for a string. A `split /\n/` line list is still *accepted* (the
  pattern tolerates a missing terminator), but no converged site produces one; that
  tolerance exists for unconverged callers, not as a second supported idiom.
- **Lone CR is out of domain.** `fence_map` treats `\r` as an ordinary character, and
  `split /^/` — like `readline` — does not break on it, so a CR-only file is one line to
  both and *n* lines to `cwf-markdown-reader`, which splits on `/\r\n|\n|\r/a`. That
  divergence is real, is unchanged by D4 (the split convergence does not close it, since
  neither model treats a lone CR as a terminator), and is pinned as an expected one in
  D8 with its own fixture — not left to be discovered as a conformance failure.
- **`@state`**: same length as `@lines`, index-aligned. True when line *i* is inside a
  fenced block, delimiters included.
- **`$unclosed`**: 1 when a fence was open at end of input, else 0.
- **Guarantees**: pure; index-preserving; ASCII-only matching, so the result is the same
  for byte and decoded input; no cache; no I/O; no exceptions.
- **Empty input**: empty state list, `$unclosed = 0`.
- **Void context is the third case, and it is named.** `wantarray` returns three values,
  not two: true, false, and `undef` in void context. A context-branching return that
  documents only two leaves the third to whatever the `if`/`else` happens to do. Calling
  `fence_map` in void context is meaningless — it is pure, so it has no effect to want —
  and the contract says so explicitly rather than leaving it to be discovered. The
  documented API and its tests cover all three.

### `fence_unclosed($file_path) → 1 | 0 | undef` (scalar) / `(1|0)` | `(undef, $reason)` (list)
- 1 when the file has a fence open at EOF; 0 when it does not; **`undef` when the file
  cannot be opened** — a distinct answer, because the sole caller reaches this on a
  failure it has not yet explained.
- **The return shape is `wantarray ? (undef, "$!") : undef`, and this settles a
  three-way contradiction the previous revision carried.** The header said
  `→ 1 | 0 | undef`; one bullet mandated a bare `return;`; the Validation checklist
  demanded "its errno". A bare `return;` has **no slot for a reason**, so at most two of
  those three could hold.

  **The obvious repair is a trap, and is rejected explicitly.** `return (undef, $!)`
  yields `$!` — a *truthy string* — in the scalar context the sole call site
  (`TaskState.pm:322`) uses, so "cannot read the file" would report as "the fence is
  open": the precise conflation this function exists to prevent, introduced by the fix
  for it.

  The chosen shape keeps scalar `undef` (call site unaffected) and puts the reason in the
  second element for a list-context caller that wants it. It is also **not** `return
  undef`, which is the one-element list `(undef)` and therefore *true* in list context —
  the `subroutines.md` trap the earlier bullet correctly named, and which the chosen shape
  still avoids because the list form has two elements and its first is the answer.
  Header, this bullet and the Validation checkbox now state one shape.
- **Open posture: a plain `open`, matching `has_section` and `find_field_line`.** An
  earlier draft asked for `O_NOFOLLOW`. Two things are wrong with that. It is
  unreachable as specified — Perl's `open` follows symlinks and no layer changes that;
  every site in this tree holding the property uses `sysopen` + `Fcntl`
  (`Common.pm:448`, `security-review-classify:284`, `cwf-manage:276`). And it would buy
  nothing where it sits: this is the *third* read of a path `find_field_line` has already
  opened plainly and `status_set` is about to open for writing, so guarding it closes no
  window while making one of three sibling functions behave differently for a reason the
  module cannot explain locally. If `O_NOFOLLOW` is wanted it belongs on all three reads,
  and that is a different task. The file is slurped, so it is unsuitable for unbounded
  input; it writes nothing and returns only a scalar.
- **Why it re-reads rather than using the caller's lines**: on the failure path the
  caller has none. `find_field_line` returns `()` for *both* an unopenable file and a
  missing field (`MarkdownParser.pm:55` and the fall-through), so `status_set`'s `@lines`
  is empty at `TaskState.pm:322`. That conflated empty return is precisely what this
  function disambiguates; using "the lines in hand" would require changing
  `find_field_line`'s return shape, which D6 exists to avoid.
- **Exported, and settled here.** An earlier form of D6 decided "not exported" and this
  section then pointed at `d-implementation-plan.md` for the reversal — leaving `c-`
  contradicting itself on its own contract, with D6's argument for the unexported form
  still standing beneath a note saying it had been overturned. A phase file **is** the
  interface (`.cwf/docs/abstractions/wf-phase.md`): it must be resumable and reviewable
  from itself alone, so a design cannot decide something in the next phase's file. The
  reversal's argument is the better one and is adopted here: `CWF::TaskState` calling
  `CWF::MarkdownParser::fence_unclosed` makes the function public **by construction**,
  whether or not `@EXPORT_OK` names it. The fully-qualified spelling at the call site is
  retained as a naming choice — it marks the single-call-site status — but it is not an
  access control and is no longer presented as one.
- **This changes its dead-code disposition, which is recorded rather than left implicit.**
  An exported function with one internal caller is a category-6 published-surface
  commitment under
  [Plan-time heuristics](../../.cwf/docs/dead-code-audit.md#plan-time-heuristics)
  ("Public API without internal use"), which is a *different* justification from the
  single-call-site
  exception D6 originally argued. The commitment is accepted deliberately: the alternative
  is a private cross-module call, which is the worse of the two.
- **The unopenable case carries its errno.** Returning a bare `undef` for "cannot read"
  discards `$!` on precisely the failure this function exists to explain — so the improved
  `status_set` message could still not separate "no such file" from "permission denied"
  from a directory. `$!` is a libc string, **not** model-written markdown from the artefact
  under review, so D6's no-echo rule does not reach it: that rule exists to keep untrusted
  file content out of a diagnostic, and an errno is neither untrusted nor content. The
  function therefore returns the reason alongside the boolean, and `status_set`'s message
  names it.
- **The read handle states its intent: `<:raw`.** The "plain `open`, matching
  `has_section` and `find_field_line`" posture was reasoned from D4's byte-identity
  contract — but that contract binds those two because they *round-trip*. `fence_unclosed`
  round-trips nothing; it returns a scalar. What a plain `open` actually gives it is the
  ambient lax `:utf8` from `PERL5OPT=-CDSLA` that D5 measures, including its
  malformed-sequence warning, on a diagnostic path where that warning is noise. Since D5
  establishes that the rule gives the same answer for bytes and characters, `:raw` states
  the intent exactly. It is **not** caught by D4's prohibitions: it is neither a
  line-ending layer nor a change to an existing handle — this handle is new in this task.

### Data Models
None. The only structure is an arrayref of booleans parallel to the input.

## Site Disposition

| Site | Rule today | Outcome |
|------|-----------|---------|
| `CWF::MarkdownParser::has_section` | naive | converged (stream → slurp) |
| `CWF::MarkdownParser::find_field_line` | naive | converged |
| `CWF::Backlog::_build_fence_map` | naive (own variant) | deleted; callers use `fence_map` |
| `CWF::TaskState::_task_reference_key_scan` | naive | converged |
| `CWF::TaskState::_task_reference_insert_point` | naive | converged |
| `CWF::TaskState::_has_deferred_code_review` | naive | converged — **fails narrow**, see D10 |
| `CWF::TaskState::_collect_review_states` (×3 loops) | naive | converged, one map (D12) |
| `CWF::Validate::SectionRefs::_blank_fenced_lines` | **correct** | converged (becomes the caller of what it donated) |
| `CWF::Common::md_section` | delegates to the reader | **unchanged** — already satisfies FR5 by delegation; in-process availability does not change it, because its correctness comes from using the same rule the citation *fetch* uses, and a subprocess boundary is what guarantees that |
| `cwf-markdown-reader::parse_headings` | **correct** | **unchanged** — portability (D8); also the conformance oracle |
| `security-review-classify:192-214` | length-only | **unchanged** — verifier at a trust boundary |
| `security-review-changeset::read_verdicts` | naive | **unchanged** — separate entry (D9) |
| `CWF::ContextInheritance::Core::extract_headers` | none | **owner decision** — see below |
| `CWF::ContextInheritance::Core::calculate_boundaries` | none | **owner decision** |
| `context-inheritance-v2.0` / `-v2.1` script copies | none | **owner decision** |

Every unchanged row's reason lives in the D11 roster, not in four separate annotations.

### Line-model disposition (D4's second half)

Separate from the fence-rule convergence above, because it partitions on a different
question: *is this a text-file line model, or is it output parsing?* The owner has
authorised the rewrite; the discriminator is what keeps it from spreading.

**A conversion is a split *and* its reassembly.** Three of these sites rejoin, and the
rejoin is where the damage is — reviewers found two independently, and both were verified
in source. Presenting the change as a one-token substitution is what would have shipped
them:

| Site | Splits | Rejoins | Outcome |
|---|---|---|---|
| `Validate/SectionRefs.pm:226` | `/\n/, -1` | no | → `split /^/` — the donor; carries the measured CRLF defect. **Measured** by axis 2 |
| `backlog-manager:334` | `/\n/, -1` then `map "$_\n"` | via the `map` | → `split /^/`, `map` deleted. **Not a no-op removal**: the `map` also *appends* a terminator the final line may not have had, so the conversion must preserve the "body ends in a newline" property explicitly. **Measured** by axis 4 |
| `Validate/PerlConventions.pm:350` | `/\n/, -1` | **`join "\n", @out` (`:364`)** | → `split /^/` **and** `join '', @out`, **and** the comment-blanking sentinel `$ln = ''` (`:361`) becomes `"\n"`. Left as-is the rejoin *deletes* blanked lines and shifts every subsequent line number — in the validator whose entire output is `line N`. **Measured** by axis 5 |
| `cwf-apply-artefacts:600` | `/\n/, -1` | **`join "\n"` ×3 (`:614`, `:616`, `:617`) plus `.= "\n"` (`:615`)** | → `split /^/` **and** `join ''` throughout, with the manual terminator bookkeeping removed. Left as-is it doubles every newline **in a file it writes back to the user's `CLAUDE.md`**. **Measured** by axis 5 |
| `Validate/TemplateRefs.pm:74` | `/\n/, -1` | no | → `split /^/` — scan-only with a `$lineno` counter; the retained terminator cannot affect `$TOKEN`. Converted for one-model consistency, not to fix anything. **Measured** by axis 5 |
| `security-review-classify:199` | `/\n/, -1` | no | **unchanged — dropped from the rewrite.** See below |
| `TaskContextInference.pm:320` | `/\n/` | — | **unchanged** — parses `git worktree list` output |
| `security-review-changeset:1574` | `/\n/` | — | **unchanged** — parses command output |
| `plan-mechanical-check:388` | `/\n/` | — | **unchanged** — parses command output |
| `docs/skills/security-review.md:381` | `/\n/` | — | **unchanged** — documentation example over `qx{git ls-files}` |

**`security-review-classify:199` is dropped from the conversion**, on two reviewers'
recommendation and for a reason that also sharpens the discriminator. Its patterns
(`` /^\s*(`{3,})\s*$/ ``) are `$`-anchored with `\s*`, so they already tolerate a retained
terminator and the conversion would be behaviour-neutral — which is exactly the argument
against making it: it is the verdict verifier at a trust boundary, D9 already prohibits
converging its fence rule, and editing it costs a hash refresh plus a re-review of a
security-critical parser to buy nothing. It classifies and discards; it neither preserves
bytes nor reports positions, so it has no line-model obligation to meet.

**The discriminator, stated as a rule rather than left to per-site judgement.** An earlier
form of this rule asked only *"is the input the contents of a file?"*, and that is what put
`security-review-classify` on the wrong side — its input is a captured report, which is
file contents, yet it has no line-model obligation whatever. The question is not where the
text came from but **what the code owes it**:

> A split owes the file's line model when its output is **written back**, or when
> **positions in it are reported** (`line N`). Those must preserve terminators, and both
> the split and its reassembly are part of the conversion.
>
> A split owes nothing when it **classifies and discards** — extracting a token, deciding
> a boolean, matching a pattern — because no terminator survives into the answer.

By that test: `SectionRefs`, `PerlConventions` and `TemplateRefs` report positions;
`backlog-manager` and `cwf-apply-artefacts` write back; `security-review-classify` and the
three command-output sites do neither. The command-output sites are additionally governed
by the `-z` convention in `docs/conventions/git-path-output.md`, which is the reason they
would be wrong to convert even if they did rejoin.

`backlog-manager:334` is the worked example of the owing kind, and its `map "$_\n"` is the
diagnostic to look for: **code that re-adds what it just removed is a line model fighting
itself.** `PerlConventions`' `join "\n"` over `''`-blanked lines is the same tell in the
harder-to-see direction — it does not re-add a terminator, it silently relies on the split
having removed one.

**Owner decision — taken here as `split`, with the reversal window named.** Carried
unresolved through `a-` and `b-`; resolving it in the design rather than passing it to
implementation, because `d-` has to enumerate an edit set and cannot do that against an
open question.

The four context-inheritance sites have *no* fence awareness rather than a wrong rule, so
converging them is a larger behaviour change of a different kind; their two script copies
are a duplication defect in their own right; and folding them in roughly doubles D7's
delta surface for a class of change its axes were not designed around. **Three independent
reviews have now recommended the split**, and nothing in this design depends on the answer
— they would be four more callers of the same `fence_map`, addable later without revisiting
a decision made here.

**Decided: split to a follow-up entry**, leaving this task "one rule, one map, the
wrong-rule sites converge". This is a recommendation adopted, not an owner instruction
received, so it is reversible at plan review; reversing it widens `d-`'s edit set and D7's
axes and does not change any decision D1–D16. If it is to be reversed, the cheapest moment
is before `d-` is written.

## Silently-Degrading Consumers (b-plan FR7)

Enumerated here so the requirement has a design home rather than dissolving into D7's
axes. For each: what it does on a failed query, and whether this design changes it.

| Consumer | Degrades to | Disposition |
|---|---|---|
| `alignment-resolve:229-244` | pushes the doc onto `@skipped`; a convention doc silently leaves the review set | measured by axis 2; the readability probe / `has_section` split is preserved, so `dropped` stays distinct from `skipped`. **Gap now CLOSED, by calling `fence_unclosed` rather than by widening `has_section`.** The earlier revision recorded this as a deliberate non-adoption — the site has an error channel, the in-tree precedent (`SectionRefs.pm:100-103`) routes `$unclosed` into `@UNSCANNED`, and this design computed `$unclosed` here and discarded it. That non-adoption cannot stand beside an *exported* `fence_unclosed`: the two positions together say the unclosed signal is worth a published surface and simultaneously not worth using at the one site that has somewhere to put it. `fence_unclosed` is exactly the function that supplies the signal **without** touching `has_section`'s contract, which is what D6 was protecting. Cost: one extra read, on the failure path only |
| `CWF::Validate::Consistency.pm:148` | `Unknown` | measured by axis 1 |
| `CWF::TaskState::status_get` → `CWF::StatusAggregator::Core:54` | `Unknown` → **0%**, and the STDERR warning is suppressed for `Unknown` — a number that reads as an answer | measured by axis 1. **Not fixed here**: the unclosed-fence signal reaches `status_set` (the write path, D6) but not the aggregate read path, which has no error channel to carry it. Recorded as a known, unclosed gap rather than left implicit; it is a display concern with its own fix, and widening `status_get`'s contract is out of scope |
| `review_complete` → the review anchor | a phase reads complete or incomplete | measured by axis 3; direction rules in D10 |
| `CWF::Backlog` entry enumeration | entries drop out of the parse | measured by axis 4 |

## Constraints
- Perl core modules only; `use utf8;`; `#!/usr/bin/env perl` with `PERL5OPT=-CDSLA`;
  `/a` on every pattern and `\z` anchors, never `$`.
- `find_field_line`'s `@all_lines` round-trips byte-identical **with respect to the text
  it was given** — a signature, not an implementation detail. The scan does not strip and
  no handle gains a layer, so the parser converts nothing. **The writer path does convert,
  before the parser sees anything** (D15a's `\R` → `\n`) and again on the way out (D15's
  `encode`). An earlier form of this constraint said the round trip holds "because
  **neither** side converts", which was true under the superseded preservation contract
  and is not true now; what holds is that the *parser* is not where conversion happens.
- Line indices are preserved across the scan; `SectionRefs` reports "line N" from them.
- Scratch paths come from `CWF::Common::scratch_dir` per
  `.cwf/docs/conventions/tmp-paths.md`, mode 0700; `use lib` names only the extracted
  baseline `lib`, and `.` is never on `@INC`.
- Every file added or edited under `.cwf/` — the reference doc included — has its
  `script-hashes.json` entry refreshed in the same commit. No hash is recomputed to
  silence a mismatch; no recorded permission is widened.
- Fence patterns stay line-anchored, and the bound is carried by **the negated character
  class plus the anchors** — `` [^`]* `` between `\A` and `\z`, with the repetition
  operands (`` `{3,} `` and `` [^`]* ``) matching **disjoint** character sets, so there is
  no ambiguous repetition and therefore nothing to backtrack over.

  **Measured on the donor patterns verbatim**, forced-failure input, 20 iterations:

  | input length | time | ratio |
  |---|---|---|
  | 1,000 | 0.0007 s | — |
  | 10,000 | 0.0067 s | 9.6× |
  | 100,000 | 0.0653 s | 9.7× |

  Linear. Catastrophic backtracking requires two repetition operators whose character sets
  **overlap**, so the engine can re-partition the same input many ways; here the operands
  are `` ` `` and `` [^`] ``, complementary by construction, so there is exactly one way to
  split any input and nothing to re-try.

  **This corrects an earlier form of this constraint that required "possessive quantifiers
  or an atomic group"** — a generic ReDoS recipe imported into b-plan AC2-redos without
  checking it against these patterns. It was unsatisfiable alongside D3, which mandates the
  donor body move verbatim with *two* changes and no others (`SectionRefs.pm:236-241`
  contains neither construct), and unnecessary on the measurement above: adding possessive
  constructs to a pattern with no ambiguous repetition changes matching semantics and buys
  nothing. AC2-redos's presence check is satisfied by naming *this* construction as the
  bound; its scaling assertion (1×/10×/100×, no worse than linear) is unaffected and
  remains the mechanical half — the table above is that assertion, run once at design time.
  A wall-clock ceiling is still rejected: it tests the machine, and fails under load, on
  slower CI and under coverage instrumentation with no defect present.
- Prohibitions restated in full because a pointer reads as permission: **do not** add a
  fence-strictness flag; **do not** converge `security-review-classify`; **do not**
  converge `cwf-markdown-reader`; **do not** fold in `read_verdicts` or the
  `status_percent` / `status_to_percent` divergence; **do not** land a
  `review_complete` 0 → 1 delta as an intended fix; **do not** add a PerlIO line-ending
  layer to any handle (D4 measured it corrupting the common case); **do not** change any
  existing handle's layers — `SectionRefs::_slurp`'s `:encoding(UTF-8)` pin is deliberate
  and stays; **do not** hand-roll a line-terminator alternation (`\r?\n?`, `\r\n|\n|\r`)
  in new code — `\R` is the construct; **do not** convert a command-output `split /\n/`
  to `split /^/` (see the line-model disposition: three named sites and one doc example
  stay as they are).
- **New text-splitting code uses `split /^/` or `readline`, and nothing else.** Stated as
  a positive rule because the prohibition above only covers conversion of existing sites,
  and a new `split /\n/` on file contents would rebuild the defect this task removes.
- **The write path changes, and this constraint is the amended form of one that said the
  opposite.** The superseded text read *"the write path keeps its current posture … this
  task neither adds nor removes atomicity or symlink handling there"*. It was written when
  the write was a one-line edit. Under FR4a it is a whole-file rewrite, and D15 therefore
  routes both writers through the `atomic_write_text` contract. The non-regression half of
  NFR4 still binds — no defence is *removed* — but "unchanged" is no longer the way to
  satisfy it, and leaving the old wording would have made the design contradict its own
  requirement. Recorded as an amendment rather than a silent replacement because a
  constraint that reverses is exactly the kind a later reader assumes was never revisited.
- **The `.gitattributes` entry is applied through `cwf-apply-artefacts`, never by a
  bespoke writer**, and its `base-path` value is screened by the **same** derivation as
  `security-review-changeset:1500-1524`, not a copy of it.
- **Normalisation does not manufacture a final terminator.** A file whose last line has no
  terminator keeps it that way; the writer rewrites the terminators that exist. Stated as a
  constraint because "every line ends `\n`" read literally would append one, which changes
  content the caller did not change.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — No; the design reduced the work to one function plus a dozen small edits.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition — **Yes again, at two.** The b-plan counted three because a lines-taking section facility was assumed; D2 removed it, leaving one function and its callers. D4's second half adds a second, genuinely separable concern: the line model, five conversions across four files, partitioned by its own discriminator and touching sites the fence work does not (`PerlConventions`, `cwf-apply-artefacts`, `backlog-manager`). Two concerns, not three — **kept together deliberately**, because splitting them would land the fence rule on the old split and re-create the exact CRLF defect D4 measured, then remove it again in a follow-up. The owner directed the line model be fixed once rather than reworked; sequencing it after the fence convergence would be reworking it.
- [x] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — Yes; unchanged, and inseparable from the change. D7 and D10 are the mitigation.
- [x] **Independence**: Can parts be worked on separately? If yes, consider decomposition — Yes, the context-inheritance sites, which is the open owner decision above.

Three signals now. Two are decisions already on the table (the context-inheritance split,
and the deliberate coupling argued above); the third, Risk, is inseparable from the change
and is what D7 and D10 exist to mitigate. No further decomposition proposed — but the
widening is recorded here rather than absorbed silently, because a scope change the owner
authorised is still a scope change the next phase must see.

## Validation
- [ ] Design review completed
- [ ] `fence_map`'s output matches `cwf-markdown-reader`'s classification over the bounded conformance domain (D8), with the frontmatter case asserted as expected divergence
- [ ] Every converged call site verified to preserve its own section/field semantics
- [ ] Byte-identity of `find_field_line`'s `@all_lines` verified across **plain LF**, CRLF, lone CR, BOM, no-final-newline and empty fixtures
- [ ] On-disk terminators after a workflow-file write are **uniformly LF** for LF, CRLF, lone-CR and mixed fixtures — this replaces an earlier checkbox asserting that terminators *never change*, which was the superseded preservation contract and now asserts the opposite of FR4a
- [ ] A CRLF `CLAUDE.md` fixture keeps its **host** line terminators through `cwf-apply-artefacts` (the negative control: normalisation has not leaked into the preserving writer). The marker and block lines CwF authors are LF today and stay LF — that defect is BACKLOG'd, deliberately out of scope, and **not** asserted here
- [ ] No handle's layers are changed by this task (D4); `SectionRefs::_slurp` keeps its `:encoding(UTF-8)` pin
- [ ] The `SectionRefs` CRLF defect measured in D4 is asserted fixed, not merely assumed closed
- [ ] The lone-CR and frontmatter divergences from the oracle are asserted as *expected*, with the adjudication rule D7 states
- [ ] The published contract — fence rule, CR/frontmatter positions, **list, scalar and void** context, byte/decoded invariance, `fence_unclosed`'s scalar-`undef` / list-`(undef, $reason)` shape — lives in `CWF::MarkdownParser`'s own **POD** (`DESCRIPTION` for the contract, `DIAGNOSTICS` for the failure distinctions), not in a `.cwf/docs/` page; any existing reference doc points at it rather than restating it, and the D11 roster is current
- [ ] The POD is **one contiguous block after `__END__`** — the module has none today, so this task creates its first; placing it at the end settles the interleaved-vs-consolidated question once instead of per-sub
- [ ] The module's existing top-of-file comment block is **triaged, not wholesale moved**: the *why* (why conflating the three states matters) stays a comment; only the caller-facing contract becomes POD
- [ ] **The POD parses** — a `Pod::Checker` gate (core, so it meets the core-only constraint) carried as one more D13 `PerlConventions` row rather than a new mechanism. Without it the single home for the published contract has nothing proving it renders
- [ ] Both normalising writers go through the `atomic_write_text` contract (D15): a simulated `print` **and** a simulated `close` failure each leave the target byte-identical and report failure rather than success
- [ ] **The write encodes** — a workflow-file fixture containing U+00B1 (and one containing a codepoint above U+00FF) round-trips byte-identical. Asserted explicitly because a decoded string on `atomic_write_text`'s `:raw` handle corrupts the U+0080–U+00FF range **with no warning**, and only the above-U+00FF case would surface as `Wide character in print`
- [ ] The target's existing mode survives the temp-plus-rename, taken by `stat` before the write; a failed `stat` **aborts** rather than falling back to `atomic_write_text`'s `0644`, which would widen a `0600` workflow file
- [ ] Both writers **refuse a symlinked target** (`-l`), matching `backlog-manager:455-460`, with the residual TOCTOU recorded rather than implied
- [ ] A **lone-CR** workflow fixture: `**Status**:` is found, the write succeeds, and the result is uniformly LF — the case that was unsatisfiable before D15a, since neither `readline` nor `split /^/` breaks on CR
- [ ] A **CRLF fixture set to the status it already holds** comes back LF — D15b's hole, invisible to a read-modify-write criterion
- [ ] A workflow file with **no final terminator** round-trips without gaining one
- [ ] The `.gitattributes` entry is produced by the shared `base-path` derivation — asserted by pointing the second caller at a `base-path` the ladder rejects (`..`, absolute, `.cwf`-rooted, disallowed characters) and observing **no entry**, not a repaired one
- [ ] `git check-attr text eol -- <base-path>/x.md` on a fixture whose `.gitattributes` already carries a conflicting `*.md -text` rule reports the **CwF entry winning** after the apply — the effective attribute, not the presence of a line, since `apply_line_additive` never removes one and a text-presence check therefore passes unconditionally
- [ ] `.gitattributes` appears in `@ALLOWED_DEST_PREFIXES` and the inventory row is registered — the allowlist extension is deliberate and reviewed, not incidental
- [ ] **Each of the five `split /^/` conversions is checked for a dependency on the trailing phantom field** that `split /\n/, -1` produced — a loop bound, a `$#`, or an index compared against a count from elsewhere — and the check is recorded **per site**
- [ ] **Each conversion's reassembly is converted with it**, recorded per site: `join "\n"` becomes `join ''`, and any blank-line sentinel (`push @out, ''`) becomes `"\n"`. Specifically `PerlConventions.pm:361,364` and `cwf-apply-artefacts:614-617`
- [ ] `backlog-manager`'s `map { "$_\n" }` is deleted **and** the "body ends in a newline" property it supplied is preserved explicitly — the deletion is not a no-op removal
- [ ] `security-review-classify:199`, the three command-output splits and the one doc example are confirmed **unchanged**, so the line-model rewrite is shown not to have spread past its discriminator
- [ ] `git grep 'split /\\n/'` over `.cwf/` returns only the sites the line-model disposition marks unchanged — and this grep is the D13 validator row's own test, not the enforcement
- [ ] The D13 `PerlConventions` row lands **after** the conversions and passes on the converted tree
- [ ] Axis 5 shows no change to any violation's `line N`, no byte difference in `cwf-apply-artefacts` output, and no change to any violation *set*
- [ ] The driver's extraction directory was created fresh (`mkdir` succeeded), is not a symlink, and has no group/other bits — asserted **before** `use lib`
- [ ] `_has_deferred_code_review` has a deterministic fixture asserting its verdict on a fenced vs live **heading** (not a `**State**:` line), independent of the corpus axis
- [ ] `review_complete` refuses to return 1 when `fence_map` reports `$unclosed` for the file it judges (D10's runtime guard)
- [ ] **Every delta that makes a previously-fenced line live is dispositioned** — the site or the emitting document is fixed. An explanation does not discharge one: D10 states it can never be an intended fix, so "explained" is not a terminal state for it (this replaces an earlier checkbox that asked only that no `review_complete` 0 → 1 delta remain *unexplained*, which weakened the prohibition into an explain-and-proceed gate)

## Plan Review — design (superseded run `d5d18edfd0d2`, retained as evidence)

Plan revision reviewed: `d5d18edfd0d2dba60921c41c175252a52171c065`

**Heading qualified and States stripped to prose deliberately**, per
`.cwf/docs/skills/plan-review.md` § "The section block in the plan file". The reports
remain under `plan-reviews/design/d5d18edfd0d2/`.

That run reviewed the design as it stood under the **preservation** contract, before the
owner reversed it. Its findings were applied and survive: `security-review-classify`
dropped from the rewrite, the `use lib` directory created fresh with the mkdir/`!-l`/mode
triad asserted before load, the phantom-field obligation widened from split to
split-*and*-reassembly with per-site rows, D10's table rebuilt with both directions, the
line model given a convention home and a validator row (D13), and `fence_unclosed`'s
export settled in `c-` rather than deferred.

## Plan Review — design

Plan revision reviewed: `46ffd0e108412ef8c184eb84fb91995ac8e1a577`
Run key: `46ffd0e10841`

**This run reviewed the reconciliation against the amended requirements** — D14 reversed
from preservation to normalisation, plus the new D15/D16. All five lenses returned
findings, and the run was unusually productive because most of what it found was in text
this revision had just written.

**Three findings were defects I introduced in this revision**, and each was a claim
asserted without checking the code it described:

- **D14 said "merging is unsafe as a bare append, which is why it is not one" — and then
  adopted a strategy that is one.** `apply_line_additive:339-342` appends. For
  `.gitignore` that is order-insensitive; for `.gitattributes`, which is last-match-wins,
  an appended entry does not co-exist with a host rule but **beats** it — reintroducing
  the renormalisation harm D14 refuses to risk with `*.md`. Resolved by refusing rather
  than overriding, and by replacing a checkbox that `apply_line_additive` satisfied
  *trivially* (it never removes a line) with an effective `git check-attr` assertion.
- **D15 routed decoded text through a bytes-only writer.** `atomic_write_text` is
  `binmode ':raw'` and both existing callers encode first. Printing decoded characters
  there writes U+0080–U+00FF as single bytes — invalid UTF-8, **no warning**; only
  above-U+00FF raises `Wide character in print`. So the corruption is silent precisely in
  the range that occurs in tracked workflow files.
- **A Constraint I added required possessive quantifiers or an atomic group**, which D3's
  verbatim port forbids and which the patterns do not need: `` `{3,} `` and `` [^`]* ``
  match disjoint sets between `\A` and `\z`, so there is no ambiguous repetition to
  defuse. The bound is the negated class plus the anchors, and naming that satisfies the
  requirement without a third change.

**One finding was a requirement the design made unsatisfiable.** FR4a requires reads to
accept lone CR and AC3a requires a lone-CR fixture to come back uniformly LF — but the
Interface Design declared lone CR out of domain and the input contract admits only
`readline` and `split /^/`, neither of which breaks on CR. An implementer had to fail one
document or the other. **D15a** resolves it without a third line producer: the writer
applies `s/\R/\n/g` to the *text*, before anything splits, so `fence_map`'s domain is
untouched and a CR-only file is an ordinary LF file by the time the parser sees it. The
b-plan had already named that mechanism; nothing said where it lived. **D15b** closes the
sibling hole — `status_set`'s idempotent early return skips normalisation entirely, and
both readings of the requirement passed the acceptance criteria as written.

**One finding corrected my reading of a documented boundary, which is the class I am most
prone to.** D7 called `scratch_dir`'s absent leaf-check "a real gap in a shared helper" and
proposed filing it. `.cwf/docs/conventions/tmp-paths.md:164-165` says the opposite in
terms: *"The leaf is intentionally left to the fail-closed write (no redundant leaf
check)."* Filing it would also have duplicated an existing Task 239 entry. Nothing is
filed. The **actual** deviation — putting code on `@INC` under a scratch root the same
convention calls "a place to keep a diff, not an executable" — is now named as a
deviation carrying a guard, with the worktree alternative that removes it recorded and
its blocking condition (`worktree.baseRef: head` at project scope) stated as an open item
for `d-`.

**Two positions could not both stand, and the review made that visible.** An *exported*
`fence_unclosed` alongside a recorded *non-adoption* at `alignment-resolve` said the
unclosed signal was worth a published surface and simultaneously not worth using at the
one site with somewhere to put it. `alignment-resolve` now calls it — which closes the
known gap **without** widening `has_section`'s contract, the thing D6 was actually
protecting.

**⚠ One item is put back to the owner rather than decided here**: the repo-root
`* text=auto eol=lf` on CwF's own tree. `text=auto` appears nowhere in `b-`; what was
directed is the host-scoped `<base-path>/**` entry. The premise the root attribute
enforces is no longer load-bearing after this revision, while its cost — forcing D7's
fixtures to be generated — is real and recorded by the design itself. Recommendation is to
drop it from this task and take it as a one-line change of its own. Flagged in D14 rather
than cut, because it sits under a heading that says "owner decision, taken" and part of
that heading genuinely is one.

**Mechanical check (step 0b)**: 1 finding, `path-advisory` on `t/fixtures/` — adjudicated
as correct-to-surface and not a defect: the design's own D7 replaced a committed
`t/fixtures/` tree with a generator, so the path is named in the record of a rejected
alternative rather than as a path this task creates.

### Security Review

**State**: findings

Summary: D14 rejects a bare append into the host's .gitattributes and then adopts cwf-apply-artefacts' line-additive strategy, which is a bare append — under last-match-wins CwF's entry silently overrides a host's own -text/binary rules for the task-doc tree (the renormalisation harm D14 refuses to risk with *.md), and the validation checkbox asserts only that the host's line still exists, which apply_line_additive guarantees trivially; D15's mode preservation states no failure behaviour over a 0644 default that widens a 0600 workflow file; the read_verdicts roster row omits the readline mechanism that D13's split-keyed validator row cannot see.

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/design/46ffd0e10841/security.md`

### Best-Practice Review

**State**: findings

Summary: fence_unclosed's return shape is stated three incompatible ways and the errno repair the plan implies would return a truthy string in the scalar context its only call site uses; D3's verbatim port and the Constraints' possessive-quantifier requirement are mutually unsatisfiable, and the ported patterns are in fact bounded by negated classes rather than by the construct the Constraint names; has_section's stream-to-slurp regression is justified by a necessity claim that is false of a forward-only fence rule; and the POD home decision fixes the sections but not placement, the disposition of the existing header comments, or a core podchecker gate the D13 validator row could carry.

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/design/46ffd0e10841/best-practice.md`

### Improvements Review

**State**: findings

Summary: the before/after measurement loads baseline code out of a shared temp directory and then has to prove that directory safe, when the requirements already name a guarded second checkout that has no such cost; a repo-wide git line-ending attribute is added that no requirement asks for and that only constrains this task's own fixtures; and a new exported three-valued module function with an accepted public-surface commitment exists to improve a single error message

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/design/46ffd0e10841/improvements.md`

### Robustness Review

**State**: findings

Summary: D15 routes decoded workflow-file lines through atomic_write_text's ':raw' bytes-only contract, silently corrupting lines whose non-ASCII is U+0080-U+00FF (measured; `±` occurs in tracked wf files) while the Constraints still claim neither side converts; FR4a's lone-CR read acceptance and AC3a's line-count criterion are foreclosed by the design's own out-of-domain declaration and two-producer input contract, making the uniformly-LF checkbox unsatisfiable; no decision names the code that rewrites terminators, and three sections (Component Overview, Data Flow step 4, Constraints) still state the superseded preservation contract; status_set's idempotent early return bypasses normalisation invisibly to AC3a; and D10's runtime guard returns a bare 0 for an unclosed fence, the value-that-reads-as-an-answer conflation NFR5 forbids, without the @UNSCANNED-style signal the design cites elsewhere.

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/design/46ffd0e10841/robustness.md`

### Misalignment Review

**State**: findings

(No `Summary:` line: this reviewer's verdict block carried `lens`, `phase` and `state` but
no `summary:` value. The contract is to omit the line rather than invent one.)

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/design/46ffd0e10841/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every design decision D1–D16 landed as specified. Three reconciliations were run
against this file before exec began, each driven by a review finding or an owner
decision rather than by drift — the writer partition as a **content** guard
rather than a path guard, both `TaskState` writers onto the `atomic_write_text`
contract, and the `.gitattributes` entry as a `line-additive` inventory row
reusing the base-path validator rather than copying it.

The open decision this file was asked to surface — whether the four
`ContextInheritance` sites converge here or split — was recorded as a
recommendation to split, and the owner took it. They remain the last
fence-relevant scans outside the one walk, tracked in `i-maintenance.md`.

## Lessons Learned
- **A "path guard" that guards no path is worse than no guard.** The writer
  partition was designed as though only wf files reach `status_set`;
  `cwf-set-status` passes `@ARGV` unvalidated, so the real partition is by
  **content** — any file carrying a `**Status**:` line. Correcting it in design
  cost a paragraph. Discovering it in exec would have cost the blast-radius
  argument that justified moving both writers onto `atomic_write_text`.
- **Widening a write's blast radius and hardening its write path belong in the
  same decision.** FR4a turned a one-line write into a whole-document rewrite.
  Deciding those separately would have shipped a full-file overwrite through a
  path that discarded both `print` and `close` return values.
- **"By construction" and "by a guard" are different properties and the design
  should say which it is relying on.** Never modifying a pre-existing repo-root
  `.gitattributes` rule holds because `apply_line_additive` has no removal path.
  Add one and the property is gone with no test to fail.
- **Reusing a validator means calling it, not re-deriving it.** The base-path
  ladder became `base_path_checked` in `CWF::Versioning` with each caller
  supplying its own consequence clause — the alternative, a generic half the
  caller appends to, makes "exactly one line, terminated" a convention instead of
  a structural property.
