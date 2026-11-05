# Own markdown fence and section scanning - Testing Plan
**Task**: 266 (feature)

## Task Reference
- **Task ID**: internal-266
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/266-own-markdown-fence-and-section-scanning
- **Template Version**: 2.2
- **Review Anchor**: fbdc657b197bf4d949ca8ad1e38b58d3f82f843a

## Goal
Define what has to be demonstrated before a fence-rule change, a line-model conversion and
a rewrite of the two workflow-file writers can be called correct — and which
demonstrations block.

## What Changed Since the Previous Revision of This File
This plan sat at commit `96035480`, which predates `b-` (`5f763d1c3c92`), `c-`
(`46ffd0e10841`) and `d-` (`170b0c72`). Two of its criteria asserted the **opposite** of
what is now required, and both are corrected below rather than quietly dropped:

1. **TC-6 required that "no file's line terminators change".** That was the superseded
   *preservation* contract. Under FR4a the writers **smash to LF**, so the old criterion
   would now fail the correct implementation and pass the wrong one. It is inverted, and
   the inversion is flagged because a stale copy of an assertion is worse than a missing
   one — it reads as reviewed.
2. **"Six axes" and "does not need `.cwf/scripts`"** are both stale. There are five axes
   (`d-` Step 12), and the baseline extraction now needs `.cwf/scripts` because axis 5
   measures `cwf-apply-artefacts` and `backlog-manager`, which live there.

Everything under "The write path", "The line model" and "The declaration" below was new at
that revision — those surfaces did not exist when this file was first written.

**Second reconciliation, against `d-` at `aac301e8ad75`.** Four owner decisions landed, one
of which changed the code shape, and a fourth review round found six more defects. What
this adds:

- **Section scoping is now a composition** (owner decision, overruling `b-` FR4).
  `section_bounds` is a new sub whose contract three reviewers found stated two
  incompatible ways, so the cases below pin it rather than exercise it.
- **`status_set` no longer calls `fence_unclosed`.** Step 8 puts the lines in its hands, so
  the unclosed answer comes from `fence_map` over those lines. TC-10 gains a **read-count**
  assertion, because a message-only test passes against the superseded two-read form.
- **`_task_reference_set`'s insert path is a new blocking case** — it re-reads the file at
  `TaskState.pm:758`, which no existing case reaches.
- The print/close write-failure simulation is **gone for good**; TC-27 is the only
  write-failure fixture.

## Test Strategy

### What this task can and cannot prove with tests
The rule itself is unit-testable in isolation. The **behaviour change** is not: it lands
on files that already exist, whose current parse is what the tooling has always seen, and
no assertion written today can distinguish "newly correct" from "newly broken" without a
comparison against the old behaviour. So this plan has two halves, and the second is not
a test suite:

- **Suite** (`prove`) — the rule, the converged call sites, the write path, the line-model
  conversions and the regression nets. Deterministic, repeatable, runs in CI.
- **Differential run** (`d-` Step 12) — old versus new over every tracked `.md`, five
  axes, adjudicated per delta. It runs once, produces committed evidence, and carries the
  blocking rules. It is a **gate**, and it is where this task's real risk is retired.

Neither substitutes for the other. A green suite with an unadjudicated differential run
is not a pass.

**One class of defect is invisible to both, and is called out so the fixtures close it
deliberately.** The write path's failure mode on a lone-CR file is *index* corruption, and
CRLF preserves line counts — so a fixture set that tests CRLF and calls the terminator
question answered will pass while the implementation discards documents. Every write-path
case below that could be satisfied by a terminator-only assertion carries a **byte-for-byte
content** assertion instead.

### Test Levels
- **Unit** — `fence_map`, `fence_unclosed`, `section_bounds` and `base_path_checked` against
  generated fixtures, with no task directory, git repository or CwF domain object in scope.
- **Integration** — each converged call site against its own semantics:
  `MarkdownParser`'s two scans plus its new lines-taking door, `SectionRefs`' blanking,
  `Backlog`'s entry enumeration, `TaskState`'s six loops and its two write paths,
  `alignment-resolve`'s dropped/skipped split.
- **System** — the existing suites that exercise these through their real entry points:
  `cwf-set-status`, checkpoint anchoring, status aggregation, alignment resolution,
  backlog round-trip, section-refs validation, `cwf-apply-artefacts`, `cwf-manage validate`.
- **Acceptance** — the `b-` plan's AC1–AC7 and the AC3a family, each mapped to a named
  test or to the differential run.

### Coverage Targets
The repository has no coverage instrumentation and this task does not add one, so targets
are stated as obligations rather than percentages:
- **The rule**: every branch of the ported body — backtick open, tilde open, close on
  same char at ≥ length, non-close on shorter run, non-close on different char, indent 0
  to 3, four-space non-open, info string with and without a backtick, EOF while open.
- **Critical paths — 100%, meaning every one has a test that fails without the change**:
  the decoy read, the decoy write, `find_field_line`'s byte-identical `@all_lines`,
  `fence_map`'s input immutability, `has_section`'s return-0-on-unopenable, the lone-CR
  write's content preservation, and the mode preservation.
- **Edge cases**: empty file, single line, no final newline, CRLF, lone CR, leading BOM,
  non-ASCII body, unclosed fence at EOF, frontmatter containing a fence-like line, and the
  three non-terminator vertical-whitespace characters.
- **Regression**: every `t/*.t` touching the changed modules runs green, and `prove -r t/`
  runs green as a whole.

### Fixtures
One generator, `CWFTest::Fixtures::create_fence_fixtures($dir)`, called by `prove` into a
`File::Temp` dir and by the differential driver into scratch. It is `create_*` to match
every existing helper in that module, and it needs its `@EXPORT_OK` entry — without the
export neither consumer can import it. The module header's helper list at `:5-8` is
refreshed at the same time; it is already one behind.

**No `t/fixtures/` tree** — `t/cwf-markdown-reader.t:6` records that this repo builds
fixtures in-test, and four categories (CRLF, lone CR, no-final-newline, BOM) are byte
properties a committed file cannot carry reliably. Every fixture carries a `##` heading
**inside** its fence and another **outside** it; without that pair the fixture cannot be
put to the oracle (TC-3).

Categories: **plain LF**, CRLF, **lone CR**, no final newline, **leading BOM**, empty,
nested four-backtick, tilde, three-space-indented opening, four-space (non-)opening, info
string, unclosed, and a fence-like line inside frontmatter.

