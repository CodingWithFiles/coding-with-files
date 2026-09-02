# Own markdown fence and section scanning - Implementation Plan
**Task**: 266 (feature)

## Task Reference
- **Task ID**: internal-266
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/266-own-markdown-fence-and-section-scanning
- **Template Version**: 2.1
- **Review Anchor**: 552f68a3386c739a982dd7bf6afa7008c6d40139
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Land `fence_map` and converge its callers; converge the line model the same rule depends
on; make the two normalising writers durable — in an order where the decoy test fails
first and every behaviour delta is adjudicated before the change is called done.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## What Changed Since the Previous Revision of This File
This file previously sat at commit `1d1678b9`, which predates three revisions of its
inputs: `b-` at `5f763d1c3c92` and `c-` at `46ffd0e10841`. The edit set has widened and
one step has been added that did not exist:

1. **The line model converges too** (design D4's second half). `split /^/` replaces
   `split /\n/, -1` at five sites across four files, **with their reassemblies**. The
   closers become `[ \t]*\R?\z`, not the hand-rolled `[ \t]*\r?\n?\z` this file previously
   specified — `\R` is the documented construct and `\r?\n?` is now prohibited outright in
   the Constraints.
2. **The two `TaskState` writers change**, where this file previously said in bold to
   leave them exactly as they are. That instruction was correct under the superseded
   preservation contract and is wrong under FR4a: the write is now a whole-file rewrite,
   so D15 routes both through `atomic_write_text` with an `encode`, a `stat`-preserved
   mode and an `-l` refusal, and D15a puts a terminator transform in front of the parse —
   `s/\x0D\x0A?/\n/g`, **not** the `s/\R/\n/g` the earlier files name (correction 1), fed
   through a lines-taking parser entry point that does not exist yet (correction 2).
3. **`.gitattributes` becomes a deliverable** — an inventory row, an allowlist entry, and
   the extraction of the `base-path` ladder to one shared home.
4. **`fence_unclosed`'s contract changed shape.** The bare `return;` this file specified
   is superseded: `c-` settles it as `wantarray ? (undef, "$!") : undef`, and the handle
   is `<:raw`.
5. **D7's axes are renumbered and there are five.** Axis 5 is now the line-model
   conversions; the old axis 5 (write positions) folds into it, and the design's proposed
   sixth axis folds into it too — it was axis 5 plus a lone-CR fixture (Step 12).
6. **Section scoping is now a composition, by owner decision** (correction 2a). `b-` FR4
   excluded it; the exclusion is overruled and `b-` is deliberately not amended. It costs
   one sub, `section_bounds`, and *removes* a duplicated section-entry rule from two
   places — the same defect this task exists to fix, one subject up.

**No design decision is reversed in this file.** The two reversals it used to carry —
`fence_unclosed` being exported, and its plain `open` over `O_NOFOLLOW` — are now settled
in `c-` itself, in the Interface Design section, with their arguments in place. A phase
file is the interface: `c-` deciding its own contract is the fix for what was previously
a design pointing forward at an implementation plan for its own API.

## Corrections to the Inputs, and One Owner Override, Recorded Here

### 1. `s/\R/\n/g` is far wider than the three terminators it is named for
`b-` FR4a names the mechanism as `s/\R/\n/g` and `c-` D15a adopts it. **`\R` matches seven
codepoints, not three.** Measured this session:

| codepoint | `\R` | in FR4a's contract? |
|---|---|---|
| U+000A LF, U+000D CR, CRLF | matches | **yes** |
| U+000B vertical tab, **U+000C form feed** | matches | **no** |
| U+0085 NEL, U+2028 LS, U+2029 PS | matches | **no** |

`\R` is `(?>\x0D\x0A|\v)`, and `\v` is *vertical whitespace* — which is where the extra
four enter. Two consequences, both measured, neither survivable:

**On the decoded write path** the transform mutates content and invents lines:

```
before: a U+0085 b U+2028 c U+000C d CRLF e LF     2 lines
after:  a  \n     b  \n    c  \n    d  \n  e \n    5 lines
```

That is a content change AC3a's "content otherwise unchanged" forbids, and the added lines
shift every index in a task whose axis 5 compares reported line numbers. Form feed is the
one an ordinary document plausibly carries.

**On `fence_unclosed`'s `<:raw` handle it corrupts UTF-8**, because `\R` is applied to
*bytes* and `0x85` occurs as a continuation byte. U+2045 is `E2 81 85`:

```
before bytes: 78 E2 81 85 79 0A
after  bytes: 78 E2 81 0A 79 0A     -- the character is split
```

This also falsifies the reasoning Step 3 rests on. D5's byte/decoded invariance is a
property of `fence_map`'s **ASCII-only patterns**; it is not a property of `\R`. Under
`\R` the two paths answer the fence question about *different line counts*, which is the
agreement D15a was added to guarantee.

**The transform is therefore `s/\x0D\x0A?/\n/g`** — CRLF first, then lone CR, LF already
correct, everything else untouched. Verified against all six cases above, and verified to
retain the `\r\n`-before-`\r` ordering that `\R` was chosen for.

**This is an explicit carve-out from the Constraints' "do not hand-roll a line-terminator
alternation", and the carve-out is narrow.** That prohibition was written for the *fence
closers*, where `\R`'s extra width is harmless because the pattern is anchored and the
padding class is `[ \t]`. It does not transfer to a whole-blob substitution over document
text, where width is the entire problem. The closers keep `\R?\z` (Step 2); only the
normalising transform is hand-rolled, and only because the contract enumerates exactly
three terminators.

**Fixtures**: a workflow file containing U+0085, one containing U+2028, and one containing
U+000C, each asserted **unchanged** across a write.

### 2. `find_field_line` opens the file itself, so there is no door for normalised text
D15a mandates slurp → `s/…/\n/g` → parse. **The parser cannot be handed text.**
`status_set` calls `_find_status_line` (`TaskState.pm:958-961`) → `find_field_line`
(`MarkdownParser.pm:51-55`), which **opens `$file_path` itself** and returns
`($idx, $current, @lines)`. `_task_reference_set` (`:750-751`) is the same. No
text-accepting or lines-accepting entry point exists.

Left unaddressed, an executor has three options and the design names none: widen the edit
set with a new entry point, duplicate `find_field_line`'s scan inside `TaskState` (a fourth
fence claimant, in the task that exists to remove them), or — the path of least resistance —
normalise into `$text` while still calling `_find_status_line($file_path)` on the
**un-normalised file**.

The third is wrong in a way **no CRLF fixture can detect**: CRLF preserves line counts, so
the indices agree and the test passes. On a lone-CR file `find_field_line` sees **one**
line while the normalised blob has *n*, so `$lines[$line_idx] = "**Status**: …\n"`
overwrites line 0 and **discards the document** — on precisely the input D15a exists for.

**Resolution: `find_field_line` gains a lines-taking sibling, and becomes its wrapper.**

```
find_field_line_lines(\@lines, $section_re, $key_re) -> ($idx, $value, @lines)
find_field_line($file_path, $section_re, $key_re)    -> slurp, split /^/, delegate
```

**Three arguments, and the two regexes are the caller's.** `find_field_line` today takes
`($file_path, $section_re, $key_re)` (`MarkdownParser.pm:51-52`) and **every** caller in
the tree supplies pre-compiled regexes it owns — `TaskState.pm:426`, `:751`, `:960`,
`alignment-resolve:244`, `:355`. "Caller owns the regexes, parser owns the scan" is the
module's abstraction. A two-argument `(\@lines, $field)` form would force a field-name →
regex table *inside* `MarkdownParser`, duplicating `alignment-resolve`'s `key_re()` and
changing the module's interface in a task that bars exactly that. **This arity is stated
once here and every other mention in this file must match it.**

This is the shape the source backlog entry asked for — *"a lines-taking variant, not a new
module"* — and it is the `from_lines` half of the composition the owner has now adopted
(see the decision below). It also removes a double read on the write path.
`MarkdownParser.pm` is already in the edit set; this adds one sub, not a file.

### 2a. Section scoping becomes a composition — owner decision, overruling `b-` FR4
**The owner has adopted the composition reading.** `b-` FR4 excluded section scoping, and
that exclusion is superseded. **`b-` is deliberately not amended** — the owner's
instruction is that the later edits show the way and the git history is the record — so
this section is the only place the override is written down.

**What FR4 got right and what it missed.** FR4 rejects the *flag* reading — a
`legacy_fence`-style strictness switch — and that rejection **stands**, unchanged. What it
never engaged is the *composition* reading, and the code says composition is a **reduction**
rather than a widening:

```
has_section     (:27-39)  open → walk → fence-skip → first $section_re match → return 1
find_field_line (:51-83)  open → walk → fence-skip → first $section_re match → $key_re scan
                                        ↑ the same section-entry rule, written twice
```

That is the identical defect this task exists to remove — one rule with two
implementations — sitting **one subject up** from the fence rule. Converging the fence rule
while leaving the section rule duplicated beneath it would be answering the smaller half of
the question the backlog asked.

**The shape:**

```
section_bounds(\@lines, $section_re, $fence) -> ($start, $end) | ()   # the ONE rule
has_section($path, $section_re)                     -> 1 | 0
find_field_line_lines(\@lines, $section_re, $key_re) -> ($idx, $value, @lines) | ()
find_field_line($path, $section_re, $key_re)         -> slurp, split /^/, delegate
```

**`section_bounds` returns a LIST and only a list, and callers use list assignment.** This
is stated because the other two new subs in this task each needed their context contract
settled explicitly — `fence_map` has a `wantarray` branch with void context named and
tested (Step 2), `fence_unclosed`'s shape took a whole review cycle (Step 3) — and this one
must not arrive by accident. Specifically:
- **Do not write `has_section` as `defined section_bounds(...)`.** That evaluates
  `section_bounds` in **scalar** context, where `return ($start, $end)` yields `$end` via
  the comma operator: the answer would arrive from the wrong element, by an artefact of
  Perl's list-comma semantics, in a plan that spends two bullets refusing exactly that.
- **`has_section` returns literal `1` or `0`**, per its documented contract
  (`MarkdownParser.pm:26`, "1 if the section header is present, 0 otherwise") and because
  `alignment-resolve` requires an unreadable file to score `0`. `defined(...)` yields `''`,
  not `0`.
- **Empty list on no match**, not `(undef)` — the same `()`-vs-`(undef)` distinction Step 3
  argues for `fence_unclosed`, for the same reason.

**Export disposition**: `find_field_line_lines` **is** added to `@EXPORT_OK` — `CWF::TaskState`
calls it (Step 8), which makes it public by construction. `section_bounds` is **not**
exported: both its callers are inside `MarkdownParser`, so exporting it would be a
published surface with no external consumer. Both are documented in POD regardless, because
`section_bounds` decides *which line the writers overwrite*.

`find_field_line_lines` is correction 2's door, so this completes the `from_file`/
`from_lines` pair the source backlog entry named rather than adding a second mechanism.

**Behaviour preservation is argued, not assumed.** The two subs differ in what they do
*after* the section starts — `has_section` returns immediately, `find_field_line` scans to
the next `## ` — but both take the **first** `$section_re` match and neither looks past it
for a better one. So a single `$start` from `section_bounds` is the same line both find
today. `$end` is `find_field_line`'s boundary or EOF, and `has_section` simply ignores it.
Fenced headings are excluded identically because both consult the same `$fence` map.

