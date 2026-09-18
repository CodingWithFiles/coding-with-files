# One section-extent function - Testing Plan
**Task**: 275.3 (bugfix)

## Task Reference
- **Task ID**: internal-275.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.3-one-section-extent-function
- **Template Version**: 2.1
- **Review Anchor**: 01aa9e21133d8d391920f27db7f5ab0f3e220a13

## Goal
Show every [b-](b-requirements-plan.md) acceptance criterion with committed tests, a
scratch-only corpus run and a regression-first baseline, following the eight steps in
[d-](d-implementation-plan.md).

## Test Strategy
### Test Levels
- **Unit**: the four `CWF::MarkdownParser` subs, `fence_map`'s third value, and
  `_task_reference_locate`.
- **Integration**: the TaskState readers and writers, `_judge_round`/`closure_refusal`, the
  reader CLI, and the structural-map producers, each run on fixture files.
- **System**:
  - the four `anchor_get` callers run as real processes;
  - the D9 corpus run over every tracked `.md` file at the baseline commit (scratch, not
    committed);
  - the final `prove -r t/` and `cwf-manage validate`.

### Regression-first
- A case marked **R** must fail against `git archive f0d513aa .cwf`, extracted to scratch, and
  pass after its step. The failing assertion name is recorded in `f-`.
- A case marked **G** is a guard. It passes on both trees, and `f-` records that it passed on
  the baseline.
- If an **R** case passes on the baseline, stop: the defect premise is wrong.
- If a **G** case fails on the baseline, stop too: the baseline already fails open there.

Either stop means re-planning.

### Coverage Targets
- Every AC in b- has at least one case below.
- Every census row in the FR2 denominator has at least one converged-site case.
- Every `anchor_get` caller, and each of the three Task Reference writers and readers, has a
  cut-short case.
- No test is disabled or marked TODO. The existing root-only chmod skip pattern is the only
  permitted skip.

## Test Cases
### Functional Test Cases

#### Oracle and grammar (AC1, AC6; S1–S3)
- **TC-1 (G)**: the fixture corpus agrees with the reader as captured.
  - **Given**: the S1 `.md` and `.json` fixtures, and the list of hand-corrected fixture names.
  - **When**: `headings`/`heading_extent` run over each fixture (S2 onward).
  - **Then**: the level, title and 1-based line match the `.json` for every fixture, and each
    hand-corrected entry is named in the test with its reason. Extents match the hand-written
    table.
- **TC-2**: the capture precedes the convergence.
  - **Given**: the git history of `t/fixtures/markdown-headings/`.
  - **When**: `f-` compares the commit adding the fixtures with the commit editing
    `cwf-markdown-reader`.
  - **Then**: the fixture commit is an ancestor.
- **TC-3**: `heading_of` follows the grammar at its edges.
  - **Given**: lines with 0–3 spaces of indent, 4 spaces, a tab separator, seven `#`, a bare
    `##`, `## ` with a trailing space, a closing `#` run, a U+00A0 pad, and CRLF and LF
    terminators.
  - **When**: `heading_of` runs on each.
  - **Then**: the level and title match the reader-captured grammar. Four spaces, seven `#`, a
    bare `##` and an empty title return `()`. The terminator never appears in the title.
- **TC-4**: every converged site gives the same extent.
  - **Given**: the fixture corpus.
  - **When**: `section_bounds`, the reader's `section`, `Core::calculate_boundaries` and
    `_last_plan_review_range` run on the nested, `#`-inside-`##` and fenced fixtures.
  - **Then**: the start and end agree with the hand-written extent table, allowing for each
    site's index base.

#### Refusal and `fence_map` (AC3, AC12; S2)
- **TC-5**: a non-heading start is refused, distinguishably.
  - **Given**: a document where `qr/^\*\*Status\*\*/` matches before any heading.
  - **When**: `section_bounds` runs with that pattern.
  - **Then**: it croaks with `(not-a-heading)`. The message holds no line content. `eval` shows
    the croak differs from an empty-list return.
