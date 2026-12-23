# Weigh each requirement before review - Design
**Task**: 336 (feature)

## Task Reference
- **Tracker ID**: internal-336
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/336-weigh-each-requirement-before-review
- **Template Version**: 2.2

## Goal
Decide where the weighing, the owner's stop and the recorded answer live, in text that is already
read at the moment each is needed.

## Key Decisions
### Existing code (from a-)
- **Requirements skill**: changes — gains the owner's stop (D2) and loses a stale gotcha (D4).
  Correct, much more than Efficient: a stop described anywhere else is skipped.
- **Requirements guidance** (`.cwf/docs/workflow/phases/requirements.md`): changes — the "challenge
  every requirement" bullet is replaced by FR1's rule (D1), and repeated questions go (D4). Simple:
  one rule, not two.
- **Requirements template**: changes — shows the two losses once, under its first example
  requirement (D1). Correct over Efficient, by a couple of lines per new task.
- **Plan-review guidance** (`.cwf/docs/skills/plan-review.md`): changes — question 5 of "Weighing a
  finding" (D3).
- **Rules reviewers share, and the reviewers' own definitions**: stay — the improvements reviewer
  already asks whether each requirement is needed. The gap was in who answers, not who asks.
- **`t/owner-question-rule.t`** (found in design, not named by a-): changes — its count of owner
  stops in the requirements skill goes from 1 to 2. Correct, for one digit.
- **The other four skills that flag findings** (found in design): change — one link moves (D3), and
  the design and implementation plan skills lose the same stale gotcha (D4).

### D1: the two losses sit under the requirement they defend (FR1)
- **Decision**: every requirement, functional or not, carries one short sub-item, in the plan for
  good: `*Dropped — purpose*: … *Task*: …`. The rule is stated once, in the requirements guidance:
  what each loss means, that it is judged against what already exists, that the author deletes a
  requirement whose purpose loses nothing, and when to add the cost of keeping it. One clause says
  that the goal, a named deliverable and a security requirement are the owner's to strike, and
  links to "Applying the model" in the standing requirements, which says why. The template shows
  the form once and points at the rule.
- **Rationale**: Task 322's revision did this by hand, with an "Earns:" line per requirement and
  its goal split into purpose and task, and it took that plan from 12 requirements to 5.
- **Alternatives**: a table of losses, apart from the requirements, goes stale when one changes.
  Keeping the losses only in the owner's list hides from reviewers why a requirement is there.
- **Trade-offs**: a line or two more per requirement (Efficient, a little) for a reason anyone can
  challenge later (Useful, more).
- **Not covered by the form**: acceptance criteria, which stand or fall with their requirement.

### D2: the owner's stop is its own step, before the review step (FR2)
- **Decision**: a new Step 7a in the requirements skill, between the decomposition check and plan
  review. It is skipped when the plan already has the line from item 4.
  1. If the owner named everything in the plan, write that line and go on to Step 8.
  2. Otherwise commit the draft with `cwf-seal work`, the command Step 8 already uses, always with
     `--add=` and the plan's path. Without it a plan git doesn't track yet is skipped, and what the
     owner strikes would be lost.
  3. Ask the owner which to strike, through the question tool, or in plain text where there is
     none. The question's text holds the whole list: each requirement, its two losses, its cost
     where noted, and whether it is one they named or a security one. The choices are "strike
     nothing" and requirements they did not name; they can strike any other in their own words.
  4. Delete what is struck, with whatever was kept only for it. Write one line under
     `## Trade-offs`, one of:
     - `Owner's strikes: none`
     - `Owner's strikes: made; only the owner brings one back (see the first committed draft)`
     - `Owner's strikes: not asked, all named`

  The step ends with the standing line on unanswered questions, so no answer means stop.
- **Rationale**: Step 8 is where a round opens, so a step before it cannot be read as part of the
  review, and Step 8's own commit covers the strikes. The recorded line is what makes the stop
  happen once: a resumed session, a later round and an owner who keeps everything all leave it
  there, so none needs a condition of its own. It also tells every later reader, reviewers
  included, who may bring a struck requirement back.
