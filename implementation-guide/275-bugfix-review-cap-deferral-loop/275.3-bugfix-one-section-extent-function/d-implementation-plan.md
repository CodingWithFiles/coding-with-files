# One section-extent function - Implementation Plan
**Task**: 275.3 (bugfix)

## Task Reference
- **Task ID**: internal-275.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.3-one-section-extent-function
- **Template Version**: 2.1
- **Review Anchor**: ee3aec2f8bca53d4b27f1e721911cde190bffe9b
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Carry out [c-](c-design-plan.md) D1–D10 in the design's ordering. Each step is one commit that
passes the suite and `validate`.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

**Regression-first method** (275.2, restated because every regression step relies on it):
1. Extract `git archive f0d513aa .cwf` into `<scratch>/task-275.3/baseline/`.
2. Run the new test file against that tree with `PERL5LIB` pointed at its `lib`.
3. Record the failing assertion names in `f-`.
4. Commit the test only together with its fix, so the committed suite stays green.

A case that already passes on the baseline is recorded as a **guard**.

## Measured at this phase
- **`fence_map` callers that use list context**: `TaskState.pm:534, :1055, :1709, :2166`, and
  `fence_unclosed` (`MarkdownParser.pm:225`). All take `[1]` or two values, so a third return
  value is additive.
- **`WorkflowFiles::get_template_version` returns `"1.0"` when no field is found.** The S6
  conversion keeps that default: `extract_field` returns `"Unknown"`, which maps to `"1.0"`. The
  `TaskPath.pm:606-640` and `migrate-v2.1-file-order:69-100` read loops keep their own
  not-found branches, re-expressed on `find_field_line` returning `()`.
- **The `anchor_get` callers' current not-found paths**:
  - `cwf-checkpoint-commit:150`: a write-once guard;
  - `:218`: warns and keeps the baseline window;
  - `cwf-record-code-review-disposition:270` (`successor_anchored`, called at `:191`): a
    boolean;
  - `security-review-changeset:950`: pushes the note `no-recorded-anchor` and returns
    `(undef, undef)`, which falls back to the baseline window.
- **`_judge_round`** (`TaskState.pm:2158`) already returns `ROUND_UNDECIDABLE` for an
  unclosed-fence file (`:2166`) and for an unusable roster (`:2180`). D5 adds a third
  undecidable reason at the same point, before the `$launched` test at `:2198`.
- **Existing test homes**:
  - `t/markdownparser.t` (TC-3 at `:324`)
  - `t/cwf-markdown-reader.t`
  - `t/contextinheritance.t`
  - `t/checkpoint-anchor.t`
  - `t/fence-converged-sites.t`
  - `t/fence-convergence.t`
  - `t/markdown-fences.t`
  - `t/phase-set-consumers.t`

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/MarkdownParser.pm`:
  - add `heading_of`, `headings` and `heading_extent`, exported;
  - `fence_map` gains `$open_idx` as a third list value;
  - `section_bounds` is re-expressed and croaks on a non-heading start;
  - POD and block comment updated.
- `.cwf/scripts/command-helpers/cwf-markdown-reader`:
  - FindBin/lib bootstrap;
  - delete `parse_headings` and `extract_section`;
  - call the module at `:351`, `:374` and `:479`;
  - rewrite the header comment `:9-12` and the oracle comment `:189-190`.
- `.cwf/lib/CWF/ContextInheritance/Core.pm`: `extract_headers` and `calculate_boundaries`
  become adapters over the module.
- `.cwf/scripts/command-helpers/context-inheritance-v2.1` and `-v2.0`: delete their local
  `extract_headers`/`calculate_boundaries`, `use CWF::ContextInheritance::Core`, and call its
  pair.
- The three Template Version reads (S6–S8):
  - `.cwf/lib/CWF/WorkflowFiles.pm` (`get_template_version`);
  - `.cwf/lib/CWF/TaskPath.pm` (`:606-640`);
  - `.cwf/scripts/migrations/migrate-v2.1-file-order` (`:69-100`).

  Each moves to `find_field_line`/`extract_field` over `^## Task Reference`.
- `.cwf/lib/CWF/TaskState.pm`:
  - `_task_reference_locate` replaces `_task_reference_key_scan` and
    `_task_reference_insert_point`;
  - `_task_reference_set` refuses on `cut`;
  - `reviewers_launched_get` and `off_record_evidence_get` surface `cut`;
  - `anchor_get` gets its list and scalar-croak forms;
  - `_last_plan_review_range` is re-expressed;
  - `_collect_review_states` gets the new lens terminator, the orphan-State rule and the
    level-1-in-block rule;
  - `_judge_round` maps the new undecidable reason.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit`, `:150` and `:218`: list-context
  `anchor_get`. On `$why`, warn naming the class and return (S5).
- `.cwf/scripts/command-helpers/cwf-record-code-review-disposition`: `successor_anchored` gets
  a third outcome, refused at `:191`.
- `.cwf/scripts/command-helpers/security-review-changeset`:
  - `:950` exits non-zero on `$why`;
  - `read_verdicts` `:1278` terminator becomes `^[ ]{0,3}#{1,6}(?:[ \t]|$)` (S6).