- **TC-6**: `$open_idx` is correct.
  - **Given**:
    1. a closed fence on the last line;
    2. a closed fence directly followed by an unclosed opener;
    3. a single unclosed opener at index k.
  - **When**: `fence_map` runs in list context.
  - **Then**: (1) `$unclosed` 0, `$open_idx` undef; (2) the opener's index, not the earlier
    block's; (3) k. In one- and two-value contexts, the results are unchanged from the
    baseline.
- **TC-7 (corpus, scratch)**: no live section pattern matches a non-heading.
  - **Given**: the baseline documents and every live section pattern from the D3 recorded grep.
  - **When**: the D9 harness runs.
  - **Then**: every matched line satisfies `heading_of`, and the run is recorded in `f-`.

#### Consumers unchanged (AC7; S2, S4, S8)
- **TC-8 (corpus, scratch)**: the before and after outputs over one document set.
  - **Given**: `git archive f0d513aa` documents extracted once, plus baseline code and final
    code.
  - **When**: the harness runs the anchor read, Status read, `has_section` for the
    alignment-resolve patterns, `md_section` for the template-copier and
    plan-mechanical-check titles, the Template Version read, and both structural maps.
  - **Then**:
    - the outputs are identical except for named documents;
    - each difference has an FR7 class and a committed test from TC-1/TC-9/TC-10;
    - an unclassified difference fails the step;
    - the fenced `#` lines in parent 275's `d-` map are expected to disappear.
- **TC-9**: the structural map ignores fenced headings.
  - **Given**: a parent wf file with a fenced block containing `# comment` lines, and a nested
    `###` section.
  - **When**: `context-inheritance-v2.1` and `-v2.0` build the map (via Core.pm).
  - **Then**:
    - no fenced line appears;
    - the nested section's end line is the same-or-higher boundary;
    - the rendered text is otherwise byte-identical to the baseline script on the same file.
- **TC-10**: the Template Version reads, S6–S8.
  - **Given**:
    1. a normal wf file;
    2. a heading between `## Task Reference` and the field;
    3. a fenced example of the field outside the section and no real field;
    4. no field.
  - **When**: `get_template_version`, the `TaskPath` read and the migration read run.
  - **Then**: (1) the value; (2) the value; (3) the not-found default (`"1.0"`/each caller's
    own); (4) the same default.

#### Reader contract and load path (AC8, AC9; S3)
- **TC-11**: the reader's existing suite still passes. `t/cwf-markdown-reader.t` passes with
  none of its assertions edited.
- **TC-12**: a decoy module on `PERL5LIB` is not loaded.
  - **Given**: `<tmp>/CWF/MarkdownParser.pm`, which dies when loaded, `PERL5LIB=<tmp>`, and cwd
    `<tmp>`.
  - **When**: the reader runs `sections` on a fixture.
  - **Then**: exit 0, the expected output, and no decoy marker.
- **TC-13**: the loaded module set is pinned.
  - **Given**: the `t/lib/reader-inc-probe` harness, with `$0` set to the reader path, run from
    an unrelated cwd.
  - **When**: it runs `sections` on a fixture.
  - **Then**:
    - `CWF/*` is exactly `{CWF/MarkdownParser.pm}`;
    - `CWF/Common.pm` is absent;
    - every other key is within the literal core superset;
    - `$INC{'CWF/MarkdownParser.pm'}` is under this checkout's `.cwf/lib`.

#### Integrity boundary (AC4; S7) — all G, per c- "Measured at this phase"
- **TC-14 (G)**: tampering near a disposition record never passes.
  - **Given**: a verified disposition record, then each of these inserted between its heading
    and the fenced block: `# x`; an unclosed fence opener; a second `## ` heading.
  - **When**: `_disposition_state`, `closure_refusal` and the disposition reader run.
  - **Then**: `verified` is 0, the record is not discharged, and closure is refused or the record
    reads unverified. No die is swallowed into a pass.