- **Plain LF is listed first and is not an afterthought.** It is the entire tracked corpus
  (`git grep -lI $'\r' -- '*.md'` → 0 files), and its absence from an earlier byte-identity
  fixture list is what let a superseded `:crlf`-layer design measure as correct while it
  would in fact have rewritten every workflow file.
- **Lone CR is an expected divergence from the oracle, and a first-class target for the
  writer.** Two different roles, which is why it appears in both TC-4a and TC-22.
- **`t/cwf-markdown-reader.t` keeps its own fixtures.** The duplication is deliberate and
  `c-` D7 reversed an earlier decision to share: an oracle that shares a fixture generator
  with the thing it checks is one edit away from making both suites wrong in the same
  direction at once, with the conformance check still green.

## Test Cases

### The rule

- **TC-1 — The decoy, on read.** *(FR2, AC1; the measured defect)*
  - **Given**: a wf file whose nested four-backtick fence contains an example
    `## Status` / `**Status**: Decoy`, followed by the real `## Status` /
    `**Status**: Finished`.
  - **When**: `extract_field` is called for `**Status**`.
  - **Then**: `Finished`. **Written first and observed failing** with `Decoy` before any
    production change — a version of this test that passes against the current code is
    testing the wrong thing.

- **TC-2 — The decoy, on write.** *(FR2)*
  - **Given**: the TC-1 fixture.
  - **When**: `status_set` writes a new status.
  - **Then**: the real `**Status**:` line changes; the decoy inside the fence is
    byte-identical; every other line is byte-identical.

- **TC-3 — Conformance with the oracle, at the lines it can rule on.** *(FR1, AC2)*
  - **Given**: each generated fixture, each carrying an in-fence and an out-of-fence
    heading.
  - **When**: `cwf-markdown-reader sections --json` is run over it, and `fence_map` is
    run over the same lines.
  - **Then**: the reader's heading set equals the heading-shaped lines `fence_map` leaves
    unfenced, above the frontmatter boundary.
  - **The boundary comes FROM the oracle, never recomputed**: `frontmatter_end` is a
    private sub of `cwf-markdown-reader` (`:238`) that no command reports, so the test
    derives the offset from `cwf-markdown-reader frontmatter FILE` output. Reimplementing
    its rule here would put a second copy of the reader's frontmatter logic beside the
    fence rule this task exists to de-duplicate.
  - **Note the bound, deliberately**: the reader has no per-line fence output — its fence
    rule is observable only through which headings it omits — so this checks heading-shaped
    lines only. It is the strongest comparison the oracle can answer.

- **TC-4 — Frontmatter divergence is expected, not a failure.** *(design D8)*
  - **Given**: a fixture whose YAML frontmatter contains a fence-like line.
  - **Then**: the two **differ** before `frontmatter_end` and agree after it, and the test
    asserts that divergence rather than tolerating it.

- **TC-4a — Lone-CR divergence from the oracle is expected.** *(design D8)*
  - **Given**: the lone-CR fixture.
  - **Then**: the reader reports *n* headings and `fence_map` sees one line, and the test
    asserts that divergence. **Unchanged by the line-model convergence** — `split /^/`, like
    `readline`, does not break on CR either, so converging the split does not close this.

- **TC-4b — Fence delimiters classify as inside, both ends, both fence characters.**
  *(design D2; the donor-port defect)*
  - **Given**: a backtick fixture and a tilde fixture, each with a known opening and
    closing delimiter index.
  - **Then**: **both** the opening and the closing delimiter index are true.
  - **Why this exists as its own case**: the donor body has **four** pushes
    (`SectionRefs.pm:228`, `:238`, `:242` push `''`; `:245` pushes `$line`), and a port
    that converts only two leaves the two *opener* pushes emitting a false state — so
    every fence opening delimiter would classify as outside the fence. TC-3 structurally
    cannot catch it: a delimiter line is not a heading and never enters the oracle's
    heading set. This is the assertion that does.

- **TC-5 — Input immutability.** *(FR4)*
  - **Given**: `@lines` from the LF and CRLF fixtures, and a copy of each.
  - **Then**: `@lines` is byte-identical to the copy, terminators included. `fence_map`
    strips nothing, so this asserts a structural property rather than guarding a mutation
    — and it is the tripwire for anyone who later reintroduces a `chomp` or an `s///`,
    which is how the first two drafts of this task went wrong.

- **TC-8 — List, scalar and void context.** *(design D2)*
  - **Then**: list context yields exactly **two** elements (`scalar(@got) == 2`); scalar
    context yields the state arrayref, not the boolean; **void context is exercised and
    asserted harmless**. `wantarray` returns three values, not two, and a context-branching
    return that documents only two leaves the third to whatever the `if`/`else` happens to
    do. Empty input yields `([], 0)` — an arrayref and a zero, **not** an empty list,
    because a `wantarray` slip that returns an empty list binds both to `undef` and
    `$fence->[$i]` then autovivifies instead of dying.

- **TC-18 — Byte and decoded input agree.** *(FR1, design D5)*
  - **Given**: one fixture containing non-ASCII content, read once with a decoding layer
    and once as raw bytes.
  - **Then**: identical maps. **Scope it to `fence_map`**: this invariance is a property of
    the ASCII-only patterns, and it does **not** extend to the writer's terminator
    transform (TC-21 is where that is checked).

### `fence_unclosed`

- **TC-9 — `fence_unclosed`'s three answers, in both contexts.** *(NFR5, design D6)*
  - **Given**: a file with a fence open at EOF; a well-formed file; a nonexistent path;
    **and a directory path**.
  - **Then**: 1, 0, and the unopenable answer for the last two.
  - **The contract is `wantarray ? (undef, "$!") : undef`** — this supersedes the bare
    `return;` an earlier revision asserted. So: scalar context yields `undef`; **list
    context yields exactly two elements, the first `undef` and the second the errno
    string**. Assert both.
  - **The list assertion is the one that matters.** A scalar-`undef` check is satisfied
    *identically* by `return undef`, which is the one-element list `(undef)` and therefore
    **true** in list context. The difference lives entirely in list context.
  - **`return (undef, $!)` unconditionally is the trap this asserts against**: it yields
    `$!` — a truthy string — in the scalar context the sole call site uses, so "cannot read"
    would report as "the fence is open".
  - **The directory case is not redundant with the nonexistent one** — it is the case that
    exercises the *read* check rather than the *open* check. `open '<', $dir` **succeeds**
    on Linux and the read then fails; an unchecked slurp would yield `undef` and the
    function would return 0 ("no unclosed fence") for a path it could not read.