### Supporting Changes
- `t/fixtures/markdown-headings/*.md` and `*.json` (new): the D8 oracle corpus.
- `t/markdownparser.t`:
  - TC-3 re-pointed at the fixtures, with no subprocess;
  - new subtests for `heading_of`, `headings`, `heading_extent`, the `section_bounds` refusal
    and `$open_idx`.
- `t/cwf-markdown-reader.t`: unchanged and must pass, plus two new subtests: the planted-decoy
  `PERL5LIB`, and the `%INC` pin (exact `CWF/*`, forbidden `CWF/Common.pm`, core superset).
- `t/contextinheritance.t`: fenced-heading and nested-level cases through Core.pm.
- `t/checkpoint-anchor.t`: cut-short cases 1 and 2 for all three writers and three readers;
  `anchor_get` scalar croak; the four callers' refusals.
- `t/task-reference-template-version.t` (new): S6–S8, including a heading between
  `## Task Reference` and the field.
- `t/review-round-headings.t` (new): AC5a. It covers:
  - a `####` State;
  - `# x` in a lens;
  - `# x` in a Plan Review block, with and without a roster;
  - an orphan State;
  - an empty-title marker;
  - `closure_refusal` with `findings` configured to refuse.
- `t/security-review-changeset.t`: `read_verdicts` terminator case; the `:950` cut-short exit.
- **S7b (round 2)**:
  - `.cwf/lib/CWF/Backlog.pm` and `.cwf/scripts/command-helpers/backlog-manager` (D12, D13, D15);
  - `BACKLOG.md` and `CHANGELOG.md` (the D14 correction);
  - `t/backlog-structure.t` (new), plus `t/fixtures/backlog-structure/`;
  - `t/backlog-tree-parse.t`, `t/backlog-tree-validate.t` and `t/backlog-tree-mutators.t`
    (updated to the new behaviour);
  - `t/backlog-manager.t` (writer refusals, `retire --task` subtask and leading-zero cases, the
    D15 embedding).
- `.cwf/docs/reference/cwf-markdown-reader.md`: roster rows and prose (D10), and the audit
  section and transitive table (D7).
- `.cwf/security/script-hashes.json`: refreshed in each commit that touches a registered file.

- **Deletes**: parse_headings, extract_section, _task_reference_key_scan, _task_reference_insert_point, _check_body_before_meta, body_before_meta, assert_backlog_structure

  Live code references outside the two owning files. Each is updated in the step that deletes
  its symbol:
  - Comments naming `parse_headings`: `.cwf/lib/CWF/Common.pm:1193`,
    `.cwf/lib/CWF/Validate/SectionRefs.pm:217`, `t/common.t:400`,
    `t/template-copier-standing-requirements.t:361`. Re-pointed at `headings` in S3. `Common.pm`
    and `SectionRefs.pm` are hash-registered, so they are refreshed in S3.
  - A call to both locator subs at `t/fence-converged-sites.t:214-217`, rewritten against
    `_task_reference_locate` in S5.
  - A comment at `t/fence-convergence.t:203`, re-pointed in S5.

  References in `CHANGELOG.md`, `BACKLOG.md` and past task directories are history, and are
  left alone.

## Implementation Steps

### S1 — Oracle corpus, captured from the unmodified reader (D8; design ordering 1)
- [ ] Write the fixture `.md` files. The cases are:
  - a fenced heading-like line (backtick and tilde);
  - nesting to level 4;
  - `#` inside `##`;
  - leading frontmatter containing `# x`;
  - a heading padded with U+00A0;
  - an unclosed fence;
  - an indented heading (1–3 spaces), and 4 spaces;
  - a tab separator;
  - seven `#`;
  - a bare `##` and `## ` with a trailing space;
  - a closing `#` run;
  - the lens cases: `#### Detail` + State, `# x` + State, `##### x` + State, and an
    empty-title `#### ` + State.
- [ ] For each fixture, run today's reader `sections --json` and write the output beside it.
  Nothing in the module changes in this step.
- [ ] Record in `f-` every captured output that contradicts b- FR1, and edit those `.json`
  files by hand. Each edit is listed in a comment block at the top of the TC-3 replacement.
  The expected one is the unclosed-fence case; the NBSP case is checked against CommonMark by
  hand.
- [ ] Commit the fixtures only. No temporary test is added. The capture commit itself shows
  AC6's "capture precedes convergence"; the reader does not change before S3; and the existing
  subprocess TC-3 keeps comparing reader and module until then.

### S2 — The module: grammar, list, extent, refusal, `$open_idx` (D1, D3; design ordering 2)
- [ ] `heading_of`: one pattern,
  `\A[ ]{0,3}(\#{1,6})[ \t]+([^\n]*)\z` with `/a`, applied to a copy with `\r?\n\z` removed.
  The title is trimmed exactly as `cwf-markdown-reader:225-228` trims it, and an empty title
  returns `()`.