#### Cut-short Task Reference (AC5, FR11 read side; S5)
- **TC-15 (R)**: an unclosed fence above a key does not produce a second key line.
  - **Given**: `## Task Reference`, then an unclosed ```` ``` ````, then an existing
    `- **Review Anchor**:` line.
  - **When**: `anchor_set` runs.
  - **Then**:
    - after: the file is byte-identical and the refusal names `<cut-short Task Reference>`;
    - baseline: two anchor lines (probed at design).
- **TC-16**: the same for the other two writers. As TC-15, for `reviewers_launched_set` and
  `off_record_evidence_set`. Each is marked R or G according to its baseline result.
- **TC-17**: a key below an inserted `# x` is refused.
  - **Given**: `## Task Reference`, `# x`, then an existing key line, for each of the three keys.
  - **When**: the writer runs.
  - **Then**: the file is byte-identical and the class is named.
- **TC-18**: the three readers name the cut-short class.
  - **Given**: the TC-15 and TC-17 files.
  - **When**: the readers run: `anchor_get` in list context, `reviewers_launched_get`,
    `off_record_evidence_get`.
  - **Then**: `$why` is `<cut-short Task Reference>`, never absent and never
    `<outside Task Reference>`.
- **TC-19**: scalar `anchor_get` croaks on a cut-short section.
  - **Given**: the TC-17 file.
  - **When**: `my $s = anchor_get($f)` runs.
  - **Then**: it croaks with the class. On a genuinely anchorless intact file, it returns undef
    without croaking.
- **TC-20**: an anchorless file with a dangling fence elsewhere reads absent.
  - **Given**: a file whose `## Task Reference` has no anchor, with an unclosed fence opening
    after the section.
  - **When**: `anchor_get` runs.
  - **Then**: `(undef, undef)`, and `anchor_set` writes exactly one line.
- **TC-21**: no regression on an intact section. For an intact section with the key absent,
  each writer inserts exactly one line. With the key present, each writer replaces it in place
  and is idempotent.
- **TC-22**: the four callers.
  - **Given**: a cut-short successor file.
  - **When**: these run:
    - `cwf-checkpoint-commit`, reaching `:150`;
    - `cwf-checkpoint-commit` on an incomplete phase with a cut-short own file, reaching
      `:218`;
    - `cwf-record-code-review-disposition`, reaching `successor_anchored`;
    - `security-review-changeset`, reaching `:950`.
  - **Then**:
    - checkpoint-commit warns naming the class, writes no anchor, and its commit still lands
      (exit 0);
    - record-disposition refuses with its existing refusal code;
    - security-review-changeset exits non-zero, names the class, and writes no baseline-window
      artefact.

#### Review rounds (AC5a; S6)
- **TC-23 (R)**: `# x` inside a lens record.
  - **Given**: a `### Security Review` (plan) or `## Security Review` (exec) block, then `# x`,
    then `**State**: findings`.
  - **When**: `_judge_round` and `closure_refusal` run, with `refuse-on-states: [findings]`.
  - **Then**:
    - after: `ROUND_UNDECIDABLE` (orphan-state), and closure refused;
    - baseline: the State is credited to Security.
- **TC-24 (R)**: `##### x` inside a lens record. As TC-23.
- **TC-25 (G)**: a `#### Detail` subsection containing a State.
  - **Given**: a plan-shape lens, `#### Detail`, then `**State**: no findings`.
  - **When**: `_judge_round` runs.
  - **Then**: the State is not credited to the lens (a **G** assertion: the baseline does not
    credit it either), and the round is undecidable (orphan). That second assertion is new
    behaviour, so it is **R** only if the baseline reads the round as closable.
- **TC-26 (R)**: an empty-title marker. A lens, then `#### ` with a trailing space, then a
  State. After: not credited, and the round is undecidable. Baseline: `^#{2,4} ` also ends the
  lens, so mark G if the baseline agrees.
- **TC-27**: `# x` inside a Plan Review block, with a roster.
  - **Given**: a `## Plan Review — design` block with a roster, and `# x` above the last two
    lens sections, both `findings`.
  - **When**: `_judge_round` and `closure_refusal` run with `refuse-on-states: [findings]`.
  - **Then**: `ROUND_UNDECIDABLE` (level1-in-block), and closure refused. On the baseline, the
    block is not narrowed and closure is refused via the configured state, so mark G for the
    refusal outcome.
