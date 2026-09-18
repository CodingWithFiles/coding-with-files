# One section-extent function - Requirements
**Task**: 275.3 (bugfix)

## Task Reference
- **Task ID**: internal-275.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.3-one-section-extent-function
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Every in-tree answer to "where does this markdown section end?" is the same answer, and no
boundary that reads through it becomes weaker. See [a-](a-task-plan.md#goal).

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

## The census this file is written against

Parent D14 named seven call sites. A re-measurement at this phase (a grep for hand-rolled
heading terminators and heading scans under `.cwf/lib`, `.cwf/scripts` and `.claude/hooks`)
found **more**. The candidate set below is the denominator for FR2. It is a grep result, and
design re-runs it rather than inheriting it.

| # | Site | What it answers | Fence-aware today |
|---|---|---|---|
| S1 | `MarkdownParser.pm:249` `section_bounds` | section extent, terminates on `^## ` only | yes |
| S2 | `cwf-markdown-reader:191` `parse_headings`, `:545` `extract_section` | heading list and extent, level-aware, from `frontmatter_end` | yes (inline) |
| S3 | `ContextInheritance/Core.pm:40/79` | heading list and extents for the structural map | **no** |
| S4 | `context-inheritance-v2.1:94/121` | same, script copy | **no** |
| S5 | `context-inheritance-v2.0:90/117` | same, script copy | **no** |
| S6 | `WorkflowFiles.pm:502-507` | Template Version field, stops at `^## ` other than Task Reference | **no** |
| S7 | `TaskPath.pm:624-629` | same | **no** |
| S8 | `migrate-v2.1-file-order:89-93` | same | **no** |
| S9 | `TaskState.pm:2813` `_task_reference_key_scan` | Task Reference extent, terminates on `^## ` | yes |
| S10 | `TaskState.pm:2841` `_task_reference_insert_point` | Task Reference extent, terminates on `^## ` | yes |
| S11 | `TaskState.pm:2870` `_last_plan_review_range` | last `## Plan Review` block extent, terminates on `^## ` | yes |
| S12 | `TaskState.pm:2946` (`_collect_review_states`) | lens sub-record, ends at `^#{2,4} ` | yes |
| S13 | `security-review-changeset:1260` `read_verdicts` | lens sub-record, ends at `^#{2,4} ` | naive toggle |
| S14 | `CWF::Common::md_section` | section text, by subprocess to S2 | via S2 |
| S15 | `CWF::Backlog` entry grammar | BACKLOG entry boundaries (`^## (Task\|Bug):`) | yes |

**S9–S13 and S15 are not in D14's seven.** The roster in
`.cwf/docs/reference/cwf-markdown-reader.md` (`## The fence-rule roster`) records
`TaskState.pm`'s section scoping as "via `find_field_line_lines`", and that is **false for
S9–S12**. Two of the roster's recorded carve-outs sit at the verdict trust boundary:
`read_verdicts` (S13) and `security-review-classify`. Their independence is a recorded
security disposition, not drift.

**Outside the denominator, with the reason**:
- **S12 and S13** answer a different question: they bound a lens sub-record, not a section.
  They are **not converged onto FR1**. Converging S12 would *widen* a lens record past a
  `####` line. Both feed gates, so they come under FR11.
- **`security-review-classify`** has no heading scan. Its carve-out is on the fence axis only,
  and the roster already records it.

**S15 moved into the denominator by owner decision** (see
[a-](a-task-plan.md#scope-widened-by-owner-decision-2026-09-17-after-the-first-planning-pass)).
The first revision excluded it as "a different question", and that was wrong. Measured:
`CWF::Backlog::_parse_tree` ends an entry only at the next *entry* heading, so a non-entry
level-1/2 heading is absorbed into the previous entry. Every other reader treats it as a
sibling. That is not a different question but a second answer to the same one, and it hides
**60** mis-levelled headings in `BACKLOG.md` and **41** in `CHANGELOG.md` (a fence-aware count).
The comment on `backlog_structure_errors` (`Backlog.pm:444-445`) records those bodies as
"legitimately" carrying `## ` headings. That claim is retired.

The FR2 denominator is **S1–S11, S14 and S15**.

## Functional Requirements
### Core Features

- **FR1 — One extent rule, over one heading grammar.** A section runs from its heading to the
  line before the next heading of the **same or higher level**, or to end of file.
  - **A heading** is a line outside any fenced block (and, for the reader, outside leading
    frontmatter) that has:
    - at most three spaces of indent;
    - one to six `#`;
    - then at least one space or tab;
    - then a title that is non-empty once trailing blanks and a closing `#` run are trimmed.

    This is the reader's recorded grammar (`cwf-markdown-reader:223-228`), and FR6's fixtures
    are its executable definition. *Corrected at design:* the first revision said "a space, a
    tab or end of line". The reader does not treat a bare `##` as a heading.
  - A line of seven or more `#`, or with four spaces of indent, is not a heading.

  Every site in the FR2 denominator gives this answer.

- **FR2 — Every site dispositioned, none silently.** Each census row ends in exactly one of
  these states:
  - **converged**: it takes its answer from the one rule;
  - **unchanged, with reason**: the reason is recorded at the site and in the roster.

  A carve-out is allowed only where its independence is itself the property being protected
  (the trust-boundary readers) or where the site answers a different question (a sub-record or
  entry grammar, not a section extent). "Out of scope" is not an available disposition for a
  site that answers the section-extent question.

- **FR3 — A start that is not a heading is refused, and the refusal is distinguishable.**
  - Asking for the extent of a section whose matched start line is not a heading (FR1) returns
    a refusal, never a defaulted extent.
  - A caller can tell the refusal apart from "no such section". The refusal is not the empty
    list.
  - Each caller class states what it does with a refusal, and none turns it into "not found"
    or 0 (NFR5).
  - **No live caller reaches the refusal** on today's documents (AC3). If one does, that caller
    is fixed first.

- **FR4 — The integrity boundary fails closed.** A code-review disposition record whose
  `window` or `digest` line falls outside its located section reads **unverified** and **not
  discharged**. This includes the case of a single `# x` line inserted between the section
  heading and the record's fenced block.

- **FR5 — A cut-short Task Reference is never written as though the key were absent.** A
  writer of a `## Task Reference` key (Review Anchor, Reviewers launched, Off-record evidence)
  on a **cut-short** section:
  - leaves the file byte-identical;
  - reports a named class;
  - never adds a second line for the same key.

  **Cut short**, closed definition. Either of these holds:
  1. a line matching that writer's key pattern lies after the located extent and before the
     next `## ` line or end of file (the key sits below a heading that FR1 now treats as
     ending the section);
  2. the file's fence map is unclosed at or before the end of the located extent.

  A section that is not cut short behaves as today: key present → replaced in place; key absent
  → exactly one line inserted. The mechanism is design's (OD-2). The existing in/out-of-section
  split in `_task_reference_key_scan` is the candidate for case 1.

- **FR6 — An oracle independent of the implementation.** Heading-extent behaviour is checked
  against recorded expected outputs that share no code with the implementation under test.
  - The recorded outputs are captured from today's reader **before** its own scan is removed.
  - They cover at least: a heading-like line inside a fence; nested sections to level 4; a
    `#` line inside a `##` section; a leading frontmatter block; a heading padded with a
    non-breaking space; and an unclosed fence.
  - Retiring the oracle is not an available outcome (parent D14, owner decision).
  - Where today's output contradicts FR1, the fixture is **corrected by name**, each correction
    listed with its reason. It is never silently re-captured from the new code.

- **FR7 — Existing consumers keep their answers on today's documents.** For every tracked
  `.md` file in the repository, the output is unchanged for:
  - the review-anchor read;
  - the Status read;
  - `has_section` (via `alignment-resolve`);
  - `md_section` (via `template-copier-v2.1` and `plan-mechanical-check`);
  - the Template Version reads;
  - the structural map produced by both `context-inheritance` scripts, **byte for byte**.

  Where an output changes, it changes only because the old rule and FR1 disagree on that
  document. Examples: a heading-like line inside a fence, a higher-level heading inside a
  section, an indented or tab-separated heading, or a seven-`#` line. Each such change is
  named and asserted by a test.

- **FR8 — The reader keeps its external contract.** `cwf-markdown-reader`'s subcommands, output
  shapes, exit codes and frontmatter handling are unchanged. It must stay true that:
  - which `CWF::` parser implementation the reader loads does not depend on the caller's
    working directory or on `PERL5LIB`.

  **Scope**: shadowing *core* modules (and `FindBin`) through `PERL5LIB` is a pre-existing
  surface shared by every helper. It is out of scope here and recorded as such in the audit
  (FR9). No symlink clause is required: no install or invocation route that symlinks the
  reader is known. If one is found, it reopens OD-4.

  Its documented self-containment claim is replaced by an accurate statement, not left
  standing or silently deleted.

- **FR9 — The reader's security audit stays true.** The recorded audit in
  `.cwf/docs/reference/cwf-markdown-reader.md` (`## Security audit of the shipped bytes`)
  states "no `use lib`, no `FindBin`" and a transitive-module table. After this task:
  - every claim in it is either still true of the shipped bytes or corrected;
  - the transitive table covers every module the reader now loads;
  - **the loaded set is pinned by a test**, so adding a module to the reader's load graph
    (including a new `use` in `CWF::MarkdownParser`) fails the suite until the audit is
    re-done.

  The reader is the one helper reviewer subagents are permitted to run on untrusted content
  (`.claude/settings.json:86`), so this is a security record, not documentation.

- **FR10 — Records corrected with the behaviour.** In the same commit as the behaviour each
  describes, correct:
  - both axes of the roster, including the false `TaskState.pm` row and the ContextInheritance
    row's "out of scope";
  - the `section_bounds` POD, including its stale "Not exported";
  - the module's section-scoping block comment;
  - one-line in-code pointers to the roster at the sites that do **not** converge. At a
    converged site, the call itself is the pointer. *Reworded at design review.*

  Every hash-registered file touched has its manifest entry refreshed in that commit.

- **FR11 — No gate reader moves toward pass.** At every reader whose answer feeds a gate:
  - the disposition locator;
  - S11, the Plan Review block, read by `_collect_review_states` and `plan_review_header_get`;
  - S12 and S13, the lens sub-records;
  - the Task Reference reads: Review Anchor, Reviewers launched, Off-record evidence.

  Three inputs are in play: an inserted heading at any level, an unclosed fence, and a
  duplicated section heading. None of them, whether converged or carved out, may:
  - credit a `**State**:` line to a lens it was not written under;
  - drop a lens record or a run key and read the result as complete;
  - report a recorded Task Reference key as **absent**. A cut-short Task Reference (FR5's
    definition) reads as the same named class on the read side. An absent anchor widens the
    next changeset, which is the loop parent Task 275 exists to close.

  A cut-short or widened record reads as unverified, missing or incomplete, never as a pass.

- **FR12 — The entry files mean what they say.** In `BACKLOG.md` and `CHANGELOG.md`, every
  non-entry level-1/2 heading after the first entry heading is re-levelled. This applies
  outside fences. The heading, and the headings subordinate to it within the same entry, move
  down so that the entry keeps them as its own content. The correction is **content-preserving**,
  and is judged over each entry's **flattened line sequence**, not over its parsed tree nodes.
  The tree's subsection set changes by design when a body heading becomes a `###` subsection.
  - Every entry's non-blank lines are the same, in the same order, with heading `#` prefixes
    normalised. "Before" is the old parser on the old file (run from the extracted pre-fix
    tree); "after" is the converged parser on the corrected file.
  - No entry is added, removed, reordered or renamed.
  - Every entry's **metadata set is unchanged, in both directions**. No re-levelled heading may
    become a metadata node, and no existing metadata node may stop being one.
  - Blank-line differences are allowed **only** where the canonical serialisation inserts or
    removes them next to a re-levelled heading. They are counted and listed in `f-`. Any other
    non-prefix byte difference is a failure.
  - **All-or-nothing**: if any invariant fails for any entry, the correction writes nothing and
    names the failing entry by line number.

  The introductory content before the first entry is untouched.

- **FR13 — The entry parser uses the one extent rule.** An entry in either file ends at the
  next heading of the same or higher level, under FR1's grammar and fence rule, exactly as every
  other reader. **Detection and refusal are one site**: when the parser meets a non-entry
  level-1/2 heading after the first entry, it ends the entry and reports the FR14 error through
  the parse-error channel it already has (`_parse_tree`'s `@errs`). It never builds a tree that
  places that content anywhere, because the tree has only `intro` and `entries`, and inventing a
  node or dropping lines on write are both wrong. On every file FR14 accepts, "ends at the next
  entry heading" and "ends at the next same-or-higher heading" agree. Further requirements:
  - **A changelog entry for a subtask is an entry.** `## Task 275.2: …` is recognised.
    Measured: the entry pattern `^## Task (\d+):` makes today's two subtask entries parse as
    intro. Filed as BACKLOG, "the CHANGELOG parser does not recognise subtask entries", and
    closed by this task.
  - **A task number is a string, end to end**, per
    `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`. That covers parse, construction,
    `write_tree` and lookup. Today `task_num => $cap1 + 0` (`Backlog.pm:236`, `:794`) and `==`
    (`:665`) would make `275.10` equal `275.1` and write it back as `275.1`. The grammar is the
    existing one, `CWF::TaskPath::validate` (`TaskPath.pm:86-89`), which covers top-level and
    subtask numbers in one anchored `/aa` pattern, not a third pattern. *Corrected at design: the
    first revision named `CWF::Versioning::is_subtask_num`, which rejects top-level numbers.*
  - **Every path that takes a task number** (lookup, retire, and the directory derivation guarded
    by `^\d+$` at `Backlog.pm:762`) either accepts a subtask number correctly or refuses it with a
    named error. It never matches a different task.
  - **Parse, then write, is idempotent** on the corrected files: `write_tree(parse_*_tree(f))`
    reproduces `f` byte for byte.

- **FR14 — Drift back is refused, not absorbed.** A non-entry level-1/2 heading, outside a fence
  and after the first entry heading, is reported as an **error**:
  - by the validator for that file;
  - by the tool that adds or edits entries, **before** it writes.

  The message carries a rule identifier, the line number and the construct kind, and no heading
  text (NFR2). The intro's existing rules (BACKLOG-000, CHANGELOG-001) keep their meaning. This
  does not forbid widening BACKLOG-000's range, which is the candidate mechanism. A heading-like
  line inside a fence is not a heading and is never reported.
  - **An unclosed fence is also an error**, at end of file or at the end of an entry. An
    unbalanced opener in one entry would otherwise turn every later entry into its body, and
    hide every stray heading after it from this rule. Deleting or retiring that entry would then
    take the hidden entries with it.
  - **Writers refuse on the file already on disk**, not only on the incoming body. Any
    subcommand that rewrites the file refuses, with the file byte-identical and the class named,
    when the parsed file carries an FR14 error. Otherwise a stray heading already present would
    be silently dropped by the next parse-mutate-serialise.
  - **Existing mechanism, named**: `backlog_structure_errors` (BACKLOG-000, `Backlog.pm:455-493`)
    already scans outside fences for headings, with a kind-and-line message and no text. It is
    enforced before any write by `assert_backlog_structure` (`backlog-manager:62-66`). Its only
    limit is that it stops at the first entry. CHANGELOG has no equivalent guard. OD-8 is decided
    against this: extend, mirror or depart, with the reason.

### User Stories
- **As a** CwF maintainer **I want** one answer to "where does this section end" **so that** a
  fix to the rule is made once and cannot be missed at a site nobody remembered.
- **As a** reviewer subagent reading a structural map **I want** fenced examples not to appear
  as sections **so that** quoted documentation is not presented to me as the task's structure.
- **As the** closure gate **I want** a narrowed extent to read as unverified **so that** a
  heading inserted above a disposition record cannot turn a tampering refusal into a pass.
- **As a** reader of `BACKLOG.md` in any tool **I want** an entry's sections to sit under that
  entry **so that** the outline I see is the structure the backlog tooling acts on.

## Non-Functional Requirements
### Performance (NFR1)
- No reader in the census becomes more than 2× slower on the largest tracked `.md` file,
  measured before and after on one machine. No tighter bound is set: these are
  interactive helpers over files of a few hundred KB at most.
- Kept, against a simplification finding, for one concrete reason. Converging the structural-map
  parsers (S3–S5) as one extent query per heading, each scanning from line 0, is quadratic,
  and `BACKLOG.md` is large enough to show it. This bound is what catches that.

### Usability (NFR2)
- A refusal (FR3) or a truncation (FR5) is reported as a named class with the file path and no
  file content. Content is model-written markdown and may be read back by an agent.

### Maintainability (NFR3)
- After convergence, the extent rule's termination condition appears in exactly one place in
  code. Carve-outs under FR2 each carry a one-line pointer to the roster, not a restatement of
  the rule.
- No new public entry point is added where an existing one answers the question (OD-A,
  decided: no `section_extent`).

### Security (NFR4)
- The trust-boundary carve-outs (`read_verdicts`, `security-review-classify`) keep their
  independence unless design argues otherwise explicitly and the roster records it. S11, S12
  and the disposition locator are also gate readers. Their disposition is argued explicitly in
  design against FR11, not inherited.
- No heading text reaches a diagnostic, refusal or log line (NFR2).
- The heading-recognition pattern is ASCII-bounded (`/a`) and anchored. A non-breaking space
  must not make a line a heading, and must not stop one being a heading, in a way that differs
  from the fence rule's `/a` treatment.

### Reliability (NFR5)
- No converged site degrades a read failure into an empty or "not found" answer that it did
  not give before.
- The suite is green (`prove -r t/`), no test is disabled, and `cwf-manage validate` is OK at
  every commit.

## Constraints
- Perl core modules only; POSIX only; `use utf8;` in every Perl file under `.cwf/`.
- **The line model stays pinned, not converged** (parent D14). The module reads by
  `readline`/`split /^/`; the reader splits on `/\r\n|\n|\r/a`. The lone-CR divergence is
  declared out of scope in the test file. No requirement here may be met by converging it.
- **No frontmatter concept is added to `CWF::MarkdownParser`.** The reader keeps its own
  frontmatter boundary.
- **`section_bounds` keeps its name, `@EXPORT_OK` membership, argument order and
  `($start, $end) | ()` return.**
- **`ContextInheritance::Core.pm` is not deleted here** (see [a-](a-task-plan.md#constraints)).
- **The two entry files are corrected once, not reformatted.** No other change to
  `BACKLOG.md` or `CHANGELOG.md` rides along with FR12: no rewording and no reflow. The one
  exception is the blank-line canonicalisation FR12 permits next to re-levelled headings. It is
  counted and listed, so FR13's idempotence and this constraint are consistent rather than in
  tension.
- **The parser convergence (FR13), the drift rule (FR14) and the data correction (FR12) land in
  one commit.** If the parser or the rule landed first, `validate` would fail at that commit on
  101 headings (NFR5). If the data landed first, FR12's "after" comparison could not be
  evaluated there.
- The `## Standing Requirements` block above is project text and is not edited.
- Hash refresh in the same commit, never later.

## Open Decisions
Carried from [a-](a-task-plan.md#open-decisions), and restated because each decides a
requirement's shape:
- **OD-1**: is `$fence` required or optional on `section_bounds`? FR10 and the roster's
  by-construction claim for `md_section` depend on the answer.
- **OD-2**: where does FR5's truncation state come from: the write site's own scan, or a richer
  read return? The second changes the contract that the anchor read and the Status read share.
- **OD-3**: do S6–S8 converge onto the field read or onto the extent rule? Either meets FR1 and
  FR7. Parent `d-` Correction 2 measured the field read as sufficient.
- **OD-4**: `FindBin::Bin` (the idiom of all 54 `FindBin` users under `.cwf/`) or `RealBin`?
  With no known symlinked install (FR8 scope), `Bin` meets FR8, and design confirms it. The
  fleet question is filed rather than swept, unless design finds a symlink route.
- **OD-5 (owner)**: whether `max-lines: 2000` stands. Not blocking.
- **OD-6 — settled wide by the owner** (2026-09-17). S9–S11 and S15 are in the denominator.
- **OD-7**: how far a re-levelling reaches beneath a mis-levelled heading (FR12), and what happens
  to an existing `###` beneath one. Demoting it to `####` removes a subsection, and removes a
  metadata node if it has the `Key: value` shape. The files decide this, and design measures them
  in both directions.
- **OD-8**: whether FR14 extends `backlog_structure_errors`/`assert_backlog_structure`, mirrors
  them for CHANGELOG, or departs from them; and whether one rule identifier serves both files.
- **OD-9**: whether FR12's correction is a committed migration or a scratch script whose
  before/after comparison is recorded in `f-`. The review leans scratch: the correction runs once,
  a committed migration would be a permanently hash-registered file never run again, and FR14
  turns any later drift into a refusal.
- **OD-10, measured at review, not hypothetical**: **10** mis-levelled headings would read as
  metadata if demoted to `###`: `BACKLOG.md:7757`, and `CHANGELOG.md:783, 1140, 1179, 1941,
  2142, 2969, 9412, 9432, 9477` (including `## Retired: …` and three `## BACKLOG Task: …`).
  **One stray heading has `###` children that are subsections today**: `## Scope` at
  `BACKLOG.md:6468`, with children at `:6506` and `:6524`.
- **OD-7, sharpened by that measurement: the demotion depth.**
  - **`###`**: the outline is conventional, but the 10 key-shaped headings become metadata
    (FR12 forbids that), every other demoted heading becomes a subsection (bringing CHANGELOG-003's
    order check and blank-line canonicalisation into play), and FR12's blank-line allowance is
    needed.
  - **`####`**: every demoted line stays opaque body under both parsers, so OD-10 disappears,
    CHANGELOG-003 and the serialisation are untouched, and FR12's comparison becomes a plain tree
    and line equality. The `###` children at `:6506/:6524` can then stay as they are (still
    subsections, still content of the same entry). The cost is an outline that skips level 3
    where the entry has no subsection.

  **Decided by the owner at design (2026-09-17): `###`, with the metadata rule tightened** so
  that `### Key: value` is metadata only in the leading block under the entry heading. See
  [c-](c-design-plan.md) D11/D12.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [x] **Complexity**: 3+ distinct concerns? Yes, since the fold-in. The concerns are the rule and
      its readers, the gate boundaries, and the entry files (data, parser, validation). The owner
      chose to fold them in rather than split to 275.4.
- [x] **Risk**: FR4 and FR5 sit at integrity and silent-failure boundaries; handled by ordering.
- [ ] **Independence**: the context-inheritance sites (S3–S5) could move alone, but FR1 wants one
      rule in the tree, not two between tasks.

Two signals. No split, by owner decision. The widened scope raises the task plan's risk R6, a
review-cap breach ([a-](a-task-plan.md#medium-priority-risks)). The exec window is re-measured
per step.

## Acceptance Criteria
- [ ] **AC1** (FR1): FR6's fixture set, one corpus and not a second one, gives the same extent
      from every converged site.
- [ ] **AC2** (FR2): the census is re-run at design and exec. Every denominator row has a
      recorded disposition in the roster, and a carve-out row names its reason. No row reads
      "out of scope". The excluded sites are listed once, with the reason.
- [ ] **AC3** (FR3):
      - A direct test: a non-heading start yields a refusal that is distinguishable from no
        match.
      - Inside the AC7 corpus run: every line any live caller's section pattern matches is a
        heading under FR1.
      - The caller enumeration is a recorded grep at design, not a maintained list in `t/`.
- [ ] **AC4** (FR4): each of these, placed between a disposition section's heading and its
      fenced record block, makes the record read unverified and not discharged:
      - an inserted `# x`;
      - an unclosed fence opener;
      - a second level-2 heading.

      No exception is swallowed into a pass. **Each test is shown failing against the
      extracted pre-fix tree** (`git archive` of the baseline, the method 275.2 used) wherever
      the pre-fix code fails open. A case that already passes before the fix is labelled a
      guard, not a regression test. *Corrected at design:* "committed before the fix commit"
      would mean committing a red suite, which the quality gate forbids.
- [ ] **AC5** (FR5): for each of the three Task Reference keys, both cut-short cases in FR5 leave
      the file byte-identical and report a named class. An intact section with the key absent
      still writes exactly one line. **Shown failing against the extracted pre-fix tree
      wherever the pre-fix code fails open** (as AC4).
- [ ] **AC5a** (FR11):
      - A `####` subsection carrying a `**State**:` line inside a lens record is not credited to
        that lens.
      - A `# x` inside a `## Plan Review` block does not read as a complete round with fewer
        lenses.
      - A `# x` inside `## Task Reference` makes the anchor, roster and marker reads report the
        cut-short class, not absent.

      Shown failing against the extracted pre-fix tree wherever the pre-fix code fails open
      (as AC4).
- [ ] **AC6** (FR6): the oracle fixtures exist and were committed in a commit that precedes the
      one removing the reader's scan. They cover the six named cases. `t/markdownparser.t`
      checks the implementation against them, with no subprocess to the implementation.
- [ ] **AC7** (FR7): the before and after runs both read **the file set and bytes of one pinned
      commit** (this task's baseline). Only the code under test differs. The outputs are
      identical except on named documents asserted by test: the anchor read, the Status read,
      `has_section`, `md_section`, the Template Version read, and both structural maps (byte
      for byte).
- [ ] **AC8** (FR8): the reader's existing test file passes unchanged. Run from another cwd, with
      a decoy `CWF/MarkdownParser.pm` planted in `PERL5LIB`, the reader loads the in-tree module
      and not the decoy.
- [ ] **AC9** (FR9): the audit section's claims are re-checked against the shipped bytes and the
      transitive table lists every loaded module. A test asserts the reader's loaded module set
      after startup equals the audited set.
- [ ] **AC10** (FR10): the roster, POD and block comments match the code. `validate` is OK at
      each commit with no deferred hash refresh.
- [ ] **AC11** (NFR1): before/after timing on the largest tracked `.md` is recorded, and within
      2×.
- [ ] **AC13** (FR12): a comparison over both files shows, for every entry:
      - the same header and the same metadata set;
      - the same flattened non-blank line sequence, with `#` prefixes normalised, under the old
        parser on the old bytes (from the extracted pre-fix tree) and under the converged parser
        on the corrected bytes;
      - blank-line differences only next to re-levelled headings, counted and listed.

      The intro regions are byte-identical. The count of re-levelled headings agrees with a
      fence-aware recount. A deliberately broken fixture (a re-levelled `Key: value` heading, or
      a demoted metadata node) makes the correction write nothing and name the entry.
- [ ] **AC14** (FR13):
      - fixtures with a non-entry `##` inside an entry show the entry ending there;
      - a `## Task 275.2:` changelog entry parses as an entry with task number `275.2`;
      - `275.1` and `275.10` are distinct entries, parse and write back unchanged, and look up to
        themselves only; `275.3.1` likewise;
      - retire and lookup accept a subtask number correctly, or refuse it with a named error;
      - `write_tree(parse)` is byte-identical on the corrected `BACKLOG.md` and `CHANGELOG.md`.

      **Shown failing against the extracted pre-fix tree** for the absorbed-heading fixture and
      for the subtask cases. A case that already passes there is labelled a guard.
- [ ] **AC15** (FR14):
      - a stray `##` after the first entry is an error in the validator for each file, with a
        rule, a line and no heading text;
      - the add/edit path refuses to write a body carrying one, and the file is unchanged;
      - a fenced `## x` and an intro `## Section` are not reported;
      - an unclosed fence inside an entry is an error, and the add/edit path refuses to write;
      - with a stray `##` already planted in a fixture file, **every** rewriting subcommand
        refuses, and the file is byte-identical;
      - the stray-`##` validator case is shown **not reported** against the extracted pre-fix
        tree;
      - `backlog-manager validate` (the command that runs these validators; `cwf-manage
        validate` does not, and design confirms this) is clean on the corrected files.
- [ ] **AC12** (NFR2/NFR4): refusal and truncation messages carry a class and a path, and no
      heading text.

## Plan Review — requirements (round 1, superseded by round 2 below)

Plan revision reviewed: `3fec81dc580c164d7e10b02a153ba65c38ce07a5`
Run key: `3fec81dc580c-1789629331`

The first capture held each reviewer's post-hand-back acknowledgement, not its report, so all
five classified `error`. This is the capture-hook defect filed in BACKLOG. Each reviewer was
resumed to end on its full report, using the workaround recorded there, and the re-capture
classified as below. That workaround costs the round's age check:
`run-attribution: ledger-absent`.

### Security Review

Recorded state (round 1): findings

Summary: converging section extents can widen a review-state lens record past a #### subsection with no requirement forbidding a gate moving toward pass; reader's newly loaded module set is unpinned; hostile-PERL5LIB and disposition-tamper tests are too narrow

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/requirements/3fec81dc580c-1789629331/security.md`

### Best-Practice Review

Recorded state (round 1): findings

Summary: the tests for the two live fail-open defects (inserted heading above a disposition record, truncated Task Reference on write) are not required to fail before the fix, so they may not prove the defect was reproduced

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/requirements/3fec81dc580c-1789629331/best-practice.md`

### Improvements Review

Recorded state (round 1): findings

Summary: Remove NFR1/AC11, merge AC1 into the FR6 fixtures, replace AC3's caller-enumeration test with a one-off grep, reuse _task_reference_key_scan for FR5, ground or drop FR8's symlink clause, exclude S12/S13/S15 from the census, fold FR8/FR9 into FR10

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/requirements/3fec81dc580c-1789629331/improvements.md`

### Robustness Review

Recorded state (round 1): findings

Summary: heading grammar is undefined, so legitimate indent/tab diffs break the output-equivalence rule; fail-closed covers only the disposition record, leaving plan-review verdict/lens readers and the anchor read open to narrowing by an inserted heading; the truncation state and refusal shape are not closed-form testable

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/requirements/3fec81dc580c-1789629331/robustness.md`

### Misalignment Review

Recorded state (round 1): findings

Summary: a task risk labelled R6 reads as a standing requirement; security-review-classify is called a trust-boundary carve-out but has no census row, so FR2 does not cover its disposition

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/requirements/3fec81dc580c-1789629331/misalignment.md`

## Plan Review — requirements

Plan revision reviewed: `21cc3fb5341af9220af3055102c913af14ed15bc`
Run key: `21cc3fb5341a-1789631269`

Round 2 follows the owner's scope widening (FR12–FR14). The capture defect recurred five of five
and was recovered by resume (`run-attribution: ledger-absent`).

### Security Review

**State**: findings

Summary: an unbalanced code fence in one backlog or changelog entry hides every later entry from the parser and from the new stray-heading refusal, and no requirement rejects it before write

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/requirements/21cc3fb5341a-1789631269/security.md`

### Best-Practice Review

**State**: findings

Summary: the new backlog/changelog parser fix only requires its subtask test to fail on pre-fix code; the measured bug of a stray level-2 heading being absorbed into the previous entry, and the new validator error for it, need not be reproduced red first

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/requirements/21cc3fb5341a-1789631269/best-practice.md`

### Improvements Review

**State**: findings

Summary: backlog drift refusal can reuse the existing BACKLOG-000 pre-write structure check widened past the preamble; parser convergence and refusal should be one detection; demoting stray headings to ### turns 10 of them into metadata, #### avoids it

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/requirements/21cc3fb5341a-1789631269/improvements.md`

### Robustness Review

**State**: findings

Summary: re-levelling backlog headings to ### changes subsection/metadata sets and triggers blank-line canonicalisation, clashing with the content-preserving and no-reformat rules; a stray heading already on disk can be silently dropped by any rewrite; subtask numbers stored numerically make 275.10 collide with 275.1; parser/data commit ordering is unstated

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/requirements/21cc3fb5341a-1789631269/robustness.md`

### Misalignment Review

**State**: findings

Summary: changelog subtask numbers would be parsed and matched as floats (275.1 equals 275.10), breaking the string-based task-numbering abstraction; the new stray-heading refusal ignores the existing BACKLOG-000 structure rule and pre-write guard it would extend

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/plan-reviews/requirements/21cc3fb5341a-1789631269/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 275.3
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every FR and NFR verified in `g-testing-exec.md` (TC-1–TC-50, all PASS). NFR1 held at
1.26× / 1.22× against a ≤ 2.0 ceiling; NFR3's sweep found one residual hit, a comment.

## Lessons Learned
Writing the extent-narrowing requirement as a security requirement — a `window` or
`digest` line moved outside its section must read **unverified**, never pass — is what
made S7's guards testable. Stated as a refactor requirement it would have had no
failing case to write.