- [ ] `headings(\@lines, $fence, %opt)`:
  - croak if `$fence` is not an arrayref;
  - croak on an unknown option key;
  - `from` defaults to 0.
- [ ] `heading_extent(\@list, $n, $last_idx)`: a forward scan over the list from `$n + 1`.
- [ ] `section_bounds`:
  - first unfenced line matching `$section_re`;
  - `croak "section_bounds: section pattern matched a line that is not a heading
    (not-a-heading)"` unless `heading_of`;
  - otherwise build `headings(... from => $start)` and return `($start, heading_extent(..., 0,
    $#$lines))`.
- [ ] `fence_map`: record `$open_idx` when an opener starts. In list context, return
  `(\@state, $unclosed, $unclosed ? $open_idx : undef)`.
- [ ] Update `@EXPORT_OK`, the POD (the stale "Not exported", the new termination rule, the
  refusal, the pinned lone-CR divergence) and the block comment at `:228-248`.
- [ ] `t/markdownparser.t`: unit subtests for the four subs and `$open_idx`, including:
  - a closed fence on the last line gives `$open_idx` undef;
  - a closed fence immediately followed by an unclosed opener gives the opener's index.

  Also a fixture run of `headings` against every S1 `.json`.
- [ ] **Corpus check before any consumer moves** (D9 scaffold):
  - the scratch harness runs the anchor read, the Status read, `has_section` and `md_section`
    over the extracted baseline documents, with baseline code and with this commit's code;
  - it asserts every line matched by a live section pattern is a heading;
  - every difference is classified in `f-`, and an unclassified difference stops the step.
- [ ] Refresh the hashes; `prove -r t/`; `validate`; commit.

### S3 — Converge the reader (D2 S2, D7)
- [ ] Bootstrap: `use FindBin; use lib "$FindBin::Bin/../../lib";`, then
  `use CWF::MarkdownParser qw(fence_map headings heading_extent);`.
- [ ] `cmd_sections`, `cmd_sections_json` and `cmd_section`:
  - `my $h = headings($lines, scalar fence_map($lines), from => frontmatter_end($lines));`
  - the row maps use `$_->{idx} + 1` and `$lines->[$_->{idx}]`.
- [ ] Replace `extract_section` with a local presentation helper, `section_rows`. It takes the
  extent from `heading_extent`, then applies today's heading skip and blank-line trimming.
- [ ] Delete `parse_headings`. Rewrite the header comment (`:9-12`: the dependency and its
  resolution) and `:189-190`.
- [ ] Delete TC-3's subprocess form. S2's fixture run is its replacement.
- [ ] `t/cwf-markdown-reader.t`:
  - the decoy test plants `<tmp>/CWF/MarkdownParser.pm`, which dies if loaded, sets
    `PERL5LIB=<tmp>`, runs from `<tmp>` as cwd, and expects normal output;
  - the `%INC` pin runs a small committed harness, `t/lib/reader-inc-probe`. The harness sets
    `$0` to the reader's absolute path in a `BEGIN` block before `do` (under `-e`, FindBin
    would otherwise resolve `Bin` to cwd), then prints `sort keys %INC` and
    `$INC{'CWF/MarkdownParser.pm'}` at `END`. The test runs it with `sections` args on a
    fixture from an unrelated cwd, and asserts:
    - `CWF/*` is exactly `{CWF/MarkdownParser.pm}`;
    - `CWF/Common.pm` is absent (named);
    - everything else is within a literal core superset;
    - `$INC{'CWF/MarkdownParser.pm'}` resolves under this checkout's `.cwf/lib`.
- [ ] Audit doc:
  - rewrite the "no `use lib`, no `FindBin`" bullet;
  - add `CWF::MarkdownParser`, `Exporter`, `FindBin` and `lib` rows to the transitive table,
    with the reference-build `%INC` set measured from the pin test's output and the superset
    named;
  - roster rows `:347/:348` and the oracle prose `:357-361` move to the fixture story.
- [ ] Refresh the hashes (reader, doc, module if touched); `chmod` the reader to its recorded
  mode; suite; `validate`; commit.

### S4 — Converge the structural map and the Template Version reads (D2 S3–S8)
- [ ] `Core.pm`:
  - `extract_headers($path)` opens the file and returns `()` on failure, as today;
  - it slurps with `<$fh>` and builds `headings(\@l, scalar fence_map(\@l))`;
  - it maps to `{ level, title, line => idx + 1 }`.

  `calculate_boundaries(\@headers, $total_lines)` converts to the module list shape, calls
  `heading_extent($list, $i, $total_lines - 1)`, then adds 1 to `end`.
- [ ] `context-inheritance-v2.1` and `-v2.0`: delete the local subs, add
  `use CWF::ContextInheritance::Core ();`, and call `CWF::ContextInheritance::Core::extract_headers`
  and `::calculate_boundaries` fully qualified (`-v2.1:258/262`, `-v2.0:208/212`). Measured:
  Core.pm has no `Exporter` and its SYNOPSIS calls fully qualified, so an import list would
  silently import nothing. It loads only `CWF::TaskState`, which both scripts already load.