- **TC-11 — `has_section`'s unopenable contract survives the rewrite.** *(NFR2)*
  - **Given**: a nonexistent path. **Then**: 0 — not a die, not an empty return.
    `alignment-resolve` sweeps whole rosters and probes readability separately; one
    unreadable file must score 0, not abort the sweep.

- **TC-12 — Section queries ignore fenced headings.** *(FR3)*
  - **Then**: absent for a file whose only `## Status` is fenced; the real one's position
    for a file with both.

### The write path *(new — D15/D15a/D15b/D16)*

- **TC-19 — The lines-taking door exists and `find_field_line` delegates to it.**
  *(`d-` correction 2)*
  - **Given**: a set of lines already in memory.
  - **When**: `find_field_line_lines(\@lines, $section_re, $key_re)` is called, and
    separately `find_field_line($path, $section_re, $key_re)` on a file with the same bytes.
  - **Then**: identical results. Without this door the writer cannot hand the parser
    normalised text, and the shortcut it forces is what TC-22 exists to catch.
  - **Three arguments, and the two regexes are the caller's.** Every caller in the tree
    supplies pre-compiled regexes it owns (`TaskState.pm:426`, `:751`, `:960`,
    `alignment-resolve:244`, `:355`). A two-argument `(\@lines, $field)` form would force a
    field-name → regex table inside `MarkdownParser`; assert the three-argument form so a
    drift back to it fails rather than compiles.

### Section scoping as a composition *(new — `d-` correction 2a, owner decision)*

- **TC-44 — `section_bounds` returns a list, and an empty one on no match.**
  - **Given**: lines containing the section; lines not containing it; lines where the only
    match is **inside a fence**.
  - **When**: `section_bounds(\@lines, $section_re, $fence)` is called in list context.
  - **Then**: two elements for the first; **`scalar(@got) == 0`** for the other two.
  - **Empty list, never `(undef)`** — the same distinction TC-9 draws for `fence_unclosed`,
    and for the same reason: `(undef)` is a one-element list and reads as **true**.
  - **`$start` is the first match *outside* a fence**, and `$end` is the next `/^## /`
    outside a fence, or the last index.

- **TC-45 — `has_section` returns literal `1` or `0`, asserted against literals.**
  - **Then**: `is($got, 1)` and `is($got, 0)` — **not** `ok($got)` / `ok(!$got)`.
  - **The literal assertion is the whole point.** The natural-looking composition
    `defined section_bounds(...)` returns `''` on a miss, not `0`, *and* forces scalar
    context where the sub's list return yields `$end` via the comma operator. A truthiness
    assertion passes against `''` and against the wrong element, so it cannot see either
    defect. `MarkdownParser.pm:26` documents `1`/`0`, and `alignment-resolve` requires `0`
    for an unreadable file.
  - **Plus the unopenable case**: a nonexistent path returns `0` (TC-11 covers the contract;
    this covers the literal).

- **TC-46 — The composition is behaviour-preserving across both callers.**
  - **Given**: a file where the section heading appears **inside a fence first** and live
    afterwards.
  - **When**: `has_section` and `find_field_line` are each called.
  - **Then**: both resolve to the **same** live heading — neither is fooled by the fenced
    one, and neither picks a different match.
  - **Why this fixture and not a simpler one**: the two subs differ in what they do *after*
    the section starts, but both take the **first** match and neither looks past it. This is
    the fixture that would catch a `section_bounds` that returned a later match, or one that
    stopped consulting the fence map, in one assertion covering both callers.

- **TC-20 — Mode is preserved, not defaulted and not hardcoded.** *(AC3a-mode)*
  - **Given**: **two** workflow fixtures, one `0600` and one `0640`.
  - **When**: `status_set` writes each.
  - **Then**: each keeps its own mode.
  - **Both fixtures are required.** A single `0600` fixture passes identically against an
    implementation that hardcodes `0600`, which is the wrong fix — it would narrow a mode
    a user deliberately widened. And a missing mode argument silently widens every task
    document to `atomic_write_text`'s `0644` default under this project's `umask 0077`.
  - **Plus**: a `stat` failure **aborts** rather than falling back to the default.

- **TC-21 — The terminator transform is narrow.** *(`d-` correction 1)*
  - **Given**: three workflow fixtures containing **U+0085** (NEL), **U+2028** (line
    separator) and **U+000C** (form feed) respectively, each in ordinary body text.
  - **When**: each is read, modified and written.
  - **Then**: each of those characters is **unchanged**.
  - **Why this is a test and not a note.** `\R` is `(?>\x0D\x0A|\v)` and `\v` is vertical
    whitespace, so `s/\R/\n/g` — the mechanism `b-` FR4a and `c-` D15a both name — matches
    **seven** codepoints, not the three the contract enumerates. Measured: a document
    containing all three loses four characters and gains three lines, which violates
    AC3a's "content otherwise unchanged" and shifts every reported line number. Form feed
    is the one an ordinary document plausibly carries.
  - **Plus, on the `<:raw` path**: a fixture containing U+2045 (`E2 81 85`) read through
    `fence_unclosed` is unchanged — `\R` matches the *byte* `0x85`, which is a UTF-8
    continuation byte, and would split the character.

- **TC-22 — A lone-CR workflow file survives the write with its content intact.**
  *(AC3a; the data-loss case)*
  - **Given**: a lone-CR workflow file with a `**Status**:` line and several other lines
    of content.
  - **When**: `status_set` sets a new status.
  - **Then**: the status line changes, **every other line is byte-for-byte identical**,
    and the result is uniformly LF.
  - **The content assertion is the point, and a terminator-only assertion is not a
    substitute.** If the writer normalises into a blob but parses the un-normalised file,
    the parser sees **one** line where the blob has *n*, so the assignment overwrites line
    0 and discards the document — while the terminators still come back LF. That
    implementation passes a terminator check and every CRLF fixture, because CRLF preserves
    line counts. This is the assertion that fails it.

- **TC-23 — Both idempotent early returns normalise.** *(AC3a-noop, D15b)*
  - **Given**: a CRLF workflow file already at its target status; and a CRLF workflow file
    whose task-reference value is already at its target.
  - **When**: `status_set` and `_task_reference_set` are called respectively.
  - **Then**: each comes back **LF**, and each still reports `0` (unchanged).
  - **Both are required.** `TaskState.pm:323` and `:754` have the identical bypass — they
    return before any write — and an earlier revision of the design named only the first.
    The `0` half matters too: the normalisation must not leak into the return contract.