**`has_section`'s unopenable contract survives**: `open … or return 0` stays in the
file-taking wrapper (`MarkdownParser.pm:25-29` — "including unopenable — the caller is
expected to have probed readability separately"). `alignment-resolve` sweeps whole rosters,
where one unreadable file must score 0 rather than abort the sweep.

**`CWF::Common::md_section` is dispositioned against `section_bounds` — unchanged, with
reason.** Promoting section scoping to a converged subject means the roster must be re-run
against *it*, not only against the fence rule, or this task adds a second section-boundary
derivation while claiming to remove duplication. `md_section` (`Common.pm:537-568`) answers
the same question and its comment (`:548-550`) states the objection directly:

> Line numbers are deliberately KEPT: the emitted prefix is what gives the splice its
> destination range, and re-deriving section boundaries by scanning `/^## /` would be
> fence-unaware — a second markdown parser.

- **That objection is satisfied, not superseded.** It names *fence-unaware* scanning as the
  defect. `section_bounds` takes the `$fence` map as an argument and cannot run without one,
  so the property the comment protects holds by construction.
- **They stay separate because their interfaces and trust models differ**, not because the
  work was skipped. `md_section` takes a *title* and shells out to `cwf-markdown-reader`,
  and `c-`'s Site Disposition records that the **subprocess boundary is load-bearing**: its
  correctness comes from using the same rule the citation *fetch* uses. `section_bounds`
  takes an in-memory line list plus a caller-owned regex and a fence map, and has no
  subprocess. Collapsing them would either put a subprocess on the write path or break
  `md_section`'s guarantee that it agrees with the fetch.
- Recorded as a roster row in Step 13, so the next reader finds two in-tree answers to one
  question **with** a note saying which is authoritative where.

### 3. `PerlConventions` reports no line numbers
`c-` D7 axis 5 requires `PerlConventions::validate`'s compared value to include
**`line N`**, and the D4 line-model disposition table justifies converting
`PerlConventions.pm:350` on the grounds that the stale rejoin "shifts every subsequent
line number — in the validator whose entire output is `line N`".

**`CWF::Validate::PerlConventions` reports no line numbers.** `_violation`
(`PerlConventions.pm:416-426`) builds `{category, file, field, actual, expected, fix}` —
there is no `line` key and no caller adds one. The validators that *do* report positions
are `TemplateRefs` (`_violation($rel, "line $lineno", …)`, `:80`) and `SectionRefs`.

The conversion is still required, and the hazard is still real — it is a different
hazard, and a better-hidden one. `_strip_pod_and_comments` blanks a comment line to `''`
and rejoins with `join "\n"`, so today the line **count** is preserved and its output
`$code` is used for `^`-anchored multiline matching at `:294`. Convert the split without
converting the sentinel and the rejoin, and adjacent lines are **glued together** — every
`@PHASE_SET_RULES` pattern anchored on `^` then matches, or stops matching, against text
that no longer has the line structure it was written for. A violation appearing or
vanishing is the compared value; there was never a line number to compare.

Recorded here rather than left to execution because the design's stated reason for an
edit does not survive checking, and an executor who verifies the reason before making the
edit would otherwise be entitled to skip it.

**The corrections stand in `d-` alone, and `b-`/`c-` are deliberately left as they are.**
Correction 1 supersedes the mechanism `b-` FR4a and `c-` D15a both name; correction 2
supplies a step D15a assumed existed; correction 3 withdraws a stated justification in `c-`
D7 and the D4 disposition table; and 2a overrules `b-` FR4's exclusion outright. **The owner
has declined to amend the earlier files**: the later edits show the way and the git history
is the record. So `b-` and `c-` are the *superseded* record by design, not by neglect — a
reader who finds them contradicting this file is reading the history working correctly, and
`d-` is the file an executor works from.

**A second, related consequence, which this task creates.** `_strip_pod_and_comments`
deletes POD blocks with `s/^=\w+.*?^=cut\s*$//msg` — the *whole* block, newlines
included — so the line structure of `$code` already diverges from the file wherever POD
exists. This task adds `CWF::MarkdownParser`'s **first** POD block. Nothing in
`PerlConventions` reports a line, so nothing regresses; it is stated because the
`__END__`-terminated block (design Validation) sits after all code, which is the
placement that keeps `$code` unchanged, and an interleaved `=head2`-per-sub placement
would not.

## Files to Modify
### Primary Changes — the fence rule
- `.cwf/lib/CWF/MarkdownParser.pm` — add `fence_map` and `fence_unclosed`, both exported;
  add `section_bounds` (correction 2a) and `find_field_line_lines` (correction 2), and make
  `has_section` and `find_field_line` compositions over them; replace the two `/^```/`
  toggles at lines 33 and 64 with map lookups. `has_section` becomes a slurp. Gains the
  module's first POD block, after `__END__`. **No change to either existing handle.**
  - **Net effect on this file is two rules converged, not one.** The fence rule stops being
    written twice here (`:33`, `:64`) *and* the section-entry rule stops being written
    twice (`:35`, `:70`). Both are instances of the defect the task names.
  - **`has_section`'s slurp is a consequence of D2's batch signature, not a necessity of
    the rule.** Fence state at line *i* depends only on lines 0..*i*, so the rule is a
    forward scan and *could* stream; what needs the whole list is `fence_map`'s
    lines-in/state-out shape (and `$unclosed`, which `has_section` does not consume). An
    earlier revision of this file wrote "it can no longer stream", which is the claim `c-`
    corrected. Stated accurately so that a later reader revisiting this after the NFR1
    measurement is not stopped by a necessity that does not exist. `alignment-resolve`
    calls it across whole rosters, and the file sizes are small; the trade is accepted
    under R4-last, and it is a trade.
- `.cwf/scripts/command-helpers/alignment-resolve` — **closes the degradation `c-` records
  as CLOSED**. [Silently-Degrading Consumers](c-design-plan.md#silently-degrading-consumers-b-plan-fr7)
  states the gap is shut *"by calling
  `fence_unclosed` rather than by widening `has_section`"*; an earlier revision of this
  file omitted the site entirely, which would have left `fence_unclosed` an exported,
  three-valued, POD-documented public surface with **one** caller, improving one `die`
  string. The edit is on the `@skipped` branch (`:222-245`): a doc whose fence is unclosed
  routes to `@dropped` with its own reason instead of silently leaving the review set.
  Its import list at `:89` gains `fence_unclosed`. Hashed file — per-step refresh applies.
- `.cwf/lib/CWF/Validate/SectionRefs.pm` — `_blank_fenced_lines` (lines 223–249) donates
  its body to `fence_map` and becomes a caller: split, map, blank-or-keep. Its
  `($lines, $unclosed)` return shape and its caller at line 100 are unchanged; its
  `split /\n/, -1` at `:226` becomes `split /^/` (line-model conversion); its
  `:encoding(UTF-8)` slurp at `:204` is **untouched**. The amended closers plus the split
  each independently fix its measured CRLF defect.
- `.cwf/lib/CWF/Backlog.pm` — delete `_build_fence_map` (lines 129–147); repoint the
  three call sites (199, 226, 543) at `fence_map`. **No handle changes.**
- `.cwf/lib/CWF/TaskState.pm` — six loops converge (802, 831, 855, 880, 895, 915);
  `status_set`'s `die` at line 322 gains two more cases via `fence_unclosed`; **both
  write paths change** (see below). Gains a `DIAGNOSTICS` POD entry beside `status_set`.

### Primary Changes — the write path (D15/D15a/D15b/D16)
- `.cwf/lib/CWF/TaskState.pm` — `status_set` (`:312-332`) and `_task_reference_set`
  (`:745-784`): `-l` refusal, slurp, `s/\x0D\x0A?/\n/g` (correction 1), `split /^/`, parse
  via `find_field_line_lines` (correction 2), modify, `encode('UTF-8', …)`,
  `atomic_write_text` with a `stat`-read mode. **Both** idempotent early returns — `:323`
  and `:754` — gain a not-already-LF branch.
- **Deliberately not touched**: `atomic_write_text` itself, and its existing callers.
  Its `mode => 0644` default stays as it is — the fix is that these two callers pass a
  mode, not that the helper changes for everyone.

### Primary Changes — the line model (D4's second half)
Five conversions, each a split **and** its reassembly:
- `.cwf/lib/CWF/Validate/SectionRefs.pm:226` — split only, no rejoin. Covered above.
- `.cwf/lib/CWF/Validate/PerlConventions.pm:350` — split, **plus** `join "\n"` → `join ''`
  (`:364`) **plus** the blanking sentinel `$ln = ''` → `"\n"` (`:361`). See the correction
  above for what actually breaks if the sentinel is missed.
- `.cwf/lib/CWF/Validate/TemplateRefs.pm:74` — split only; `$lineno` counter unaffected by
  a retained terminator. Converted for one-model consistency, and it is one of the two
  validators that genuinely reports `line N`.
- `.cwf/scripts/command-helpers/backlog-manager:334` — `map { "$_\n" } split /\n/, $body, -1`
  becomes `split /^/, $body`. **Not a no-op deletion**: the `map` also appended a
  terminator the final line may not have had, so the "body ends in a newline" property is
  restored explicitly rather than inherited.
- `.cwf/scripts/command-helpers/cwf-apply-artefacts:600` — split, **plus** `join "\n"` ×3
  (`:614`, `:616`, `:617`) → `join ''` and the manual `.= "\n"` (`:615`) removed. This is
  the site that rewrites a user's `CLAUDE.md`.

**Explicitly unchanged, and asserted so**: `security-review-classify:199` (verdict
verifier at a trust boundary, D9), `TaskContextInference.pm:320`,
`security-review-changeset:1574`, `plan-mechanical-check:388` (all command output, and
governed by `docs/conventions/git-path-output.md`), and the `docs/skills/security-review.md:381`
documentation example.

### Primary Changes — the `.gitattributes` declaration
- `.cwf/lib/CWF/Versioning.pm` — **hosts the extracted `base-path` ladder** as
  `base_path_checked()`, added to `@EXPORT_OK`. See Step 11 for why this module and not a
  new one.
- `.cwf/scripts/command-helpers/security-review-changeset` — `doc_pathspec` (`:1493-1525`)
  loses the ladder and keeps its pathspec construction, calling `base_path_checked()`.
  Its own fail-safe consequence sentence stays at this call site.
- `.cwf/scripts/command-helpers/cwf-apply-artefacts` — `.gitattributes` added to
  `@ALLOWED_DEST_PREFIXES` (`:64-69`); a `gitattributes-entries` inventory row
  (`line-additive`) beside `gitignore-entries` (`:82-83`); the `lines` value derived at
  apply time from `base_path_checked()`.
- `.cwf/lib/CWF/Validate/Security.pm` — **the second, mirrored copy of the same
  allowlist** (`:42-47`), which an earlier revision of this file missed. Its own comment
  states the relationship: *"Mirrors cwf-apply-artefacts. Kept here so cwf-manage validate
  detects a tampered manifest without needing to invoke the helper."* `Security::validate`
  allowlist-checks every artefact `dest` (`:284-294` → `_check_path_allowlist`,
  `:312-326`), and that sub **dies** on a non-allowlisted prefix — so adding the manifest
  entry without this edit produces an `artefact:gitattributes-entries:dest` violation on
  every `cwf-manage validate`. Step 14's "validate clean" checkbox could not pass, and the
  failure would surface at the end of a fourteen-step task rather than in the step that
  caused it. Both copies change in the same step and the same commit.
- `.cwf/install-manifest.json` — the `gitattributes-entries` artefact entry. Its `lines`
  are **not** baked with a base path at generation time; see Step 10.

### Primary Changes — the convention and its validator row (D13)
- `docs/conventions/perl.md` — the line-model rule and its owes/owes-nothing discriminator.
- `.cwf/lib/CWF/Validate/PerlConventions.pm` — a rule row making `split /\n/` on file
  contents a violation over the existing `@SCAN_ROOTS`, with a hard-coded exemption list
  beside `@GRANDFATHERED` / `%PHASE_SET_EXEMPT`; **and** the `Pod::Checker` row.

### Supporting Changes
- `.cwf/docs/reference/cwf-markdown-reader.md` — the
  [fence-rule roster](../../.cwf/docs/reference/cwf-markdown-reader.md#the-fence-rule-is-triplicated)
  section becomes the single roster (design D11). (An earlier revision wrote this
  backticked, reasoning that a link here resolves relative to this file; that reason was
  wrong — `../../` reaches the repo root, as the working link in the review block below
  already demonstrates. The backtick form stays correct for the **in-code** pointers of
  Step 13, which is a different case and argued there.)
- `.cwf/scripts/command-helpers/cwf-markdown-reader` — comment only: a one-line pointer
  at the roster beside `parse_headings`. No behaviour change (design D8).
- `.cwf/scripts/command-helpers/security-review-classify` — comment only: pointer at the
  roster beside its fence scan. No behaviour change.
- `.cwf/scripts/command-helpers/security-review-changeset` — comment only: pointer at
  the roster beside `read_verdicts`, naming the failure direction (design D9). Separate
  from the `doc_pathspec` edit above, in the same file.
- `t/lib/CWFTest/Fixtures.pm` — a **`create_fence_fixtures($dir)`** builder, the fence
  corpus for this task's two consumers: `t/markdownparser.t` (which already does
  `use lib "$FindBin::Bin/lib"`) and the Step 12 driver.
  - **`create_*`, not `write_*`** — every existing helper in that module is `create_`
    (`create_task_dir`, `create_git_repo`, `create_config`, `create_templates_tree`).
  - Add it to `@EXPORT_OK`, without which neither consumer can import it, and refresh the
    module header's helper list at `:5-8`, which is already one behind
    (`create_templates_tree` is missing). `t/lib/**` has no `script-hashes.json` entry, so
    there is no manifest work here.
  - Categories: **plain LF** (the whole corpus, and the case whose absence let the
    superseded `:crlf` design measure as correct), CRLF, **lone CR**, **leading BOM**,
    no-final-newline, empty, nested, tilde, indented (three- and four-space), info string,
    unclosed, and a fence-like line inside frontmatter.
- **`t/cwf-markdown-reader.t` is NOT rewritten**, and the resulting duplication with its
  own fence fixtures is accepted deliberately — design D7 reversed the earlier
  factor-out on D8's own argument: an oracle that shares a **fixture generator** with the
  thing it checks is one edit away from making both suites wrong in the same direction at
  once, with the conformance check still green. Seven short fixture strings at two sites is
  under the Rule of Three in any case.
- `t/markdownparser.t` — the decoy regression, the fence-rule suite, the
  byte/decoded-invariance assertion, input-immutability, list/scalar/**void** context
  returns, `fence_unclosed`'s three answers in both contexts.
- `.cwf/security/script-hashes.json` — refreshed entries for every edited `.cwf/` file,
  **in the same commit as the edit**. That means the refresh (and the recorded-permission
  restore) belongs in **each** step that touches a `.cwf/` file, not batched into a
  documentation step: with per-step checkpoint commits, batching would leave every
  intermediate commit reporting a sha256 mismatch under `cwf-manage validate` — turning
  the project's loudest tampering signal into routine noise.
- Comparison driver — scratch only, via `CWF::Common::scratch_dir(266)` plus a fresh
  guarded subdirectory; committed under `evidence/` alongside its capture (Step 12).
- `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/evidence/`
  (new) — the committed comparison capture (derived values only: booleans, indices,
  hashes; never verbatim extracted text), the driver, and a short `README.md`.

- **Deletes**: _build_fence_map

  Also removed, but not as named symbols: the `map { "$_\n" }` at `backlog-manager:334`;
  the manual terminator bookkeeping at `cwf-apply-artefacts:615`; the eight-clause
  ladder's body from `doc_pathspec` (which moves rather than dies — the sub survives).

**No `t/fixtures/` tree.** `t/cwf-markdown-reader.t:6` records the repository's position:
"Every fixture is built in-test in a `File::Temp` dir; there is no `t/fixtures/` tree in
this repo (69 of 86 `t/*.t` build their inputs the same way)." A committed tree is also
the wrong carrier for four of the categories — CRLF, lone CR, no-final-newline and BOM are
*byte* properties. Under the repo-root `* text=auto` policy that is still an open owner
decision (below), a committed CRLF fixture would be normalised away by the very policy;
without it, nothing pins the bytes against an editor or a future `core.autocrlf`. Both
reasons point the same way. One generator, two callers.

## Implementation Steps

### Step 1: Baseline measurement, fixtures, and the failing test (nothing else)
- [ ] **Take the NFR1 "before" median now**, while the tree still *is* the baseline:
      five runs each of `cwf-manage validate` and `workflow-manager status`, median **and
      spread** recorded into `evidence/`. It cannot be taken later — `cwf-manage validate`
      resolves its own root with `find_git_root` and cannot be pointed at the Step 12
      extraction, so a late "before" would mean a checkout at the end of the task for an
      advisory number.
- [ ] Add `create_fence_fixtures($dir)` to `t/lib/CWFTest/Fixtures.pm` — **and to
      `@EXPORT_OK`, and to the header helper list at `:5-8`** (which is already one behind:
      `create_templates_tree` is unlisted). One file per rule-difference category: nested
      four-backtick block, tilde fence, three-space-indented opening, four-space
      (non-)opening, info string, plain LF, CRLF endings, lone CR, no final newline, empty
      file, unclosed fence, leading BOM, and a fence-like line inside YAML frontmatter.
- [ ] **Every fixture carries a `##` heading inside its fence and another outside it.**
      This is not decoration: it is what makes the fixture answerable by the oracle
      (Step 2). A fixture with no heading inside the fence cannot demonstrate anything
      the oracle can see.
- [ ] Add the Task 247 decoy fixture: an example `## Status` / `**Status**: Decoy`
      inside a nested fence, followed by the real `## Status` / `**Status**: Finished`.
- [ ] Write the decoy test in `t/markdownparser.t` against `extract_field` **and** a
      write through `find_field_line`. **Run it and watch it fail** — `extract_field`
      must return `Decoy` before the fix. A test that passes at this point is testing
      the wrong thing.

### Step 2: `fence_map`
- [ ] Move the body of `SectionRefs::_blank_fenced_lines` into
      `CWF::MarkdownParser::fence_map`. Do not retype the patterns — move them.
- [ ] **There are FOUR pushes, not two.** `SectionRefs.pm:228` (fence interior), `:238`
      (backtick opener) and `:242` (tilde opener) all push `''`; `:245` pushes `$line`.
      **Three become 1, one becomes 0.** Converting only the first `''` and the `$line` —
      which is what "the two push statements" invited — leaves `:238`/`:242` pushing `''`,
      i.e. **false**, so every fence *opening delimiter* classifies as outside the fence.
      That silently inverts D2's delimiter-is-inside convention, stops
      `_blank_fenced_lines` blanking opener lines (a live change to what `cwf-manage
      validate` scans), and is **invisible to the Step 2 conformance test**, because a
      delimiter line is not a heading and never appears in the oracle's heading set.
- [ ] Assert both the opening **and** closing delimiter indices are 1, for backtick and
      tilde fences. This is the assertion that would have caught the above.
- [ ] **The two closing patterns end `[ \t]*\R?\z`** (design D4) — **not** the
      `[ \t]*\r?\n?\z` an earlier revision of this file specified, which the Constraints
      now prohibit by name ("do not hand-roll a line-terminator alternation"). `\R` is
      `(?>\x0D\x0A|\v)`, core since 5.10, and `/a` does not restrict it. That is the only
      pattern edit. Both openers already tolerate a terminator (`` [^`]* `` accepts one;
      the tilde opener is unanchored at the end), so nothing else changes.
- [ ] **Change no handle.** No `binmode`, no layer list on any existing `open`, and
      specifically **do not touch `SectionRefs::_slurp`'s `:encoding(UTF-8)`**
      (`SectionRefs.pm:204`) — that pin is deliberate and carries its own comment. Design
      D4 records that a `:crlf` layer was planned and measured out: paired, it rewrites
      every LF file as CRLF; read-only, it normalises every CRLF file to LF. It
      translates, it does not preserve. (`fence_unclosed`'s `<:raw` in Step 3 is not an
      exception to this: that handle is new in this task, and `:raw` is not a
      line-ending layer.)
- [ ] **`fence_map` reads its argument and never writes to it.** No `chomp`, no
      `s///`, no per-line copy, and no normalising helper. This is not a style preference:
      moved to `fence_map(\@lines)` the loop becomes `for my $line (@$lines)`, where
      `$line` **aliases the caller's element**. `find_field_line` returns that same array
      to `CWF::TaskState`, which prints it back to the file — so any in-place strip
      collapses every workflow file the tooling writes into one physical line. Adjusting
      the pattern means the hazard does not exist rather than being guarded against.
- [ ] Leave the six `chomp(my $t = ...)` in `CWF::TaskState` alone. Measured: `chomp` on a
      CRLF line leaves the `0d`, so they are half-correct on CRLF input — which is the
      status quo, is unreachable from the all-LF corpus, and is recorded in the D11 roster
      and `BACKLOG.md` rather than fixed here. The fence rule no longer consults the
      chomped value, so this does not affect it.
- [ ] Return `(\@state, $unclosed)` in list context and `\@state` in scalar context via
      `wantarray` (design D2). **Void context is the third case and is documented and
      tested**, not left to whatever the `if`/`else` happens to do — `wantarray` returns
      true, false, *or* `undef`.
- [ ] Comment the ASCII-only invariant as the load-bearing property and `/a` as its
      guard — **not** as the thing excluding U+00A0 from `[ \t]`, which it is not
      (design D5), and **not** as restricting `\R`, which it also is not.
- [ ] Add both `fence_map` and `fence_unclosed` to `@EXPORT_OK`.
- [ ] Suite:
      - fence classification over every generated fixture;
      - **input immutability**: after `fence_map(\@lines)`, `@lines` is byte-identical —
        asserted on the LF and CRLF fixtures. Nothing in the loop writes, so this asserts
        a structural property rather than guarding a mutation; it is the tripwire for
        anyone who later reintroduces a `chomp` or an `s///` here, which is how the first
        two drafts of this task went wrong;
      - **conformance against the oracle, at the only lines the oracle can rule on.**
        `cwf-markdown-reader` has no per-line fence output: its commands are `sections`,
        `sections --json`, `section`, `frontmatter`, and the fence rule inside
        `parse_headings` is observable *only* as which headings it omits. Asking for a
        per-line classification would mean adding an output mode to the hashed script
        that D8 exists to leave alone. So: run `cwf-markdown-reader sections --json` over
        each fixture and assert its heading set equals the heading-shaped lines
        `fence_map` leaves unfenced, above the frontmatter boundary. This is weaker than a
        full map comparison and that is stated, not hidden — it is the strongest
        comparison the oracle can answer, and it is exactly the property the consumers
        depend on;
      - **take the frontmatter boundary FROM the oracle, never recompute it.**
        `frontmatter_end` is a private sub of `cwf-markdown-reader` (`:238`, called at
        `:194`) and no command reports it — `sections --json` emits only
        `{file, headings:[{line, level, title}]}`. Reimplementing its rule here would put
        a second copy of the reader's frontmatter logic beside the fence rule this task
        exists to de-duplicate, which is the same parallel-implementation defect one
        subject over. Use `cwf-markdown-reader frontmatter FILE` (`cmd_frontmatter`,
        `:388`) and derive the offset from its output; or drop the index filter entirely
        and pin the frontmatter fixture's divergence the way lone CR is pinned;
      - the frontmatter **and lone-CR** fixtures asserted as **expected divergence**
        (design D8). Lone CR because the oracle splits on `/\r\n|\n|\r/a` while neither
        `readline` nor `split /^/` breaks on CR, so the two disagree on how many lines
        exist before any fence question is asked — assert the divergence, do not converge
        it. **This is unchanged by the line-model convergence**, which is worth stating:
        `split /^/` does not close it either;
      - the same fixture read as bytes and as decoded text yielding identical maps;
      - scalar context returns the arrayref; void context is exercised and asserted
        harmless;
      - **empty input returns `([], 0)`** — a two-element list whose first element is an
        empty arrayref, *not* an empty list. Assert `scalar(@got) == 2`. A `wantarray`
        slip that returns a genuinely empty list binds both `$state` and `$unclosed` to
        `undef`, and `next if $fence->[$i]` then autovivifies instead of dying.

### Step 3: `fence_unclosed`
- [ ] `fence_unclosed($file_path)`: **`open my $fh, '<:raw', $file_path`** — design
      Interface Design. `:raw` states the intent exactly: the function round-trips
      nothing, it returns a scalar, and D5 establishes the rule gives the same answer for
      bytes and characters. A plain `open` would instead inherit the ambient lax `:utf8`
      from `PERL5OPT=-CDSLA` *including its malformed-sequence warning*, on a diagnostic
      path where that warning is noise. This is a **new** handle, so it is not caught by
      the "change no existing handle's layers" prohibition, and `:raw` is not a
      line-ending layer.
- [ ] **The return shape is `wantarray ? (undef, "$!") : undef` for the unopenable case**,
      1 or 0 otherwise. This supersedes the bare `return;` an earlier revision of this
      file specified: a bare `return;` has no slot for the reason, and `status_set`'s
      message is required to name it.
      - **`return (undef, $!)` unconditionally is the trap, and is rejected.** In the
        scalar context the sole call site uses (`TaskState.pm:322`), that yields `$!` — a
        *truthy string* — so "cannot read the file" would report as "the fence is open":
        the precise conflation this function exists to prevent, reintroduced by the fix
        for it.
      - It is also **not** `return undef`, which is the one-element list `(undef)` and
        therefore *true* in list context. The chosen shape's list form has two elements
        and its first is the answer.
- [ ] **Check the read, not just the open.** `open '<', $dir` **succeeds** on Linux and
      the read then fails; so does an EIO. An unchecked slurp yields `undef`, `fence_map`
      splits `undef` (uninitialized warning), and the function returns **0** — "no
      unclosed fence" — so `status_set` would report "no such **Status** field" for a path
      it could not read. That is the exact conflation this function exists to remove,
      reintroduced one layer down. Assert `defined $content` and check `close`/`$!`, and
      route any read failure to the unopenable return.
- [ ] **Normalise on this path too** (design D15a): **`s/\x0D\x0A?/\n/g`** — *not*
      `s/\R/\n/g` — before `fence_map`, so the fence question is asked about the same bytes
      the write will produce. Asking it of the un-normalised text would let a CRLF file's
      answer differ from its own post-write state.
      - **The narrow form is mandatory here, not merely preferable.** This handle is
        `<:raw`, so the transform runs over **bytes**, and `\R` matches the byte `0x85` —
        which is a UTF-8 continuation byte. Measured: `78 E2 81 85 79 0A` → `78 E2 81 0A 79
        0A`, splitting U+2045 mid-sequence. See correction 1.
- [ ] **Do not claim byte/decoded invariance for this path.** D5 establishes that invariance
      for `fence_map`'s ASCII-only *patterns*; it does not extend to the transform. With the
      narrow form the two paths agree because `\x0D` and `\x0A` are ASCII and cannot occur
      inside a multi-byte sequence — which is the reason it is safe, and is the reason to
      state rather than the invariance.
- [ ] **Why this function exists at all, not just why it is exported.** The smaller-looking
      alternative is inlining `CWF::TaskState::_read_lines` (`:723-729`) plus `fence_map`
      in list context at the `die` site. Rejected on two counts: `_read_lines` returns `()`
      for an **empty** file as well as an unopenable one, so a zero-byte wf file would be
      reported "cannot read" — reintroducing a conflation at the site built to remove one;
      and it has the same unchecked-read defect as above, which would then live inline in
      a status-setter rather than behind a contract that can state it. The three-valued
      function is the smaller *correct* option, not the smaller one.
- [ ] **Comment the two reuse caveats, and put both in the POD** (Step 13) — they are
      interface properties now that the function is exported, and a code comment does not
      travel with a reuse.
      - **TOCTOU**: `alignment-resolve` has already probed the file, so this is a second
        read; safe *because* it only selects a disposition on a path that degrades either
        way. A future caller consulting it on a decision path inherits a
        time-of-check/time-of-use gap.
      - **Unbounded slurp**: the function reads the whole file, so it is unsuitable for
        input of unbounded size. `c-` carries this sentence and an earlier revision of this
        file dropped it while applying its companion findings; it is restored rather than
        left to the design file alone.
- [ ] Tests: all three answers, including a nonexistent path returning `undef` in scalar
      context (not 0 — returning 0 there would reinstate the conflation), **and a
      directory path**, which is the case that exercises the read check rather than the
      open check.
- [ ] **Assert the unopenable case in LIST context too**: two elements, first `undef`,
      second the errno string. The scalar `undef` check above is satisfied *identically*
      by `return undef`, so on its own it cannot detect the thing the chosen shape was
      picked to prevent — the difference lives entirely in list context. Same technique
      Step 2 uses one step earlier for the `wantarray` slip.

### Step 4: `SectionRefs` — the donor becomes the caller
- [ ] `_blank_fenced_lines($src)` keeps its name, its string argument and its
      `($lines, $unclosed)` return: **`split /^/`** (line-model conversion, `:226`), call
      `fence_map`, then blank or keep per line.
- [ ] **Check the trailing-phantom dependency and record it.** `split /\n/, -1` invented a
      trailing empty field for any string ending in a newline; `split /^/` does not. Verify
      no loop bound, `$#`, or count comparison here depended on it. This sub does not
      rejoin, so the conversion is the split alone.
- [ ] **The change closes a live defect here.** Measured on the current code: given a CRLF
      source, `_blank_fenced_lines` returns `unclosed=1` and blanks every line from the
      opening fence to EOF, because `split /\n/` leaves a `\r` that `[ \t]*\z` cannot
      match. Assert that directly — a CRLF fixture must produce the same map as its LF
      twin — rather than letting it ride in as a side effect nothing names. Note **either
      half of D4 fixes this one instance**; they are kept together because only the split
      removes the class.
- [ ] Leave `_slurp`'s `:encoding(UTF-8)` (`:204`) exactly as it is.
- [ ] Verify indices are preserved — its violation reports say "line N" and the caller
      at line 100 counts on it. `SectionRefs` is one of the two validators that genuinely
      reports a position; see the correction at the top of this file.
- [ ] `prove t/cwf-manage-section-refs-guard.t t/validate-section-refs.t` — the second is
      the unit test of the module whose body is being donated away and whose closing
      patterns change; running only the guard test leaves it unexercised.

### Step 5: `MarkdownParser`'s own two scans
- [ ] `find_field_line`: slurp as now, `fence_map` the lines, replace the toggle with
      `next if $fence->[$i]`. `@all_lines` returns **unmodified** — this is a signature,
      not an implementation detail, and Step 2's immutability assertion is what keeps it
      true. It round-trips byte-identically **with respect to the text it was given**;
      the conversion on the writer path happens in `TaskState`, before this sub is
      called and after it returns, which is the amended form of the Constraints' round-trip
      clause.
- [ ] **Add `section_bounds(\@lines, $section_re, $fence)`** (correction 2a) returning
      `($start, $end)` or `()`. This is the **one** section-scoping rule, and it is what
      makes the composition a reduction: `:35` and `:70` today implement the same
      first-`$section_re`-match-outside-a-fence rule independently.
      - `$start` is the first index where `$section_re` matches and `$fence->[$i]` is false.
      - `$end` is the next `/^## /` outside a fence, or `$#$lines`.
      - **Assert behaviour preservation directly**, because this is a rewrite of two
        callers at once: both subs take the *first* match and neither looks past it, so one
        `$start` is the line both find today. `has_section` ignores `$end` entirely.
- [ ] **Add `find_field_line_lines(\@lines, $section_re, $key_re)`** — `section_bounds`,
      then `$key_re` over `$start+1 .. $end`. This is correction 2's door and what Step 8
      depends on.
- [ ] **`find_field_line` becomes a wrapper**: slurp, `split /^/`, delegate. Its signature,
      its `($idx, $value, @lines)` return and its callers are unchanged.
- [ ] `has_section` becomes a slurp plus **`my @b = section_bounds(\@lines, $section_re,
      $fence); return @b ? 1 : 0;`** — list assignment, literal `1`/`0`. **Not**
      `defined section_bounds(...)`: that forces scalar context, where the sub's list return
      yields `$end` through the comma operator, and it returns `''` rather than `0`.
      - **State the slurp's reason accurately**: it is D2's batch signature that wants the
        whole list, not the rule — fence state at line *i* depends only on lines 0..*i*, so
        the rule is a forward scan and could stream. Accepted under R4-last; a trade, not a
        necessity.
      - **Record the reuse caveat, because the input set is host-supplied.** `has_section`
        today streams and returns at the **first** match (`:35`), so a pathological file
        costs one line of memory; after this it reads the whole file first. Its
        highest-volume caller is `alignment-resolve:244`, whose roster comes from
        `resolve_project_docs_root()` — a **host-configurable** key (`:182-187`), globbed at
        `:193-199`. Safe here because the enumerated docs roots hold small, project-authored
        markdown; **audit any future reuse of `has_section`, `fence_map` or `fence_unclosed`
        on a path where the file set is not size-bounded.** That sentence goes in the POD
        `DESCRIPTION` (Step 13), not only here — this prose is not where a later reuser
        looks.
- [ ] **Preserve `has_section`'s documented unopenable contract**: `open ... or return 0`
      (`MarkdownParser.pm:25-29` — "including unopenable — the caller is expected to have
      probed readability separately"). The rewrite is exactly where a `die` or a bare
      `return` creeps in, and `alignment-resolve` calls it across whole rosters, where
      one unreadable file would then abort the sweep instead of scoring 0. Test it on a
      nonexistent path.
- [ ] **Close the `alignment-resolve` degradation**
      ([Silently-Degrading Consumers](c-design-plan.md#silently-degrading-consumers-b-plan-fr7):
      *"Gap now CLOSED, by calling `fence_unclosed` rather than by widening
      `has_section`"*). On the `@skipped` branch (`:222-245`), a doc whose fence is
      unclosed routes to `@dropped` with its own reason instead of silently leaving the
      review set; add `fence_unclosed` to the import list at `:89`. Cost: one extra read,
      on the failure path only. **This is also what makes `fence_unclosed`'s exported,
      three-valued, POD-documented surface earned rather than speculative** — without it
      the function has one caller and improves one `die` string, which is the configuration
      `c-` was warned about and resolved.
- [ ] The decoy test from Step 1 now passes. Re-run it and confirm it changed state.
- [ ] `prove t/markdownparser.t t/alignment-resolve.t` — the second now covers a new branch.

### Step 6: `Backlog`
- [ ] Delete `_build_fence_map`; repoint lines 199 and 226.
- [ ] **Line 543 needs `scalar`**: `return (\@lines, _build_fence_map(\@lines));` is a
      list return, so a bare `fence_map` call flattens it to
      `(\@lines, $state, $unclosed)`. Both current callers (`Backlog.pm:413`, `:465`)
      destructure two scalars, so `$fence` still binds to the arrayref and `$unclosed` is
      silently dropped — the failure is **latent, not live**: a mismatched arity between
      the sub's two return branches, waiting for a third caller. Write
      `scalar fence_map(\@lines)`. (An earlier draft of this plan claimed callers would
      receive a boolean as their fence map; that was wrong, and an overstated failure
      mode teaches its executor to discount the ones that hold.)
- [ ] Grep for any other list-context call introduced in this step, for the same reason.
- [ ] **This is a semantic widening, not only an arity fix.** `_build_fence_map`
      (`Backlog.pm:133-147`) recognises only `/^```/` at column 0: no tilde fence, no 0–3
      space indent, no closer-length match, no info-string rule. Its delimiter treatment
      *does* match the donor (opener and closer both inside), so that half is a clean swap;
      the rule **width** is not. `Backlog`'s map feeds the serialiser as well as the
      parsers, so this is a round-trip question over `BACKLOG.md`. Fixture a tilde block
      and an indented opener, both directions.
- [ ] `prove t/backlog-tree-parse.t t/backlog-tree-validate.t t/backlog-roundtrip-live.t
      t/backlog-manager.t`.

### Step 7: `TaskState` — the fence convergence
- [ ] `_collect_review_states`: **one** map for all three of its loops (design D12).
      Note this changes fence-parity semantics for the two sub-range loops — today each
      resets `$in_code = 0` at `$from`; under one whole-file map they inherit. The effect
      is null, but **not** because "`$from` is never inside a fence" — that is false, as
      `$from` is `$last_plan_block + 1` and that line can be a fence *opening* delimiter,
      which D2 counts as inside. The argument that holds: the whole-file map's parity at
      `$from` is 0 whenever `$last_plan_block` is outside a fence, and in the delimiter
      case today's local loop toggles on that same line and `next`s, giving an identical
      skip. Still a semantic change, not a mechanical substitution — assert it with a
      fixture covering both the ordinary and the delimiter case.
- [ ] `_task_reference_key_scan`, `_task_reference_insert_point`,
      `_has_deferred_code_review`: one map per sub. **Do not** thread `$fence` through
      private signatures to share maps across subs (design D12 — R4 ranks last).
- [ ] `_has_deferred_code_review` and the `SectionRefs` loop iterate values; give them
      `for my $i (0 .. $#$lines)`.
- [ ] **These two subs drive a rewrite, not a read.** `_task_reference_key_scan`'s
      `$loose` becomes `$lines[$loose] = $new` (`:767`); `_task_reference_insert_point`'s
      `$insert` becomes `splice @lines, $insert, 0, $new` (`:772`). Strict fencing moves
      both indices, and not only safely: `_task_reference_insert_point`'s
      `last if $t =~ /^## /` (line 839) today terminates on a `## ` inside a `~~~` block,
      because tilde is invisible to `/^```/`; under `fence_map` that block is fenced, the
      scan runs on, and the splice lands elsewhere. Fixture both directions.
- [ ] `status_set` (line 322): **six** distinct failure classes once Step 8 lands, and they
      are enumerated in one place — here — because they are documented in one place
      (Step 13's `DIAGNOSTICS`):
      1. invalid status value (existing, `:318`);
      2. no such `**Status**:` field (existing, `:322`);
      3. unclosed fence — new;
      4. cannot read the file, naming the errno — new;
      5. refusing a symlinked target — new, Step 8;
      6. cannot `stat` the target — new, Step 8.
- [ ] **`status_set` does NOT call `fence_unclosed`, and this reverses an earlier revision
      of this file.** D6 argued that function into existence against "inline a slurp plus
      `fence_map` at the `die` site", and the pricing was right **against the writer as it
      then was**: `status_set` reached the field through `_find_status_line`, held no lines,
      and a slurp would have been new. **Step 8 changes the premise** — the sub now slurps,
      normalises and splits *before* it parses, so at the `die` site it already holds
      `@lines`.
      - Class 3 comes from `my ($fence, $unclosed) = fence_map(\@lines)` over the lines in
        hand — **no second read**. Step 7 applies exactly this pattern a few bullets later
        for `review_complete`'s guard.
      - Class 4 comes from **the checked slurp in Step 8**, which reports its own errno and
        cannot survive to the parse; a later re-read could not report it anyway.
      - What this removes: one extra read per failing `status_set`; the mixed-provenance
        answer where a `<:raw` byte pass and a decoded write pass disagree about one file;
        and the TOCTOU gap this plan would otherwise concede between the two reads.
      - **`fence_unclosed` still exists and is still exported** — `alignment-resolve` needs
        the path-taking form (Step 5), and that is the consumer that earns the surface. What
        changes is that the POD must not cite `status_set` for its errno branch (Step 13).
- [ ] The message **names the class only**: no line number (the map's answer is a boolean
      and cannot supply one) and **no echo of the line** (it is model-written markdown from
      the artefact under review, and this string is read by an agent).
- [ ] **Two exemptions from the no-echo rule, both named** — a rule with one stated
      exemption and two unstated ones will be read as a rule with one exemption.
      - **`$!` is exempt**: a libc string is neither untrusted nor artefact content.
      - **`$file_path` is exempt**: it is caller-supplied (from `cwf-set-status`'s `@ARGV`),
        not content read out of the artefact. Existing class 2 already echoes it
        (`TaskState.pm:322`) and Step 8 adds two more echoes, so leaving it
        undispositioned under a rule written for this exact message set is what makes the
        rule ambiguous.
      - **Record the residual, because this repo already treats it as real.** A POSIX
        filename may contain a newline, and `alignment-resolve:205-210` sanitises **every**
        filename-derived emitted value for precisely that reason — *"a file planted in the
        project-owned docs root could otherwise emit a fence-initial line by the back
        door"*. These messages go to STDERR on a dying path rather than into a structured
        report, which is why the exemption is accepted rather than a sanitiser added. A
        future caller routing this string into a report inherits the problem, and this is
        where it is written down.
- [ ] **Step 8's `-l`/`stat` run first, which changes an existing message class.** A
      missing file today reaches class 2 ("No **Status**: field found in …"); with the
      `stat` ahead of the parse it becomes class 6 ("Cannot stat …"). That is the better
      message, and it is a **behaviour change to an existing string** — check
      `t/cwf-set-status.t` for a pin on the old one and update it deliberately rather than
      discovering it as a failure.
- [ ] **`review_complete`'s unclosed guard lands here** (design D10), not in the
      measurement step. It refuses to return 1 when `fence_map` reports `$unclosed` for the
      file it judges. It lives in this module (`:642`), which this step already edits, so
      siting it in Step 12 would mean a third edit-plus-hash-refresh-plus-checkpoint on one
      file *and* a behaviour change to a function that step is simultaneously measuring,
      with no stated ordering against the driver run.
- [ ] `prove t/checkpoint-anchor.t t/cwf-set-status.t t/statusaggregator.t
      t/status-terminality.t t/phase-set-consumers.t`.

### Step 8: `TaskState` — the write path
**This step replaces an instruction the previous revision of this file gave in bold:
"Leave both write paths exactly as they are."** That was correct under the superseded
preservation contract, where the write edited one line. Under FR4a it re-emits every line
of the document, so a `print` or `close` failure after `open '>'`'s immediate truncation
loses the document rather than one line's worth of near-identical content.

- [ ] **Refuse a symlinked target first**, in both writers: `croak … if -l $file_path`,
      matching `backlog-manager:459-460` and `:672-673` (two sites, same idiom, comment
      *"atomic_write_text would otherwise rename through"*). Record the residual TOCTOU
      rather than implying it is closed. **Order matters**: `stat` follows symlinks, so
      without the `-l` first, the mode copied onto the replacement would be the link
      *target's*, not the entry's.
- [ ] **`croak`, not `die`, for every new failure site in this module.** `backlog-manager`
      is a *script*, where plain `die` is right; `CWF::TaskState` is a **module**, and
      library code throws with `Carp::croak` so the reported file and line blame the caller
      rather than a line inside the module. This is not an imported house style:
      `TaskState.pm:7` already does `use Carp qw(carp croak)`, and `_task_reference_set` —
      one of the two subs this step edits — already reports its write failures with `croak`
      (`:771`, `:776`, `:781`, `:782`). Copying the script's `die` would put a `die` and a
      `croak` in one sub for adjacent failures on the same write path. This step makes the
      same argument for the checked `print`/`close` ("finishes applying a rule already in
      this module, one sub away") and must apply it to the reporting mechanism too.
      - **`status_set`'s existing `die`s (`:318`, `:322`) stay `die`**, and that is a
        deliberate non-change: Step 7 adds messages to that set, and converting the set is
        a separate, wider edit with its own test surface (`t/cwf-set-status.t` pins
        messages). New sites `croak`; the existing set is left alone and the split is
        stated rather than left to look like an oversight.
- [ ] **Read the mode by `stat` and pass it explicitly; abort if the `stat` fails.**
      `atomic_write_text`'s `mode => 0644` default (`ArtefactHelpers.pm:56`, chmod'd
      unconditionally at `:77`) is **wider than a workflow file under this project's
      `umask 0077`**. Measured: every `.md` in this task directory is `0600`. Falling back
      to the default would make every task document group- and world-readable on the first
      `status_set` — a silent, permanent widening produced by a line-ending change, and one
      NFR4 structurally cannot catch because workflow files are not in
      `script-hashes.json`.
- [ ] **The mode is preserved, not hardcoded to 0600.** Assert on **two** fixtures, `0600`
      and `0640`. A single-fixture test passes identically against a hardcoded constant,
      which is the wrong fix (it would narrow a mode a user deliberately widened).
- [ ] **Normalise before parsing** (design D15a): slurp, **`s/\x0D\x0A?/\n/g`** over the
      whole blob, split `/^/`, *then* parse **through the lines-taking door**. The order is
      slurp → transform → split → parse → modify → encode → atomic write. Parsing first and
      normalising after would leave the writer choosing terminators per line, which is the
      mixed-terminator defect FR4a exists to close.
      - **The door is `find_field_line_lines` (correction 2), and it is why this step edits
        `MarkdownParser.pm`.** `find_field_line` opens the file itself, so without the
        sibling there is no way to hand it normalised text. The tempting shortcut —
        normalise into `$text` but keep calling `_find_status_line($file_path)` — passes
        every CRLF fixture and **destroys a lone-CR document**, because the parser sees one
        line where the normalised blob has *n*.
      - A blob transform has no line model at all, which is why it is this and not a
        CR-aware split: adding a third line producer would contradict the input contract
        and push CR-awareness into `fence_map`'s domain, where D8 keeps it out.
      - **`\x0D\x0A?` matches CRLF before lone CR** — the `?` is greedy — so a CRLF file
        yields one `\n` per line, not two. Verified. This is the property `\R` was chosen
        for, retained without `\R`'s width (correction 1).
      - **It does not add a missing final terminator.** A file ending without one still
        ends without one. Fixture it.
      - **Fixture the content-preservation direction explicitly**: a lone-CR workflow file
        whose non-status content is asserted **byte-for-byte identical** after the write —
        not merely that its terminators came back LF. Terminator-only assertions are
        exactly what the shortcut above satisfies.
- [ ] **Encode before writing.** `atomic_write_text` does `binmode($tmp, ':raw')`
      (`:71`), so it takes **bytes**; `@lines` arrive from a plain `open` under
      `PERL5OPT=-CDSLA`, i.e. decoded characters. Printing a decoded string to a `:raw`
      handle writes each U+0080–U+00FF codepoint as **one byte** — Latin-1 where UTF-8 is
      expected — producing invalid UTF-8 **with no warning**; only codepoints above U+00FF
      raise `Wide character in print`, which is exactly the wrong way round for finding
      it. Both existing callers encode first (`Backlog.pm:380`,
      `plan-mechanical-check:144`). Write
      `atomic_write_text($path, encode('UTF-8', $text), mode => $mode)`.
      - Assert on a **workflow-file** fixture containing U+00B1, and a second containing a
        codepoint above U+00FF. The first is the one that fails silently.
- [ ] **`status_set`'s idempotent early return normalises** (design D15b). As it stands
      `return 0 if $current eq $new_status` (`:323`) fires before any write, so a CRLF
      workflow file already at its target status is never normalised — no matter how many
      times it is set. AC3a tests read-modify-**write**, so the case is structurally
      invisible to it: both readings pass. The branch stays idempotent *in content* — it
      still never rewrites the status line — but writes once when the on-disk terminators
      are not already LF, after which the early return holds forever.
      - Fixture: a CRLF workflow file set to the status it already holds, asserted LF
        afterwards **and** asserted to still report `0` (unchanged), so the normalisation
        does not leak into the return contract.
- [ ] **`_task_reference_set` has the same bypass, and it is fixed too.** `TaskState.pm:754`
      — `return 0 if $current eq $value` — fires before any write, for the identical reason
      `:323` does, so a CRLF wf file whose anchor or reviewer list already holds its target
      value is never normalised. An earlier revision of this step named `:323` only: two
      writers, one rule, applied to one of them, in the step whose thesis is that *both*
      write paths change. Extend the branch to `:754` and fixture it.
- [ ] **The checked-write property now comes from the helper, and the assertions must
      follow it there.** Once both writers route through `atomic_write_text`, neither
      contains a `print` or a `close` — the helper owns both, checks both, and unlinks the
      temp on failure (`ArtefactHelpers.pm:72-75`); this step puts the helper out of scope.
      So an earlier revision's "simulate a `print` failure and a `close` failure" named a
      path this step deletes, and its neighbouring bullet instructed preserving code the
      same step removes. **Assert the property through a failure the caller can actually
      trigger**: an unwritable containing directory (temp create or `rename` fails). The
      target is byte-identical afterwards and the call dies. That is the property `open '>'`
      could not have and the whole reason for the change; the mechanism is the helper's.
- [ ] **Name the partition in the code comment** (design D16): these writers are confined
      by **what the target contains**, not by where it lives. `cwf-set-status:11-20` is an
      arity check that passes `@ARGV` straight through, and `status_set` performs no path
      check at all — it proceeds on finding a `**Status**:` line. A file carrying that line
      *is* a workflow file by CwF's own reckoning; there is no registry to consult.
      **Rejected: a path allowlist at the writer** —
      `ArtefactHelpers::validate_write_path_allowlist` (`:93-106`) refuses absolute paths,
      which is exactly what the recorded guidance tells `cwf-set-status` callers to pass,
      so adopting it would break the documented invocation.
- [ ] **Delete `_task_reference_set`'s second read at `TaskState.pm:758`.** In the
      field-absent branch — which is the **first-time** anchor/reviewers set, i.e. the
      common path — the existing code discards `@lines` and re-reads the file
      (`@lines = _read_lines($file_path);`), then scans, splices, and writes **that** array.
      Left in place it defeats the whole step:
      - on a **CRLF** wf file the inserted `- **$key**: $value\n` is bare LF among CRLF
        lines, so the write emits **mixed terminators** — precisely the defect FR4a exists
        to close, silently;
      - on a **lone-CR** file `_read_lines` returns one line, `_task_reference_insert_point`
        never matches `/^## Task Reference/`, and the sub croaks *"No ## Task Reference
        section"* against a file that has one.

      Reuse the normalised `@lines` from the split. This is the same "removes a double read
      on the write path" argument correction 2 already makes for `find_field_line`, applied
      to the branch it missed. **Fixture the insert path, not only the replace path**, on a
      CRLF file, asserting uniform LF.
- [ ] **Factor the recipe into two private helpers rather than writing it twice.** The
      prologue is identical for both writers — `-l` refusal, `stat` mode, checked slurp,
      `s/\x0D\x0A?/\n/g`, `split /^/` — as is the epilogue: `encode('UTF-8', join '',
      @lines)` then `atomic_write_text(…, mode => $mode & 07777)`. Stating each rule once in
      prose and then saying "both writers" is discharged by copying seven lines.
      ```
      _read_normalised_for_write($file_path) -> (\@lines, $mode)   # refusal, stat, slurp, transform, split
      _write_normalised($file_path, \@lines, $mode)                # encode, atomic write
      ```
      - **The module already keeps a shared private read** (`_read_lines`, `:723-729`), so
        this is that idiom, not a new one.
      - **Rule of Three is reached**: two writers plus `fence_unclosed` all carry the
        terminator transform.
      - **The trade favours factoring here specifically because the duplicated lines are
        *ordered* and safety-relevant.** `_task_reference_set` gaining `stat`-before-`-l` in
        the wrong order, or missing the `mode` argument, is a silent permission widening
        that this plan itself says NFR4 structurally cannot catch. Cost: two private subs
        and one indirection at each call site.
- [ ] **Failure fixture**: an **unwritable containing directory** — the temp create or the
      `rename` fails — leaves the target **byte-identical** and the call dies. (An earlier
      revision asked for simulated `print` and `close` failures; those name a path this step
      **deletes**, since `atomic_write_text` owns and checks both and is out of scope.)
- [ ] **Add the imports.** `CWF::TaskState` has `use CWF::MarkdownParser qw(find_field_line);`
      (`:11`) and no `Encode`, no `ArtefactHelpers`. This step introduces
      `find_field_line_lines`, `fence_map`, `encode` and `atomic_write_text` into it. The
      plan is explicit about `alignment-resolve`'s import list and `SectionRefs`'
      `@EXPORT_OK`; be equally explicit here.
- [ ] **Accept the helper's own `die`s as they are.** `atomic_write_text` throws plain `die`
      with a `[CWF] ERROR:` prefix (`ArtefactHelpers.pm:62,73,75,78,84`), so the write path
      carries both `croak` (this module's new sites) and `die` (the helper's). That mix is
      accepted rather than smoothed: the helper is out of scope, and wrapping its
      exceptions to re-report them would add a layer for cosmetic consistency.
- [ ] **Non-goal**: a general write-path refactor. Only the two writers FR4a binds change.
      `atomic_write_text`'s existing callers are untouched and the helper's default is
      unchanged.
- [ ] `prove t/cwf-set-status.t t/checkpoint-anchor.t t/taskstate*.t`.

### Step 9: The remaining line-model conversions
Each is a split **and** its reassembly; each records its trailing-phantom check per site
(design Validation).

- [ ] `backlog-manager:334` — `map { "$_\n" } split /\n/, $body, -1` → `split /^/, $body`.
      **The `map` deletion is not a no-op**: it also *appended* a terminator the final line
      may not have had, so restore the "body ends in a newline" property explicitly.
      Fixture a body with and without a final newline.
- [ ] `PerlConventions.pm:350` — `split /^/`, **`join ''`** (`:364`), **and the blanking
      sentinel `$ln = ''` → `"\n"`** (`:361`). Missing the sentinel glues adjacent lines
      together in `$code`, which is matched `^`-anchored at `:294` — see the correction at
      the top of this file for why the design's stated reason (a shifted `line N`) does not
      apply to this module and what does.
      - The shebang branch (`:353-355`) pushes `$ln` unchanged and is unaffected: under
        `split /^/` the shebang keeps its own terminator.
- [ ] `TemplateRefs.pm:74` — `split /^/`. Scan-only with a `$lineno` counter; the retained
      terminator cannot affect `$TOKEN`. Converted for one-model consistency, not to fix
      anything — and this **is** one of the two validators whose output is `line N`, so its
      counter is the axis-5 compared value.
- [ ] `cwf-apply-artefacts:600` — `split /^/`, **`join ''` at `:614`, `:616`, `:617`**, and
      the manual `.= "\n"` at `:615` removed. Left as-is this **doubles every newline in a
      file it writes back to the user's `CLAUDE.md`**. Compare `--dry-run` output byte for
      byte over a fixture set containing both a legacy blockquote block and an
      already-wrapped one; a doubled newline is invisible to a line-count check.
- [ ] **Assert the rewrite did not spread past its discriminator.**
      `security-review-classify:199`, `TaskContextInference.pm:320`,
      `security-review-changeset:1574`, `plan-mechanical-check:388` and
      `docs/skills/security-review.md:381` are confirmed **unchanged**.
      `security-review-classify` is the instructive one: its patterns
      (`` /^\s*(`{3,})\s*$/ ``) already tolerate a retained terminator, so the conversion
      would be behaviour-neutral — which is the argument *against* making it. It is the
      verdict verifier at a trust boundary, D9 prohibits converging its fence rule, and
      editing it costs a hash refresh plus a re-review of a security-critical parser to buy
      nothing. It classifies and discards; it has no line-model obligation.

### Step 10: `.gitattributes` — the shared derivation
- [ ] **Extract the ladder, and state where it lands.** `doc_pathspec`
      (`security-review-changeset:1493-1525`) is a **private sub in a script** — not
      `use`-able — that returns git pathspec magic rather than a validated value, and
      `grep -rn "base-path" .cwf/lib/` returns **nothing**. "Share the validator" is
      therefore a deliverable, not a citation: extract, repoint, register. Left unstated,
      an implementer satisfies the words with a copy and a comment, which is FR1's own
      defect one layer up.
- [ ] **Host it in `CWF::Versioning` as `base_path_checked()`, not in a new module.**
      The design leaves the host an implementation choice ("that there is exactly one is
      not"). `CWF::Versioning` already owns `read_config()` — which `doc_pathspec` calls —
      already exposes a config accessor of the same shape (`wf_step_setting`), is already
      registered in `script-hashes.json`, and is already reachable from
      `cwf-apply-artefacts`, which puts `.cwf/lib` on `@INC` at `:34`. A new module would
      add a file, a manifest entry and an `@EXPORT_OK` surface to hold eight `elsif`s.
      **This is narrower than `b-` FR8 assumed** — FR8's new-module clause was scoped to
      this extraction; choosing an existing registered module satisfies it without
      exercising it. Recorded as a reduction, not a silent substitution.
      - **Stated against the choice**: `CWF::Versioning::config_path` (`:31-36`) hardcodes
        `"$git_root/implementation-guide/cwf-project.json"`, so this hosts base-path
        validation in a module whose own path resolution ignores base-path. Defensible —
        the config file's location is not the task-doc tree's — but it is a fact the four
        reasons above omit.
- [ ] **There are THREE readings of this config key in the tree, and this step dispositions
      all of them.** An earlier revision rested "there is no existing home" on
      `grep -rn "base-path" .cwf/lib/` returning nothing — a grep keyed to one spelling,
      which is the evidence standard this file rejects everywhere else. `doc_pathspec`'s
      own header comment (`security-review-changeset:1488-1489`) names the second reading
      outright. Re-state the evidence as a search over **both spellings plus the literal
      default string**, and carry this disposition table:

      | Site | Reading | Outcome |
      |---|---|---|
      | `security-review-changeset:1493` (`doc_pathspec`) | `directory-structure.base-path`, kebab — correct | **converged** — becomes a caller of `base_path_checked()` |
      | `template-copier-v2.1:216` | `{directory_structure}{base_path}`, snake_case — **never matches**; falls through to `'implementation-guide'` | **unchanged, with reason** — a known-latent defect that `doc_pathspec`'s comment already documents (*"do NOT copy … it never matches, latent bug"*). Fixing it changes where tasks are created for any project with a non-default base path, which is a behaviour change with its own blast radius and its own task. Named here so it is not mistaken for a site this step converged |
      | `TaskPath::find_base_dir` (`:33-43`) | consults no config; hardcodes `implementation-guide` | **unchanged, with reason** — it answers "where is the task-doc tree *from here*" by probing, which is a different question from "is this configured value safe to write into a git control file". Named because it is the module that otherwise owns this subject and is therefore the rival host a reader will think of |

      A step whose deliverable is "one shared home for the base-path ladder" that repoints
      one caller and never names the other two reproduces, one subject over, the
      parallel-implementation defect this whole task exists to remove.
- [ ] **What moves and what does not.** `base_path_checked()` takes the whole ladder —
      the `read_config` guard, the `\A[A-Za-z0-9._/-]+\z` allowlist and the eight rejection
      clauses (`.`/`./`, leading `./`, trailing `/`, `//`, `..`, absolute, `.cwf`-rooted) —
      and returns the validated `$bp`, or nothing. `doc_pathspec` keeps only its two-line
      pathspec construction.
- [ ] **The warning splits, and this is the one non-mechanical part of the extraction.**
      Today's message is `"base-path '$bp' $bad; task-doc markdown counts as production
      (not discounted)"` — the second clause is `security-review-changeset`'s *own*
      fail-safe consequence, and the design records that the consequence is the **reverse**
      for the apply caller (there, omitting the entry means checkout re-introduces CRLF and
      every write re-smashes it, so FR4a's "one whole-file diff, once" becomes recurring).
      So: the shared sub emits the generic half (which key, the rejected value, the
      reason), and **each caller adds its own consequence sentence**. A single shared
      message would tell an `cwf-apply-artefacts` user about production line counting.
      - `$PROG` is script-scoped; the module uses a passed-in or module-local prefix.
- [ ] **Repoint `doc_pathspec` and prove the behaviour is unchanged** — this is a
      security-relevant parser and the extraction must be behaviour-preserving. Table-test
      the ladder directly against each rejection clause, then assert `doc_pathspec` still
      returns the same pathspec pair for a valid `base-path` and nothing for each invalid
      one.
- [ ] **The test must assert STDERR, because the behaviour being preserved is a
      three-way split, not a two-way one.** `doc_pathspec` today distinguishes: absent /
      JSON-null / non-scalar / empty return **silently** (`:1498-1503`), while
      present-but-malformed returns **after a `warn`** (`:1515-1518`) — and the file header
      documents that split at `:1490-1491`. "Returns nothing for each invalid one" cannot
      see a silent case turned into a warning, a warning emitted twice, or a warning
      dropped, and this step is *splitting the message*, which is exactly when that
      happens. Assert: **empty STDERR** for the absent/empty rows; **exactly one line**
      naming the key, the rejected value and the reason for each malformed row; the
      "counts as production" clause present at the `security-review-changeset` call site
      and **absent** at the `cwf-apply-artefacts` one.
- [ ] **Add `.gitattributes` to `@ALLOWED_DEST_PREFIXES` in BOTH copies** — the helper's
      (`cwf-apply-artefacts:64-69`) **and** the mirror in
      `CWF::Validate::Security.pm:42-47`, whose comment states it exists so
      `cwf-manage validate` can detect a tampered manifest without invoking the helper.
      Missing the mirror makes Step 14's "validate clean" checkbox unreachable (see Files
      to Modify). A deliberate allowlist extension in both places, in one commit, through
      the `docs/conventions/design-alignment.md` audit.
- [ ] **Note what the allowlist actually does, so the next extension is not made on a false
      reading.** `_check_path_allowlist` matches `index($path, $p) == 0 || $path eq $p`
      (`Security.pm:322-324`; `ArtefactHelpers.pm:102-104` likewise), i.e. a **prefix**
      match — while `cwf-apply-artefacts:204` comments *"'CLAUDE.md' / '.gitignore' are
      exact, allow them."* They are not: `.gitignore-old`, `CLAUDE.md.bak` and now
      `.gitattributesX` all pass. The check's stated purpose is manifest-tampering defence,
      so the looseness matters precisely at the boundary being extended.
      - **Correct the comment. Do NOT anchor the match in this task.** An earlier revision
        offered anchoring as "the smaller of the two risks to take while the file is already
        open" — and "while the file is already open" is the argument that grows an edit set.
        Anchoring changes what a **manifest-tampering** check accepts, in two mirrored
        copies, with no axis in Step 12 that observes it and no fixture in Steps 1–11 that
        would catch a regression. That is the same reasoning Step 9 applies in the opposite
        direction to `security-review-classify` — *"editing it costs a hash refresh plus a
        re-review of a security-critical parser to buy nothing"*.
      - **BACKLOG the anchoring**, with the three strings that currently pass
        (`.gitignore-old`, `CLAUDE.md.bak`, `.gitattributesX`). Recording it now is the
        async-backlog rule, not a deferral of the finding.
- [ ] **Add the `gitattributes-entries` inventory row**, strategy `line-additive`,
      `baseline_source => 'install-manifest'`, beside `gitignore-entries` (`:82-83`), with
      its `.cwf/install-manifest.json` artefact entry (`kind`, `dest`, `lines`).
- [ ] **Derive `<base-path>` at apply time, never bake it into the manifest.** `lines` is
      manifest data, which the apply path treats as trusted-by-position; `<base-path>`
      comes from host-editable `cwf-project.json`. Baking it at generation time would let a
      host config value inherit manifest trust without ever meeting the validator. The
      content is `<base-path>/** text eol=lf`.
- [ ] **A rejected or absent `base-path` DROPS THE INVENTORY ROW ENTIRELY. The line is
      never built from an empty value.** This is a code requirement, not only a test
      assertion, and the distinction is the whole finding: `base_path_checked()` returns
      the validated value **or nothing**, and an implementer reading "the content is
      `<base-path>/** text eol=lf`" writes an interpolation. With the ladder rejecting,
      that interpolation yields:

      ```
      /** text eol=lf
      ```

      In `.gitattributes` a leading `/` **anchors at the repo root**, so `/**` matches
      **every file in the host repository**. Under last-match-wins plus an append, that is
      exactly the whole-repo renormalisation event `c-` D14 reason (b) refuses to risk even
      with `*.md` — whole-file diffs, damaged blame, conflicts in open PRs — reintroduced
      by the *fail-safe* path rather than the success path. It also destroys the premise
      that justifies the "CwF wins" decision at all: that argument rests entirely on the
      entry naming `<base-path>/**` **and nothing else**.
      - Mechanically: check the return `defined` and non-empty, and **do not enumerate the
        row** when it is not. `apply_line_additive` is then never reached. "Assert no
        entry" and "interpolate the derived value" are both satisfied by code that emits
        `/** text eol=lf`; only naming the mechanism excludes it.
- [ ] **Substitute before dispatch, or the newline guard inspects a placeholder.**
      `apply_line_additive`'s `[\r\n]` rejection iterates `@{ $entry->{lines} }` at the
      **top** of the sub (`:308-314`), before `%seen` and before the append. It therefore
      covers the derived value only if `<base-path>` is already in `$entry->{lines}` when
      the strategy is dispatched. Substituting inside the strategy, or on `@to_add` after
      the loop, leaves the ladder's `\A[A-Za-z0-9._/-]+\z` as the **only** layer — not the
      second one this step credits. The interpolation happens where the inventory row is
      built.
- [ ] **State what the manifest entry actually carries.** `apply_line_additive` hard-requires
      `ref $entry->{lines} eq 'ARRAY'` and returns `$EXIT_INTERNAL` otherwise (`:298-306`);
      an empty array logs "already up to date" and applies nothing (`:328-331`). So the
      manifest cannot simply omit `lines`, and cannot carry `[]`. Record the chosen shape —
      a template token substituted at row-build time — so the executor does not write an
      entry that fails the internal check or silently no-ops.
- [ ] **The entry wins, and that is the intent.** `apply_line_additive:339-342` computes
      `$current . join('', map { "$_\n" } @to_add)` — an append with exact-string `%seen`
      dedupe (`:325-327`). `.gitattributes` is last-match-wins, so an appended entry does
      not co-exist with a host rule over the same paths: it **beats** it. An earlier form
      of the design treated that as a hazard and proposed refusing on conflict; the owner
      rejected that — an entry that yields to whatever the host declared is a no-op dressed
      as a policy. The blast radius is `<base-path>/**` and nothing else: a tree CwF
      creates, writes, and is being made authoritative over by FR4a in the same breath.
      - The re-append behaviour follows: `%seen` is exact-string, so a host that edits
        CwF's line gets CwF's original re-appended next run, winning again. That is the
        mechanism working, and the tool's existing diff-and-prompt path is where a host
        sees it and can decline.
- [ ] **Assert the *effective* attribute, not the surviving text.** A checkbox reading
      "the host's `*.md -text` line is still present" passes **unconditionally** —
      `apply_line_additive` never removes a line, so it would pass against a no-op, a
      correct entry and a wrong one alike. The assertion is
      `git check-attr text eol -- <base-path>/x.md` on a fixture whose `.gitattributes`
      already carries a conflicting `*.md -text`, before and after, expecting the CwF entry
      to **win**.
- [ ] **Assert the fail-safe by pointing the second caller at a rejected `base-path`**
      (`..`, absolute, `.cwf`-rooted, disallowed characters) and observing **no entry** —
      not a repaired one. No entry beats a wrong entry in a file git reads as control.
- [ ] Inherit, and name, the second layer: `apply_line_additive`'s newline-injection guard
      at `:309-314` rejects any manifest line containing `[\r\n]`. That is a genuine second
      defence over the ladder, and it is a reason to reuse the strategy rather than write a
      bespoke writer.
- [ ] **No repo-root `*` attribute is inserted, and an existing one is never touched.**
      Owner decision. This task adds no `* text=auto eol=lf` to CwF's own root or to any
      host's, and `cwf-apply-artefacts` neither modifies nor removes a repo-root rule it
      finds.
      - **The never-touch half is satisfied BY CONSTRUCTION, not by a guard**, and the
        difference matters to a later reader because the two fail differently:
        `apply_line_additive` only ever appends (`:339-342`) and has **no removal path at
        all**, so there is no code that could regress into touching a host's rule and no
        check that could be dropped. A guard would need a test; this needs the property
        stated.
      - **Not inserting costs nothing, because the two rules coexist rather than compete.**
        Our entry is `<base-path>/** text eol=lf` — *more specific* than `*` **and**
        appended later — so under last-match-wins it governs the task-doc tree while a
        pre-existing host `*` rule keeps governing everything else. The declaration CwF
        needs is about CwF's own tree; a repo-wide `*` would claim authority the requirement
        never asked for, which is reason (a) of `c-` D14's own argument.
- [ ] **Out of scope**: the installer's own behaviour. What this task owns is the inventory
      row, the allowlist entry and the shared derivation; when and how the installer runs
      `cwf-apply-artefacts` is unchanged.
- [ ] `prove t/cwf-apply-artefacts*.t t/security-review-changeset*.t t/versioning*.t`.

### Step 11: The convention and its validator rows (D13)
**Ordering is load-bearing: this step lands after Steps 4, 8, 9 and 10, or the row fires on
the code the same commit is fixing.** It is the last of the `.cwf/` behaviour edits.

- [ ] Record the line-model rule and its discriminator in `docs/conventions/perl.md`:
      > A split owes the file's line model when its output is **written back**, or when
      > **positions in it are reported** (`line N`). Those must preserve terminators, and
      > both the split and its reassembly are part of the conversion.
      >
      > A split owes nothing when it **classifies and discards** — extracting a token,
      > deciding a boolean, matching a pattern — because no terminator survives into the
      > answer.
- [ ] Add the `PerlConventions` row: `split /\n/` on file contents is a violation over the
      existing `@SCAN_ROOTS` (`.cwf/scripts`, `.cwf/lib/CWF`). This is a **row in an
      existing mechanism**, not a new one — `PerlConventions` already walks these roots on
      every `cwf-manage validate` and already asserts `use utf8;`, the shebang form and the
      git `-z` rule.
- [ ] Name the exempt sites in a hard-coded list beside `@GRANDFATHERED` and
      `%PHASE_SET_EXEMPT`, each with a one-line reason. The existing idiom states its own
      rationale in place — *"adding entries requires editing this file and is therefore
      visible in code review"* (`:30-33`) — which is exactly the property wanted: the
      discriminator made executable, so each judgement is a reviewable source edit rather
      than a re-derivation.
- [ ] **Not a blanket ban.** The row cannot see intent, so a genuinely new command-output
      split is expected to be added to the exemption list with its reason. Visible, cheap,
      and the point.
- [ ] Add the **`Pod::Checker` row** to the same module. Verified: `Pod::Checker` **1.75**
      is present and core; **`Test::Pod` is not installed**, so the obvious tool is the one
      this project's core-only constraint forbids. Carrying it as a `PerlConventions` row
      rather than a standalone command in the validation step is what makes it a standing
      gate instead of a one-off — this task adds the module's first POD block and the repo
      has no POD test today (`PerlConventions.pm:344` only *strips* POD; it does not
      validate it).
- [ ] The row's own test is the `git grep 'split /\n/'` in Step 14 — the grep becomes the
      row's unit test rather than the enforcement.
- [ ] `prove t/validate-perl-conventions.t t/cwf-manage*.t`.

### Step 12: The comparison run
- [ ] Extract the baseline with `git archive 6a981088 --output=<extract>/baseline.tar
      -- .cwf/lib .cwf/scripts`, then **`tar -xf <extract>/baseline.tar -C <extract>`** —
      two list-form spawns, **no shell pipeline**. `.cwf/scripts` is now included (the
      previous revision of this file excluded it): axis 5 needs baseline
      `cwf-apply-artefacts` and `backlog-manager`, which live there.
- [ ] **`-C <extract>` is load-bearing, not tidiness.** The archive's members are
      `.cwf/lib/...` and `.cwf/scripts/...` *relative* paths, and the cwd for every Bash
      call in this project is the repo root. A bare `tar -xf` therefore extracts over the
      **live** tree — and run here, after Steps 2–11 have landed, it would silently replace
      the implementation with its v1.1.265 baseline. The comparison would then run baseline
      against baseline, report zero deltas on all six axes, and the blocking D10 gate would
      pass **vacuously** while the work was gone from the working tree.
- [ ] **Scratch, and the guard triad.** Scratch root from `CWF::Common::scratch_dir(266)`,
      which returns `($path, $kind)` — propagate the kind, do not re-derive a path. Then
      extract into a **fresh, uniquely-named subdirectory beneath the leaf**, and verify it
      **before `use lib`**: the `mkdir` must **succeed** (not find the directory already
      present), then `lstat` it and assert both `! -l` and `(stat)[2] & 0077 == 0`.
      Failing any of the three aborts rather than loads.
      - Creating it fresh is what makes the mode assertion meaningful: on a directory that
        already existed, a passing check says nothing about who wrote what into it
        beforehand. `scratch_dir` does **not** supply this — `Common.pm:142-159` applies
        its symlink rejection to `$SCRATCH_BASE` and `$parent` only, and the leaf's
        `mkdir($scratch, 0700)` sits behind `unless (-d $scratch)`, so a pre-existing leaf
        (which this task's is) never reaches it.
      - **This is a stated deviation with a local mitigation, not a derivation that happens
        to land somewhere safe.** `.cwf/docs/conventions/tmp-paths.md:172-186` rules the
        case out in terms — *"Never site an executable the harness invokes under the
        scratch root"* — and closes with the disposition this must engage: whether a
        predictable path is a place to keep a diff or a place to keep an executable, *"It
        is the former."* `use lib` on the extracted tree makes the leaf a code source. The
        leaf-guard asymmetry itself is **documented intent** (`tmp-paths.md:164-165`:
        *"The leaf is intentionally left to the fail-closed write"*), already carries a
        BACKLOG entry from Task 239, and **nothing is filed by this task**.
- [ ] **The design's open item is CLOSED here, answered from a doc already in the tree.**
      D7 asked whether the guarded `EnterWorktree`/`ExitWorktree` path can create a
      worktree at an **arbitrary historical commit**, and made the whole guard triad
      contingent on the answer. It is **no**:
      - `.cwf/docs/conventions/worktree-process.md:34-37` specifies exactly one creation
        call — `EnterWorktree(name: <slug>)`, *"based on current HEAD via the
        `worktree.baseRef: head` setting"* — with **no per-call ref parameter**.
      - `:51-52` (P1) prohibits the raw `git worktree add <commit>` that would be the
        workaround, and `:61-63` forbids solving the friction by broadening the allowlist.
      - `:67-70` pins `worktree.baseRef: head` in committed project settings as a mandate,
        so retargeting it is a project-settings change, not a call-site option.

      **Therefore the `git archive` extraction stands and the guard triad is its price.**
      Recorded rather than left open because a plan that instructs an executor to resolve
      this mid-step books a plan rewrite — three assertions, a Constraints bullet and a
      Validation checkbox all deleted — arriving inside the step that carries the blocking
      D10 gate. One paragraph now, or a rewrite at the worst moment.

      Note `git archive` extraction is **not** a checkout, so `worktree-process.md` does
      not bind to it — an archive has no `.git` and no working tree.
- [ ] On any `scratch_dir` failure, report through `CWF::Common::scratch_fail_hint($kind)`
      (`Common.pm:166`, already in `@EXPORT_OK`) rather than printing a bare kind token. It
      exists so every caller names the cause the same way, and returns `''` for the
      non-base kinds so it appends unconditionally.
- [ ] **The run needs a negative control, because its failure mode is a clean bill of
      health.** Nothing otherwise asserts the two passes loaded *different* code, and every
      plausible operator error — tar not extracted, `@INC` ordered wrong, both passes in
      one process where `%INC` caches the first `CWF::MarkdownParser` — produces zero
      deltas, which the blocking gate reads as a pass. So: each capture records
      `$INC{'CWF/MarkdownParser.pm'}` **and its sha256**, and the driver **dies** if the
      two captures' hashes are equal, or if the extracted tree has no
      `CWF/MarkdownParser.pm`. A gate that cannot tell "no difference" from "same library
      twice" is not a gate.
- [ ] **Assert the extraction landed where it was aimed, before the driver runs**:
      `<extract>/.cwf/lib/CWF/MarkdownParser.pm` exists, **and**
      `git status --porcelain -- .cwf/lib .cwf/scripts` is unchanged across the extraction.
      A rig that can quietly restore the baseline over its own subject needs the check, not
      just the correct flag. A per-file `git show` list is also wrong — it goes stale and
      gives a mixed baseline where old `TaskState` loads new `CWF::Common`.
- [ ] Driver in the guarded subdirectory; `use lib` names **only** the extracted
      `.cwf/lib`, ordered first, plus `<repo>/t/lib` for the fixture generator; `.` never
      on `@INC`.
- [ ] Corpus: `git ls-files -z -- '*.md'`, split on NUL, count recorded so an
      under-enumeration is visible rather than reading as "no delta". No fixture exclusion
      is needed — the fence corpus is generated into a temporary directory, not committed.
- [ ] **Why the baseline is extracted rather than captured in Step 1** — stated so the
      cheaper-looking alternative is not re-proposed. Taking the "before" axes in Step 1
      against the still-baseline tree would drop the `git archive`, the dual `@INC`, the
      guard triad and the negative control. It does not work: the axes run over
      `git ls-files -- '*.md'`, and this task **edits wf files at every step — including
      this plan** — so the two passes would compare different *content* as well as
      different code. The extraction is what holds the corpus fixed.
- [ ] **Six axes**, each with a named consumer:
      1. field extraction — `**Status**`, `**Task**`, `**Branch**`,
         `**Reviewers launched**`;
      2. section presence — index-entry pattern, review-record headings, `**State**:`
         lines;
      3. `review_complete($file_path, $repo_root, $phase_letter)` — the verdict itself.
         **Three arguments, not two** (`TaskState.pm:569`, `:642`; caller
         `cwf-checkpoint-commit:177`) — the design's D7 gives a two-argument shorthand,
         and `$repo_root` is load-bearing: the sub returns 0 unless
         `-f "$repo_root/$rec->{report}"`, so both runs must pass the **same** working-tree
         root or every delta is an artefact of a different filesystem. Roughly 2013 of 2448
         tracked `.md` files are wf files, so this axis is near-corpus-wide;
      4. backlog entry enumeration over `BACKLOG.md` — whose old rule is a *different*
         naive rule (it also marks the delimiter line) and which no other axis reaches;
      5. **the line-model conversions.** Axes 1–4 all run through `fence_map`;
         `PerlConventions`, `TemplateRefs` and `cwf-apply-artefacts` are reached by none of
         them, so a regression there would produce an **empty delta on every other axis and
         read as "no change"**. Per site:
         - `PerlConventions::validate` — the full violation **set** over the scan roots:
           rule and path. **Not `line N`** — `_violation` (`:416-426`) has no `line` key.
           See the correction at the top of this file; the compared value is a violation
           appearing or vanishing, which is what a glued-together `$code` causes.
         - `TemplateRefs::validate` — same shape **plus `line $lineno`** (`:80`), which
           this module genuinely reports.
         - `SectionRefs::validate` — the full violation set, plus `skipped_count()` and
           `unscanned_files()` (`cwf-manage:671`, `:674`). This is the one converged site
           with a *measured* live defect (Step 4) and a guard role: `cwf-manage` runs it
           corpus-wide at `:644`. Step 14's "validate clean" cannot substitute — a
           section-ref violation that **should** fire and no longer does still reads as
           clean, and convergence flips `~~~` blocks from scanned to fenced, which is
           exactly that direction.
         - `cwf-apply-artefacts` — `--dry-run` output over a fixture set containing both a
           legacy blockquote block and an already-wrapped one, compared **byte for byte**.
           A doubled newline is invisible to a line-count check and obvious to a byte
           compare.
         - `backlog-manager add` — a body with and without a final newline, asserting the
           trailing-terminator property the deleted `map` used to supply.
         - **write positions** — `_task_reference_key_scan`'s `($in_idx, $out_idx)` and
           `_task_reference_insert_point`'s index, per wf file. Indices are already a
           permitted capture value, so this costs nothing at the evidence boundary, and
           without it the one converged path that *rewrites a committed file* is the one
           path with no measurement.
      **There is no sixth axis.** `b-` FR6's lone-CR line-number requirement is measured
      **inside axis 5**, by adding lone-CR inputs to the `TemplateRefs` comparison — and
      that is what an earlier revision's "axis 6" actually described. Its own text conceded
      the requirement's framing "does not survive checking": `b-` FR4a says the widening
      renumbers `SectionRefs`' reports on host markdown, but **`SectionRefs` does not scan
      host markdown** — `_scoped_files` (`:157-186`) enumerates `.cwf/*.md`,
      `.cwf/*.md.template` and `.claude/**/cwf-*.md` only, and the source records the reason
      for the narrowness. That is a deliberate scope boundary, not a gap. What remains true
      is that a reported line number is *already* a compared value on axis 5, so lone-CR
      inputs on the fixture side pin the property the requirement wanted without asserting
      a reach the code does not have — which is a fixture, not an axis. **Record the
      mapping in `evidence/README.md`** so FR6 does not read as unmeasured to a later
      reader; that line is the whole cost of the fold.

      **Blocking classes**: any change to a violation's `line N`; any byte difference in
      `cwf-apply-artefacts` output; any change to the *set* of violations (a guard that
      stops firing is the same class as `review_complete` 0 → 1); any write-position delta.
- [ ] No heading-set axis: D8 keeps the reader unconverged, so that axis would compare it
      with itself.
- [ ] Run twice, diff. **Adjudicate every difference.** Where the difference is on a
      heading-shaped line, the oracle rules (Step 2's method). Where it is not — a
      `**Status**:` line, a `**State**:` line, a backlog entry, a write index — the
      oracle returns nothing, so adjudication is against a fixture-pinned expectation
      plus stated reasoning. Say which of the two applied, per delta. An unadjudicable
      difference blocks.
- [ ] **Two regions where the oracle cannot answer, with their rule stated so the gate has
      a decision procedure rather than a category it can only refuse** (design D7):
      *inside frontmatter*, the reader classifies nothing, so `fence_map`'s own
      classification is authoritative; *in a lone-CR file*, the two disagree on where
      lines are, so per-line comparison is undefined and the delta is recorded as the
      expected divergence D8 pins, not adjudicated.
- [ ] **Record elapsed time for both runs.** Nearly free — the driver already makes both
      passes over the whole corpus — and it is the only measurement that isolates the
      library change from process startup, which is what the Component Overview's warning
      about `has_section` becoming a slurp is actually about. Step 1's and Step 14's
      helper-level medians remain the *user-visible* number; this is the one that says
      where the time went. Neither is a gate (NFR1 is advisory), but an advisory budget
      with no number is not a budget.
- [ ] **Two delta classes are regressions by definition and block until dispositioned:**
      - any `review_complete` 0 → 1 delta (design D10) — the anchor would advance past
        unreviewed code. **An explanation does not discharge one**: D10 states it can never
        be an intended fix, so the site or the emitting document is fixed;
      - any field-extraction delta whose "after" value is `Unknown`. The oracle would
        *approve* these as correct-per-rule, and they are; but the observable effect is a
        task's status silently vanishing into `StatusAggregator::Core:54`'s
        warning-suppressed 0%, which this plan records as an unhandled downstream gap. A
        gate that waves through the one class it cannot fix downstream is not a gate. The
        capture records the file list.
- [ ] **The fail-narrow case gets a fixture, not only a corpus axis** (design D7). D10
      names `_has_deferred_code_review` as the one site that can silently advance an anchor
      past unreviewed code, and a corpus scan that returns empty reads as "no risk" — the
      wrong reading for the case the design calls the sharp edge. One deterministic
      fixture: a wf file carrying a fenced `## Changeset Review … Deferred` **heading** and
      a live one, asserting the verdict directly under `prove`. It must use the *heading*;
      a `**State**: deferred` fixture would assert nothing, because the function never
      reads that line.
- [ ] Record the alignment doc set and the unresolved-status count before and after
      (`b-` FR7); the capture is that measurement — do not build a second rig.
- [ ] Commit the capture under `evidence/` as derived values only — **and commit the
      driver and a short `README.md` naming the method beside it**, as both existing
      precedents do (tasks 257 and 258 each carry their extraction scripts, a runner and a
      README). The derived-values-only rule governs the *capture*, not the code that
      produced it; without the driver, a blocking gate's evidence is a set of adjudicated
      booleans no later reader can reproduce or re-run.
- [ ] Delete nothing from the tree afterwards, because nothing was added to it: no
      selector, no duplicate path, no flag (`b-` FR6/AC6).

### Step 13: Documentation, roster and manifest
- [ ] Rewrite the roster section in `.cwf/docs/reference/cwf-markdown-reader.md` as
      **the** roster: correct the `CWF::MarkdownParser` row (it is now the converged
      home, not "known-wrong"), correct the count (it says "triplicated" and omits
      `SectionRefs`), and carry a row for every disposition — converged
      (`MarkdownParser`, `SectionRefs`, `Backlog`, `TaskState`), unchanged-by-delegation
      (`CWF::Common::md_section`), and unchanged-with-reason (`cwf-markdown-reader`,
      `security-review-classify`, `security-review-changeset::read_verdicts`, the last
      with its failure direction **and its mechanism**).
- [ ] **The roster gains a second axis, because this task now converges two rules.** Every
      row is dispositioned against the **fence** rule *and* against **section scoping**
      (correction 2a). The row that changes is `CWF::Common::md_section`: unchanged-by-
      delegation for the fence rule, **unchanged-with-reason** for section scoping — it
      answers the same "where does this section end" question, and `Common.pm:548-550`'s
      objection to a `/^## /` scan (that it "would be fence-unaware") is **satisfied** by
      `section_bounds` taking the fence map, not superseded. They stay separate because
      `md_section`'s subprocess boundary is load-bearing: its correctness comes from using
      the same rule the citation *fetch* uses.
- [ ] **Name `read_verdicts`' line model in its roster row, not only its failure
      direction.** `c-` carried the mechanism and an earlier revision of this file dropped
      it. Verified: `security-review-changeset:1128-1135` is
      `open '<:encoding(UTF-8)'` + `while (my $line = <$fh>)` under the default `$/` with
      `chomp` — a **`readline`** line model, not a `split /\n/`. Both enforcement paths this
      task builds are split-keyed (Step 11's `PerlConventions` row, Step 14's
      `git grep 'split /\n/'`), so a `readline`-based model at the **verdict trust
      boundary** is invisible to the row *and* to the row's own test. The roster row is the
      only place that records it.
- [ ] **Add the fourth claimant.** `.cwf/docs/reference/cwf-markdown-reader.md:333-352`
      enumerates the fence rule in prose in a **hash-registered** doc, which makes it a
      rival source of truth on exactly the reasoning already applied to `Backlog.pm`'s
      "Single source of fence truth" comment. It points at the roster or is folded into it.
- [ ] Reduce the three in-code annotations to one-line pointers at that section, written
      as **backticked `path.md#anchor`** — `` `.cwf/docs/reference/cwf-markdown-reader.md#<slug>` ``.
      `docs/conventions/cross-doc-references.md:20` retires the `§ "Heading"` row; it does
      **not** retire the inline-backtick path#anchor row at `:19`, which stays preferred
      for a path-plus-anchor reference. Two reasons this matters here: there are zero
      markdown links to a `.md` in any comment under `.cwf/lib` or `.cwf/scripts`, and
      `CWF::Validate::SectionRefs:78-80` matches only the backticked form (plus `§`) — so
      authoring these as `[text](path.md#anchor)` would silently drop them out of
      `cwf-manage validate` coverage at the very moment the roster they point at is
      rewritten. The link form is for doc-to-doc prose.
- [ ] **The published contract goes in `CWF::MarkdownParser`'s own POD**, as **one
      contiguous block after `__END__`** — the module has none today, so this task creates
      its first, and end-placement settles the interleaved-vs-consolidated question once
      instead of per-sub. It is also the placement that leaves `PerlConventions`' `$code`
      line structure unchanged (see correction 3 at the top of this file). **`NAME` plus
      four named sections**, so a contract item cannot be buried in narrative prose:
      - **`NAME`** — one line, and the only section here with a *functional* rather than
        organisational effect: without `=head1 NAME`, `perldoc CWF::MarkdownParser` renders
        a page with no name line and `whatis`-style lookup has nothing to key on. An
        earlier revision listed four sections as a closed set, which an executor
        implementing literally satisfies with POD that `podchecker` **passes** — it checks
        markup, not section presence — and `perldoc` renders headless. The Step 11
        `Pod::Checker` row cannot see this, which is why it is specified here.
      - **`DESCRIPTION`** — the fence rule; the CR and frontmatter positions; index
        preservation; input immutability; byte/decoded invariance; **and the size-bounded
        reuse caveat** from Step 5 (these subs slurp; audit reuse where the file set is not
        size-bounded).
      - **`SYNOPSIS`/`SUBROUTINES`** — the caller-facing input contract (the two line
        producers, `readline` and `split /^/`, and nothing else); the **list, scalar and
        void** context returns; **and `section_bounds`' list-only return with its
        empty-list-on-no-match**, because it is the rule that decides which line the writers
        overwrite and the `()`-vs-`(undef)` distinction matters here for the same reason it
        does for `fence_unclosed`.
      - **`DIAGNOSTICS`** — `fence_unclosed`'s three answers and its
        scalar-`undef` / list-`(undef, $reason)` shape. **Do not cite `status_set` as the
        consumer of the errno branch** — Step 7 removes that call. Its caller is
        `alignment-resolve`, and note there that `alignment-resolve:233` probes openability
        before the branch, so the errno form is reachable only through a TOCTOU race; the
        contract keeps it, and the POD says so rather than implying a live caller.
      - **`CONFIGURATION AND ENVIRONMENT`** — the encoding layer, the `PERL5OPT=-CDSLA`
        position, and `fence_unclosed`'s `<:raw` posture.
- [ ] **Triage the existing top-of-file comment block; do not move it wholesale.** The
      *why* — why conflating the three states matters — stays a comment. Only the
      caller-facing contract becomes POD. The ASCII-invariant note stays a code comment for
      the same reason.
- [ ] **`fence_unclosed`'s TOCTOU caveat goes in the POD, not only in Step 3's code
      comment.** While the sub was internal it was safe by callsite invariant. Exporting it
      means that invariant no longer travels with the callsite, so "safe on an error path,
      a time-of-check/time-of-use gap on a decision path" becomes interface text.
- [ ] **Document `status_set`'s six `die` classes in `CWF::TaskState`'s POD**, as a
      `DIAGNOSTICS` list beside `status_set`, matching that module's existing `=head2`
      convention. Step 7 identifies this string as read by an agent, which makes the message
      set a consumed contract rather than incidental prose. List the classes, not the exact
      strings.
- [ ] Run the [rename audit checklist](../../docs/conventions/design-alignment.md#3-rename-audit-checklist)
      — a repo-wide grep for each of `fence_map`, `fence_unclosed`, `section_bounds`,
      `find_field_line_lines`, `create_fence_fixtures`, `_read_normalised_for_write`,
      `_write_normalised`, `_build_fence_map`, `base_path_checked`, `doc_pathspec` and
      **`gitattributes-entries`**, not a spot check.
      - **`section_bounds` and `create_fence_fixtures` were both added after this list was
        first assembled** — the same late-addition mechanism that produced the
        `gitattributes-entries` miss a previous review caught. `create_fence_fixtures` is
        referenced by two test files plus `@EXPORT_OK` and the module header list at
        `t/lib/CWFTest/Fixtures.pm:5-8`.
      Expect `_build_fence_map` hits in historical wf files, `BACKLOG.md` and
      `CHANGELOG.md`: those are the record of when it existed and are **not** edited. Only
      `.cwf/lib/CWF/Backlog.pm` is a live reference.
      - **`gitattributes-entries` is the name that matters here**, because it is the one
        with more than one registry: the inventory row, the manifest, and the two mirrored
        allowlists. Running the audit on it is what surfaces
        `CWF::Validate::Security.pm` — the omission that would otherwise have failed
        Step 14. `gitignore-entries` is the shape to compare against.
- [ ] **Decide explicitly whether `.claude/skills/cwf-init/SKILL.md:71` gains a mention.**
      It documents the `gitignore-entries` artefact by name at install step 6b, and a
      sibling artefact the installer applies has a claim to the same line. This is a
      **name-audit** item, not installer behaviour, so Step 10's out-of-scope clause does
      not cover it. Decide it; do not leave it to fall between the two.
- [ ] Refresh `script-hashes.json` for every edited `.cwf/` file **in the same commit** as
      that edit — including this step's doc edit, which is a hash-registered file. Never
      recompute a hash to silence a mismatch.
- [ ] Restore each edited hashed script to its **recorded** permissions (not a bumped
      0700); `cwf-manage fix-security` on any drift, on sight.

### Step 14: Validation
- [ ] `prove -r t/` green.
- [ ] `.cwf/scripts/cwf-manage validate` clean.
- [ ] **`git grep 'split /\n/'` over `.cwf/`** returns only the sites the line-model
      disposition marks unchanged. This is the D13 row's own test, not the enforcement.
- [ ] The D13 `PerlConventions` row passes on the converted tree, and the `Pod::Checker`
      row passes on `CWF::MarkdownParser`'s new POD.
- [ ] NFR1 "after" median, same method as Step 1's "before". Advisory: a breach is
      recorded and argued, not a gate. **Record the spread as well as the median** — a
      median over five runs cannot separate a real delta from noise, and if "after" lands
      near "before" the number cannot support the argument it is being collected for.

## Code Changes

### Before — the naive toggle, in eight places
```perl
        chomp(my $t = $lines->[$i]);
        if ($t =~ /^```/) { $in_code = !$in_code; next }
        next if $in_code;
```

### After — one lookup
```perl
        chomp(my $t = $lines->[$i]);
        next if $fence->[$i];
```

### The terminator belongs in the pattern, and the construct is `\R`
```perl
# The loop stays read-only over @$lines — no chomp, no s///, no copy.
# \R is (?>\x0D\x0A|\v); /a does not restrict it. A hand-rolled \r?\n? is prohibited.
-    $fence_re = qr/\A[ ]{0,3}(`+)[ \t]*\z/a;
+    $fence_re = qr/\A[ ]{0,3}(`+)[ \t]*\R?\z/a;      # and the ~ closer likewise
```

### A conversion is a split *and* its reassembly
```perl
# PerlConventions::_strip_pod_and_comments — the sentinel is half the conversion.
-    my @lines = split /\n/, $src, -1;
-    $ln = '' if $ln =~ /\A\s*\#/;
-    return join "\n", @out;
+    my @lines = split /^/, $src;
+    $ln = "\n" if $ln =~ /\A\s*\#/;
+    return join '', @out;
```

### The write path, in order
```perl
# slurp → transform → split → parse → modify → encode → atomic write.
# Order is load-bearing, and the modified list is what gets written -- not $text.
# Both writers share this via _read_normalised_for_write / _write_normalised.
my ($lines, $mode) = _read_normalised_for_write($file_path);
#   ... which is: croak if -l; stat or croak; checked slurp or croak;
#       $text =~ s/\x0D\x0A?/\n/g;   # NOT \R -- see correction 1
#       split /^/, $text             # the one line model

my ($idx, $current) = find_field_line_lines($lines, $STATUS_SECTION_RE, $STATUS_KEY_RE);
croak "No **Status**: field found in $file_path" unless defined $idx;   # die class 2
return 0 if $current eq $new_status && _already_lf($file_path);         # D15b, :323
$lines->[$idx] = "**Status**: $new_status\n";

_write_normalised($file_path, $lines, $mode);
#   ... which is: atomic_write_text($p, encode('UTF-8', join '', @$lines), mode => $mode & 07777)
```

### One section rule, composed — not two walks
```perl
# Today: :35 and :70 each find the section independently, each with its own fence skip.
# After: one rule, two compositions over it.
sub section_bounds {            # ($start, $end) | ()  -- the ONE section-scoping rule
    my ($lines, $section_re, $fence) = @_;
    ...                         # LIST return only; empty list on no match, never (undef)
}

sub has_section {               # file-taking; 1 | 0, never '' -- alignment-resolve wants 0
    my ($file_path, $section_re) = @_;
    open my $fh, '<', $file_path or return 0;      # documented contract, :25-29
    my @lines = <$fh>; close $fh;
    my $fence = scalar fence_map(\@lines);
    my @b = section_bounds(\@lines, $section_re, $fence);
    return @b ? 1 : 0;          # NOT `defined section_bounds(...)` -- that is scalar
}                               # context, where the list return yields $end via the comma
```

### The call that must force its context
```perl
# Backlog.pm:543 — a list return; without scalar the two branches have different arity.
-    return (\@lines, _build_fence_map(\@lines));
+    return (\@lines, scalar fence_map(\@lines));
```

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

### Decisions, all settled
**Nothing on this list is open.** It is kept because a decision recorded with its reasoning
is what stops a rejected option being re-proposed, and because two of these reverse an
earlier position in this same file.

1. **The repo-root `* text=auto eol=lf` — DROPPED, and an existing one is never touched.**
   *Owner decision.* Not in `b-`; elected in the design and then argued against by the
   design itself once its premise was re-traced — the benefit it existed to buy (upgrading
   D4's "the corpus is not mixed" from observed to enforced) is gone, because the `:crlf`
   rejection is settled independently, the reader accepts all three terminators, and D15a
   makes the writers emit LF regardless. It is also not free: under `* text=auto` a
   committed CRLF fixture is normalised away, which is one of the two reasons this plan's
   fixtures must be generated. **This task inserts none**, and Step 10 records that never
   modifying an existing one holds *by construction* — `apply_line_additive` has no removal
   path — rather than by a check.
2. **The four context-inheritance sites — SPLIT to a follow-up.**
   (`CWF::ContextInheritance::Core::extract_headers`, `::calculate_boundaries`, and the
   `context-inheritance-v2.0` / `-v2.1` script copies.) They have *no* fence rule rather
   than a wrong one; their two script copies are a duplication defect in their own right.
   **Three reviews recommended the split and `c-` adopted it** — a recommendation adopted,
   not an owner instruction, and it changes no decision D1–D16. Reversing it would make
   them four more callers of `fence_map` and widen the axes; the cheapest moment to reverse
   has passed, since this file now enumerates the edit set.
3. **Section scoping as composition — ADOPTED.** *Owner decision, overruling `b-` FR4.*
   The reasoning and the resulting shape are in correction 2a above. FR4's rejection of the
   *flag* reading stands; its exclusion of the *composition* reading is superseded, and
   `b-` is deliberately not amended.
4. **The line-ending contract stays with the fence convergence — NOT SPLIT.** *Owner
   decision, and the condition attached to it is met.* The terms were: CRLF and LF smashed
   to LF for CwF's own files, and lone CR normalised too **if it is cheap**. It is not
   merely cheap, it is **free** — `s/\x0D\x0A?/\n/g` (correction 1) handles CRLF and lone CR
   in the *same* substitution: no third line producer, no second pass, no extra branch, and
   `\x0D\x0A?` is greedy so CRLF is consumed before lone CR. Splitting the contract out
   would land the fence rule on the old split and re-create the CRLF defect D4 measured,
   then remove it again in a follow-up.

**Also closed**: whether `EnterWorktree` can target an arbitrary baseline commit — answered
**no** in Step 12 from `worktree-process.md:34-37`, `:51-52` and `:67-70`.

**`b-` and `c-` are deliberately NOT amended.** *Owner decision.* The corrections at the
top of this file supersede them on four points, and the later edits plus the git history
are the record. A reader who finds `b-` FR4a naming `s/\R/\n/g`, or `b-` FR4 excluding
composition, is reading the superseded record working correctly — not a contradiction left
by neglect.

**Known unclosed gap, recorded not hidden**: the unclosed-fence signal reaches the write
path (`status_set`) but not `CWF::StatusAggregator::Core:54`, where an unreadable status
still degrades to `Unknown` → 0% with the warning suppressed. Widening `status_get`'s
contract is out of scope for this task; Step 12's `Unknown` block rule is the compensating
control while it stands.

**Deliberately out of scope, and BACKLOG'd rather than fixed**: `cwf-apply-artefacts`
authors LF marker and block lines into a host `CLAUDE.md` that may be CRLF. Step 9 converts
that file's line model and asserts the host's own terminators survive byte-for-byte; it
does **not** make CwF's authored lines match them.

## Plan Review — implementation (superseded runs `3e7fdb003bdb`, `c75c40a451fd`, `f54da1ceab2e`, retained as evidence)

**Headings qualified and States stripped to prose deliberately**, per
[The section block in the plan file](../../.cwf/docs/skills/plan-review.md#the-section-block-in-the-plan-file):
a retained block carrying live `**State**:` lines puts the superseded-run hazard back on
the one channel the next phase's resolver trusts. Each run's reports remain under
`plan-reviews/implementation/<run-key>/`.

- **`3e7fdb003bdb`** — the strip-based form. Superseded wholesale when the design's `:crlf`
  layer was rejected on measurement.
- **`c75c40a451fd`** — the pattern form. Its sharpest finding was mechanical: `tar -xf`
  named no destination, so extracting the baseline after the conversion steps would have
  overwritten the live `.cwf/lib` and the blocking gate would have passed **vacuously**
  against itself.
- **`f54da1ceab2e`** — the first run against the widened inputs. Three findings would have
  caused real damage: the lone-CR write with no parser door, the `s/\R/\n/g` width, and the
  `.gitattributes` fail-safe emitting `/** text eol=lf`. All applied.

## Plan Review — implementation

Plan revision reviewed: `aac301e8ad752bcdf59b952fbfc14036872710e8`
Run key: `aac301e8ad75`

**Fourth review of this phase**, triggered by four owner decisions — three of which changed
the plan. All five lenses returned findings, and **the great majority were defects this
turn's own edits introduced**, which is the useful result: the composition adoption was a
late, owner-directed change to a file that had already been reviewed three times, and late
changes to reviewed files is exactly the population that produces this shape.

**Three lenses independently caught the same two defects, and both were mine.**
`find_field_line_lines` was given **three different signatures** in three places, and two
of them dropped the `$section_re` — which would have reintroduced an unscoped whole-file key
scan, the defect `TaskState.pm:759-764`'s own comment records as having silently rewritten a
fenced example line. And `section_bounds` was specified both as `defined section_bounds(...)`
and as a list form: the first forces **scalar** context, where the sub's list return yields
`$end` through the comma operator, and returns `''` where the documented contract and
`alignment-resolve` both require `0`. Two new subs, both load-bearing on the write path,
both with their context contract left to accident — in a file that spends two full bullets
refusing exactly that for `fence_map` and `fence_unclosed`.

**Robustness found a second write-path bypass, and it is the finding of the run.**
`_task_reference_set`'s field-absent branch — the **first-time** anchor/reviewers set, i.e.
the common path — discards the lines it was given and **re-reads the file** at
`TaskState.pm:758`, then scans, splices and writes *that* array. Step 8 named only the parse
door and the `:754` idempotent return, so an executor keeps the re-read: on CRLF the
inserted line is bare LF among CRLF lines, emitting **mixed terminators** silently; on
lone CR the sub croaks *"No ## Task Reference section"* against a file that has one. This is
the same defect shape as the `f54da1ceab2e` round's headline finding, in the branch that
round did not reach.

**Improvements found that a function this task adds is no longer needed where it was
argued for.** D6 priced `fence_unclosed` against "inline a slurp plus `fence_map` at the
`die` site" and was **right at the time** — `status_set` held no lines. Step 8 changes the
premise: the sub now slurps, normalises and splits *before* parsing, so at the `die` site it
already holds `@lines`, and `fence_map`'s `$unclosed` answers class 3 with no second read.
Nothing in the ordering told the executor to collapse the two. Dropping the call also
removes the mixed-provenance case where a `<:raw` byte pass and a decoded write pass
disagree about one file, and the TOCTOU gap the plan otherwise conceded. `fence_unclosed`
survives — `alignment-resolve` earns it — but the POD must no longer cite `status_set` for
its errno branch.

**Two findings tightened a boundary rather than moving one.** Improvements argued the plan
should *not* anchor the artefact allowlist's prefix match, because "while the file is
already open" is the argument that grows an edit set — and because Step 9 applies the
opposite reasoning two steps earlier for `security-review-classify`. Reduced to correcting
the comment, with the anchoring recorded in `BACKLOG.md`. Misalignment required
`CWF::Common::md_section` to be dispositioned against **section scoping**, not only the
fence rule, since correction 2a promotes it to a converged subject: `Common.pm:548-550`
objects to a `/^## /` scan on the grounds it "would be fence-unaware", and the resolution is
that `section_bounds` takes the fence map, so the objection is **satisfied rather than
superseded** — they stay separate because `md_section`'s subprocess boundary is load-bearing.

**Security's `$file_path` finding is the one with in-tree precedent.** Step 7's no-echo rule
is derived from "this string is read by an agent" and named exactly one exemption (`$!`),
while Steps 7 and 8 interpolate the caller-supplied path into three message classes.
`alignment-resolve:205-210` sanitises **every** filename-derived emitted value for precisely
this reason — *"a file planted in the project-owned docs root could otherwise emit a
fence-initial line by the back door"*. The path is now a named exemption with its warrant
and its residual, because a rule with one stated exemption and two unstated ones reads as a
rule with one exemption.

**One correction of a correction.** A previous round converted a `§ "Heading"` citation to
link form; this round authored two new references back in the retired form, and the stated
reason for one of them — *"a link in this file resolves relative to this file"* — was
**false**, as the same file already carried a working `../../` link produced by that earlier
fix. Both converted. The in-code backticked pointers of Step 13 are a different case and
stay as they are.

**Also applied**: the superseded print/close failure-fixture bullet (which the same step's
amended bullet says is deleted) removed; the seven-step write recipe factored into
`_read_normalised_for_write` / `_write_normalised`, on the module's existing shared-private-
read idiom and because the duplicated lines are *ordered* and safety-relevant; `TaskState`'s
import lines added to the edit set; the `has_section` slurp's reuse caveat routed into the
POD rather than left in plan prose, since the roster comes from a **host-configurable**
docs root; `section_bounds` and `create_fence_fixtures` added to the rename audit — the same
late-addition mechanism that produced the previous round's `gitattributes-entries` miss; the
POD's `DIAGNOSTICS` class count corrected from four to six; and `fence_unclosed`'s
unbounded-slurp caveat restored, which a previous author response had recorded as
deliberately not applied with its reason held only in the preserved report rather than in
the plan.

**Mechanical check (step 0b)**: 13 findings, unchanged from the previous run and adjudicated
identically — twelve `path-advisory` (seven `path:line` citations the prober cannot resolve,
one regex mistaken for a path, one deliberate does-not-exist illustration, `evidence/` ×2
created by Step 12, and `t/fixtures/` as a **negative** reference), plus one `symbol` finding
listing live references to `_build_fence_map`, of which only `.cwf/lib/CWF/Backlog.pm` is
live.

### Security Review

**State**: findings

Summary: Step 5 converts has_section from a streaming early-return scan to a whole-file slurp and adds a second slurp via fence_unclosed, on alignment-resolve's roster over a host-configurable docs root, and the plan engages this only as an NFR1 latency trade rather than stating the size-bounded invariant as an FR4(e) reuse caveat; Step 7's no-echo die rule is derived from "this string is read by an agent" and exempts only $!, while Steps 7 and 8 interpolate the caller-supplied $file_path into three message classes without dispositioning it, in a repo whose own alignment-resolve:205-210 sanitises filename-derived output precisely because a POSIX filename is a content channel; and section_bounds — the late owner-override sub that decides which line the writers overwrite — is absent from the @EXPORT_OK disposition, the Step 13 POD contract and the Step 13 rename-audit list, with its return contract stated two different ways in one file. All five findings from the prior implementation round and all three from the design round are applied and none are re-raised.

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/implementation/aac301e8ad75/security.md`

### Best-Practice Review

**State**: findings

Summary: section_bounds is the only new sub with no context contract and its sole consumer is written two incompatible ways (defined section_bounds(...) vs @b ? 1 : 0), so the scalar-context answer arrives via the list comma operator and has_section returns '' where its documented contract and alignment-resolve want 0 (subroutines.md #119/#120); find_field_line_lines is given three different signatures in three places, the same one-interface-three-statements defect this lens raised against c-'s fence_unclosed and the author settled there (subroutines.md #115); and fence_unclosed's unbounded-slurp caveat (io.md #131/#132), raised against the previous revision of this file and carried in c-, is absent from both Step 3 and the Step 13 POD contract while its companion findings were applied.

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/implementation/aac301e8ad75/best-practice.md`

### Improvements Review

**State**: findings

Summary: the status-setter is told to re-open and re-scan a file it has just slurped and normalised in the same subroutine, when the fence answer is already available from the lines in hand; the identical seven-step write recipe is specified for two subroutines to copy rather than share, in a module that already keeps a shared private read helper; and a security allowlist's matching semantics are offered up for change in two mirrored copies for a pre-existing defect no test or measurement in the plan observes

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/implementation/aac301e8ad75/improvements.md`

### Robustness Review

**State**: findings

Summary: _task_reference_set's else-branch re-read at TaskState.pm:758 discards the normalised lines and writes the un-normalised file, so the first-time anchor/reviewers path emits mixed terminators on CRLF and croaks "No ## Task Reference section" on lone CR — the insert path is the common path and Step 8 never names it; Step 8 also still carries the superseded print/close failure-fixture bullet (:827-829) that the same step's amended bullet says the change deletes; find_field_line_lines is given three incompatible signatures (:132 2-arg, :612 3-arg, :1418 2-arg) and two of them drop the section scope, reintroducing the unscoped key scan the code's own comment records as a past defect; the write-path snippet assigns at an unchecked index, which on a miss overwrites line 0 with only an uninitialized warning; has_section's composition is specified both as `defined section_bounds(...)` (scalar-context comma-operator behaviour, unstated) and as a list form with a wrong argument list; and Step 13 still says four status_set die classes where Step 7 enumerates six, leaving the symlink and stat failures out of the agent-consumed DIAGNOSTICS contract.

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/implementation/aac301e8ad75/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/plan-reviews/implementation/aac301e8ad75/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned step executed. Nothing planned was deferred; two items were
deliberately not done and both were already decided in this file — anchoring the
artefact destination allowlist's prefix match (BACKLOG'd with the three strings
that currently pass it) and the four context-inheritance sites (split to a
follow-up per `c-`).

Deviations were few and each is recorded at its step in `f-`. The two that
changed an interface: `base_path_checked` takes the caller's consequence clause
and emits the joined line itself, and `t/security-review-changeset.t` TC23's
allowed-symbol set was widened **with a second positive assertion** rather than
just relaxed — widening it alone would have hollowed the case out.

Two things this file did not anticipate: twelve historical documents becoming
unparseable under the corrected rule, and the code review being deferred over cap
in both exec phases.

## Lessons Learned
- **An implementation plan detailed enough to enumerate the edit set is also
  detailed enough to make reversing a split expensive.** This file records why
  the context-inheritance split could not cheaply be reversed once written: the
  edit set was already enumerated against it. Worth knowing when deciding *when*
  to take a split decision, not just whether.
- **A conversion is not done until its reassembly is done.** All five
  `split /^/` conversions needed their `join ''` counterparts, and three needed
  more than that (`PerlConventions` a `$ln = "\n"` sentinel, `backlog-manager` an
  explicit trailing-terminator restoration, `cwf-apply-artefacts` all three joins
  plus a manual `.= "\n"` removed). Planning the split and leaving the reassembly
  implicit is how a line model gets replaced by an assumption.
- **A plan that names its own blocking class earns its keep at exec time.** This
  file marked "any field-extraction delta whose 'after' value is `Unknown`" as
  blocking. That sentence is what made the twelve-document repair in-scope work
  rather than a judgement call made under time pressure.
