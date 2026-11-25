# Plan-phase prompts for objectives and trade-offs - Design
**Task**: 312.1 (feature)

## Task Reference
- **Tracker ID**: internal-312.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.1-plan-phase-prompts-for-objectives-and-trade-offs
- **Template Version**: 2.2
- **Review Anchor**: c2d0c4451ed9becf9b39ab00437368fb09905ad7
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Place b- FR1–FR5's prompts: the wording goes in the four plan-phase docs, and each
template gets a slot and a one-line pointer.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### DD1 — Wording in the phase docs, slots in the templates
- **Decision**: each phase doc (`planning.md`, `requirements.md`, `design.md`,
  `implementation-planning.md` under `.cwf/docs/workflow/phases/`) gets one bold-led
  paragraph that holds that phase's prompt wording and links
  `.cwf/docs/conventions/standing-requirements.md`. Each pool template gets only a
  placeholder line or section, with an HTML comment naming the doc and paragraph.
- **Rationale**: b- NFR3 and NFR4. The phase docs are hash-recorded and the templates are
  not, and every plan skill already reads its phase doc at Step 5, so no skill changes.
- **Trade-offs**: Simple to maintain (one home per prompt) against Simple to use (the
  author follows a pointer to read the full ask), a small cost. Correct gains: the
  wording is integrity-checked.

### DD2 — a-: two lines in `## Goal`, no new section
- **Decision**: after `**Explicit request:**`, which stays untouched as the owner's
  verbatim record, the a- template gets:
  - `**Useful?** <the task: what having it costs, or the alternative>`, followed by one
    sub-bullet per Explicit request item, `- "<item, quoted>": <cost or alternative>`;
  - `**Existing code touched:** <paths or areas, or "none" and why>`;
  - an HTML comment above them, naming `planning.md` § "Objectives prompt" and the
    per-item sub-bullets, so the instruction survives once the placeholders are filled.
  This reads b- AC1's "beside its item" as directly under the list, one sub-bullet per
  item. The owner's text is not annotated.
  The `planning.md` paragraph ("**Objectives prompt**") says:
  - a bare "yes" is not an answer;
  - the task's own line is required even when the request is "none stated";
  - a deliverable judged not worth having goes to the owner, per the existing
    goal-ownership comment and § "Goal ownership" (pointed to, not restated);
  - the touched-code list is answered later, in c-, or in d- for chore and hotfix.
- **Rationale**: b- FR1, AC1, FR2 and NFR2. The answers sit beside the deliverables they
  judge.
- **Trade-offs**: two more lines to fill in each a- (Efficient, minor cost) buy the
  usefulness judgement before any requirement is written (Useful).

### DD3 — b-: a `## Trade-offs` section between the standing block and FR1
- **Decision**: the b- template gets `## Trade-offs` after the `## Standing Requirements`
  anchor section, with one placeholder line: "which standing requirements this task's
  requirements trade against which, roughly by how much; any task-specific weighting
  factors, with their reason". The `requirements.md` paragraph cites
  `standing-requirements.md` § "Applying the model" ("A task's own factors" bullet) as
  the rule for factors. The existing `requirements.md` sentence "Your task's own
  requirements go beneath it, starting at `FR1`" is amended to name `## Trade-offs` as
  the first section after the block, then the FRs.
- **Rationale**: b- FR3 and AC3. It is a sibling section, so the copier's section
  replacement and `plan-mechanical-check`'s `md_section` comparison of
  `## Standing Requirements` are untouched. No existing b- section fits: Functional
  Requirements is per-requirement, and Constraints is limits, not trades.
- **Trade-offs**: one new section in every b- (Simple, minor) against folding the
  statement into an FR preamble, which an author would skip (Useful).

### DD4 — c-: one `**Existing code**` entry under `## Key Decisions`
- **Decision**: the c- template's `## Key Decisions` gets a first entry:
  `### Existing code (from a-)` with one line, `- <each a- item>: stays | changes | goes — <trade-off>`.
  The `design.md` paragraph says that every a- item gets a line; that when a- named
  none, the list reads `- none: a- named none`; and that code found to be touched
  after a- is added with its own answer. It cites
  "Applying the model" for the "existing code is not exempt" and "security is not cut on
  usefulness alone" bullets. Beside the link, one clause says that a "goes" or weaken
  answer on a security control goes to the owner. The per-decision `**Trade-offs**:`
  line is unchanged.
- **Rationale**: b- FR2 and AC2. A list keyed by a-'s items makes an unanswered item
  visible. Folding the answer into each decision's Trade-offs line would not.
- **Trade-offs**: a second place in c- that names trade-offs (Simple, minor cost) against
  a- items going unanswered (Correct).

### DD5 — d-: a `## Trade-offs` section after `## Goal`
- **Decision**: the d- template gets `## Trade-offs` after `## Goal`, with:
  - `**Spends / buys**: <which standing requirements the change spends and buys>`
  - `**Expected size**: <n> production edit-lines over f-`
  - `**Existing code (from a-)**: <chore and hotfix only, which have no c-: each a- item: stays | changes | goes — trade-off; other types write "see c-">`
  The `implementation-planning.md` paragraph defines the size basis: added plus deleted
  production lines, as `security-review-changeset` counts them
  (`security-review.md` § "Counting basis and cap value"), over the whole f- phase from
  its review anchor. The value is one non-negative integer, or `unknown: <reason>`;
  312.4 may treat anything else as malformed. For the chore and hotfix line, the
  paragraph points to `design.md`'s paragraph (DD4) for how to answer, and restates
  none of its rules.