- **TC-24 — A symlinked target is refused, and the refusal runs before the `stat`.**
  *(AC3a-symlink)*
  - **Given**: a symlink pointing at a valid workflow file **whose mode differs from the
    link's own** (e.g. target `0640`, link entry in a `0600` tree).
  - **Then**: both writers refuse (`-l`), the link **and its target** are untouched, and
    **no mode is ever read from the link target**.
  - **The differing mode is what makes this an ordering test rather than a refusal test.**
    `stat` follows symlinks, so a `stat`-before-`-l` implementation reads the *target's*
    mode; with equal modes that mistake is invisible. This is the fixture that sees it.
  - `rename` would otherwise replace the *entry*, destroying the link and leaving the
    target unchanged — a different outcome, not a guarded one.
  - The residual TOCTOU window is recorded, not asserted closed.

- **TC-47 — `_task_reference_set`'s INSERT path normalises.** *(blocking; the second
  write-path bypass)*
  - **Given**: (a) a **CRLF** workflow file with a `## Task Reference` section that does
    **not** yet carry the key; (b) a **lone-CR** workflow file that **does** have a
    `## Task Reference` section.
  - **When**: `_task_reference_set` sets the key on each.
  - **Then**: (a) the key is inserted, the whole file comes back **uniformly LF**, and the
    inserted line's terminator matches the rest; (b) it **does not** croak *"No ## Task
    Reference section"*.
  - **Both fail against the current code, and the branch is the common one.** The
    field-absent branch is the **first-time** anchor/reviewers set, and it discards the
    lines it was given to re-read the file (`TaskState.pm:758`), then writes *that* array.
    On CRLF the inserted `- **$key**: $value\n` is bare LF among CRLF lines — **mixed
    terminators**, silently. On lone CR `_read_lines` returns one line, so
    `_task_reference_insert_point` never matches `/^## Task Reference/`.
  - **The replace path is not a substitute.** TC-23 and TC-6 exercise the branch where the
    key already exists, which does *not* re-read — so every existing case passes while this
    one fails. That asymmetry is why it is called out rather than folded into TC-6.

- **TC-25 — The write encodes.** *(AC3, D15)*
  - **Given**: a workflow fixture containing **U+00B1**, and one containing a codepoint
    **above U+00FF**.
  - **Then**: both round-trip byte-identical, and the file is valid UTF-8.
  - **The U+00B1 case is the one that matters.** A decoded string on `atomic_write_text`'s
    `:raw` handle writes U+0080–U+00FF as **single** bytes — Latin-1 where UTF-8 is
    expected — with **no warning**. Only above U+00FF does Perl raise `Wide character in
    print`, which is exactly the wrong way round for finding it.

- **TC-26 — A no-final-terminator file does not gain one.** *(Constraints)*
  - **Then**: the file still ends without a terminator after a write. Normalisation
    rewrites the terminators that exist; it does not manufacture one.

- **TC-27 — A failed write leaves the target byte-identical.** *(AC3a-atomic)*
  - **Given**: a workflow file whose **containing directory** is not writable.
  - **When**: `status_set` is called.
  - **Then**: it dies, and the target is byte-identical.
  - **This targets the surviving failure mode, not a deleted one.** Once both writers route
    through `atomic_write_text`, neither contains a `print` or a `close` — the helper owns
    both, checks both, and unlinks the temp on failure — and the helper is out of scope. So
    "simulate a `print` failure" names a path that no longer exists. An unwritable directory
    is a failure the caller can actually trigger, and it asserts the property (`open '>'`
    could not have it) rather than the mechanism.

- **TC-10 — `status_set`'s six failure classes are distinct.** *(NFR5)*
  - **Given**: an invalid status value; a file with no `**Status**:` line; a file whose
    `## Status` is swallowed by an unclosed fence; an unreadable path; a symlinked target;
    a path that cannot be `stat`ed.
  - **Then**: **six distinct messages**, every one a die — never a silent no-op, never a
    write to a line inside fenced content. The message names the class only: no line number
    and no echo of the line, since it is model-written markdown read by an agent. `$!` and
    `$file_path` are the two named exemptions — a libc string and a caller-supplied path,
    neither of them artefact content.
  - **Two classes changed source and the test must not care about the source — except for
    the read count.** Class 3 (unclosed fence) now comes from `fence_map` over the lines
    `status_set` already holds, and class 4 (cannot read) from the checked slurp. So:
    **assert `status_set` opens the target exactly ONCE on the failure path.**
  - **Why the read count is asserted rather than the mechanism.** The whole value of
    dropping `fence_unclosed` from `status_set` is the removed second read; a test that
    checks only the six messages passes **identically** against the superseded two-read
    form, so it cannot see the change it exists to verify. Count opens (a `$^O`-portable
    way is to wrap `CORE::open`, or to point the sub at a path whose second open would
    fail differently); one open, one answer.
  - **Assert the missing-file message deliberately.** With `-l`/`stat` ordered first, a
    missing file now dies "Cannot stat" where it previously died "No **Status**: field
    found". `t/cwf-set-status.t` is checked for a pin on the old string and updated as a
    decision, not discovered as a failure.

### The line model *(new — D4's second half)*

- **TC-28 — Each conversion is checked for the trailing phantom, per site.**
  - **Given**: each of the five `split /^/` conversions.
  - **Then**: no loop bound, `$#`, or count comparison depended on the empty field
    `split /\n/, -1` invented for a string ending in a newline. Recorded **per site**, not
    asserted once.

- **TC-29 — `PerlConventions`' sentinel and rejoin convert together.**
  - **Given**: a Perl source string with comment lines interleaved between code lines.
  - **When**: `_strip_pod_and_comments` runs.
  - **Then**: the output preserves line structure — blanked comment lines remain as lines.
  - **What breaks without the sentinel change**: `$ln = ''` plus `join ''` glues adjacent
    lines together, and `$code` is matched `^`-anchored at `:294`, so a `@PHASE_SET_RULES`
    pattern starts or stops matching against text with no line structure. **The compared
    value is a violation appearing or disappearing — not a shifted `line N`**: `_violation`
    (`:416-426`) has no `line` key, contrary to what `c-` D7 and the D4 table assert.