- [ ] Run the D9 structural-map comparison over every parented task on the baseline
  extraction, before and after. Byte-identical, except for classified differences (expected:
  fenced `#` comment lines disappearing from maps, as seen in parent 275's `d-`). Each class
  gets a `t/contextinheritance.t` case.
- [ ] S6 `WorkflowFiles::get_template_version`:
  `my $v = extract_field($file_path, qr/^## Task Reference\s*$/, qr/^- \*\*Template Version\*\*:\s*([0-9.]+)/);`,
  returning `"1.0"` when `$v eq 'Unknown'`.
- [ ] S7 and S8: the same shape on `find_field_line`, keeping each caller's own not-found
  branch.
- [ ] `t/task-reference-template-version.t`: each of S6–S8 on:
  - a normal file;
  - a heading between `## Task Reference` and the field (the field is still found, because
    extent is same-or-higher);
  - a fenced example of the field outside the section;
  - no field.
- [ ] Hashes; `chmod` the scripts to their recorded modes; suite; `validate`; commit.

### S5 — The Task Reference locator and its callers (D4; design ordering 3)
- [ ] **Regression-first**: add the cut-short cases to `t/checkpoint-anchor.t` and run them
  against the baseline extraction. Expect a failure on unclosed-fence-after-heading (a second
  anchor line, as probed at design). Record which cases are regressions and which are guards.
- [ ] `_task_reference_locate(\@lines, $loose_re)`:
  - `my ($fence, $unclosed, $open_idx) = fence_map($lines)`;
  - `section_bounds` over `$REF_SECTION_RE`;
  - `in_idx` and `out_idx` computed as today;
  - `insert` computed as today, but within the extent;
  - `cut` set when case 1 holds: a loose hit after the end and before the next level-2 heading
    or EOF;
  - `cut` set when case 2 holds: `$unclosed && $open_idx <= $end`.
  - When `section_bounds` finds no section and the file is `$unclosed`, set `cut` **only if a
    line at or after `$open_idx` matches `$REF_SECTION_RE`**: the section exists and the fence
    masks it. Otherwise the key is genuinely absent. A test covers an anchorless file with a
    dangling fence elsewhere, which reads absent, not cut.
- [ ] `_task_reference_set`: `_refuse(io => "$file_path: <cut-short Task Reference>; …")` when
  `cut` is set, before any write. The message names the class and the path, with no content.
- [ ] `reviewers_launched_get` and `off_record_evidence_get`: return `cut` as `$why`, taking
  priority over `<outside Task Reference>`.
- [ ] `anchor_get`: build on `_read_lines` plus the locator plus the strict match. `wantarray`
  returns `($sha, $why)`; scalar context croaks with the class when `$why` is set. POD updated.
- [ ] The callers:
  - `cwf-checkpoint-commit:150` and `:218`: `my ($sha, $why) = anchor_get(...);`. On `$why`,
    **warn naming the class and the path, then `return`**. `record_review_anchor`'s documented
    rule (`:133-135`) is warn-and-return, never exit, because the phase commit has already
    landed. The write is blocked independently by `_task_reference_set` refusing on `cut`.
    **Deviation from c- D4, recorded**: D4 said "refuse". The observable refusal is that no
    anchor is written and the class is named. The next window stays wide, which is the fail-wide
    direction (more is reviewed, not less), and the named warning is what distinguishes it from
    a quiet "no anchor";
  - `successor_anchored`: return `'cut'` on `$why`, and have `:191` refuse via the script's
    existing refusal path;
  - `security-review-changeset:950`: on `$why`, print the class and path to stderr and exit 1
    (the helper's existing "any other non-zero" branch, which the skill already records as
    `error`), never the baseline fallback.

  For `successor_anchored`, check `:191`'s existing refusal branch and reuse its exit code. The
  two checkpoint-commit sites do not exit (above).
- [ ] Delete `_task_reference_key_scan` and `_task_reference_insert_point`, and update the
  comment at `:2809-2811` that names them.
- [ ] Hashes; `chmod`; suite; `validate`; commit.

### S6 — Review-round readers (D5, D6; design ordering 4)
- [ ] **Regression-first**: `t/review-round-headings.t` against the baseline extraction. Expected
  regressions:
  - `# x` in a lens credits the State;
  - `##### x` credits the State;
  - an orphan State is credited.

  Expected guards: `####` + State (already ends the lens), and `# x` in the Plan Review block
  (the baseline does not narrow).
- [ ] `_collect_review_states`:
  - the lens terminator is a **local** regex, `/\A[ ]{0,3}(#{1,6})(?:[ \t]|\z)/a`, with a
    one-line comment pointing at c- D6. It is deliberately wider than `heading_of`, so it does
    not call `heading_of` too: that half would never change the result and would only make the
    line read as if the shared grammar decided it;
  - track **orphans**, narrowly. When a heading ends a lens, remember its level. A `**State**:`
    line that arrives while `$current` is undef is an orphan only when the heading that ended
    the lens was **deeper or shallower** than the lens heading's own level (2 in the exec shape,
    3 in the plan shape). A **same-level** sibling heading legitimately owns its State lines:
    the disposition section `## Changeset Review — Code (<Kind>)`, written by
    `_disposition_render` (`TaskState.pm:2012-2014`), is one, and so is an out-of-vocabulary
    lens name. An orphan sets `$undecidable = 'orphan-state'`;
  - `_last_plan_review_range`'s `level1-in-block` flag, when set, sets
    `$undecidable = 'level1-in-block'`;
  - return shape: `($shape, \%states, $undecidable)` on **every** exit path, **including** the
    empty-states early return at `:2957`. That return is exactly where `# x` above every lens
    ends up, and dropping the flag there would reproduce `ROUND_NONE`;
  - callers, measured: `_judge_round` (`:2169`) and `plan_review_states_get` (`:811`, used by
    `plan-round-resolve:428/554`). `plan_review_states_get` returns `{}` when `$undecidable` is
    set, so its callers read "unknown", never a partial map. It gets its own test.