- **TC-28**: the same, with no roster.
  - **Given**: the same, with no `**Reviewers launched**` line and `# x` above every lens.
  - **When**: `_judge_round` runs.
  - **Then**: `ROUND_UNDECIDABLE`, never `ROUND_NONE`.
- **TC-29 (G)**: a disposition section after the lenses is not an orphan.
  - **Given**: an exec file with five lens sections, all terminal, followed by
    `## Changeset Review — Code (Waived)` and its `**State**:`.
  - **When**: `_judge_round` runs.
  - **Then**: not `ROUND_UNDECIDABLE`, and the result equals the baseline.
- **TC-30**: `plan_review_states_get` never returns a partial map.
  - **Given**: the TC-23, TC-27 and TC-28 files.
  - **When**: `plan_review_states_get` runs.
  - **Then**: `{}`.
- **TC-31**: `plan_review_header_get` on a narrowed block. A run-key line below an inserted
  `# x` gives `(1, undef)`.
- **TC-32**: `read_verdicts` terminators.
  - **Given**: a verdict section followed by `##### x` and a State line; and one followed by a
    bare `####` and a State line.
  - **When**: `read_verdicts` runs.
  - **Then**: neither State is attributed to the lens. Mark R or G for each by its baseline
    result.

#### Records (AC2, AC10; S7, S8)
- **TC-33 (inspection)**: the census, re-run.
  - **Given**: the b- census grep.
  - **When**: it runs at S7 and at S8.
  - **Then**: every hit is a converged site, an excluded site with a roster row and a pointer, or
    inside a fence. The output is recorded in `f-`.
- **TC-34**: the roster matches the code.
  - **Given**: the roster table.
  - **When**: it is checked row by row against D2.
  - **Then**: no row reads "out of scope". S9–S12 are named correctly, and pointers exist only
    at S12, S13 and S15.
- **TC-35**: no live reference to a deleted name.
  - **Given**: `git grep` for the seven deleted names (d- Deletes) under `.cwf/` and `t/`.
  - **When**: it runs.
  - **Then**: no hit.

#### Backlog and changelog (AC13, AC14, AC15; S7b) — added in round 2
All of these run in `t/backlog-structure.t` (new) unless another file is named. The R and G labels
follow § Regression-first.

- **TC-36 (R)**: a stray heading is refused, not absorbed.
  - **Given**: a BACKLOG fixture whose second entry contains an unfenced `## Scope` heading.
  - **When**: `parse_backlog_tree` runs.
  - **Then**:
    - `@errs` holds `BACKLOG-008` as a full record (file, line, rule, severity `error`, and a
      message with no heading text);
    - the tree is `_structure_invalid`.

    Baseline: no error, and the heading is absorbed into the entry.
- **TC-37 (G)**: fenced and intro headings are not reported.
  - **Given**: a fenced `## x` inside an entry, and `## Section` in the intro.
  - **When**: the file is parsed and validated.
  - **Then**: no BACKLOG-008. BACKLOG-000's intro rule behaves as on the baseline.
- **TC-38**: an unclosed fence and an entry heading inside a fence.
  - **Given**: (1) an entry body with an unclosed fence opener; (2) two unbalanced fences in two
    entries that cancel by end of file, masking an entry heading between them.
  - **When**: the file is parsed.
  - **Then**: `BACKLOG-009` in both cases. Mark R or G by baseline result.
- **TC-39 (R)**: subtask changelog entries.
  - **Given**: a CHANGELOG fixture with `## Task 275.2:`, `## Task 275.10:`, `## Task 275.1:` and
    `## Task 275.3.1:`.
  - **When**: it is parsed, looked up by each number, and written back.
  - **Then**:
    - four distinct entries, each `task_num` a string equal to its heading;
    - each lookup returns only its own entry;
    - the write is byte-identical.

    Baseline: `275.2` is intro, and `275.1`/`275.10` collide.
- **TC-40**: leading zeros are refused.
  - **Given**: `## Task 0275:` and `## Task 275.03:` headings; and `retire --task 0275` and
    `--task 275.03`.
  - **When**: the file is parsed and `retire` runs.
  - **Then**:
    - neither heading is an entry, and each is reported as `CHANGELOG-006`;
    - `retire` refuses by name and changes neither file.