- **TC-30 — `cwf-apply-artefacts` output is byte-identical.**
  - **Given**: a fixture set containing both a legacy blockquote block and an
    already-wrapped one.
  - **When**: `--dry-run` is run before and after the conversion.
  - **Then**: **byte for byte** identical. A doubled newline — which is what `join "\n"`
    over terminator-carrying lines produces — is invisible to a line-count check and
    obvious to a byte compare. This is the site that rewrites a user's `CLAUDE.md`.

- **TC-31 — `backlog-manager`'s deleted `map` was not a no-op.**
  - **Given**: a body **with** and a body **without** a final newline.
  - **Then**: the "body ends in a newline" property holds in both cases. The deleted
    `map { "$_\n" }` also *appended* a terminator the final line may not have had, so the
    property must be restored explicitly rather than assumed to follow from the deletion.

- **TC-32 — The rewrite did not spread past its discriminator.**
  - **Then**: `security-review-classify:199`, `TaskContextInference.pm:320`,
    `security-review-changeset:1574`, `plan-mechanical-check:388` and
    `docs/skills/security-review.md:381` are **unchanged**, and
    `git grep 'split /\n/'` over `.cwf/` returns only those.
  - This grep is the D13 validator row's own unit test, not the enforcement.

- **TC-33 — The D13 row fires on a violation and passes on the converted tree.**
  - **Given**: a fixture file under a scan root containing `split /\n/` on file contents;
    and the converted tree.
  - **Then**: a violation for the first, none for the second. The row lands **after** the
    conversions, or it fires on the code the same commit is fixing.

### The declaration *(new — D14)*

- **TC-34 — The CwF entry wins against a conflicting host rule.** *(AC3a-attr-apply)*
  - **Given**: a fixture repo whose `.gitattributes` already carries `*.md -text`.
  - **When**: `cwf-apply-artefacts` applies the `gitattributes-entries` row.
  - **Then**: `git check-attr text eol -- <base-path>/x.md` reports the **CwF entry
    winning**, before and after.
  - **The effective attribute is the assertion, never the presence of a line.** A check
    reading "the host's rule is still present" passes **unconditionally** —
    `apply_line_additive` never removes a line — so it would pass against a no-op, a
    correct entry and a wrong one alike. Winning is the intended effect under the owner's
    decision; under the superseded refuse-on-conflict rule it would have been the failure.

- **TC-35 — A rejected `base-path` produces NO entry.** *(AC3a-attr; the fail-safe)*
  - **Given**: `base-path` values that the ladder rejects — `..`, absolute, `.cwf`-rooted,
    disallowed characters — and the absent/empty cases.
  - **Then**: **no entry is written**, and specifically **not** `/** text eol=lf`.
  - **This is the test that catches the fail-safe failing open.** `base_path_checked()`
    returns the value *or nothing*, and a naive interpolation emits `/** text eol=lf` — a
    leading `/` anchors at the repo root, so `/**` matches **every file in the host
    repository**. That is the whole-repo renormalisation `c-` D14 refuses to risk even with
    `*.md`, arriving via the fail-safe path, and it destroys the bounded-blast-radius
    premise the "CwF wins" decision rests on. Assert the *absence* of a row, not a repaired
    one.

- **TC-36 — The ladder's STDERR split is preserved by the extraction.**
  - **Given**: absent, JSON-null, non-scalar, empty and each malformed `base-path`.
  - **Then**: **empty STDERR** for absent/null/non-scalar/empty; **exactly one line**
    naming the key, the rejected value and the reason for each malformed case.
  - **Plus the caller split**: `security-review-changeset`'s "counts as production" clause
    present at that call site and **absent** at the `cwf-apply-artefacts` one — their
    fail-safe consequences are opposite, so one shared message would tell an apply user
    about production line counting.
  - "Returns nothing for each invalid one" cannot see a silent case turned into a warning,
    a warning doubled, or a warning dropped — and this step *splits the message*, which is
    exactly when that happens.

- **TC-37 — `doc_pathspec` is behaviour-preserving after the extraction.**
  - **Then**: the same pathspec pair for a valid `base-path`, nothing for each invalid one.
    Table-driven against every rejection clause.

- **TC-38 — `cwf-manage validate` stays clean with the new artefact.**
  - **Given**: the `gitattributes-entries` entry in `install-manifest.json`.
  - **Then**: no `artefact:gitattributes-entries:dest` violation.
  - **This fails unless BOTH allowlists are updated.** `CWF::Validate::Security.pm:42-47`
    mirrors `cwf-apply-artefacts:64-69` — its own comment says so — and
    `_check_path_allowlist` (`:312-326`) **dies** on a non-allowlisted `dest`. Missing the
    mirror makes the final validation checkbox unreachable, discovered at the end of the
    task rather than in the step that caused it.

- **TC-39 — `CLAUDE.md`'s host terminators survive.** *(the negative control)*
  - **Given**: a CRLF `CLAUDE.md` fixture.
  - **When**: `cwf-apply-artefacts` runs its embedded-block strategy.
  - **Then**: the host's line terminators are **unchanged** — normalisation has not leaked
    from the workflow writers into the preserving writer.
  - **What is deliberately NOT asserted**: that CwF's own authored marker and block lines
    match the host's terminators. They are LF today and stay LF; that defect is BACKLOG'd
    and out of scope, and asserting it here would fail the correct implementation.

### The converged call sites

- **TC-13 — `SectionRefs` keeps its line numbers.** *(FR4 positional correspondence)*
  - **Then**: the reported "line N" matches the physical line. Blanking, not deleting, is
    what makes this true. `SectionRefs` is one of the two validators that genuinely reports
    a position — the other is `TemplateRefs`.

- **TC-14 — `SectionRefs` still surfaces an unclosed fence.** *(NFR5)*
  - **Then**: the file appears in `unscanned_files` rather than reporting clean.

- **TC-14a — The measured `SectionRefs` CRLF defect is fixed.** *(design D4)*
  - **Given**: a CRLF source and its LF twin.
  - **When**: `_blank_fenced_lines` runs on each.
  - **Then**: **identical maps**, and `unclosed = 0` for both.
  - Measured on the current code: the CRLF source returns `unclosed = 1` and blanks every
    line from the opening fence to EOF, because `split /\n/` leaves a `\r` that `[ \t]*\z`
    cannot match. Asserted directly rather than left to ride in as a side effect nothing
    names.