- [ ] `_last_plan_review_range`:
  - the last element of `headings` with `level == 2` and a title matching `\APlan Review\b`;
  - `heading_extent` for the end;
  - also return whether any level-1 heading lies between it and the next level-2 heading or
    EOF, as `level1-in-block`.
- [ ] `_judge_round`: after the fence check at `:2166`, and **before** the roster and
  `$launched` logic, `return (ROUND_UNDECIDABLE, …)` when `$undecidable` is set, with a
  `carp` naming the class.
- [ ] `plan_review_header_get`: unchanged code, now fed by the new range; its test covers a
  run-key line outside the narrowed block reading `(1, undef)`.
- [ ] `read_verdicts`: the terminator widens to `^[ ]{0,3}#{1,6}(?:[ \t]|$)`, the same form as
  S12, so the two readers agree on a bare `####`. The naive toggle is kept. Add a
  `##### x` case and a bare-marker case to `t/security-review-changeset.t`.
- [ ] AC5a closure tests:
  - `closure_refusal` with `workflow.closure.refuse-on-states: [findings]` on each regression
    fixture refuses (undecidable, or configured-state);
  - the roster-absent Plan Review file with `# x` above every lens reads undecidable, not
    `ROUND_NONE`;
  - the **roster-present** file with `# x` in the block reads undecidable;
  - **a guard**: an exec file with lens sections followed by a code-review disposition section
    must **not** read undecidable. It pins the same-level exemption.
- [ ] Hashes; suite; `validate`; commit.

### S7 — Disposition guards and the records (FR4, D10)
- [ ] `t/task-state.t`, which hosts the `_disposition_state` cases (`:703`, `:1010`, `:1146`):
  guards for `# x`, an unclosed opener and a second level-2 heading between a disposition
  heading and its block. Each reads not verified, and no
  exception becomes a pass.
- [ ] Roster (`cwf-markdown-reader.md`):
  - `:351` names S9–S12;
  - `:354` gains the `read_verdicts` terminator;
  - `:355` drops "out of scope";
  - new rows for S6–S8, S11 and S15;
  - the `md_section` paragraph is checked still true (`$fence` stays required).
- [ ] One-line roster pointers at S12, S13 and S15 only.
- [ ] Re-run the census grep from b- and record its output in `f-`. Every hit must be a
  converged site, an excluded site with a roster row, or inside a fence.
- [ ] Hashes; suite; `validate`; commit.

### S7b — Backlog and changelog on the one rule (D11–D15; design ordering 6; one commit)
Added in round 2 by owner decision. Every item below lands in **one** commit together with the
corrected `BACKLOG.md` and `CHANGELOG.md`. Run `backlog-manager validate --all` at the end
(`cwf-manage validate` does not run these validators).

- [ ] **Regression-first** (against the extracted `f0d513aa` tree). New test file
  `t/backlog-structure.t`, with a fixture under `t/fixtures/backlog-structure/`. The expected
  failures or non-reports on the baseline are:
  - a stray `##` inside an entry is absorbed with no error;
  - `## Task 275.2:` is intro;
  - `275.1` and `275.10` collide under `==`;
  - a metadata-shaped `###` after body is hoisted on write;
  - **retire of an entry with a `### Sub` subsection splits `Retired Backlog Items`**.

  Record each as R (regression) or G (guard) in `f-`.
- [ ] **D13** (`Backlog.pm`):
  - a new exported predicate, `canonical_task_num($n)`, is `CWF::TaskPath::validate($n)` plus
    "no component has a leading zero" (`$n !~ /(?:\A|\.)0[0-9]/a`). It is written **once**, and used
    by the CHANGELOG entry capture and by `retire --task`;
  - `task_num` is stored as the string, at `:236` and `:794`;
  - lookup at `:665` uses `eq`.

  In `backlog-manager`: `retire --task` calls `canonical_task_num` (`:449`), and its `%d` becomes
  `%s` (`:499`). The bootstrap path refuses a subtask number by name before calling
  `resolve_task_title_from_dir`.
