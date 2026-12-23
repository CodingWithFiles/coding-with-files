# Weigh each requirement before review - Implementation Plan
**Task**: 336 (feature)

## Task Reference
- **Tracker ID**: internal-336
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/336-weigh-each-requirement-before-review
- **Template Version**: 2.2

## Goal
Put the weighing rule, the owner's stop and the corner-case answer in place, in the wording below.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends a little Efficient (one owner stop and a line or two per requirement)
  and buys Useful (fewer requirements nobody needs) and Simple (stale and repeated text goes)
- **Expected size**: 70
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/docs/workflow/phases/requirements.md` - the "Simplicity" bullet is replaced (text A); the
  "Key Questions" go
- `.cwf/templates/pool/b-requirements-plan.md.template` - the "Dropped" line under FR1, and a
  comment pointing at the rule (text B)
- `.claude/skills/cwf-requirements-plan/SKILL.md` - Step 7a (text C); second gotcha and key-questions
  line go; first gotcha, Step 8a and one success criterion reworded (text E)
- `.cwf/docs/skills/plan-review.md` - question 5 and one example answer line (text D)
- `.claude/skills/cwf-design-plan/SKILL.md` - second gotcha goes; first gotcha and Step 8a reworded
  (text E)
- `.claude/skills/cwf-implementation-plan/SKILL.md` - the same as the design skill
- `.claude/skills/cwf-implementation-exec/SKILL.md` - Step 8c's link moves (text E)
- `.claude/skills/cwf-testing-exec/SKILL.md` - Step 8c's link moves (text E)

### Supporting Changes
- `.cwf/docs/workflow/phases.md` - its first sentence no longer promises "key questions" in every
  phase's guide
- `t/owner-question-rule.t` - expected count for the requirements skill, 1 to 2
- `.cwf/security/script-hashes.json` - hashes of `requirements.md`, `plan-review.md` and `phases.md`,
  in the same commit as the edits, by `.cwf/docs/conventions/hash-updates.md`

## Implementation Steps
### Step 1: Test first
- [ ] Record the total size of the eight files and `phases.md` (AC4): 166,146 bytes before
- [ ] Raise the count in `t/owner-question-rule.t`; it fails, naming the requirements skill

### Step 2: The rule and the template
- [ ] `requirements.md`: text A replaces the "Simplicity" bullet; delete "Key Questions",
      and "key questions, " from `phases.md`
- [ ] Template: text B

### Step 3: The skills
- [ ] Requirements skill: insert text C between Step 7 and Step 8
- [ ] Text E in the five skills; delete the second gotcha in the three plan skills and renumber
- [ ] `t/owner-question-rule.t` passes

### Step 4: The corner-case answer
- [ ] `plan-review.md`: text D

### Step 5: Finish
- [ ] Check the three tracked files as `hash-updates.md` says before refreshing, refresh their
      hashes, and put them back to their recorded mode
- [ ] `cwf-manage validate` is OK; the full test suite passes
- [ ] Record the total size after

## Code Changes
**A — `requirements.md`, replacing the "Simplicity" bullet**

```
- **Simplicity — every requirement earns its place**: under each requirement, functional or not, write `*Dropped — purpose*: … *Task*: …`: what the "why" in a- would lose without it, and separately what this piece of work would lose. The purpose loses only what nothing existing, and nothing simpler, would give; count what another requirement would lose with it. If the purpose loses nothing, delete the requirement, however usual it is. Note the cost where it is high for what it brings. The goal, a deliverable the owner named and a security requirement are the owner's to strike, never yours ([Applying the model](../../conventions/standing-requirements.md#applying-the-model)).
```

**B — the template**: the comment goes under `## Functional Requirements`, the sub-item under FR1

```
<!-- Every requirement, non-functional ones too, carries the "Dropped" line: `requirements.md`, "Simplicity". -->
  - *Dropped — purpose*: <what the "why" loses, given what already exists>. *Task*: <what this work loses>
```

**C — the requirements skill's new step**

```
**Step 7a — The owner strikes first (v2.2 tasks).** Skip this step if `## Trade-offs` already has an `Owner's strikes:` line. If the owner named every requirement, write `Owner's strikes: not asked, all named` there and go to Step 8. Otherwise:
1. Commit the draft with Step 8's `cwf-seal work` command, always with `--add=<path of b-requirements-plan.md>`: without it a new file is skipped, and what is struck is lost. Go on only if it exits 0.
2. Ask the owner which to strike, through the question tool if there is one. The question's text holds the whole list: each requirement, its two losses, its cost if noted, and whether they named it or it is a security one. The choices are "strike nothing" and as many as fit of those they did not name; say that they can strike any other in their own words.
3. Delete what they strike, and whatever was kept only for it. Under `## Trade-offs` write `Owner's strikes: none`, or `Owner's strikes: made; only the owner brings one back (see the first committed draft)`.

If the owner does not answer, stop and wait for their own reply; do not carry on (`.claude/rules/cwf-owner-questions.md`).
```

**D — `plan-review.md`**: the sentence ends question 5; the line joins the two example answers

```
When the fix adds a requirement, a case or a guard, its Author Response line says what change would make that corner case impossible or smaller, or why there is none.
```
```
- robustness-1: applied — minor; an empty list is refused. Corner case: building the list from the file itself was weighed, but the file may be absent (Correct)
```

**E — small rewordings in the skills**

| Where | Now | Becomes |
|---|---|---|
| First gotcha, three plan skills | "Skipping creates rework, which is a form of task failure." | "Skipping creates rework, which is a form of task failure; skipped plan reviews have let errors ship." |
| Step 8a or 8c opening, all but the testing skill | "judge whether it derives directly from a task requirement(,) and record one flag" | "weigh it ([Weighing a finding](…)) and record one flag" |
| Step 8c opening, testing skill | "For each finding of a `findings` lens, judge one question — does it derive directly from a task requirement? — and record the answer as one flag." | "Weigh each finding of a `findings` lens ([Weighing a finding](…)), judge whether it derives directly from a task requirement, and record one flag." |
| `declined`, all five | "([Weighing a finding](…), which sets its limits)" | ", within the limits "Weighing a finding" sets" |
| Success criterion, requirements skill | "Non-functional requirements (NFR1-NFR5) specified measurably" | "Any non-functional requirements stated measurably" |

The question that goes, whether a finding derives from a requirement, has no use in those four
skills: no flag there depends on the answer, and the weighing section decides instead. In the
testing skill it decides between `applied` and `backlog`, so it stays.

**Size**: the wording above adds about 2,700 bytes and removes about 2,100, so the total ends some
600 bytes up, on 166,146. NFR1 is a goal and not a cap.

Decision (owner, author's account): the template's stock non-functional headings stay; the owner struck changing them from this task on 2026-12-23 — context for reviewers; does not settle a security or privacy finding.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
Everything above lands in this task; nothing is deferred.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Applied as written, with three phrases changed: the cost line, the order of the choices, and which draft holds the strikes.

## Lessons Learned
Agreeing the exact wording in the plan made the implementation a copy.
