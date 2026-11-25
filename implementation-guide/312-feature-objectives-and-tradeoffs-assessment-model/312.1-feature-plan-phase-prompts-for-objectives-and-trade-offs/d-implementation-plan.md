# Plan-phase prompts for objectives and trade-offs - Implementation Plan
**Task**: 312.1 (feature)

## Task Reference
- **Tracker ID**: internal-312.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.1-plan-phase-prompts-for-objectives-and-trade-offs
- **Template Version**: 2.2
- **Review Anchor**: 827919ce53816023255c6dab8fa4a362d4d2a1a1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Add c- DD1–DD6: one paragraph in each of the four plan-phase docs, a slot in each of the
a- to d- pool templates, and three subtests in `t/template-copier-standing-requirements.t`.

## Trade-offs
This task predates its own d- slot, so the section is added here by hand, as a first use.
- **Spends / buys**: spends a little Simple-to-use (four more slots to fill in each new
  task) and buys Useful (the author judges the plan before review) and Correct (312.4
  gets a size to check).
- **Expected size**: 60 production edit-lines over f-. That covers the four phase docs
  (~30), the four templates (~18) and four `script-hashes.json` entries (8). `t/**` is
  excluded from the count by `security.review.exclude-paths.cap`.
- **Existing code (from a-)**: see c-.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/docs/workflow/phases/planning.md`: a `**Objectives prompt**` paragraph after
  § "Goal ownership" (DD2).
- `.cwf/docs/workflow/phases/requirements.md`:
  - Amend line 18 to read "Your task's own requirements go beneath it: first
    `## Trade-offs`, then `FR1` onward."
  - Add a `**Trade-off statement**` Focus-on bullet after the standing-requirements
    bullet (DD3).
- `.cwf/docs/workflow/phases/design.md`: an `**Existing code**` paragraph after the
  "Designs are ranked…" paragraph (DD4).
- `.cwf/docs/workflow/phases/implementation-planning.md`: a `**Trade-offs and size**`
  paragraph before Key Questions (DD5).
- `.cwf/templates/pool/a-task-plan.md.template`: after `**Explicit request:**`, a pointer
  comment, then `**Useful?**` with one quoted sub-bullet placeholder, then
  `**Existing code touched:**` (DD2).
- `.cwf/templates/pool/b-requirements-plan.md.template`: `## Trade-offs`, with a pointer
  comment and one placeholder line, between `## Standing Requirements` and
  `## Functional Requirements` (DD3).
- `.cwf/templates/pool/c-design-plan.md.template`: `### Existing code (from a-)` as the
  first entry under `## Key Decisions`, with a pointer comment and one placeholder
  bullet (DD4).
- `.cwf/templates/pool/d-implementation-plan.md.template`: `## Trade-offs` after
  `## Goal`, with a pointer comment and three bullets: `**Spends / buys**`,
  `**Expected size**` and `**Existing code (from a-)**` (DD5).

### Supporting Changes
- `.cwf/security/script-hashes.json`: refresh the `sha256` of the four phase docs, using
  `sha256sum` and an Edit per `hash-updates.md` § "How".
- `t/template-copier-standing-requirements.t`: add three subtests and raise `plan tests`
  from 14 to 17 (DD6).

## Implementation Steps
### Step 1: Tests first (red)
- [ ] **TC-O (feature slots).** Create a feature task with `create_task`. Then check:
  - a-'s `## Goal` (`section_of`) matches `**Useful?**` and `**Existing code touched:**`;
  - b-'s `## Trade-offs` section matches its pointer comment's `requirements.md` text
    (a `like`, not `defined`: `section_of` returns `''` for a missing heading);
  - c-'s `## Key Decisions` contains `### Existing code (from a-)`;
  - d-'s `## Trade-offs` matches `**Expected size**`.
- [ ] **TC-P (chore).** Run `create_task(type => 'chore')`. Check that no `c-design-plan.md`
  exists, and that d-'s `## Trade-offs` matches `**Existing code (from a-)**`.