- [ ] **D12 parser** (`_parse_tree`, `:214-286`), in this order for each unfenced line:
  1. GLOBAL-002 (`_check_heading_control`) on the raw line minus its terminator, for any line that
     `heading_of` accepts;
  2. `heading_of` gives the level;
  3. level 2 and entry grammar → a new entry, which opens a leading block;
  4. level 1/2 otherwise, after the first entry → push `BACKLOG-008`/`CHANGELOG-006` into
     `@errs` as a full record, `{file, line, rule, severity => 'error', message}`, where the
     message names the kind and line only. This is the shape `cmd_validate`
     (`backlog-manager:215-228`) prints and uses for its exit code. The same shape applies to
     `BACKLOG-009`/`CHANGELOG-007`; set `$tree->{_structure_invalid} = 1`, end the entry, and route
     the lines up to the next entry heading to a discard sink;
  5. level 3 in an entry → metadata **only while the leading block is open**, otherwise a
     subsection;
  6. any other line → body, and the leading block closes on the first non-blank, non-metadata
     line.

  Also, over the whole file:
  - an unclosed fence (`(fence_map)[1]`) or an entry-shaped line inside a fence →
    `BACKLOG-009`/`CHANGELOG-007`, and `_structure_invalid`;
  - delete `body_before_meta`, `_check_body_before_meta` and its two call sites, and the POD lines
    `:13`, `:174`, `:864-877`;
  - add a validator warning `BACKLOG-007`/`CHANGELOG-004` for a subsection whose name matches
    `/\A[A-Z][\w\- ]*:/a` (ASCII-bounded, like the other heading patterns);
  - `_check_subsection_order` (`:592`): `last` becomes `next`;
  - correct `backlog_structure_errors`' comment and message, and delete `:444-445`.
- [ ] **`write_tree`** (`:367`), before any I/O:
  - croaks on `_structure_invalid`;
  - **round-trip check**: serialises the tree, re-parses the bytes through `parse_tree_string`,
    and croaks unless the re-parse has no GLOBAL or structure error **and**
    `serialize_tree(reparsed) eq $serialised`. This one equality check catches every way a
    mutator-built tree can serialise into something that parses differently:
    - a metadata-shaped first subsection written into the still-open leading block (hoisting);
    - a body starting with `### Key: value`;
    - a name that would be rewritten on the next write.

    Because it lives in `write_tree`, every writer gets it. The per-writer re-parse above then
    only produces the user-facing refusal message.
