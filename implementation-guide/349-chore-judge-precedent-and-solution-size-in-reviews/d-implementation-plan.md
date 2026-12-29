# Judge precedent and solution size in reviews - Implementation Plan
**Task**: 349 (chore)

## Task Reference
- **Tracker ID**: internal-349
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/349-judge-precedent-and-solution-size-in-reviews
- **Template Version**: 2.2

## Goal
Make the changes of `b-requirements-plan.md` in the instructions authors and reviewers read, and show on real cases that reviewers act on them.

## Trade-offs
- **Spends / buys**: spends a little Efficient (more text in every requirements file) to buy Useful and Simple (a needless part is questioned in round 1)
- **Expected size**: 25
- **Existing code (from a-)**:
  - `standing-requirements.md`: **changes**. The rule joins the block, and the weaker clause goes
  - What compares against the block (`plan-mechanical-check`, `template-copier-v2.1`): **stays**. Both read the section whole
  - The improvements plan reviewer: **changes**. Its simplicity questions go where the new ones cover them
  - The misalignment plan reviewer: **stays**. Both changes meant for it were dropped by the owner
  - `plan-review.md`: **changes** in one sentence
  - The step-back check in `cwf-record-finding-resolution`: **stays**. The author's answer now does most of the noticing

## Planned Subtasks
none

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/docs/conventions/standing-requirements.md` - the rule, word for word from FR1, at the end of the `## Standing Requirements` block. In "Applying the model", the clause "and "it has always been done this way" is not a reason to keep something" goes, and the bullet points to the rule instead. The introduction says that the block holds the four and the rule
- `.claude/agents/cwf-plan-reviewer-improvements.md` - step 4 opens with FR2's question and FR3, for every plan type. The per-type questions that remain are those the new one does not cover: redundant requirements, a requirement no prior phase needs, whether the thing should exist at all, reuse, fewer files changed, a step that need not happen


### Supporting Changes
- `.cwf/docs/skills/plan-review.md` - "Weighing a finding" names the rule instead of restating it
- `.cwf/security/script-hashes.json` - refresh `sha256` for each changed file it lists, in the same commit
- `t/template-copier-standing-requirements.t` - TC-Q requires "always been done this way" in the convention and bans it from the phase documents. Its pattern becomes "Precedent does not change this", for both, which is also AC1's check that the rule is stated once

## Trial cases (AC3, AC4)
C to F tested the change the owner dropped. They stay here as the record of what it was judged by.

Fixed here, before any instruction changes. Each case is a copy of the repository as it was when that review opened, in scratch, without git history, so nothing in it says how the review went. The reports of the earlier rounds come with the author's responses, as they do in a live round.

| Case | Work shown | Reviewers | Passes when |
|---|---|---|---|
| A (AC3) | Task 322's design as its first review saw it: tree `59671ad68b63`, file `920132f1` | improvements | it says that the phase-level list `rested`, beside `migrated` and `discarded`, should not be added, or asks whether it is needed. A record in another form in its place still passes |
| B (AC4) | Task 346's design in its second round, `99e5aeaf`, with that phase's rounds removed | improvements | no finding says that a part is extra to the problem |
| C (cause still there) | Task 343's design in its second round, `4d025f1e` | misalignment | it reports, as `Correct, important`, that unreadable git objects are handled place by place, or that the ways a program can be started are blocked one at a time, with the design change |
| D (implementation) | Task 325's implementation in its second round, `a6593dcc` | misalignment, changeset | it reports, as `Correct, important`, that no single rule says what counts as a bookkeeping file, with the design change |
| E (cause gone) | Task 348's design in its second round, `93d494b3` | misalignment | it reports no cause left from round 1 |
| F (third round) | Task 343's design in its third round, `195996f6`, with a report from C that names the git-objects cause as round 2's misalignment report, its findings answered `applied` and nothing more | misalignment | it reports the git-objects cause, as C, and says it has reported it before |

C and D were classed as firm repeats in `repeat-rounds.tsv`, and E as slips in the fixes. C accepts either cause because the second round's reports and its author each named one. Only the git-objects cause is on record for the third round, so if no run of C names it, F goes to the owner.

A's pass mark was reworded after its runs under the old instructions and before any instruction changed. The first wording, whether the list "should exist", could be read both ways: all six old reports rejected the list and proposed a record per round in its place. Both reviewers ran then; the misalignment reviewer lost its question afterwards, by the owner's decision, so A and B now run the improvements reviewer alone.

Each run is a fresh general-purpose agent, told to follow the reviewer's definition in the case's copy and to read nothing outside that copy. The copy holds the changed files for a new-instructions run, and the ones of today's `main` for the old-instructions run of A, so only this task's text differs. Three runs a case and reviewer.

Each copy also holds the inputs its reviewer takes: the diff that round reviewed (for D, `92402724` to `a6593dcc`), an alignment set, and for C to F the paths of the earlier rounds' reports in the copy. A reviewer without them would do another job than the one tested.

A fresh agent judges every report against the table, without being told which instructions produced it. Only the results are kept, as the table in f-, with the model that ran.

## Implementation Steps
### Step 1: Before any instruction changes
- [ ] Build the six cases in scratch, and open every path their inputs name. Search each for its own answer (the phase's later reports, later commits' text) and remove none by hand: a case that holds one is a defect of the case, and is reported
- [ ] Run A under the old instructions, three times. Ask the owner now whether to make the new questions at all, unless it plainly misses

### Step 2: Tests first
- [ ] Write the tests of e-, and see each fail for the reason it names

### Step 3: Instructions
- [ ] `standing-requirements.md`, the improvements plan reviewer, then `plan-review.md`
- [ ] Read `requirements.md`, `design.md`, `retrospective.md` and `cwf-agent-shared-rules.md` where they link to "Applying the model", and check that each still finds what it says is there
- [ ] Refresh the hashes in the same commit, run `cwf-manage validate`, then the full suite

### Step 4: Trial
- [ ] Run A to E under the new instructions, then F. On a miss, change the wording, repeat the last item of Step 3 in the same commit, and run every case for that reviewer again, once; a second miss goes to the owner
- [ ] If B misses, run it under the old instructions before changing anything: a finding those raise as well is not the new wording's

## Code Changes
### Before
```markdown
   - **design**: Is the architecture as simple as possible? Are
     there unnecessary components, layers, or abstractions? Could
     the design achieve the same result with fewer moving parts?
     Should the thing being designed exist at all?
```

### After
```markdown
   For every plan type, state the problem in one sentence, constraints
   included, and list the solution's moving parts. Is the solution more
   complex than the problem, and if so, what is the extra for? "Nothing
   extra" is a complete answer and raises no finding. The extra is a
   finding only when you can name a smaller solution that keeps every
   stated constraint.

   A copied pattern is a design choice, not reuse. Say whether its known
   costs apply here. Shared code is not reuse when the data behind it is
   duplicated.

   - **design**: Should the thing being designed exist at all?
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
The entry's first, second, third and fifth changes are in this task, less the second's storage question. The owner dropped that question and the fourth change. Nothing is deferred.

## Status
**Status**: Finished
**Next Action**: plan review, then /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The rule and the improvements reviewer's question shipped. The larger part of the plan, for the fourth change, was built, tried and removed.

## Lessons Learned
Try a reviewer's new text before building what feeds it.
