# Plan-phase prompts for objectives and trade-offs - Testing Plan
**Task**: 312.1 (feature)

## Task Reference
- **Tracker ID**: internal-312.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.1-plan-phase-prompts-for-objectives-and-trade-offs
- **Template Version**: 2.2
- **Review Anchor**: 34bb5104e7d390af247797e9254810513e5b6036

## Goal
Show that b- AC1–AC6 hold: new feature and chore tasks carry the slots, the four phase
docs carry their paragraphs and cite the convention without copying it, and nothing
that already passes regresses.

## Test Strategy
### Test Levels
- **Integration (automated)**: `t/template-copier-standing-requirements.t`, run through
  the production copier against a synthetic repo, as the file already does (d- Step 1).
- **Regression**: `prove -rQ t/`.
- **System (one-off, g-)**: NFR5's `plan-mechanical-check` on a b- created in a clone,
  plus `cwf-manage validate`.
- **Inspection (g-)**: reading the four paragraphs against the b- ACs' content rules,
  which a test cannot pin without pinning wording (NFR3).

### Test Coverage Targets
- Every b- AC maps to at least one TC below.
- 100% of the existing suite passes; no test is disabled or loosened.

## Test Cases
### Functional Test Cases
- **TC-1 (AC1, AC2 a- half; automated TC-O)**: a new feature task's a- has its slots.
  - **Given**: the new pool a- template.
  - **When**: `create_task(type => 'feature')`.
  - **Then**: a-'s `## Goal` matches `**Useful?**`, a quoted sub-bullet placeholder and
    `**Existing code touched:**`. The `**Explicit request:**` line is unchanged from
    the pre-task template.
- **TC-2 (AC3; automated TC-O)**: b- has `## Trade-offs` outside the standing block.
  - **Given**: the same task.
  - **Then**: `## Trade-offs` matches its pointer text (with `like`). TC-A still
    passes, so the standing block stays byte-equal.
- **TC-3 (AC2 c- route; automated TC-O)**: c-'s `## Key Decisions` contains
  `### Existing code (from a-)`.
- **TC-4 (AC4; automated TC-O)**: d-'s `## Trade-offs` matches `**Spends / buys**` and
  `**Expected size**`.
- **TC-5 (AC2 d- route; automated TC-P)**: a chore task gets the touched-code answer in
  d-.
  - **When**: `create_task(type => 'chore')`.
  - **Then**: no `c-design-plan.md` is created, and d-'s `## Trade-offs` matches
    `**Existing code (from a-)**`.
- **TC-6 (AC5; automated TC-Q)**: one source for the model.
  - **Given**: the live pool a- to d- templates and the four phase docs.
  - **Then**:
    - none contains `3–30×`, `orders of magnitude` or `always been done this way`;
    - each phase doc contains `standing-requirements.md` and its bold label;
    - positive control: `standing-requirements.md` contains `3–30×` and
      `always been done this way`, using the same reader.
- **TC-7 (AC1, AC2, AC4 content; inspection)**: read each paragraph and confirm:
  - **`planning.md`**: a bare "yes" is not an answer; the line is required even for
    "none stated"; a deliverable judged not worth having goes to the owner; it points
    to § "Goal ownership" without restating it.
  - **`design.md`**: it gives the stays/changes/goes form with a trade-off, the
    `- none: a- named none` form and the found-later rule. It cites "Applying the
    model", and says a "goes" or weaken answer on a security control goes to the owner.
  - **`implementation-planning.md`**: it names the edit-line basis and the whole-f-
    window. The value format is an integer or `unknown: <reason>`. For chore and hotfix
    it points to `design.md`.
  - **`requirements.md`**: line 18 names `## Trade-offs` before `FR1`, and the
    factors bullet is cited.
  - **Every paragraph**: no wording copied from the convention.

### Non-Functional Test Cases
- **TC-8 (NFR5 / AC6, mechanical check)**: clone the committed branch into the scratch
  dir, create a feature task there with `task-workflow create`, and run
  `plan-mechanical-check --task-num=<n> --plan-type=requirements` from the clone. It
  reports 0 findings. Done from a scratch script, because `git clone` into scratch
  leaves the working repo untouched.
- **TC-9 (NFR4 / AC6, integrity)**: `cwf-manage validate` reports no violation in any
  file this task changes. The four phase-doc `sha256` entries match `sha256sum`.
- **TC-10 (NFR5 / AC6, regression)**: `prove -rQ t/` passes.
- **TC-11 (NFR1)**: not applicable, since no helper changes. Confirm with
  `git diff --stat` over f- that no file under `.cwf/scripts/` or `.cwf/lib/` changed.
- **Size record (312.4 input, not a pass/fail)**: note f-'s measured production
  edit-lines beside d-'s expected 60 in g-.

## Test Environment
### Setup Requirements
- Perl core and `git`, as the existing test already needs.
- The TC-8 clone lives under `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-312.1/`.

### Automation
- `prove -rQ t/` runs in the background during g-; the other checks run alongside it.

## Validation Criteria
- [ ] TC-1 to TC-10 pass; TC-11 confirmed.
- [ ] No existing test was changed except to raise `plan tests` from 14 to 17.
- [ ] Measured f- size recorded beside the expected size.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
