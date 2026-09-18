# One section-extent function - Design
**Task**: 275.3 (bugfix)

## Task Reference
- **Task ID**: internal-275.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.3-one-section-extent-function
- **Template Version**: 2.1
- **Review Anchor**: 2185a558ad4881343f2527adefbc968d786e04ca
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Settle the interface, the per-site dispositions and the fail-closed mechanisms that meet
[b-](b-requirements-plan.md) FR1–FR11. Parent D14 (`../c-design-plan.md:663-758`) is the owner
decision this implements; this file records only what D14 left open or what measurement has
changed.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Measured at this phase

- **OD-3**: every tracked wf file keeps its `Template Version` line inside
  `## Task Reference`. The count is **2123 of 2123**, from a one-off census script in task
  scratch. The Task-Reference stop-exception in S6–S8 is therefore never exercised, and
  `find_field_line` gives the same answer.
- **`anchor_get` has four callers**:
  - `cwf-checkpoint-commit:150` and `:218`;
  - `cwf-record-code-review-disposition:270`;
  - `security-review-changeset:950`.

  All four test `defined`.
- **The roster and marker readers already refuse an out-of-section key.**
  `reviewers_launched_get` and `off_record_evidence_get` return `<outside Task Reference>`,
  not "absent". FR11's read-side gap is the **anchor read alone**, which goes through
  `find_field_line` and collapses every failure into `undef`.
- **FR4 already holds under narrowing, by construction.** `_disposition_block` looks for the
  fenced run and the digest line inside the located extent only. A narrowed extent leaves the
  block outside it, so the record reads `<no digest>` and is not verified. The pre-fix code
  also fails closed on an inserted `# x`: the line sits inside the digest scope, so the record
  reads `<digest mismatch>`. AC4's cases are therefore **guards**, not regression tests. The
  requirement stands so that the behaviour is pinned.
- **One FR5 case fails open today.** In `_task_reference_insert_point` (`TaskState.pm:2841`),
  an unclosed fence opened after the `## Task Reference` heading masks the existing key lines.
  The loose scan then finds nothing, and the insert point falls back to just after the heading,
  so a **second** key line is written. **Probed against the live module**: `anchor_set` on such
  a file returned 1 and left two `Review Anchor` lines. This is the regression test AC5 needs.
- **The structural map already shows the fence-unaware defect on a live file.** In this
  session, `context-manager inheritance 275.3` listed `Before: the whole document minus the
  digest's own line.` and similar lines as sections of the parent's `d-implementation-plan.md`.
  Those are `#` comment lines inside a fenced code block. FR7 names this as an intended change.
- **Two `b-` errors were corrected at this phase**, and the corrections are recorded in `b-`:
  - FR1's grammar: the reader requires at least one blank character and a non-empty title, so
    a bare `##` is not a heading;
  - the AC4/AC5/AC5a fail-first wording: a regression is shown against an extracted pre-fix
    tree, never by committing a red suite.
- **A third `b-` correction (round 2)**: FR13 named `CWF::Versioning::is_subtask_num` plus the
  top-level form as the task-number grammar. D13 uses `CWF::TaskPath::validate` instead. It is one
  pattern covering both forms, anchored and `/aa`, whereas `is_subtask_num` rejects top-level
  numbers and carries no `/a`. `b-` FR13 is corrected to match.

## Key Decisions

### D1 — Three exported subs in `CWF::MarkdownParser`, and the rule lives in one of them

OD-A stands: no `section_extent`. The module gains a heading grammar and a heading list, which
it lacks, and nothing that duplicates `section_bounds`.

| Sub | Contract |
|---|---|
| `heading_of($line)` → `($level, $title)` \| `()` | The one heading grammar (FR1). One `/a`-flagged, `\A…\z`-anchored pattern. It strips one trailing `\r?\n` from a copy, and trims the title and the closing `#` run exactly as the reader does today. No fence knowledge: it answers "is this line, in isolation, a heading?". |
| `headings(\@lines, $fence, %opt)` → `\@list` | One pass. Each element is `{ idx, level, title }`, with `idx` 0-based. Lines where `$fence->[$i]` is set are skipped. `%opt` takes only `from => $idx` (default 0), which is how the reader keeps its frontmatter boundary. |
| `heading_extent(\@list, $n, $last_idx)` → `$end_idx` | **The termination rule, written once (NFR3).** The index before the next element of level ≤ `$list->[$n]{level}`, or `$last_idx`. |
| `section_bounds(\@lines, $section_re, $fence)` → `($start, $end)` \| `()` | **Re-expressed, not replaced.** Its name, `@EXPORT_OK` membership, argument order and return shape are kept (b- Constraints). Finds the first unfenced line matching `$section_re`. If that line is not a heading, it croaks (D3). Otherwise it returns `($start, heading_extent(...))`. |

- **OD-1: `$fence` stays required** on `section_bounds` and on `headings`. The roster's
  by-construction claim for `md_section` rests on it ("cannot run without one"). The reader has
  to build a fence map to be fence-aware at all, so an optional argument would save nothing.
- **The module's fence rule is not re-derived for the reader.** The reader calls `fence_map`.
  Its chomped lines are acceptable input, because the closers already accept an absent
  terminator (`\R?\z`).
- **Why three subs and not one.** Every real consumer except `section_bounds`'s own callers
  wants the whole heading list: the reader's `sections`, the structural map, and the lens
  terminator (D6). A single "extent for this pattern" entry point would make each of them
  rescan from line 0 per heading, which is the quadratic path NFR1 exists to catch.

### D2 — Per-site dispositions (FR2)