- **TC-15 — `Backlog`'s two return branches have the same arity.** *(design D2)*
  - **Then**: both return exactly two elements. The uncached branch is a list return, so a
    bare `fence_map` call there flattens to three; the current two callers destructure two
    scalars and would silently drop `$unclosed` — latent rather than live, and exactly what
    a third caller would trip over.

- **TC-15a — `Backlog`'s rule width changes, both directions.**
  - **Given**: a `BACKLOG.md` fixture with a tilde block and one with an indented opener.
  - **Then**: parse and re-serialise round-trip correctly. `_build_fence_map` recognised
    only `/^```/` at column 0 — no tilde, no indent, no closer-length match, no info string
    — and `Backlog`'s map feeds the serialiser as well as the parsers.

- **TC-16 — `_collect_review_states` sub-range parity.** *(design D12)*
  - **Given**: a wf file with a `## Plan Review` block preceded by fenced content, covering
    **both** the ordinary case and the case where `$from` lands on a fence *opening
    delimiter*.
  - **Then**: the same states as before the change. The delimiter case is why the naive
    argument ("`$from` is never inside a fence") is false and needs a fixture.

- **TC-17 — The task-reference write positions.** *(FR4)*
  - **Given**: a wf file whose `## Task Reference` section is followed by a `~~~` block
    containing a `## ` line — invisible to the old `/^```/` rule, fenced under the new one.
  - **Then**: the overwrite index and splice point are asserted explicitly, in both
    directions. A moved index does not produce a wrong *value*, it produces a wrong *file*.

- **TC-40 — `_has_deferred_code_review`'s verdict, on a deterministic fixture.** *(D10)*
  - **Given**: a wf file carrying a **fenced** `## Changeset Review … Deferred` heading and
    a live one.
  - **Then**: the verdict is asserted directly under `prove`, with the corpus delta as
    corroboration rather than sole evidence. A corpus scan that returns empty reads as "no
    risk", which is the wrong reading for the case the design calls the sharp edge.
  - **The fixture must use the HEADING.** A `**State**: deferred` fixture would assert
    nothing, because the function never reads that line.

- **TC-41 — `review_complete` refuses an unclosed file.** *(D10's runtime guard)*
  - **Then**: it does not return 1 when `fence_map` reports `$unclosed` for the file it
    judges.

- **TC-42 — `alignment-resolve` distinguishes dropped, skipped and unclosed.** *(NFR2)*
  - **Given**: an unreadable doc; a doc with no index-entry section; and a doc whose fence
    is **unclosed**.
  - **Then**: three distinct dispositions — the unclosed doc routes to `@dropped` with its
    own reason rather than silently leaving the review set via `@skipped`.
  - This is now the **sole** consumer of `fence_unclosed`, which is what makes its exported
    surface earned: `status_set` no longer calls it (it has the lines in hand). `c-` records
    this gap as *"CLOSED, by calling `fence_unclosed`"*, and without this edit the function
    would have no caller at all beyond the one it just lost.
  - Its import list at `alignment-resolve:89` gains `fence_unclosed`; the edit lands on the
    `@skipped` branch (`:222-245`), which sits **after** `path_contained` and the readability
    probe (`:225-236`), so the new read inherits the containment guard rather than bypassing
    it. Assert the containment behaviour is unchanged.

- **TC-6 — Round-trip content identity, terminators normalised.** *(FR4, AC3, AC3a)*
  - **Given**: fixtures with **plain LF**, CRLF, lone CR, mixed, non-ASCII content, no
    final newline, a leading BOM, and an empty file.
  - **When**: read → locate field → rewrite that one line → write.
  - **Then**: the file differs from the original in exactly the changed line's bytes and
    **its terminators, which are uniformly LF afterwards**.
  - **⚠ This criterion is INVERTED from the previous revision of this file**, which
    required that "no file's line terminators change". That was the superseded
    *preservation* contract; under FR4a the writers smash to LF, so the old assertion would
    now fail the correct implementation. Flagged rather than silently replaced, because a
    stale assertion reads as reviewed.
  - **LF remains the load-bearing case**, not the trivial one: it is the entire tracked
    corpus, and it is the case a `:crlf`-layer design would have failed while passing a
    CRLF-only fixture set.

- **TC-7 — Read-modify-read within one process.** *(FR4, no path-keyed cache)*
  - **Then**: the second read observes the modification. A path-keyed cache would return
    pre-write state with no error.

### Documentation

- **TC-43 — The POD parses, and it says what the contract requires.** *(FR9, AC7)*
  - **Then**: `Pod::Checker` reports clean on `CWF::MarkdownParser`, **and** the block
    satisfies each of these separately:
    - `=head1 NAME` is present;
    - `section_bounds` and `find_field_line_lines` are both documented — `section_bounds`
      decides which line the writers overwrite, and its **empty-list-on-no-match** return is
      part of that;
    - `fence_unclosed` carries **both** reuse caveats — the TOCTOU gap on a decision path
      **and** the unbounded slurp;
    - the size-bounded reuse caveat for the slurping subs appears in `DESCRIPTION`;
    - `DIAGNOSTICS` does **not** name `status_set` as the consumer of the errno branch —
      `status_set` no longer calls `fence_unclosed`, and a POD citing a caller that does not
      exist is worse than one citing none;
    - `CWF::TaskState`'s `DIAGNOSTICS` lists **six** `status_set` die classes, not four.
  - **These are separate assertions because `Pod::Checker` cannot see any of them.** It
    validates *markup*, not section presence or content — so POD with no `NAME`, no
    `section_bounds` entry and a stale caller citation passes it cleanly, while `perldoc`
    renders a page with no name line and `whatis` lookup has nothing to key on. Verified:
    `Pod::Checker` 1.75 is present and core; **`Test::Pod` is not installed**, so the
    obvious tool is the one this project's core-only constraint forbids.
  - Carried as a `PerlConventions` row (D13), so it is a standing gate rather than a
    one-off command.
  - The block is **one contiguous unit after `__END__`** — which is also what leaves
    `PerlConventions`' `$code` line structure unchanged.

### Non-Functional Test Cases

- **Performance (NFR1) — advisory, not a gate.** Median **and spread** of five runs of
  `cwf-manage validate` and `workflow-manager status`, same machine, same tree, warm cache;
  "before" taken in Step 1 while the tree still is the baseline, "after" in Step 14. Budget
  20%. A breach is recorded and argued, not blocking: R4 ranks last, and the dominant cost
  in `validate` is process spawns this change does not touch. The spread is required
  because a median over five runs cannot separate a real delta from noise. The measurement
  most at risk is `has_section`, which becomes a slurp — a consequence of D2's batch
  signature, not a necessity of the rule.
- **Security (NFR4).** No shell, no `system`, no backticks, no env-var dependence in any
  changed path. The differential driver runs from a **freshly created** subdirectory under
  the `scratch_dir` leaf, asserted `! -l` and `(stat)[2] & 0077 == 0` **before** `use lib`;
  `use lib` names only the extracted baseline and `.` is never on `@INC`; the extraction is
  list-form spawns, not a shell pipeline. The committed capture holds derived values only —
  booleans, indices, hashes — so it is not a carrier for markdown quoted out of the corpus.
  No recorded permission is widened (TC-20 is the workflow-file half; `cwf-manage validate`
  is the hashed-file half).
- **Reliability (NFR5).** TC-9, TC-10, TC-11, TC-14, TC-24, TC-27 and TC-42 are the
  reliability set: every failure is distinguishable from every other, and none returns a
  value that reads as a valid answer.
- **Usability (NFR2).** TC-11 and TC-42.

## The Differential Run as a Gate

Not a test case — a one-off adjudicated comparison, specified in `d-` Step 12 and
summarised here because it is the largest part of this task's validation.

- **Corpus**: `git ls-files -z -- '*.md'`, NUL-split, count recorded. The fence corpus is
  generated into a temporary directory, so it never enters the enumeration.
- **Five axes** — not six; the previously-listed sixth was axis 5 plus a lone-CR fixture
  and is folded into it, with the mapping recorded in `evidence/README.md` so FR6 does not
  read as unmeasured:
  1. field extraction (`**Status**`, `**Task**`, `**Branch**`, `**Reviewers launched**`);
  2. section presence (index-entry pattern, review-record headings, `**State**:` lines);
  3. `review_complete($file_path, $repo_root, $phase_letter)` — the verdict, **three
     arguments**, with the **same** working-tree root passed to both runs, or every delta is
     an artefact of a different filesystem;
  4. backlog entry enumeration over `BACKLOG.md`;
  5. the line-model conversions — `PerlConventions`' violation **set** (rule and path,
     **no line number**), `TemplateRefs`' set **plus `line $lineno`**, `SectionRefs`' full
     violation set plus `skipped_count()`/`unscanned_files()`, `cwf-apply-artefacts`
     `--dry-run` byte-for-byte, `backlog-manager add`, and the write positions. Lone-CR
     inputs are on this axis's fixture side.
