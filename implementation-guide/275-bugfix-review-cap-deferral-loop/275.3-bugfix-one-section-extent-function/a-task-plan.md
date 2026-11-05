# One section-extent function - Plan
**Task**: 275.3 (bugfix)

## Task Reference
- **Task ID**: internal-275.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.3-one-section-extent-function
- **Baseline Commit**: f0d513aab6897ef4e5fdf31d7fe98ffb41c3c02f
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

<!-- The Branch field as generated read `bugfix/275.3-One section-extent function`, the raw
     description rather than the slug. This is the TemplateCopier subtask-slug defect already
     filed in BACKLOG, now reproduced on a third subtask. Corrected here. -->

## Goal
Converge every reader that locates a markdown section's extent on one level-aware,
fence-aware answer, without opening a tampering or silent-failure hole at any boundary that
reads through it.

**Why (intent):** this is the half of parent Task 275's remaining plan that 275.2 handed on
(OD-C). Several separate implementations answer "where does this section end?".
- `CWF::MarkdownParser::section_bounds` hardcodes `/^## /`.
- `cwf-markdown-reader` has its own level-aware scan.
- Three structural-map parsers are fence-**unaware**: `ContextInheritance::Core.pm`,
  `context-inheritance-v2.0` and `context-inheritance-v2.1`. Their heading lines are copied
  verbatim into context handed to a model.
- Three streaming Template-Version reads are also fence-unaware: `WorkflowFiles.pm:502`,
  `TaskPath.pm:624` and `migrate-v2.1-file-order:89`.

So the same document can have different section extents depending on which reader asks.
One of the consumers is the review-anchor read, which the parent design names the widest
silently-failing surface in the codebase.

**Explicit request:** the parent plan's **S4**, `## Step 4 (S4): One section-extent function`
(`../d-implementation-plan.md:353-484`), design **D14** (`../c-design-plan.md:663-758`). It
carries three items handed on by 275.2:
- **OD-A** (decided, not reopened): no new `section_extent` entry point is built.
  `CWF::MarkdownParser` already owns section handling (`section_bounds`, `has_section`,
  `find_field_line`, `fence_map`), and a third entry point converges nothing.
- **The truncation-signal point**: the sites that write `## Task Reference` need a
  **truncation** signal, not a refusal. The anchor read
  (`find_field_line` → `find_field_line_lines`) today collapses "field absent" and "extent
  truncated or undecidable" into one `undef`. After the narrowing, a writer that reads that
  as "no anchor yet" can write a second anchor.
- **The `RealBin`/`Bin` question**: whether the `FindBin` idiom divergence across the helper
  fleet is swept here or filed.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Scope widened by owner decision (2026-09-17, after the first planning pass)

The first pass through `a-`–`e-` was committed (`e34c03ee`–`151cb8c8`). Two owner decisions
followed and widened the scope:

- **OD-6 — settled wide.** The owner asked "in this task we're removing all these hand rolled
  section handlers with the single … implementation, right?". Every scanner that answers "where
  does this section end?" converges, including the three `TaskState.pm` scanners D14 did not
  name. The recorded exceptions stay:
  - the lens sub-record terminator;
  - `read_verdicts`, a trust-boundary carve-out.
- **`CWF::Backlog` is folded in** ("fold it into this task"). Measured: its entry parser ends
  an entry only at the next *entry* heading. Any other level-1/2 heading is absorbed into the
  previous entry's body, although every other reader (the reader, the structural map, GitHub's
  outline) treats it as a sibling. The owner asked what benefit that brought; the answer was
  none. It is leniency that hides mis-levelled headings. A fence-aware count found:
  - **60** such headings in `BACKLOG.md`;
  - **41** in `CHANGELOG.md`.

  Three deliverables follow:
  1. **The data is corrected**: each mis-levelled heading, and the headings beneath it, is
     demoted so the file's structure matches what it means.
  2. **`CWF::Backlog` converges onto the one extent rule**: an entry ends at the next
     same-or-higher heading.
  3. **Validation refuses** a non-entry level-1/2 heading inside an entry file, so the drift
     cannot return silently.