- **TC-41 (R)**: the leading-block metadata rule.
  - **Given**: an entry with `### Priority: High` in its leading block, body text, then
    `### Rationale: why`.
  - **When**: the file is parsed, validated and written.
  - **Then**:
    - `Priority` is metadata;
    - `Rationale: why` is a **subsection**;
    - validate warns `BACKLOG-007` on it;
    - the write is byte-identical, with no hoisting.

    Baseline: `Rationale` is metadata and moves to the top on write.
- **TC-42**: `write_tree` refuses invalid or non-round-tripping trees.
  - **Given**: (1) a tree parsed from the TC-36 fixture; (2) a mutator-built tree whose first
    subsection is named `Key: value` with an empty body and no metadata (the hoisting shape only a
    mutator can build).
  - **When**: `write_tree` is called directly.
  - **Then**: both croak, and the target file is unchanged (byte-identical, same mtime).
- **TC-43 (G)**: GLOBAL-002 on the raw heading line.
  - **Given**: an entry title and a subsection title, each ending in a control character before
    the terminator.
  - **When**: the file is parsed.
  - **Then**: GLOBAL-002 is raised for both.
- **TC-44**: writers refuse on a structurally invalid file on disk.
  - **Given**: the TC-36 fixture as `BACKLOG.md` in a temp repository.
  - **When**: each of `backlog-manager add`, `modify`, `delete`, `retire` and `normalise` runs
    (`t/backlog-manager.t`).
  - **Then**: each exits non-zero naming the rule, and both files are byte-identical.
  - Also: `backlog-manager validate --all` exits non-zero and prints `BACKLOG-008`.
- **TC-45**: an incoming body with a stray heading.
  - **Given**: a valid `BACKLOG.md`.
  - **When**: `add` and `modify` are given a body containing `## Oops`.
  - **Then**: refused, and the file is byte-identical.
- **TC-46 (R)**: retire keeps `Retired Backlog Items` whole.
  - **Given**: a BACKLOG entry with a subsection whose body holds a `####` heading, and a second
    entry whose subsection body holds a `#####` heading; plus a CHANGELOG entry for the task.
  - **When**: `retire` runs for each.
  - **Then**:
    - the CHANGELOG entry's subsection set is unchanged;
    - the retired block contains `#### <title>`, `##### <subsection name>` and the body lines
      unchanged;
    - the re-parse shows no new subsection.

    Baseline: `### <name>` splits the block.
- **TC-47**: CHANGELOG-003 skips unknown names.
  - **Given**: an entry whose subsections are `Changes`, `Background` and `Notable`; and one with
    `Notable`, `Background` and `Changes`.
  - **When**: the entries are validated.
  - **Then**: the first is clean; the second reports CHANGELOG-003. Baseline: the second is not
    reported (the check stops at `Background`), so this case is R.
- **TC-48 (scratch; evidence in `f-`)**: the data correction (AC13).
  - **Given**: clean `git status` for both files, the extracted baseline `.cwf/lib`, and the
    converged code.
  - **When**: `correct-entry-files.pl` runs.
  - **Then**:
    - strays are 60 in BACKLOG and 41 in CHANGELOG, from the converged parser's errors and equal
      to the census scan;
    - region headings are 29 `###` and 9 `####`, rewritten one level down on unfenced lines only;
    - the subsection delta is +101/−29;
    - entry delta: BACKLOG 0, CHANGELOG +2 (`275.2`, `275.1`), with titles and order otherwise
      equal;
    - metadata sets are equal;
    - flattened non-blank lines are equal, with prefixes normalised only on recorded lines;
    - intros are equal;
    - blank-line differences all sit next to recorded lines, and are listed;
    - `serialize_tree(parse(new)) eq new`.

    Any failure writes nothing. A deliberately corrupted copy (a demoted metadata line) makes it
    abort and name the entry.