- **The negative control is part of the gate, not hygiene.** Each capture records
  `$INC{'CWF/MarkdownParser.pm'}` and its sha256, and the driver **dies** if the two
  hashes are equal or the extracted tree lacks that file. Without it, every plausible
  operator error — baseline not extracted, `@INC` misordered, both passes in one process
  where `%INC` caches the first load — yields zero deltas, and zero deltas is exactly what
  this gate reads as a pass. A gate whose failure mode is a clean bill of health is not a
  gate.
- **The extraction is asserted to have landed where it was aimed**, before the driver runs:
  the extracted `CWF/MarkdownParser.pm` exists, and `git status --porcelain -- .cwf/lib
  .cwf/scripts` is unchanged across the extraction. A bare `tar -xf` extracts over the
  **live** tree and would replace the implementation with its baseline, making the gate
  pass vacuously against itself.
- **Adjudication**: on heading-shaped lines the oracle rules (TC-3's method); elsewhere
  the oracle returns nothing, so adjudication is against a fixture-pinned expectation
  plus stated reasoning. Which of the two applied is recorded per delta. An unadjudicable
  difference blocks.
- **Two regions have their rule stated in advance**: inside frontmatter the reader
  classifies nothing, so `fence_map` is authoritative; in a lone-CR file the two disagree
  on where lines are, so the delta is recorded as the expected divergence (TC-4a), not
  adjudicated.
- **Delta classes that block**:
  1. any `review_complete` 0 → 1 — the anchor would advance past unreviewed code. **An
     explanation does not discharge one**: it can never be an intended fix, so the site or
     the emitting document is fixed;
  2. any field-extraction delta whose "after" value is `Unknown` — correct per the rule,
     and yet the observable effect is a task's status vanishing into a warning-suppressed
     0%;
  3. any write-position delta;
  4. any change to a violation's `line N` (`TemplateRefs`, `SectionRefs`);
  5. any change to the *set* of violations. `cwf-manage validate` reporting clean cannot
     detect this — a guard that has gone quiet looks exactly like a guard with nothing to
     report — and convergence flips `~~~` blocks from scanned to fenced, which is precisely
     that direction;
  6. any byte difference in `cwf-apply-artefacts` output.
- **FR7's before/after measurement is this same run**, not a second rig.

## Test Environment

### Setup Requirements
- Perl core only; no CPAN install step. `PERL5OPT=-CDSLA` comes from the session
  environment — never set inline on a command.
- `prove -r t/` from the repository root, bare.
- `Pod::Checker` (core, 1.75 present) via the D13 `PerlConventions` row. **`Test::Pod` is
  not installed** and is not to be added — core-only is a hard constraint.
- Fixtures generated per-test into `File::Temp` directories; nothing committed.
- `t/lib/CWFTest/Fixtures.pm` gains `create_fence_fixtures` **and** its `@EXPORT_OK` entry;
  without the export neither consumer can import it. Its header helper list is refreshed.
- The differential driver needs a scratch leaf from `CWF::Common::scratch_dir(266)`, a
  fresh guarded subdirectory beneath it, and a baseline extraction of **`.cwf/lib` and
  `.cwf/scripts`** at `6a981088`. **The `.cwf/scripts` half is new**: an earlier revision
  of this file said it was not needed because the oracle is the current reader, which was
  true when there were four axes. Axis 5 measures `cwf-apply-artefacts` and
  `backlog-manager`, both of which live there.
- TC-34/TC-35 need a throwaway git repository fixture with its own `.gitattributes` and
  `cwf-project.json`. **Build it under `File::Temp`, never in the repository root** — a
  reviewer's `.gitattributes` probe during the planning phase of this very task left a
  stray file in the repo root, which is the failure mode to design against.
- TC-27 needs a directory whose mode can be changed; skip it when running as root, where
  the permission check does not bite.
- Nothing in this task touches a database, a network service or any external system, so
  no test-database provisioning applies.

### Automation
- Every functional test case above lives in `prove`-run `t/*.t` files and runs in CI with
  the rest of the suite. Assignment:
  - `t/markdownparser.t` — TC-1, TC-3, TC-4, TC-4a, TC-4b, TC-5, TC-8, TC-9, TC-11, TC-12,
    TC-18, TC-19, TC-21 (the `<:raw` half), TC-43, **TC-44, TC-45, TC-46**.
  - `t/cwf-set-status.t` — TC-2, TC-10, TC-20, TC-21, TC-22, TC-23, TC-24, TC-25, TC-26,
    TC-27, TC-6, TC-7, **TC-47**.
  - `t/validate-section-refs.t` and `t/cwf-manage-section-refs-guard.t` — TC-13, TC-14,
    TC-14a. The former is the unit test of the module whose body is donated away and whose
    closing patterns change; running only the guard test would leave it unexercised.
  - `t/backlog-tree-parse.t`, `t/backlog-manager.t` — TC-15, TC-15a, TC-31.
  - `t/checkpoint-anchor.t` — TC-16, TC-17, TC-40, TC-41.
  - `t/alignment-resolve.t` — TC-42.
  - `t/validate-perl-conventions.t` — TC-29, TC-32, TC-33.
  - `t/cwf-apply-artefacts*.t` — TC-30, TC-34, TC-35, TC-39.
  - `t/versioning*.t`, `t/security-review-changeset*.t` — TC-36, TC-37.
  - `t/cwf-manage*.t` — TC-38.
  - TC-28 is a recorded per-site check, not an automated assertion.
- Existing regression suites re-run unchanged: `t/statusaggregator.t`,
  `t/status-terminality.t`, `t/phase-set-consumers.t`, `t/backlog-tree-validate.t`,
  `t/backlog-roundtrip-live.t`, `t/cwf-markdown-reader.t`.
- The differential run is **not** automated and is not in CI. It runs once, by hand,
  against this change; its output is committed as evidence. Automating a one-off gate
  whose baseline is a specific commit would be building the scaffold the task exists to
  avoid.

## Validation Criteria
- [ ] TC-1 observed **failing** before the fix, and passing after — both states recorded.
- [ ] TC-2 through TC-47 passing.
- [ ] **TC-47 observed failing before the fix** — the `_task_reference_set` insert path is a
      live defect on the common branch, so like TC-1 it must be seen red first. A test
      written after the fix cannot show it was ever broken.
- [ ] **`section_bounds`' contract is asserted against literals** (TC-44, TC-45) — empty
      list on no match, and `has_section` returning `1`/`0` rather than truthy/falsy. A
      truthiness assertion passes against `''` and against the wrong list element, so it
      cannot see either of the two defects this pins.
- [ ] **`status_set` opens its target exactly once on the failure path** (TC-10) — the
      assertion that distinguishes the change from the superseded two-read form.
- [ ] `prove -r t/` green as a whole; no test disabled, skipped or weakened to achieve it.
- [ ] `Pod::Checker` clean on the new POD **and** `=head1 NAME` present (TC-43) — two
      assertions, because the first cannot see the second.
- [ ] The differential run completed with its negative control passing (the two captures'
      library hashes differ), the extraction asserted to have landed, every delta
      classified, all six blocking classes clear or dispositioned, and the capture **plus
      the driver and a README** committed under `evidence/`.
- [ ] **Every CwF-authored workflow file is uniformly LF on disk after a write** (TC-6,
      TC-22, TC-23) — this **replaces** the previous revision's "no file's on-disk line
      terminators changed", which asserted the superseded preservation contract and would
      now fail the correct implementation.
- [ ] **No workflow file's mode is widened** (TC-20, both fixtures) and no hashed file's
      recorded permission is widened (`cwf-manage validate`).
- [ ] **The lone-CR write preserves non-status content byte-for-byte** (TC-22) — not merely
      its terminators.
- [ ] **U+0085, U+2028 and U+000C survive a write unchanged** (TC-21) — the transform is
      `s/\x0D\x0A?/\n/g`, not `s/\R/\n/g`.
- [ ] **A rejected `base-path` produces no `.gitattributes` entry at all** (TC-35) — and
      specifically never `/** text eol=lf`.
- [ ] `.cwf/scripts/cwf-manage validate` clean (TC-38 — requires **both** allowlist copies),
      with `script-hashes.json` refreshed in the same commit as each edit and no hash
      recomputed to silence a mismatch.
- [ ] The alignment doc set and unresolved-status count reported before and after.
- [ ] NFR1 before/after medians **and spreads** recorded; a breach argued, not silently
      accepted.
- [ ] `b-` plan AC1–AC7 and the AC3a family each mapped to a passing test or to an
      adjudicated differential result.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned test cases executed; results in `g-testing-exec.md`. The plan's
insistence that TC-1, TC-14a and TC-47 be **observed red first** held, and TC-48
and TC-49 — added in the second exec pass for the two `_task_reference_set` write
sites that had no coverage — were held to the same standard.

Two real defects were found by cases this plan added specifically to catch them
(TC-25's double-encode, TC-26's manufactured terminator), and four cases failed
because my *expectations* were wrong rather than the code. Deviations from the
automation assignment table are recorded in `g-`.

The plan's requirement that `has_section` be asserted against literal `1`/`0`
rather than by truthiness earned its keep directly: `defined section_bounds(...)`
yields `''`, which passes a truthiness assertion and fails `alignment-resolve`'s
need for `0`.

## Lessons Learned
- **This plan asked for assertions against literals rather than truthiness, and
  the review still found six checks that measured nothing.** The discipline was
  written down for one case (`has_section`) and not generalised. The general form
  — *an assertion bound to an artefact fails open unless the artefact's
  production is separately asserted* — is now in `i-maintenance.md` as the first
  unenforced route.
- **"Assert the count of reads, not just the message" was the right instinct and
  should be the default.** The plan required `status_set` to perform exactly one
  read on the failure path, because a test checking only the die message would
  pass against the superseded two-read form. That is the same shape as the six
  defects, caught here by planning and missed everywhere it was not planned.
- **A capability probe belongs above the plan line, always.** Four subtests
  planned `tests => N` and then reached `plan skip_all`, which croaks "You tried
  to plan twice" — turning a graceful degraded-environment skip into a hard
  failure. Mechanical, invisible until the environment degrades, and the reason
  the fallback existed at all.
- **Binding assertions to private surface needs its own justification section,
  and got one.** `g-` explains why; the short version is that the properties
  worth pinning here are internal by construction, and pinning them through the
  public surface would have asserted less while looking like more.