- **Rationale**: b- FR4, AC4 and FR2's d- route. All five types share one pool d-
  through symlinks, so the line names its own applicability instead of varying by type.
- **Trade-offs**: types with c- carry one "see c-" line (Efficient, negligible) against a
  per-type d- template, which would break the single pool (Simple, large cost).

### DD6 — Tests extend `t/template-copier-standing-requirements.t`
- **Decision**: new subtests in the same file:
  - **Feature task**: a- has `**Useful?**` and `**Existing code touched:**` in
    `## Goal`; b- has `## Trade-offs` (the standing block's byte-equality stays with the
    existing TC-A); c- has `### Existing code (from a-)`; d- has `## Trade-offs` with
    `**Expected size**`.
  - **Chore task** (`create_task(type => 'chore')`): no c-; d- has
    `**Existing code (from a-)**`.
  - **Pool templates a- to d- and the four phase docs**: none contains "3–30×",
    "orders of magnitude" or "always been done this way". Each phase doc links
    `standing-requirements.md` and carries its new paragraph's bold label:
    `**Objectives prompt**` (`planning.md`), `**Trade-off statement**`
    (`requirements.md`), `**Existing code**` (`design.md`) and `**Trade-offs and
    size**` (`implementation-planning.md`). The labels are slots, not wording; the
    link alone already passes for `requirements.md` and `design.md`. Each file is read with `must_read_text`, which dies on
    a missing file. As a positive control, the same reader and patterns find "3–30×"
    and "always been done this way" in `standing-requirements.md`.
  It checks for the slots and the citation, and never the prompt wording.
- **Rationale**: b- NFR3. It reuses the file's `create_task` and `section_of` helpers.
- **Trade-offs**: a reworded prompt that drops its question still passes (Correct, minor
  cost, caught at review) against pinning wording, which turns every edit into a test
  edit (Efficient).

### Existing code (from a-)
- Four phase docs: **change**. Each gains one paragraph; `requirements.md` also has its
  "beneath it, starting at `FR1`" sentence amended (DD3); and `planning.md` and
  `implementation-planning.md` gain the convention link they lack. `design.md`'s
  existing "Designs are ranked…" paragraph stays; the new paragraph follows it.
- Pool templates a-, b-, c-, d-: **change** (slots only). Their other placeholders are
  outside this task's goal, so they stay.
- `t/template-copier-standing-requirements.t`: **change** (DD6).
- Plan skills: **stay**. Step 5 already points at the phase doc.

## System Design
### Component Overview
- **Phase docs** (hashed): the prompt wording; one paragraph each.
- **Pool templates** (unhashed): slots and pointers.
- **template-copier-v2.1** (unchanged): copies templates and splices the standing block.
- **Test**: checks slots, citations and banned strings.

### Data Flow
1. `task-workflow create` copies the pool templates, with their slots, into a new task.
2. A plan skill reads its phase doc at Step 5, and the author fills the slot.
3. Plan reviewers read the filled slot as plan content (312.2 grades against it).
4. 312.4's exec step reads d-'s `**Expected size**`.

## Interface Design
### Data Models
The slot labels are the interface 312.4 and the test depend on:
- a-: `**Useful?**`, `**Existing code touched:**` (in `## Goal`)
- b-: `## Trade-offs`
- c-: `### Existing code (from a-)`
- d-: `## Trade-offs` → `**Spends / buys**`, `**Expected size**`, `**Existing code (from a-)**`

## Constraints
- New tasks only; no migration (b- Constraints).
- `## Standing Requirements` must stay a separate section with its anchor comment.
- The four phase docs are re-recorded in `script-hashes.json` in the f- commit.

## Decomposition Check
- [x] **Time**: >1 week? No.
- [x] **People**: >2? No.
- [x] **Complexity**: 3+ concerns? No — one concern across four phases.
- [x] **Risk**: high-risk components? No.
- [x] **Independence**: separable? Per phase, but one test and one pattern; no split.

## Validation
- [ ] Design review completed (Step 8)

## Review: design

Run key: `e4336c611c87-1795563292`

### Improvements Review

**State**: no findings

Summary: both earlier redundancies are removed (the d- phase doc now links the design doc's existing-code rules, and the repeated byte-equality assertion is dropped); wording lives once in hashed phase docs with slots in templates, reusing the c- trade-off line, the single d- template and the existing test

### Misalignment Review

**State**: no findings

Summary: design reuses the hash-checked phase docs, the single template pool, the existing edit-line counting basis and the existing test's helpers; every cited section and sentence exists, and no new check duplicates an existing one

### Robustness Review

**State**: findings

Summary: the planned test's check that each phase doc links the standing-requirements convention already passes for the requirements and design docs, so it cannot detect a missing new prompt paragraph there; assert each paragraph's bold label too

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.1-feature-plan-phase-prompts-for-objectives-and-trade-offs/plan-reviews/design/e4336c611c87-1795563292/robustness.md`

### Security Review

**State**: no findings

Summary: removing or weakening a security control still goes to the owner, now through a pointer to the one hash-checked design-phase paragraph rather than a copy; prompt wording stays in hash-recorded phase docs, templates gain only slots, the expected-size value has a strict format; no new attack surface

### Best-Practice Review

**State**: no findings

Summary: the banned-string test now scans the pool templates and phase docs with a reader that fails on a missing file and has a positive control; prompt wording has one hash-checked home in the phase docs and the templates get only slots; consistent with the Perl testing and requirements sources

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