- [ ] **TC-Q (one source; live repo, not the synthetic copy).** Read with
  `CWFTest::Fixtures::must_read_text`:
  - the four pool templates and four phase docs each match none of `3–30×`,
    `orders of magnitude` or `always been done this way`;
  - each phase doc matches `standing-requirements.md` and its bold label;
  - the positive control: `standing-requirements.md` matches `3–30×` and
    `always been done this way` with the same reader and patterns.
- [ ] Run `prove t/template-copier-standing-requirements.t`. These fail:
  - TC-O and TC-P;
  - TC-Q's label checks;
  - TC-Q's link checks for `planning.md` and `implementation-planning.md`, which
    don't cite the convention yet.

  Everything else passes.

### Step 2: Templates
- [ ] Add the four template slots listed under Primary Changes. Each pointer comment
  names the phase doc and the paragraph label. The Explicit request line stays as it
  is.

### Step 3: Phase docs
- [ ] Add the four paragraphs. Each one cites `standing-requirements.md` by path and
  copies none of its weighting sentence or its "Applying the model" bullets.
- [ ] `implementation-planning.md` defines the size basis (edit-lines as
  `security-review-changeset` counts them, `security-review.md` § "Counting basis and
  cap value", over the whole f- phase from its review anchor). It also defines the
  value format: one non-negative integer, or `unknown: <reason>`. For chore and
  hotfix it points to `design.md`'s `**Existing code**` paragraph, and otherwise
  says "see c-".
- [ ] `design.md` covers:
  - every a- item gets a line;
  - when a- named none, the list reads `- none: a- named none`;
  - code found after a- is added with its own answer;
  - the "Applying the model" bullets are cited, and a "goes" or weaken answer on a
    security control goes to the owner.
- [ ] `planning.md` covers:
  - a bare "yes" is not an answer;
  - the task's own line is required even for "none stated";
  - one quoted sub-bullet per item;
  - a deliverable judged not worth having goes to the owner, per § "Goal ownership";
  - the touched code is answered in c-, or in d- for chore and hotfix.

### Step 4: Hashes and green
- [ ] Refresh the four `sha256` entries and run `cwf-manage validate`. If it reports
  permission drift, run `fix-security`.
- [ ] Run `prove t/template-copier-standing-requirements.t`, then `prove -rQ t/`.
- [ ] Create a feature task in a scratch repo and run
  `plan-mechanical-check --plan-type=requirements` on its b- (NFR5). How this is run
  is e-'s to fix.

## Code Changes
### Before (`a-task-plan.md.template`)
```markdown
**Explicit request:** <deliverables the user named, verbatim; "none stated" if none>
```

### After
```markdown
**Explicit request:** <deliverables the user named, verbatim; "none stated" if none>
<!-- Useful? and Existing code touched: see planning.md, "Objectives prompt".
     Leave the Explicit request line as written; answer each item below it. -->
**Useful?** <the task: what having it costs, or the alternative>
- "<Explicit request item, quoted>": <cost or alternative>
**Existing code touched:** <paths or areas, or "none" and why>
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

## Review: implementation

Run key: `0a618285048b-1795563701`

### Improvements Review

**State**: no findings

Summary: this round's changes are only the robustness fixes and add no parts; the scratch-repo plan-mechanical-check step covers path and symbol checks that the existing TC-A does not, and the plan reuses the existing test helpers, hash convention, counting basis and single d- template

### Misalignment Review

**State**: no findings

Summary: plan extends the existing template test and its helpers, adds slots only to the shared template pool, refreshes hashes for just the four recorded phase docs per the hash-update convention, and cites the standing requirements rather than copying them

### Robustness Review

**State**: no findings

Summary: both earlier robustness fixes are in place: the requirements trade-offs check now fails when the section is missing, and the predicted failing tests now include the two link checks; the test reads decoded text and fails loudly on a missing file

### Security Review

**State**: no findings

Summary: the latest edits only tighten two test assertions; the four hash-listed phase docs are the only hashed files touched and are refreshed by sha256sum plus a manual edit, with no auto-fix; templates get placeholder slots only; no new attack surface

### Best-Practice Review

**State**: no findings

Summary: the plan writes failing tests first, with the full list of expected failures, a negative chore case, a positive control and a check that a missing section cannot pass; it follows the existing test suite's conventions and keeps prompt wording in one hash-checked doc per phase

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
