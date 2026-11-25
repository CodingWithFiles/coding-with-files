# Plan-phase prompts for objectives and trade-offs - Implementation Execution
**Task**: 312.1 (feature)

## Task Reference
- **Tracker ID**: internal-312.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.1-plan-phase-prompts-for-objectives-and-trade-offs
- **Template Version**: 2.2
- **Review Anchor**: 34bb5104e7d390af247797e9254810513e5b6036
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Tests first (red)
- **Planned**: add TC-O, TC-P and TC-Q, raise `plan tests` from 14 to 17, and watch them
  fail.
- **Actual**: added the three subtests to `t/template-copier-standing-requirements.t`.
  TC-O and TC-P failed, and so did TC-Q (labels, plus the links for `planning.md` and
  `implementation-planning.md`); the other 14 passed.
- **Deviations**: none.

### Step 2: Templates
- **Actual**: added the four slots, each with a pointer comment naming its doc and
  paragraph label. The a- Explicit request line is unchanged.
- **Deviations**: none.

### Step 3: Phase docs
- **Actual**: added the four paragraphs and amended `requirements.md`'s "starting at
  `FR1`" sentence.
- **Deviations**: the first draft cited `security-review.md §` and
  `standing-requirements.md §` by bare filename. `cwf-manage validate` reported
  `SECTION_REFS - 2 citation(s) … does not resolve` (none before the edit, checked with
  a stash), so they now use full paths. "Counting basis and cap value" is a bold
  paragraph, not a heading, so it is cited as a paragraph without `§`.

### Step 4: Hashes and green
- **Actual**: re-recorded the four phase-doc `sha256` entries with `sha256sum` and an
  Edit, twice: the second time after the citation fix. Editing had left the four docs
  at 0600 against a recorded 0400; `fix-security` repaired the 4 files ("validate: OK").
  `prove t/template-copier-standing-requirements.t`: PASS, 17/17. `prove -rQ t/`:
  see g-.
- **Remaining violation**: `cwf-manage validate` still reports one consistency
  violation. 312.4's `**Branch**` field doesn't match the checked-out branch, because
  312.4 is a sibling subtask that hasn't been started. It is not caused by this task.

### Size
- **Measured** (`git diff --numstat -- .cwf/`, uncommitted): 63 production edit-lines,
  against d-'s expected 60. Phase docs 36, templates 19, `script-hashes.json` 8.

### Fix round (review round 1 findings)
- The two citations of "Applying the model" (in `requirements.md` and `design.md`) are
  now markdown links, as the cross-doc convention asks; that drops SectionRefs checking
  for those two (misalignment-1).
- The four template pointer comments now backtick their filenames (misalignment-2).
- The d- `**Expected size**` slot is now `<n | unknown: reason>`, with the unit moved
  into the comment, and `implementation-planning.md` adds "and nothing else in the
  value" (best-practice-1, robustness-1).
- Re-hashed three docs and clamped their permissions with `fix-security`. TC suite
  PASS. Size is still 63 edit-lines.

### Fix round (review round 2 findings)
- The d- template comment is a pointer only again, without the unit copy that round 1
  added (improvements-1).
- The b- and c- comments get back the space after the comma that the round-1 backtick
  edit dropped (misalignment-1).
- Templates only, so no hash change. Template test PASS.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (verified in g-)
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (none deferred)

## Review: implementation-exec

Run key: `f5a90f666a0c-1795564620`

### Security Review

**State**: no findings

Summary: fix round only restores comma spacing in two template comments and shortens a third to a bare pointer; the pool templates are not hash-recorded, so skipping a hash refresh is correct, and no executable or instruction-bearing surface changed

### Best-Practice Review

**State**: no findings

Summary: the implementation-plan template comment now only points to the phase doc, which still defines the size unit, so the duplicate is gone with nothing lost; the other two template comments get back the comma spacing used across the template pool

### Improvements Review

**State**: no findings

Summary: the round-2 fix removed the repeated expected-size unit from the implementation-plan template comment, and all four template pointer comments now share one form; the round adds no new code, files or hash changes

### Robustness Review

**State**: no findings

Summary: the template comments are pointer-only and formatting edits; the unit definition still lives once in the phase doc, the expected-size slot shows both allowed forms, and no test or parser reads the changed comment text

### Misalignment Review

**State**: no findings

Summary: the space after the comma is restored in the b- and c- template pointers and the d- pointer no longer restates the size unit, so all pool pointers now share one form and the unit is defined only in the phase doc

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Four slots, four paragraphs, four hash entries and three subtests, at 63 production
edit-lines against an expected 60.

## Lessons Learned
*To be captured during retrospective*