- **Alternatives**: a line inside Step 8 is easily missed, as that step is already dense. A stop in
  `workflow-manager control` would be enforced, but needs code to read the answer. The missing
  line shows an owner or reviewer that the step was skipped, which is enough for a stop about
  usefulness and not safety.
- **Trade-offs**: one owner stop per task (Efficient, a little) for not reviewing what nobody
  wants (Useful, much more). A long list is cramped in a question, for one copy and not two.

### D3: question 5 asks for an answer, not only a preference (FR3)
- **Decision**: question 5 keeps its question and gains one sentence: when the fix adds a
  requirement, a case or a guard, the finding's Author Response line says what would remove the
  corner case, or why nothing does. The example lines in "The header, and the Author Response
  block" gain an `applied` one that shows it.
- **Reaching it**: the five skills link to "Weighing a finding" only beside `declined`, so someone
  applying a fix isn't pointed there. The link moves to the sentence that opens the step, before
  any flag is chosen. Nothing is added to the skills.
- **Alternatives**: asking the reviewers instead. They propose; whoever answers decides what goes
  in, and sees every lens's finding at once.
- **Trade-offs**: part of a sentence per added thing (Efficient, a little) for the "always" the
  owner asked for (Useful, more).

### D4: room for it comes from text that is already wrong or repeated (NFR1)
- **Decision**: these go.
  - The second gotcha in the requirements, design and implementation plan skills. It says the review
    uses "3 parallel Explore subagents", which is no longer true. The first gotcha already names
    plan review, and takes over its one piece of evidence: skipped reviews have let errors ship.
  - The "Key Questions" in the requirements guidance, which repeat its "Focus on" list, and the
    short copy of them in the requirements skill.
  - The bullet FR1's rule replaces.
- **Reworded with it**: the skill's success criterion that asks for NFR1–NFR5, which works against
  FR1. It becomes that any non-functional requirement kept is measurable.
- **Size, roughly**: about 1,900 characters go and about 2,000 come in. The implementation plan
  writes the exact text and trims it towards level. Overshooting by a sentence or two is accepted.
- **Trade-offs**: Simple and Efficient gain, and Correct a little. What is lost is the question
  phrasing of a list that stays.

## System Design
### Component Overview
- **Requirements guidance**: the one home of the weighing rule
- **Requirements template**: shows its form
- **Requirements skill, Step 7a**: the owner's stop
- **"Weighing a finding", question 5**: the one home of the corner-case answer
- **`t/owner-question-rule.t`**: fails if the stop loses its "no answer means stop" line

### Data Flow
1. The author drafts requirements, writes both losses for each and deletes those the purpose would
   not miss
2. The draft is committed; the owner strikes from the list; the plan is cut and says so in a line
3. The first review round opens on what is left
4. An answer that adds something says what would have removed the corner case

## Interface Design
A requirement, as the template will show it:

```
- **FR1**: Requirement description with clear acceptance criteria
  - *Dropped — purpose*: what the "why" loses, given what already exists. *Task*: what this work loses
```

An answer that adds a guard, as `plan-review.md` will show it:

```
- robustness-1: applied — minor; an empty list is refused. Corner case: building the list from the file itself was weighed, but the file may be absent (Correct)
```

No program reads the losses, the owner's-strikes line or the corner-case text. The flag helper does
read the answer line, so it keeps its form: the weight comes first and the objective is named.

## Constraints
- `requirements.md` and `plan-review.md` are integrity-tracked: their hashes are refreshed in the
  same commit as the edit.
- `t/limit-decision-units.t` needs each of the five skills to link "Weighing a finding", which a
  moved link still does.
- New wording reaches a session only when its skill is loaded afresh, so the trials (AC1–AC3) use
  fresh sessions.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no
- [ ] **Risk**: no
- [ ] **Independence**: no

No signals, so no subtasks.

## Validation
- [ ] Every requirement has a decision: FR1 D1, FR2 D2, FR3 D3, NFR1 D4, and the constraint on what
      only the owner may strike or bring back D1 and D2
- [ ] No rule is stated in two places

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed.

## Lessons Learned
A recorded line should hold only what a later reader must act on.