| Site | Disposition | Mechanism |
|---|---|---|
| S1 `section_bounds` | **converged home** | D1 |
| S2 reader `parse_headings`, `extract_section` | **converged**; both subs deleted | `headings(fence_map, from => frontmatter_end)` and `heading_extent`. The three call sites adapt from a list to an arrayref, and from 1-based `line` to `idx + 1`. Blank-line trimming stays in the reader (presentation, not extent). |
| S3 `ContextInheritance::Core.pm` | **converged**, not deleted (b- Constraints) | `extract_headers` slurps the lines, then calls `headings`, mapping `idx + 1` to `line`. `calculate_boundaries` maps `heading_extent` over the list with `$last_idx = total_lines - 1`, then adds 1. |
| S4, S5 `context-inheritance-v2.1`, `-v2.0` | **converged onto S3**; local copies deleted | Their `extract_headers`/`calculate_boundaries` are identical to Core.pm's apart from a comment, and both scripts already `use lib "$FindBin::Bin/../../lib"`. They call `CWF::ContextInheritance::Core`'s pair instead, with the same names and return shapes, so the map-building code below is untouched and D9 checks byte-identity against an unchanged renderer. There is one adapter, not three. |
| S6–S8 Template Version reads | **converged onto `find_field_line`** (OD-3) | The measurement above: 2123 of 2123. The stop-exception clause is dropped, and a committed test covers each caller with a heading between the section heading and the field. |
| S9, S10 `_task_reference_key_scan`, `_task_reference_insert_point` | **converged**, merged into one locator | D4 |
| S11 `_last_plan_review_range` | **converged** | The **last** level-2 heading whose title starts `Plan Review`, from `headings`, then `heading_extent`. D5 argues why narrowing is fail-closed here. |
| S14 `md_section` | **converged by delegation** | It shells out to the reader, so it inherits S2. The roster keeps the subprocess-boundary reason. |
| S12 `_collect_review_states` lens terminator | **outside denominator**; terminator changed | D6 |
| S13 `read_verdicts` | **outside denominator**; carve-out kept, terminator changed | D6 |
| S15 `CWF::Backlog` | **converged** (owner decision, round 2) | D11–D14. |
| `security-review-classify` | **outside denominator**, unchanged | No heading scan; the roster already records its fence-axis carve-out. |

### D3 — The refusal is a croak, and it propagates (FR3)

- `section_bounds` croaks
  `section_bounds: section pattern matched a line that is not a heading (not-a-heading)` when
  its first unfenced match fails `heading_of`. The message carries no line content (NFR2).
  - It cannot be the empty list, which means "no such section".
  - It cannot be a third list shape, because the return shape is fixed.