- **TC-49**: live files after correction.
  - `t/backlog-roundtrip-live.t` passes unchanged;
  - `backlog-manager validate --all` exits 0 with no BACKLOG-008/009, CHANGELOG-006/007 or new
    CHANGELOG-003;
  - a CHANGELOG-003 error that newly surfaces **stops the step** and is shown to the owner
    (c- D12).
- **TC-50**: existing tests rewritten to the new behaviour.
  - `t/backlog-tree-parse.t:140` and `t/backlog-tree-validate.t:178-190`, `:268-280` assert the
    subsection-plus-warning behaviour;
  - `t/backlog-tree-mutators.t:149`, `:175` still pass under `eq`;
  - `:92` no longer sets `body_before_meta`.

### Non-Functional Test Cases
- **NFR1**: performance. On one machine, time these five times each, baseline and final,
  taking the median:
  - `cwf-markdown-reader sections BACKLOG.md`;
  - `context-inheritance-v2.1` for the deepest parented task.

  The ratio of final to baseline must be ≤ 2.0. Record it in `f-`.
- **NFR2/NFR4**: diagnostics. Every refusal, croak and warning produced by TC-5, TC-15–TC-22
  and TC-23–TC-28 carries a class and a path. The fixture titles contain a unique marker
  (`ZZTITLEMARK`), and the tests assert it never appears in stderr.
- **NFR3**: maintainability.
  - A `git grep` for a section terminator, `^## ` or `#{2,4}` used as a section end under
    `.cwf/lib` and `.cwf/scripts`, finds only `MarkdownParser.pm`'s `heading_extent`, S12, S13
    and S15.
  - No `section_extent` sub exists.
- **NFR5**: reliability.
  - An unreadable file given to `has_section`, `find_field_line`, `extract_headers` or the
    reader behaves exactly as on the baseline (the existing tests stay unedited).
  - The suite is green and `validate` is OK at every exec commit; `f-` records both per commit.

## Test Environment
### Setup Requirements
- **Scratch base**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-275.3/`.
  - The baseline code is extracted with `git archive f0d513aa .cwf` into `baseline/`.
  - The baseline documents are extracted with `git archive f0d513aa` (tracked `.md` only) into
    `corpus/`.
- **Baseline runs**: `PERL5LIB` points at `baseline/.cwf/lib`, and scripts run from
  `baseline/.cwf/scripts/`. A test file is copied into scratch and run there, never edited in
  place.
- **Test fixtures**: temp files are created under File::Temp directories inside `t/`'s
  existing helpers (`t/lib/CWFTest/Fixtures.pm`). They are never written into the real task tree.
- **`refuse-on-states` config**: set per test in a temporary repository config, using the same
  mechanism the existing closure tests use (S6 records which file that is). Never write the
  repository's real `cwf-project.json`.

### Automation
- The committed tests run under `prove -r t/`, bare (`PERL5OPT` comes from the settings
  environment).
- The D9 corpus harness and the NFR1 timing are scratch scripts, run by hand in S2, S4 and S8.
  Their outputs are summarised in `f-`.
- No CI beyond the local suite and `cwf-manage validate`.

## Validation Criteria
- [ ] TC-1–TC-50 pass (TC-48 is the recorded scratch run). Every R case was shown failing on the baseline, and every G case passing
      on it, as recorded in `f-`.
- [ ] TC-7 and TC-8 corpus runs are recorded, with every difference classified.
- [ ] NFR1 ratio ≤ 2.0, recorded.
- [ ] `prove -r t/` green and `cwf-manage validate` OK at each of the eight exec commits.
- [ ] No test disabled, skipped (beyond the existing root-only pattern) or marked TODO.

## Decomposition Check
No new signal. The test surface follows the eight implementation steps one-to-one.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 275.3
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1–TC-50 all PASS, recorded in `g-testing-exec.md`. No test disabled, skipped beyond
the root-only chmod pattern, or marked TODO.

## Lessons Learned
A regression test that passes on the old code is coverage, not proof. The
level1-in-block assertions added during Pass 3 pass on the pre-fix code because its
message already echoed the detail; that is recorded rather than presented as a
red/green demonstration. The plan should ask for the red state explicitly wherever a
case claims to prove a fix.