- **Forced by the above**: the CHANGELOG entry pattern `^## Task (\d+):` has no dot, so
  `## Task 275.1:` and `## Task 275.2:` are not entries today (probed: they parse as intro,
  filed as BACKLOG `ac31ad00`). Under deliverable 3 they would be refused as stray headings, so
  the dotted-number fix lands here too. The BACKLOG entry is closed by this task.

## Success Criteria
- [ ] Every reader that locates a markdown section's extent returns the same bounds for the
      same document. This includes documents with heading-like lines inside fenced blocks, and
      documents with sections nested below level 2. A start line that is not a heading is
      **refused**, not given a defaulted extent.
- [ ] A disposition record whose `window` or `digest` line falls outside its located extent
      reads **unverified** and **not discharged**. Narrowing an extent never turns a tampering
      refusal into a pass.
- [ ] A writer of the task-reference block can tell "field absent" from "extent truncated or
      undecidable", and never writes a second anchor on the second.
- [ ] Heading-extent behaviour is checked against an oracle that does not share the
      implementation under test. A self-consistent change to that implementation cannot pass
      unnoticed.
- [ ] Every existing consumer's output is **shown** unchanged on today's documents, including
      the model-facing structural map (byte-identical). Where behaviour changes by design, the
      change is asserted by a test and not just assumed.
- [ ] `BACKLOG.md` and `CHANGELOG.md` have the structure their content means. Every entry
      holds exactly the text it held before the correction, and no entry gains or loses a line
      of body. The entry and changelog tooling reads them by the same extent rule as every
      other reader, subtask entries included.
- [ ] A backlog or changelog file that reintroduces a non-entry level-1/2 heading inside the
      entry list is reported as invalid, by the validator and by the tool that adds entries.

## Original Estimate
**Effort**: 3 days (was 2; +1 for the Backlog convergence, the data correction and validation)
**Complexity**: High
**Dependencies**: Task 275.1 (`be711925`, landed: the absent-digest change D14 must follow);
Task 275.2 (`f0d513aa`, landed; shares no code with this task).

## Major Milestones
1. **Oracle first**: the reader's current heading-scan output is frozen as committed fixtures
   **before** any parser code moves. The fixtures include frontmatter, non-breaking-space
   and fenced-heading cases.
2. **One extent rule in the library**: level derived from the matched start line, non-heading
   starts refused, fence-aware, and existing consumers pinned.
3. **Integrity and write boundaries fail closed**: an out-of-extent `digest`/`window` reads
   unverified; the task-reference writers act on truncation and never on a bare `undef`.
4. **Every reader converged**: `cwf-markdown-reader`, the three structural-map parsers and
   the three Template-Version reads. The structural map is shown byte-identical.
5. **Backlog and changelog on the one rule**: the data is corrected with every entry's content
   shown unchanged, the parser is converged, subtask entries are recognised, and the drift is
   refused by validation.