- **Every caller class propagates it**, with no `eval` added anywhere:
  - `has_section`;
  - `find_field_line` and `find_field_line_lines`, and so `extract_field`, `anchor_get` and the
    Status read;
  - `_disposition_locate`.

  A refusal is a programming error, a pattern that is not a heading pattern, and turning it
  into 0 or "not found" is exactly what NFR5 forbids. Existing `eval`s in callers (for example,
  `has_section`'s test at `t/markdownparser.t:396`) are not widened to catch it.
- **Unreachable by construction for every live caller, shown mechanically.** Every live
  `$section_re` today is `^## <literal>` or `^## (<alternation>)`. The AC7 corpus run asserts
  that every line any live pattern matches is a heading under `heading_of`. The caller list is
  the recorded grep in `b-` and D2, not a list maintained in `t/`.

### D4 — One Task Reference locator, with a cut-short state (FR5, FR11 read side)

`_task_reference_key_scan` and `_task_reference_insert_point` are replaced by one private sub:

```
_task_reference_locate(\@lines, $loose_re) -> {
    in_idx, out_idx,   # as today: first loose-key hit inside / outside the section
    insert,            # index for a first-time insert, undef when there is no section
    cut,               # undef, or a class: '<cut-short Task Reference>'
}
```

- **The extent comes from `section_bounds`** over `$REF_SECTION_RE`, so S9 and S10 stop
  carrying their own `^## ` terminator.
- **`cut` implements b- FR5's closed definition, both cases:**
  1. a `$loose_re` hit lies after the extent's end and before the next level-2 heading
     (`headings`) or EOF;
  2. `fence_map` reports the file `$unclosed`, **and** the dangling fence opened at or before
     the extent's end.

  **Case 2 is gated on the `$unclosed` flag `fence_map` already returns**, as
  `_disposition_locate` does. It does not infer from a run of 1s reaching EOF: closers count
  as inside, so a correctly closed fence on the last line would also form such a run, and a
  closed fence followed directly by a new opener joins two blocks into one run. The opener's
  index is **recorded where the fence opens**. `fence_map` gains a **third list-context
  value**, `$open_idx`: the index of the dangling opener, or `undef` when the file is closed.
  Existing one- and two-value callers are unaffected.
- **Writers** (`_task_reference_set`, so `anchor_set`, `reviewers_launched_set` and
  `off_record_evidence_set`): when `cut` is set, refuse through the existing `_refuse` path with
  the class and the path. No write happens, so the file stays byte-identical. The idempotent and
  replace branches run only when `cut` is undef.
- **Readers**:
  - `reviewers_launched_get` and `off_record_evidence_get` return `cut` as their `$why` when it
    is set. `cut` takes priority over `<outside Task Reference>`, because it names the
    different remedy of removing the inserted heading or closing the fence.
  - `anchor_get` is the one reader whose contract changes.
    - In **list context** it returns `($sha, $why)`.
    - In **scalar context** it returns the sha, or `undef` for a genuinely absent key, and
      **croaks** when `$why` is set.

    A scalar caller can therefore never read a cut-short section as "no anchor", which is the
    path that widens the next changeset. A test pins the scalar croak. (The `_marker` shape
    returns the value silently in scalar context; the anchor departs from that deliberately,
    because it is the one key whose absence has a fail-open consequence.)
  - All four callers switch to list context and act on a set `$why`:
    - `cwf-checkpoint-commit:150` refuses to write a successor anchor;
    - `cwf-checkpoint-commit:218` refuses and does not carry the inherited anchor forward. It
      never takes its baseline-window fallback on a set `$why`;
    - `cwf-record-code-review-disposition:270` (`successor_anchored`) gets a third outcome:
      it refuses with the class, rather than returning 0 or 1;
    - `security-review-changeset:950` exits non-zero with the class and the path, and does not
      diff from the baseline.

    Each has a cut-short test in AC5.

  `find_field_line` itself is **not** changed: its `()` contract has the widest consumer set
  (OD-2 resolved toward the write site's own scan, as the improvements review recommended).

### D5 — An inserted heading inside a review round makes the round undecidable

**Revised at plan review.** The first revision argued that narrowing was fail-closed because
nothing read "complete". Security and robustness both showed that the wrong gate had been
checked:
- completeness only controls the anchor;
- **closure** lets a `partial` round close, and `closure_refusal`'s configured-state check
  looks only at the states it collected. A dropped `findings` lens therefore stops refusing;
- a roster-less file whose narrowed block holds no lens reads `ROUND_NONE`, which also closes.

The decision is now:

- **S11**: when a level-1 heading sits between the last `## Plan Review` heading and the next
  level-2 heading (or EOF), `_collect_review_states` reports the round **undecidable**, and
  `_judge_round` maps it to `ROUND_UNDECIDABLE`, which refuses closure. This is checked before
  lenses are counted, so neither the roster-less `ROUND_NONE` path nor the `partial` path is
  reachable from an inserted heading.
- **S12 (with D6)**: an **orphan** `**State**:` line makes the round undecidable too. An orphan
  is one that sits inside the review range (the plan block, or the whole file for exec) but
  under no lens, because a non-lens heading ended the lens above it. This covers a heading
  inserted between a lens heading and its State. Before the fix, that State was credited; after
  it, dropping the State silently would read `partial`.
- `plan_review_header_get`'s `(1, undef)` for a run-key line outside the narrowed block is
  unchanged: it already reads as unusable, not as a first round.

The superseded argument is kept below for the record; it no longer decides anything.

#### Superseded (first revision)

- With S11 converged, a `# x` inside the last `## Plan Review` block ends the block early.
  - `_collect_review_states` then sees fewer lens sections, so the round reads **incomplete**:
    `review_complete` compares against the declared lens set, and the anchor does not advance.
  - It sees zero lenses if the heading sits above them all, so the round reads evidence-free
    and is refused closure.
  - `plan_review_header_get` returns `(1, undef)` when the run-key line falls outside the
    block: "a round happened and its identifier is unusable". Its POD already records that as
    distinct from a first round.
- None of these reads "complete". AC5a pins each one.
- **No `cut` class is added here**, deliberately. Reuse the existing incomplete and unusable
  states (R3) rather than add a Plan-Review-specific cut-short class. Revisit only if a test
  shows a pass.

### D6 — Lens sub-records end at any heading, not at levels 2–4 (FR11)

- **S12** is `_collect_review_states:2946`. Its lens terminator `^#{2,4} ` becomes: "`heading_of`
  returns a level, **or** the line matches `\A[ ]{0,3}#{1,6}(?:[ \t]|\z)`". The second clause is
  **deliberately wider than FR1's grammar**. The old terminator ended a lens on an empty-title
  marker such as `#### `, and `heading_of` rejects that line. A terminator is fail-closed when
  it is wide, and D5's orphan rule then makes any State stranded by it undecidable, not
  credited. A D8 fixture covers the empty-title case. Any heading at any level, indented or
  tab-separated, ends the current lens. The lens *start* pattern is unchanged. This closes both widening routes the
  security review named:
  - `# x` and `##### x` today do **not** end a lens, so a `**State**:` after them is credited
    to the lens above;
  - a `####` subsection already ends one today and still does.
- **S13** is `read_verdicts`, a trust-boundary carve-out, so it stays independent of the module.
  - Its inline terminator widens to `^[ ]{0,3}#{1,6}[ \t]`.
  - Its naive `^```` toggle is **left as is**, and the roster records that. It fails toward not
    trusting a verdict, and converging it on `fence_map` would end the independence the roster
    records.
  - The roster row gains the terminator change and the reason it was not converged.
- This is not an extent convergence. It moves the lens terminator from a level subset onto the
  shared grammar, which is why S12 and S13 sit outside FR2's denominator.

### D7 — The reader's bootstrap, its audit, and the loaded-set pin (FR8, FR9)

- **Bootstrap**: `use FindBin;` then `use lib "$FindBin::Bin/../../lib";`. This is the idiom
  all 54 `FindBin` users under `.cwf/` share (OD-4: `Bin`, with no symlinked route known).
  After it, `use CWF::MarkdownParser qw(fence_map headings heading_extent);`.
  - `use lib` prepends, so a `CWF/MarkdownParser.pm` planted on `PERL5LIB` is shadowed by the
    in-tree one. AC8 plants a decoy to show this.
  - Core and `FindBin` shadowing through `PERL5LIB` stays out of scope and is recorded in the
    audit (b- FR8 scope).
- **Header comment** (`:9-12`): the self-containment claim is replaced with the dependency and
  its resolution rule, script-relative and never cwd- or `PERL5LIB`-derived.
- **Audit** (`.cwf/docs/reference/cwf-markdown-reader.md` § "Security audit of the shipped
  bytes"):
  - the "no `use lib`, no `FindBin`" bullet is rewritten;
  - the transitive table gains `CWF::MarkdownParser`, `Exporter`, `FindBin`, `lib`, and
    whatever those load. That set is **measured at implementation, from `%INC`**, never listed
    from memory;
  - the second-pass note records that the reader no longer runs outside a CwF checkout.
- **The pin**: a test runs the reader's code under a harness that prints the sorted `%INC` keys
  after load, and checks three things:
  1. the `CWF/*` entries **exactly** equal a literal list;
  2. `CWF/Common.pm`, which spawns the reader, is **named as forbidden**;
  3. every non-`CWF` entry is within an **allowed superset** of core modules.

  An exact list for core modules would go red between Perl builds (macOS system Perl and Linux
  load different helper modules under `FindBin` and `lib`). The audit table records the set
  measured on the reference build and names the superset. A new `CWF::` module, or a core
  module outside the superset, fails the suite until the audit is updated.

### D8 — The oracle: frozen reader output plus hand-written extents (FR6)

- **Fixtures**:
  - live in `t/fixtures/markdown-headings/`, one small `.md` per case in b- FR6's list;
  - add the grammar cases from FR1: indented, tab-separated, seven `#`, a bare `##`, and a
    closing `#` run;
  - add the D6 lens cases: `####` with State, `# x`, `##### x`.
- **Expected headings** are captured from **today's** reader with `sections --json`, before
  S2 is touched, and committed as `.json` beside each fixture. The capture commit precedes the
  convergence commit (AC6).
- **Expected extents** are written by hand as a literal table in the test. They are not derived
  from any implementation, because the reader's `section` output trims blank lines and is not a
  raw extent.
- **Corrections**: where the captured output contradicts FR1, the `.json` is edited and the
  test file lists each edit with its reason. Only the unclosed-fence case is expected to need
  one. The capture step reports any others.
- `t/markdownparser.t` TC-3 stops calling the reader by subprocess. It asserts `headings` and
  `heading_extent` against the fixtures. AC1's "every converged site" runs the same fixtures
  through S2, S3–S5, S11 and `section_bounds`.

### D9 — The corpus equivalence run (FR7, AC3, AC7)

- **Mechanism**: a scratch harness, not a committed test. It extracts `git archive` of the
  baseline commit (`f0d513aa`) into scratch twice over, as documents and as code:
  - the **before** run uses the baseline code;
  - the **after** run uses the working tree's code;
  - both runs read the **same** extracted document bytes.
- **Outputs compared**:
  - anchor read, Status read, `has_section` for the alignment-resolve patterns, and the Template
    Version read, for every tracked wf file;
  - `md_section` for the template-copier and plan-mechanical-check titles;
  - both structural maps, byte for byte, for every task with a parent.
- **AC3's assertion runs inside it**: every line any live section pattern matches is a heading.
- **Every difference is listed** in `f-`, classed by an FR7 reason. A test is added for each
  class that is not already a D8 fixture. An unclassifiable difference is a stop, not a note.
- **Why scratch and not `t/`**: the corpus is the whole repository at one commit. Committing it
  as a test would tie the suite to repository content. The reproducible pieces are the D8
  fixtures and the per-class tests.

### D10 — Records (FR10)

In the commit whose behaviour each describes, correct:
- **The roster** (`cwf-markdown-reader.md` § "The fence-rule roster"):
  - `:348`, the reader's row, becomes converged on both axes, and the oracle prose at
    `:357-361` moves to D8's fixture story;
  - `:351`, the `TaskState.pm` row, names S9–S12 correctly;
  - `:354`, the `read_verdicts` row, gains D6;
  - `:355`, the ContextInheritance row, loses "out of scope";
  - `:379-387`, the `md_section` paragraph, is kept, with `$fence` still required (D1);
  - new rows for S6–S8 and S15.
- **The `section_bounds` POD**: the new termination rule, the level derivation, the refusal,
  and the stale "Not exported". **New POD for `heading_of`, `headings` and `heading_extent`**,
  including the pinned line-model divergence (lone CR).
- **The module block comment** at `MarkdownParser.pm:228-248`.
- **In-code pointers only at the sites that do not converge**: S12, S13 and S15, one line each,
  pointing at the roster. At a converged site, the call to `headings`, `heading_extent` or
  `find_field_line` *is* the pointer, and a comment beside it would be a second record that can
  drift (b- FR10 reworded to match).
- **The manifest**, refreshed in each such commit.

## Backlog and changelog (round 2, by owner decision)

### Measured for D11–D14
- **An existing test already pins idempotence on the live files.** `t/backlog-roundtrip-live.t`
  asserts `serialize_tree(parse_*_tree(f)) eq f` for both `BACKLOG.md` and `CHANGELOG.md`. FR13's
  idempotence is therefore an existing guarantee that must survive, not a new one.
- **The entry grammar already uses `####` inside entries.** `append_retired_block_tree`
  (`Backlog.pm:711`) writes each retired item as `#### <title>` under
  `### Retired Backlog Items`. A `####` line is opaque body text to the entry parser.
- **Writers**: `backlog-manager` rewrites `BACKLOG.md` in `add`, `modify`, `delete` and `retire`
  (`:357`, `:410`, `:432`, `:508`), each after `assert_backlog_structure` (`:355`, `:401`,
  `:429`, `:470`). It rewrites `CHANGELOG.md` in `retire` (`:507`) with **no** CHANGELOG
  structure check, and rewrites either file in `normalise` (`:668`), which dies on any parse
  error (`:606`).
- **`cwf-manage validate` does not run the entry-file validators.**
  `backlog-manager validate --all` does (`.claude/skills/cwf-backlog-manager/SKILL.md:26`).
- **Task-number handling**:
  - `task_num => $cap1 + 0` at `Backlog.pm:236` and `:794`;
  - `==` at `:665`;
  - `retire --task` guarded by `^\d+$` (`backlog-manager:449`) and
    `resolve_task_title_from_dir` (`Backlog.pm:762`);
  - `_scan_task_dirs` (`:742`) enumerates only the top level of `implementation-guide/`, so it
    cannot find a nested subtask directory.

  The repository's task-number grammar is `CWF::TaskPath::validate` (`TaskPath.pm:86-89`,
  `\A[0-9]+(?:\.[0-9]+)*\z` with `/aa`), and it covers top-level and subtask numbers alike.
- **Two stray headings look like file-level sections, not entry sections**:
  `BACKLOG.md:1005` `## How Task Status Works` and `:1057` `## Active Maintenance Requirements`.
  Today the parser absorbs them into the entry above them. D11 keeps them where they already
  parse. Moving them to the intro would change that entry's content, which FR12 forbids.
  **Surfaced to the owner** in the phase summary as a content question, separate from this task's
  structural fix.

### D11 — Demote to `###`, with the stray's own region shifted one level (FR12; OD-7, OD-10 resolved by the owner)

**Owner decision (2026-09-17)**, after `###` and `####` were weighed: `###`, with the metadata rule
tightened. The files' structure is to match what they mean, and that was the owner's reason for
folding this work in. `####` was the lower-risk alternative and was not chosen.

- **Measured for this decision** (census script in task scratch):
  - every stray is level 2: 60 in `BACKLOG.md`, 41 in `CHANGELOG.md`, and no level-1 strays;
  - beneath the strays sit 29 `###` headings (BACKLOG 2, CHANGELOG 27) and 9 `####` (4 + 5), and
    nothing deeper;
  - **none** of the 29 `###` is a CHANGELOG canonical subsection (`Changes`, `Notable`,
    `Retired Backlog Items`). All are the stray's own sub-sections: `Background`, `Verification`,
    `Scope`, `Options` and so on;
  - **no metadata-shaped `###` line exists outside the leading block** of any entry, so D12's
    tightened metadata rule changes no current parse. The validators also report 0
    BACKLOG-007/CHANGELOG-004 warnings.
- **The rewrite**: a stray's **region** runs from the stray heading to the line before the next
  entry heading or the next stray, whichever comes first.
  - The stray itself becomes `### ` (level 2 → 3).
  - Every heading inside its region shifts **down one level**: `###` → `####`, `####` → `#####`.
    The deepest result is level 5, so nothing is clamped.
  - **Only unfenced lines are touched**: the stray and each region heading are selected where
    `fence_map` is 0. A `# comment` inside a code block in an entry is never rewritten.

  Its children stay subordinate to it, which is what "subordinate headings move down" (FR12)
  means.
- **What the tree gains and loses, by design**:
  - each stray becomes a named subsection of its entry: +101 subsections;
  - the 29 `###` children stop being subsections and become body of their new parent subsection:
    −29 subsections;
  - body text is unchanged;
  - metadata sets are unchanged (no metadata-shaped line is touched, by measurement).
- **Guard**: if a stray's region would contain a CHANGELOG canonical subsection heading, or a
  metadata-shaped `###` line, the correction aborts. Both are measured absent; the guard exists so
  a changed file is not demoted wrongly.
- **Why not `####`** (recorded so the choice is not re-litigated): `####` would leave the parse
  unchanged but the structure wrong. The sections would stay opaque body, the outline would skip
  level 3, and nothing in the tooling could address them.

### D12 — The entry parser on the one rule; stray headings reported through the tree (FR13, FR14)
- `_parse_tree` recognises headings with `CWF::MarkdownParser::heading_of`, not its own
  `^###[ \t]+` and entry regexes. It keeps the entry and metadata grammars as they are (they
  classify a heading already recognised).
  - Level-2 heading matching the entry grammar → new entry.
  - Level-3 heading inside an entry → **metadata only while the entry's leading block is still
    open**, otherwise a subsection. **This is the tightened rule (owner decision).**
    - The leading block is the lines directly under the entry heading that are blank or
      metadata-shaped `###` lines.
    - It closes at the first line that is neither.
    - A metadata-shaped `###` after that point is a **subsection** named with the whole heading
      text, so it is never moved to the top on write.
    - Measured: this changes no current parse.
    - **`body_before_meta` and its check are deleted.** Under this rule the parser can no longer
      set the flag, and no mutator ever did (`backlog-manager:350` and `Backlog.pm:805` set 0), so
      the check would be dead code. This removes the flag, `_check_body_before_meta`, both call
      sites and the POD lines (`:13`, `:174`, `:864-877`). *Revised at design review: the first
      revision claimed mutators kept it reachable, which was false.*
    - **The rule identifiers `BACKLOG-007`/`CHANGELOG-004` are re-pointed, not retired**: the
      validator **warns** under them on a subsection whose name has the metadata shape
      (`Key: value`). That is what a hand-added `### Priority: Low` below body text now parses as,
      and it could otherwise validate clean beside a contradictory leading-block value. Measured:
      0 such subsections in the live files after D11. The tests at `t/backlog-tree-parse.t:140`
      and `t/backlog-tree-validate.t:178-190, :268-280` are rewritten to the new behaviour.
  - **Level-1/2 heading after the first entry that is not an entry heading** → the current entry
    ends there. A structure error `{rule, line, kind}` is appended to the parse error list, and
    subsequent lines up to the next entry heading go nowhere.
  - The tree is **refused as a write source** (below), so nothing is ever written from it.
  - Level ≥4 → body, as today.
- **Unclosed fence**: `fence_map`'s `$unclosed` gives the error *unclosed fence at end of file*.
  An **entry-shaped heading inside a fence** gives *entry heading inside a fence*, which catches
  two unbalanced fences in two entries that cancel out by end of file.
- **Rule identifiers**, one per kind and per file, keeping the existing BACKLOG/CHANGELOG
  numbering:
  - `BACKLOG-008` / `CHANGELOG-006`: a non-entry level-1/2 heading in the entry region;
  - `BACKLOG-009` / `CHANGELOG-007`: an unclosed fence, or an entry heading inside a fence.

  The messages name the kind and line only, and never echo text (the BACKLOG-000 convention,
  `Backlog.pm:450-451`).
- **Where the error lives (OD-8 resolved): one channel, the parse error list.** *Revised at
  design review*: the first revision stored each error twice, in `@errs` and in a tree field, and
  added `changelog_structure_errors`. `cmd_validate` (`:204-209`) already prints the parse error
  lists beside the validators' lists, so every error would have been printed twice.
  - The parser returns structure errors in `@errs` only, alongside GLOBAL-001/002. `normalise`
    already refuses on any of them, and `cmd_validate` already prints them.
  - The tree carries a single boolean, `_structure_invalid`, for `write_tree`'s refusal below. It
    is not a second error list.
  - `backlog_structure_errors` keeps only BACKLOG-000's intro check. Its comment and message are
    corrected, and the "legitimately carry `## ` headings" sentence (`:444-445`) is deleted.
  - No `changelog_structure_errors` is added.
- **CHANGELOG-003 skips unknown subsection names instead of stopping at them**
  (`_check_subsection_order`, `Backlog.pm:592`, `last unless defined $r` becomes `next unless
  defined $r`).
  - Today a non-canonical subsection ends the order check for its entry, and D11 creates 41 new
    non-canonical subsections in `CHANGELOG.md`, so leaving it would silently switch the check off
    for those entries.
  - Skipping keeps checking the relative order of `Changes`, `Notable` and
    `Retired Backlog Items` wherever they appear.
  - **Any order error this newly surfaces on the corrected file stops the step** and is shown to
    the owner. It is not waived.
- **`write_tree` itself refuses a tree marked `_structure_invalid`** (it croaks, with no
  write). The refusal therefore holds by construction for any caller: the exported function, and
  the module POD's own parse-and-write example (`Backlog.pm:845-850`), not only the writers that
  remember to assert. The per-writer assertions below stay, for their user-facing messages. A test
  calls `write_tree` directly with a damaged tree.
- **GLOBAL-002 is kept, and runs on the raw heading line.** Today `_check_heading_control` runs
  on the captured heading text (`Backlog.pm:233`, `:253`). After D12 it runs on the heading line
  with only its terminator removed, **before** `heading_of` trims the title and any closing `#`
  run, so a trailing control character cannot be trimmed away unchecked. A fixture with a control
  character at the end of an entry title and a subsection title pins it.
- **Pre-write refusal, on the file as it is on disk**:
  - `assert_backlog_structure` is generalised into **one** assertion,
    `assert_structure($errs, $tree, $path)`. It dies on any structure-rule entry
    (BACKLOG-008/009, CHANGELOG-006/007) in the parse errors `$errs`, and on BACKLOG-000 for a
    BACKLOG tree.
    - The writers stop discarding the parse error list (`my ($tree, undef) = …` at `:354`, `:400`,
      `:428`, `:467`, `:471`) and pass it in.
    - There is no CHANGELOG copy.
    - Its "Keys on BACKLOG-000 only" comment is replaced;
  - `retire` asserts **both** trees before its first write;
  - `normalise` already refuses through `@errs`;
  - an incoming `add`/`modify` body is checked by serialising the would-be tree and re-parsing it,
    before `write_tree`. This is the existing parse path, so there is no second grammar for
    "body carries a stray heading".

### D13 — A task number is a string (FR13)
- **Parse**: the CHANGELOG entry pattern captures `(\S+?)` before `:`, and the capture is accepted
  as a task number only if `CWF::TaskPath::validate` passes. Otherwise the heading is not an entry
  heading, and D12 then reports it as a stray. `task_num` is stored as the captured string, with
  no `+ 0`.
- **Construct**: `bootstrap_changelog_entry` stores the string.
- **Lookup**: `find_changelog_entry_by_task_num` compares with `eq`.
- **Serialise**: unchanged (`:331`). It already interpolates the stored value.
- **`retire --task`**:
  - validated with `CWF::TaskPath::validate`, and the `%d` in its info message becomes `%s`;
  - lookup of an **existing** subtask entry works;
  - the **bootstrap** path (no entry yet) refuses a subtask number with a named error: "bootstrap
    supports top-level tasks only; create the `## Task <num>:` entry first".
    `_scan_task_dirs` enumerates only the top level, and teaching it nested resolution is outside
    this task;
  - `resolve_task_title_from_dir`'s `^\d+$` guard stays, and is now reached only by top-level
    numbers.
- **No leading zeros.** `CWF::TaskPath::validate` accepts `0275` and `275.03`. Under `eq`, those
  would miss `## Task 275` and the bootstrap would write a duplicate entry. Both the entry parse and
  `retire --task` therefore also require that **no component has a leading zero**: a component is
  `0` or starts with 1–9. A number that fails is not an entry heading (so D12 reports it as a
  stray), and it is refused by name at `--task`. This is a canonical-form check layered on the
  shared grammar, not a third grammar.
- **Test cases**: `275.1`, `275.10` and `275.3.1` are distinct, and each round-trips and looks up
  only to itself. `0275` and `275.03` are refused at `--task` and are not entries when parsed.

### D14 — The correction is a scratch script, all-or-nothing, and lands with D12 (FR12; OD-9 resolved)
- A one-off script in task scratch, **not committed**.
  - It reads each file.
  - It finds stray headings with the **pre-change** code's view: the extracted baseline `.cwf/lib`
    gives the old parse, and a fence-aware scan gives the candidate lines.
  - It applies D11's rewrite: each stray to `###`, and each heading in its region down one level.
  - It canonicalises the result once through the converged `serialize_tree(parse(...))`.
  - It checks all five invariants below, and writes **both files or neither**.
- **Invariants checked before any write**:
  1. **flattened content**: for each entry, the non-blank lines under the old parser on the old
     bytes equal those under the converged parser on the new bytes, in order. The script records
     the **exact line numbers it rewrote**, and `#` prefixes are normalised **only on those
     lines**. Every other line, fenced or not, must match **byte for byte**. This is FR12's
     comparison, over lines, not tree nodes. The **intro** is compared the same way;
  2. **entry count, order and titles are equal, except for the named delta**. `CHANGELOG.md:5`
     `## Task 275.2:` and `:25` `## Task 275.1:` are intro under the old parser (the `(\d+)`
     pattern) and entries under D13. So `CHANGELOG.md` must show exactly **+2 entries**, those two,
     taken out of the intro with their lines, and nothing else. `BACKLOG.md` must show 0. Any other
     delta aborts. The 41-stray census already excluded both lines (its entry pattern admitted
     dotted numbers), so 41 stands;
  3. metadata sets are equal, in both directions;
  4. `serialize_tree(parse(new)) eq new` under the converged parser, which the live round-trip test
     then pins;
  5. **blank-line differences** between the rewritten bytes and the canonicalised bytes each sit
     next to a heading D11 rewrote. They are counted and listed. Any other difference aborts.

  A failure prints the entry's header line number and writes nothing.
- **"Both files or neither" is two renames, not one atomic step.** The script refuses to run unless
  `git status` shows both files clean. The recovery from a crash between the renames is
  `git restore BACKLOG.md CHANGELOG.md` and a re-run.
- **Evidence** in `f-`:
  - the stray count per file (expected 60 and 41, re-measured at run time) and the region-heading
    count (expected 29 `###` and 9 `####`);
  - the subsection delta (+101/−29);
  - the invariant results;
  - the blank-line difference list;
  - the script's own text, quoted so the reviewer of the exec changeset can read what ran.
- **Why not a committed migration**: it runs once, on two files. A committed script would be a
  hash-registered file that is never run again, and D12 turns any later drift into a refusal
  rather than something to migrate.
- **Commit**: D12, D13, D15, the corrected files and the tests land in **one** commit
  (b- Constraints).

### D15 — `retire` embeds a subsection below the retired item, not beside it (consequence of D11)
- **Measured**: `cmd_retire` (`backlog-manager:483-485`) copies each of the entry's subsections
  into the retired block as `### <name>`. `append_retired_block_tree` then writes that body under
  `#### <title>` inside CHANGELOG's `### Retired Backlog Items`.
  - A `### <name>` line there is a **new CHANGELOG subsection**. It splits the retired block, and
    everything after it leaves `Retired Backlog Items`.
  - This is a latent defect today, since few BACKLOG entries have subsections. D11 turns 60 BACKLOG
    body headings into subsections, and the next `retire` of any of those entries would corrupt
    CHANGELOG.
- **Decision: change only the subsection-name line.** `cmd_retire` (`:484`) writes
  `##### <name>` instead of `### <name>`, and body lines are copied unchanged.
  - *Revised at design review (two lenses)*. The first revision also shifted body headings two
    levels and refused, then clamped, past level 6. None of that is needed. Under D12's parse, a
    subsection body cannot hold an unfenced heading above level 4: a `###` there is a subsection,
    and a level-1/2 heading is an error. So the name line is the only line that can split
    `Retired Backlog Items`. The shift also made the 4 `#####` headings D11 creates reach level 7,
    which blocked `retire` for those live entries.
  - **Accepted cost**: in the archived block, a body `####` sits at the same outline level as the
    retired item's `#### <title>`. That is presentation only; the block parses correctly and every
    entry stays retirable.
  - The CHANGELOG tree is re-parsed before the write (D12's pre-write assertion), so a split would
    be refused rather than written.
- **Test**: retire an entry with a subsection containing a `####` heading, and one containing a
  `#####` heading. In both, the CHANGELOG entry's subsection set is unchanged and the retired block
  holds the full text. Shown splitting `Retired Backlog Items` on the extracted pre-fix tree
  (Ordering step 6).

## System Design

### Component Overview
- **`CWF::MarkdownParser`**: the fence rule (unchanged), the heading grammar, the heading
  list, the extent rule, and `section_bounds` built on them.
- **`CWF::TaskState`**: the consumers. It gains `_task_reference_locate` (D4) and the list form
  of `anchor_get`. S11 and S12 are re-expressed (D5, D6).
- **`cwf-markdown-reader`**: a CLI over the module; frontmatter and presentation stay local.
- **The structural-map producers** (S3–S5): thin adapters over the module.
- **`security-review-changeset`**: an independent `read_verdicts` (D6) and the anchor caller
  (D4).
- **`CWF::Backlog`**: the entry and metadata grammars stay in this module; heading recognition
  and fences come from `CWF::MarkdownParser`, and task numbers are validated by `CWF::TaskPath`.
  It carries the structure errors (D12).
- **`backlog-manager`**: every writer asserts the structure of the tree it will write, and of the
  file on disk, before `write_tree`.
- **The records**: roster, POD, audit, manifest.

### Data Flow
1. A caller reads lines: `readline` or `split /^/` in the module and its consumers, or
   `/\r\n|\n|\r/a` in the reader (pinned divergence).
2. `fence_map(\@lines)` → `$fence`.
3. `headings(\@lines, $fence, from => …)` → the list, using `heading_of` per unfenced line.
4. `heading_extent(\@list, $n, $#lines)` → the end index; or `section_bounds` →
   `($start, $end)`, or a croak on a non-heading start.
5. The consumer judges within the extent. Gate readers apply D4, D5 and D6 and surface a named
   class, never "absent".

## Interface Design

Summarised in D1 (module) and D4 (TaskState). Changes visible at an existing public contract:
- **`section_bounds`**: it now terminates at the next same-or-higher heading under FR1's
  grammar, not at column-0 `## `; it croaks on a non-heading start.
- **`anchor_get`**: list context gains `$why`; scalar context croaks on a set `$why`.
- **`fence_map`**: list context gains a third value, `$open_idx`, for the dangling opener.
  One- and two-value callers are unchanged.
- **`_collect_review_states` / `_judge_round`**: a new undecidable outcome, for a level-1
  heading inside the last Plan Review block or an orphan `**State**:` line (D5). It maps to
  `ROUND_UNDECIDABLE`.
- **`reviewers_launched_get` and `off_record_evidence_get`**: a new `$why` value,
  `<cut-short Task Reference>`.
- **`anchor_set`, `reviewers_launched_set` and `off_record_evidence_set`**: they refuse on a
  cut-short section.
- **`cwf-markdown-reader`**: no change to its CLI, output or exit codes. It now needs `.cwf/lib`
  beside it.
- **`CWF::Backlog`**:
  - `task_num` is a string;
  - `find_changelog_entry_by_task_num` compares with `eq`;
  - parse errors gain `BACKLOG-008/009` and `CHANGELOG-006/007`, and `write_tree` refuses a tree
    marked `_structure_invalid`;
  - `body_before_meta` is removed, and `BACKLOG-007`/`CHANGELOG-004` now warn on a
    metadata-shaped subsection name;
  - metadata is recognised only in an entry's leading block.
- **`backlog-manager retire --task`**: it accepts a subtask number for an existing CHANGELOG entry,
  and refuses bootstrap for one by name. Every writer refuses on a structurally invalid file.

## Constraints
- Every constraint in [b-](b-requirements-plan.md#constraints) applies, and these three are
  restated because each shapes a decision above:
  - **the line model stays pinned**: no decision here converges the reader's `\r` handling;
  - **no frontmatter concept in the module**: the `from` option carries the reader's boundary
    instead;
  - **`section_bounds`' name, export, argument order and return shape are unchanged.**
- Perl core only (`FindBin` and `lib` are core); POSIX; `use utf8;`.
- The integrity manifest is refreshed in the same commit as each hashed file it covers.

## Ordering (correctness constraints, not preference)
1. **D8 fixtures captured from the unmodified reader** come before any change to S2.
2. **D1 lands with S1 and the D3 refusal.** It is shown not to fire by the D9 corpus run
   before any consumer is converged on it.
3. **D4 lands in or before the commit that converges S9 and S10.** Converging the extent first
   would make case 1 reachable with no `cut` to catch it.
4. **D5's undecidable rule and D6 both land in or before the commit that converges S11.**
   Otherwise a narrowed Plan Review block could drop a `findings` lens into a closing
   `partial`, or a lens terminator that ignores `#` could credit a State. AC5a tests
   `closure_refusal` with `findings` configured to refuse, not only `review_complete`, and
   includes the roster-absent file.
5. **Regression tests** (AC5's unclosed-fence insert, and AC5a wherever the pre-fix code fails
   open) are shown failing against `git archive f0d513aa` extracted to scratch. They are
   committed green with their fix.
6. **D11–D14 land after D1**, because `heading_of` must exist, and **in one commit together with
   the corrected `BACKLOG.md` and `CHANGELOG.md`**. These cases are shown failing, or not
   reported, against the extracted pre-fix tree first:
   - the absorbed-heading, subtask-number and stray-`##` validator cases (AC14/AC15);
   - **D15's retire split**, using a BACKLOG fixture whose entry already has a subsection. On the
     old code, retiring it splits `Retired Backlog Items`.

   A case that already passes on the baseline is labelled a guard.

## Alignment
- **Reuse over new code**: `find_field_line` for S6–S8, `fence_map` for the reader,
  `_refuse` and `_marker` shapes for D4, and the incomplete and unusable states for D5.
- **Trust-boundary independence is kept where recorded** (S13, `security-review-classify`).
- **Nothing is added to `CWF::Common`**, so the reader's load graph cannot reach a spawn.

## Decomposition Check
- [ ] **Time**: >1 week? No, about 3 days.
- [ ] **People**: >2? No.
- [x] **Complexity**: 3+ distinct concerns? Yes since round 2: the rule and its readers, the gate
      readers, and the entry files. Folded in by owner decision; D11–D14 are their own exec
      commit.
- [x] **Risk**: D4 and D6 sit at gate boundaries. Handled by the ordering above.
- [ ] **Independence**: S3–S5 could land alone, but they would carry the new grammar before its
      oracle.

Two signals. No split, by owner decision. The task plan's risk R6 (a review-cap breach) is
re-measured per exec commit. The natural commit seams are the ordering steps 1–6.

## Validation
- [ ] Design review completed (plan review below)
- [ ] Every b- FR maps to a decision: FR1 → D1; FR2 → D2; FR3 → D3; FR4 → measured, D8 guards;
      FR5 → D4; FR6 → D8; FR7 → D9; FR8/FR9 → D7; FR10 → D10; FR11 → D4, D5, D6;
      FR12 → D11, D14, D15; FR13 → D12, D13; FR14 → D12
- [ ] Integration points verified against source: the line references above were read at this
      phase

## Plan Review — design (round 1, superseded by round 2 below)

Plan revision reviewed: `068943f71542dc021362f4b524cd98a2c88631ff`
Run key: `068943f71542-1789629900`

The first capture again held the reviewers' acknowledgements (`error` ×5), even though the
prompt told them to end on the report. The resume workaround recovered all five. As at
requirements, `run-attribution: ledger-absent` is its cost.

### Security Review

Recorded state (round 1): findings

Summary: a heading inserted in a Plan Review block or lens record drops a findings state so the round reads partial and closes past a configured findings refusal; the new lens terminator misses empty-title heading lines the old one caught; scalar anchor_get still turns a cut-short section into "no anchor"

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/design/068943f71542-1789629900/security.md`

### Best-Practice Review

Recorded state (round 1): findings

Summary: anchor_get keeps a scalar-context form that still returns undef ("no anchor") on a cut-short Task Reference, leaving a fail-open path for any scalar caller; croak or drop the scalar form

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/design/068943f71542-1789629900/best-practice.md`

### Improvements Review

Recorded state (round 1): findings

Summary: the two context-inheritance scripts carry byte-identical copies of Core.pm's heading subs and already load .cwf/lib, so converge Core.pm once and call it rather than rewriting three adapters; roster pointer comments at converged call sites duplicate the call itself and should be kept to carve-outs only

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/design/068943f71542-1789629900/improvements.md`

### Robustness Review

Recorded state (round 1): findings

Summary: two of the four review-anchor callers have no defined refusal on a cut-short section, one of which widens the window; an inserted top-level heading turns a roster-less reviewed round into "no round"; an exact %INC pin fails across Perl builds; the dangling-fence locator can refuse writes falsely

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/design/068943f71542-1789629900/robustness.md`

### Misalignment Review

Recorded state (round 1): findings

Summary: the design finds a dangling code fence from a run of fenced lines reaching end of file, but the fence parser marks closing delimiters as fenced, so a closed fence on the last line would wrongly refuse Task Reference writes; use the unclosed flag the parser already returns

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/design/068943f71542-1789629900/misalignment.md`

## Plan Review — design

Plan revision reviewed: `700cd009201c6dcb8cf8f5784d9be7cf2c3bfe83`
Run key: `700cd009201c-1789632073`

Round 2 covers D11–D15 (the owner's Backlog fold-in and the `###` decision). The capture defect
recurred five of five and was recovered by resume (`run-attribution: ledger-absent`).

### Security Review

**State**: findings

Summary: D12's refusal to write a damaged backlog tree must be called by each writer, and write_tree itself does not refuse, so a writer that skips it silently deletes content; D12 does not say it keeps the GLOBAL-002 control-character check on raw heading text; the D11/D15 level-shift is not stated as skipping code blocks, and D14's content check normalises # prefixes, so it would not catch rewritten lines inside a fence

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/design/700cd009201c-1789632073/security.md`

### Best-Practice Review

**State**: findings

Summary: the retire fix that stops a copied subsection heading from splitting the changelog's retired-items block is a reproducible pre-existing bug, but its test is not required to be shown failing on the pre-fix code first

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/design/700cd009201c-1789632073/best-practice.md`

### Improvements Review

**State**: findings

Summary: D15's extra two-level shift and level-6 refusal are unneeded under D12 and would block retire on entries D11 gives level-5 headings, so rewrite only the subsection-name line; D12 stores structure errors in both @errs and a tree field, so validate prints each twice and two new subs are added, so keep @errs only with one assert; BACKLOG-007/CHANGELOG-004 become dead code (no mutator sets the flag), so delete them rather than keep them

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/design/700cd009201c-1789632073/improvements.md`

### Robustness Review

**State**: findings

Summary: the migration's equal-entry-count invariant fails on the live changelog because two subtask headings move from intro to entries; string task numbers let a leading-zero number create a duplicate changelog entry; the retire heading shift refuses entries the demotion itself creates; region re-levelling is not stated fence-aware

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/design/700cd009201c-1789632073/robustness.md`

### Misalignment Review

**State**: findings

Summary: the design validates changelog task numbers with a different existing validator than the requirements name, without recording or correcting the change; a new CHANGELOG pre-write assertion would copy a three-line helper for one caller instead of generalising it

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/design/700cd009201c-1789632073/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 275.3
**Blockers**: None identified. OD-6 (census width) remains with the owner; this design
proceeds on "in scope".

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
D12 and D14 were implemented as designed. OD-A held: no new `section_extent` entry
point was built — `heading_of` plus the existing `section_bounds` was enough, and every
consumer converged by adopting the rule rather than calling a new façade.

## Lessons Learned
Converging on a shared *grammar* beats converging on a shared function. A third entry
point next to `section_bounds` and `find_field_line` would have converged nothing while
adding a surface. The design's other load-bearing choice — refuse an undecidable input
rather than return a plausible extent — is what gives the `undecidable-heading` class a
reason to exist: it names the line that is wrong instead of the roster.