- [ ] **Where names come from**: entry titles, metadata keys/values and subsection names are taken
  from the **raw heading text** (after the `#` run and its separating blanks, with trailing blanks
  trimmed, exactly as today's captures), **not** from `heading_of`'s title. `heading_of` decides
  only *whether* a line is a heading and its level, so an indented or closing-`#` heading is never
  silently rewritten.
- [ ] **`backlog-manager`**:
  - `assert_backlog_structure` becomes `assert_structure($errs, $tree, $path)`, which dies on any
    `BACKLOG-008/009` or `CHANGELOG-006/007` in `$errs`, plus BACKLOG-000 for a BACKLOG tree;
  - the parse calls at `:354`, `:400`, `:428`, `:467` and `:471` keep the error list and pass it;
  - `retire` asserts both trees;
  - `add`, `modify` **and `retire`** serialise each mutated tree, re-parse the string, and
    `assert_structure` on that result before `write_tree`. **The re-parse route is named**:
    - `_read_file_with_global_checks` (`Backlog.pm:84-124`) is split into reading the bytes and a
      new `_check_and_split($bytes, $path)`, which holds the GLOBAL-001/002 checks and the line
      split;
    - `_parse_path` calls both, and a new exported `parse_tree_string($bytes, $kind)` calls
      `_check_and_split` and then `_parse_tree`;
    - so the writer's re-parse keeps the BOM, CRLF and control-character checks, and there is no
      second split. `retire` does this for both trees, so
    every writer is covered the same way, including a tree `retire` itself would build invalid.
- [ ] **D15** (`backlog-manager:484`): write `##### $s->{name}` instead of `### $s->{name}`.
  Nothing else changes.
- [ ] **D14, the data correction** (scratch script `…/task-275.3/correct-entry-files.pl`, not
  committed):
  - refuse unless `git status --porcelain BACKLOG.md CHANGELOG.md` is empty;
  - take the stray line list from the **converged parser's own `BACKLOG-008`/`CHANGELOG-006`
    errors** on the old bytes. This uses the new entry grammar, so the two dotted CHANGELOG entries
    are entries, not strays, and it avoids a third heading scan;
  - compute each region's headings from `headings()` over the same lines;
  - as an independent check, also run the census scan and **assert its stray set equals the
    parser's**. A mismatch aborts;
  - **Deviation from c- D14, recorded**: D14 said strays are found "with the pre-change code's
    view". The pre-change parser is still what invariant 1 compares against. The candidate list
    comes from the converged parser, because it is the one definition of a stray that the rest of
    the tree will enforce;
  - apply D11 to unfenced lines only, recording each rewritten line number;
  - canonicalise through the converged `serialize_tree(parse(...))`;
  - check the five invariants of c- D14. Invariant 2's delta is BACKLOG 0 and CHANGELOG +2;
    invariant 5's blank-line differences must each sit next to a recorded line;
  - write both files only if every invariant holds.

  Record in `f-`: the counts (60/41 strays, 29/9 region headings), the +101/−29 subsection delta,
  the blank-line difference list, the invariant results, and the script's full text.
- [ ] **Existing tests updated to the new behaviour**: `t/backlog-tree-parse.t:140` and
  `t/backlog-tree-validate.t:178-190`, `:268-280` (body-before-meta now becomes a subsection plus a
  warning); and `t/backlog-tree-mutators.t:149`, `:175`, which call
  `find_changelog_entry_by_task_num($tree, 131)` with a number and still pass under `eq`. **Check
  that the fixture has no leading zeros.**
- [ ] `t/backlog-roundtrip-live.t` passes unchanged on the corrected files.
- [ ] Hashes for `Backlog.pm` and `backlog-manager`; `chmod` `backlog-manager` to its recorded
  mode; `prove -r t/`; `cwf-manage validate`; `backlog-manager validate --all` clean; commit.
- [ ] **The BACKLOG entry** "the CHANGELOG parser does not recognise subtask entries" is **not**
  retired in this commit. `CHANGELOG.md` has no `## Task 275:` entry (only 275.2 and 275.1), so
  `retire --task 275` would bootstrap a new entry for an unfinished parent. A `275.3` bootstrap is
  refused by D13. It is retired at this task's retrospective, with `retire --task 275.3`, once this
  task's own CHANGELOG entry exists. The deferral is recorded in `f-`.
- [ ] `t/backlog-tree-mutators.t:92` drops its `body_before_meta => 0` key.

### S8 — Sweep and gates
- [ ] Full D9 run over the baseline extraction, with the final code; every difference classified
  in `f-`.
- [ ] NFR1: time `sections` on `BACKLOG.md` and the structural map for the deepest parented task,
  baseline against final, with the ratio recorded. It must be ≤ 2×.
- [ ] `git grep` for the deleted names, and for `parse_headings` in docs: no live reference.
- [ ] `prove -r t/`; `cwf-manage validate`; `git status` clean apart from the null-routed dotfiles.

## Code Changes

### `section_bounds` — before (`MarkdownParser.pm:249-267`)
```perl
return ($start, $i - 1) if $line =~ /^## /;
```
### After
```perl
croak 'section_bounds: section pattern matched a line that is not a heading (not-a-heading)'
    unless heading_of($lines->[$start]);
my $list = headings($lines, $fence, from => $start);
return ($start, heading_extent($list, 0, $#$lines));
```

### `anchor_get` — before (`TaskState.pm:650-655`)
```perl
my ($line_idx, $value) = find_field_line($file_path, $REF_SECTION_RE, $ANCHOR_KEY_RE);
return undef unless defined $line_idx;
```
### After (shape)
```perl
my $loc = _task_reference_locate(\@lines, qr/^- \*\*Review Anchor\*\*:/i);
if ($loc->{cut}) {
    croak "anchor_get: $file_path: $loc->{cut}" unless wantarray;
    return (undef, $loc->{cut});
}
```

## Test Coverage
Test cases and expectations live in `e-testing-plan.md`. The homes are listed above under
Supporting Changes.

## Validation Criteria
- Every b- AC maps to a step: AC1/AC6 → S1–S3; AC2 → S7; AC3 → S2; AC4 → S7; AC5 → S5;
  AC5a → S6; AC7 → S2/S4/S8; AC8/AC9 → S3; AC10 → every step; AC11 → S8; AC12 → S2/S5;
  AC13/AC14/AC15 → S7b.
- Each commit passes `prove -r t/` and `cwf-manage validate`, with its hash refresh in that
  commit.
- **Review-window check (the task plan's risk R6)**: after S4, run `security-review-changeset
  --wf-step=implementation-exec` in dry form (read its `# cap production` record only). If the
  projected window after S8 would exceed the cap, stop and raise decomposition with the owner
  before S5. Repeat after S7b, before S8.

## Scope Completion
All nine steps (S1–S8 and S7b) are in scope, and nothing is deferred. OD-6 was settled wide by the
owner, and S7b was added by owner decision.

**R6 is now sharper.** S7b changes about 101 heading lines and their region headings in two
large files, plus `Backlog.pm` and `backlog-manager`. The review-window check below therefore also
runs **after S7b**, before S8.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [x] **Complexity**: 3+ distinct concerns? Yes since round 2. The owner folded them in; S7b is
      their own commit.
- [x] **Risk**: S5 and S6 sit at gate boundaries; regression-first plus ordering.
- [ ] **Independence**: the steps are ordered by correctness, not separable.

One signal, and the R6 check above is the trigger for revisiting it.

## Plan Review — implementation (round 1, superseded by round 2 below)

Plan revision reviewed: `e50b87fed6ac4cb7a5dbe03ce3d13e0693652024`
Run key: `e50b87fed6ac-1789630293`

The capture defect recurred five of five and was recovered by the resume workaround
(`run-attribution: ledger-absent`).

### Security Review

Recorded state (round 1): findings

Summary: the plan never says the level-1-heading-in-Plan-Review-block flag makes the round undecidable, so a heading inserted in the block can still drop a findings lens and let the phase close; the changeset verdict reader's new terminator still disagrees with the lens reader on a bare heading marker

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/implementation/e50b87fed6ac-1789630293/security.md`

### Best-Practice Review

Recorded state (round 1): findings

Summary: the new signal for a review block that can't be judged is an extra return value that plan_review_states_get discards, so an orphan State or stray level-1 heading can still count lens states when dispositions are decided

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/implementation/e50b87fed6ac-1789630293/best-practice.md`

### Improvements Review

Recorded state (round 1): findings

Summary: temporary TC-3b test is written in S1 and deleted in S3 without ever guarding a change (reader untouched in between; S2's fixture run already duplicates the TC-3 replacement) — drop it; S4's Core.pm export check is already answerable (no Exporter) and the planned `use ... qw(...)` import would silently fail — write the fully-qualified calls now

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/implementation/e50b87fed6ac-1789630293/improvements.md`

### Robustness Review

Recorded state (round 1): findings

Summary: the orphan-State rule treats the code-review disposition section's own State line as orphaned, refusing closure on normal exec files; the undecidable flag is dropped on the empty-states early return and ignored by the plan-states wrapper; the %INC pin test resolves FindBin against cwd, not the reader

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/implementation/e50b87fed6ac-1789630293/robustness.md`

### Misalignment Review

Recorded state (round 1): findings

Summary: the plan adds a process exit inside the checkpoint anchor recorder, whose documented rule is warn-and-return because the commit has already landed; it imports from a context-inheritance module that has no exporter; and it pairs a wider local heading regex with the shared heading parser, which never changes the result

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/implementation/e50b87fed6ac-1789630293/misalignment.md`

## Plan Review — implementation

Plan revision reviewed: `8525e0d2136df260b3e3cfa8dc614fe741507887`
Run key: `8525e0d2136d-1789632445`

Round 2 covers S7b (the owner's Backlog fold-in). The capture defect recurred five of five and was
recovered by resume (`run-attribution: ledger-absent`).

### Security Review

**State**: no findings

Summary: the new backlog/changelog step only tightens input checks (task number limited to digits and dots, no leading zeros, subtask refused before a directory lookup) and refuses writes of trees parsed invalid; no new shell, permission, env-var or prompt-injection surface

### Best-Practice Review

**State**: findings

Summary: the new Backlog check for metadata-shaped subsection names uses \w without the /a flag, so on decoded text it also matches non-ASCII letters, unlike the plan's other heading patterns, which are ASCII-only

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/implementation/8525e0d2136d-1789632445/best-practice.md`

### Improvements Review

**State**: findings

Summary: S7b's closing step `retire --task 275` claims an existing top-level CHANGELOG entry that does not exist (only 275.1/275.2), so it would create a new Task 275 entry for an unfinished parent — drop it and retire when this task's own entry exists; t/backlog-tree-mutators.t:92 still sets the deleted body_before_meta key and is missing from the deletes list

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/implementation/8525e0d2136d-1789632445/improvements.md`

### Robustness Review

**State**: findings

Summary: closing the subtask backlog entry retires into a Task 275 CHANGELOG entry that does not exist, so it would bootstrap a new In Progress parent entry after the gates have already run; the add/modify pre-write check only catches structure errors, so a metadata-shaped subsection can still be moved into metadata unnoticed

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/implementation/8525e0d2136d-1789632445/robustness.md`

### Misalignment Review

**State**: findings

Summary: S7b's add/modify re-parse names no route, and only a path-based parser exists; the D14 correction script finds strays with its own scan instead of the list the converged parser reports; the leading-zero task-number check is written out in two files instead of one shared predicate

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/implementation/8525e0d2136d-1789632445/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 275.3
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
S1–S8 executed in order, one commit each, plus S7b for the widened BACKLOG/CHANGELOG
scope. S7b stopped once by design when CHANGELOG-003 surfaced a lost Task 138 heading;
resolved by owner decision. Suite green and `cwf-manage validate` OK at every commit.

## Lessons Learned
Ordering the oracle capture (S1) before the rule change (S2) as its own commit is what
made the convergence checkable against something that does not share the implementation
under test. The ordering had to be in git, not just in the plan, for TC-2 to assert it.