6. **Records and gates**: the single-home records (reader reference roster, `section_bounds`
   POD, module block comment, the reader's self-containment header) are corrected in the same
   commit as the behaviour. Manifest refreshed there, suite green, `validate` OK.

## Risk Assessment
### High Priority Risks
- **R1 — The narrowing opens a tampering hole at the boundary Task 275 exists to close.** For
  a `##` section, the level-aware rule only ever narrows. One `# x` line inserted above a
  disposition record's fenced `window`/`digest` block puts the digest outside the located
  extent.
  - **Mitigation**: fail-closed is a success criterion, tested directly with the
    inserted-heading case. The absent-digest dependency (275.1) has landed.
- **R2 — A second anchor gets written because truncation reads as absence.** This is the
  write-path counterpart of R1, and it is silent: a corrupted anchor widens the next changeset
  and can push it over the cap, which is the loop Task 275 exists to close.
  - **Mitigation**: its own success criterion (SC3). The signal lands in or before the
    commit that narrows the extent, never after. 275.2's first implementation-plan review
    found exactly that ordering defect.
- **R3 — The only independent oracle is voided by the convergence.** `t/markdownparser.t`
  TC-3 checks the module against `cwf-markdown-reader` by subprocess. Once the reader calls
  the module, that check compares the implementation with itself.
  - **Mitigation**: the oracle is **replaced, not retired** (D14, owner decision). Retiring
    it is not an available branch. The fixtures are captured before `parse_headings` is
    deleted, or the oracle is generated by the code it checks.

### Medium Priority Risks
- **R4 — The plan's own interface record contradicts itself.** Parent `d-` S4 says both
  "`$fence` stays REQUIRED on `section_bounds`" and "`$fence` becomes optional". Only the
  first keeps the by-construction guarantee recorded in `cwf-markdown-reader.md`.
  - **Mitigation**: settled as an explicit design decision (OD-1). Neither bullet is inherited
    silently.
- **R5 — A retired property is being relied on.** `cwf-markdown-reader` is the one helper
  documented as working outside a CwF-configured session, and it is the helper reviewer
  subagents may run on untrusted content.
  - **Mitigation**: its library path is resolved relative to the script, never from cwd or
    `PERL5LIB`. The self-containment claim is replaced at the line in the same commit.
- **R6 — This task's own changeset breaches the review cap.** A module, seven readers,
  several tests, docs and the manifest is the same shape that halted the parent.
  - **Mitigation**: checkpoint commits advance the anchor, and the exec window is re-measured
    after each step. If it still presses the cap, decomposing is raised with the owner.
- **R7 — The data correction silently moves content between entries.** A demotion that stops
  at the wrong heading, or a parser change that lands before the data is corrected, can shift
  body text into the wrong entry in two files every other tool reads. The damage would be
  silent: the files still parse.
  - **Mitigation**: the correction is shown content-preserving by comparison, not by
    inspection. Each entry's text under the old parser is compared with the same entry under
    the new parser on the corrected file, and they must be equal apart from the demoted `#`
    prefixes. The data correction lands before, or in the same commit as, the parser change.
- **R8 — Validation of the drift blocks legitimate writes.** A rule refusing non-entry
  level-1/2 headings could reject the files' own introductory sections, or an entry whose body
  quotes a heading inside a fence.
  - **Mitigation**: the rule is fence-aware and applies only after the first entry heading; the
    intro keeps its level-1/2 sections. Both cases are tested.

## Dependencies
- Task 275.1 (`be711925`), landed. The ordering constraint is satisfied: the absent-digest
  change comes before the narrowing.
- Task 275.2 (`f0d513aa`), landed. No code dependency.
- No external dependencies. Perl core only.

## Constraints
- Perl core modules only; POSIX only; `use utf8;` in every Perl file under `.cwf/`.
- Every hash-registered file touched is re-hashed **in the same commit**, never later.
- **The line model stays pinned, not converged** (D14). The module contracts for
  `readline`/`split /^/`, and the reader splits on `/\r\n|\n|\r/a`. The lone-CR divergence is
  recorded as pinned and declared out of scope in the test file.
- **No frontmatter concept is imported into the module.** It would change five existing
  consumers, including the anchor read. The reader keeps its own frontmatter boundary.
- **`ContextInheritance::Core.pm` is converged and not deleted in this task.** A deletion
  argument needs `.cwf/docs/dead-code-audit.md` §§ 2–4, and that audit records
  `context-inheritance-v2.0` as a case where a library-only grep missed a live caller.
- Forward-only; single-developer tooling on linear git.

## Open Decisions
- **OD-1**: does `section_bounds` keep a **required** `$fence` argument, or is `$fence`
  optional? Parent `d-` S4 records both. Required keeps the recorded by-construction
  guarantee; optional saves the reader one call.
- **OD-2**: which signal lets a task-reference writer tell truncation from absence? Is it
  derived from the heading list at the write site, or returned by the field read? The first
  keeps `find_field_line`'s contract; the second changes a contract with the widest consumer
  set.
- **OD-3**: does "same bounds from every reader" hold for the three Template-Version reads by
  converging them onto `find_field_line` (parent `d-` Correction 2)? Or do they need the
  extent function? Correction 2 was measured at 275's `d-`; requirements confirm it still
  holds rather than inheriting it.
- **OD-4**: is the `RealBin`/`Bin` divergence swept across the helper fleet here, or is it
  recorded and filed? Measured today: 54 files under `.cwf/` use `FindBin::Bin` and none uses
  `RealBin`. So this is a question about the idiom this task adds, not a fleet divergence.
  Requirements confirm which idiom the reader's security argument (R5) actually needs.
- **OD-5 (owner, carried)**: does `max-lines: 2000` stand as standing policy? It was
  inherited from 275.1 and does not block this task, but R6 depends on it.
- **OD-6 — settled wide by the owner** (see "Scope widened").
- **OD-7**: how far does a demotion reach? Candidates: only the stray heading, or the stray
  heading and every heading beneath it down to the next entry heading. The measured files
  decide this. A mis-levelled `## Scope` with `###` children under it needs its children demoted
  too, or they become its siblings.
- **OD-8**: where does the drift refusal live? In the existing `validate_backlog_tree` /
  `validate_changelog_tree` error codes, in the add-entry path, or both? And is it an error or a
  warning under the validators' existing severity scheme?
- **OD-9**: which tool performs the data correction? A committed migration script run once, or a
  one-off scratch script with its before/after comparison recorded in `f-`? The correction
  touches two tracked files once and never again.

Not reopened: OD-A (above); "the oracle is replaced, not retired" (D14); `section_bounds`
keeps its name, `@EXPORT_OK` membership, argument order and return shape (parent `d-` S4).

## Decomposition Check
- [ ] **Time**: >1 week? No, 3 days.
- [ ] **People**: >2? No.
- [x] **Complexity**: 3+ distinct concerns? Borderline, now yes. There are three: the extent
      rule and its readers, the gate boundaries that read through it, and the backlog/changelog
      data plus parser plus validation. The third was folded in by owner decision rather than
      split to 275.4, when both were offered.
- [x] **Risk**: high-risk components needing isolation? Yes. R1 and R2 sit at integrity and
      silent-failure boundaries. Isolation comes from ordering inside the task: oracle before
      convergence, signal before narrowing.
- [ ] **Independence**: separable? Only superficially. The structural-map parsers could move
      alone, but every site must share one rule, and splitting would put two differing rules
      in the tree between tasks.

**Assessment**: two signals fire (Risk and Complexity), which normally recommends a split. The
owner was offered 275.4 and chose to fold the work in, so it is not re-raised here. The
concerns are ordered in-task, with the Backlog work as its own exec steps after the extent rule
exists. R6 remains the trigger for reopening this question if the exec window presses the cap.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 275.3
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All seven success criteria met in 1 day against a 3-day estimate. The scope widened
once (OD-6) and a–e were re-run rather than amended. OD-1, OD-2, OD-3, OD-7, OD-8 and
OD-9 were settled in the phases that owned them; OD-4 closed on measurement (no
`RealBin` divergence exists to sweep); **OD-5 remains open for the owner**.

## Lessons Learned
Costing the artefact rather than the task is what moved the estimate: three days
assumed a committed migration tool for the BACKLOG/CHANGELOG correction, and OD-9
resolved to a one-off script that leaves nothing to maintain. Re-running the planning
phases after a widening is cheaper than patching them, and the duplicate phase commits
are a fair price for a requirement set that covers the delivered work.
