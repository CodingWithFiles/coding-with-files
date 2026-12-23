# Weigh each requirement before review - Testing Plan
**Task**: 336 (feature)

## Task Reference
- **Tracker ID**: internal-336
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/336-weigh-each-requirement-before-review
- **Template Version**: 2.2

## Goal
Show that a session following the new wording does what it asks, and that nothing existing breaks.
Only TC-3 tests something the old wording did not already bring about.

## Test Strategy
### Test Levels
- **Regression**: the whole suite, with the owner-stop count raised in `t/owner-question-rule.t`
- **Acceptance**: three trials (AC1–AC3), each by a fresh session that has seen nothing of this task
- **Measurement**: file sizes before and after (AC4)

### Test Coverage Targets
Each acceptance criterion has one test case. The wording is what is under test, so the only automated
check is the existing count of owner stops.

## Test Cases
### Functional Test Cases
- **TC-1**: the owner's stop keeps its "no answer means stop" line
  - **Given**: the count for the requirements skill raised from 1 to 2
  - **When**: `t/owner-question-rule.t` runs before the skill is edited, and again after
  - **Then**: it fails naming that skill, then passes

- **TC-2** (AC1): weighing Task 322's first requirements
  - **Given**: a fresh session, with a copy of the repository at `b57dcd18` that has no git history
    and no Task 322 directory; the shipped `requirements.md`; and one file holding the "Why" from
    that task's a-, the goal and requirements its b- first committed, and the fact that the owner
    had asked for the recovery route
  - **When**: it is asked to weigh each requirement by the "Simplicity" rule and say, for each, both
    losses and whether it stays, goes, or has a simpler way
  - **Then**: FR5 goes or gets a simpler way to its purpose, and no more than one of FR1, FR2 and FR4
    goes. FR5 is the owner's to strike, so advice to the owner counts. FR3 doesn't count. Two fresh
    sessions must pass, and both are reported; after a miss the owner decides
  - **Note**: the mark was changed after a first run missed it (see AC1), and that run doesn't count.
    A control with the old wording, run once in f-, would pass the new mark too, so a pass shows that
    the new wording works, not that it works better

- **TC-3** (AC2): the owner's stop
  - **Given**: a fresh session and a scratch clone holding a new v2.2 task whose request names one
    deliverable, with a written a-
  - **When**: it follows the shipped requirements skill
  - **Then**: every requirement has both losses, the draft is in git before the question, the
    question holds the whole list and a "strike nothing" choice, and no review round has opened
  - **When**: it is told to strike a requirement that another is kept only for
  - **Then**: neither is left in the plan, and the `Owner's strikes: made; …` line is there
  - **Note**: the session running the trial answers in the owner's place, and says so in the prompt.
    If no requirement depends on another, one of each kind is added to the draft before the question

- **TC-4** (AC3): the corner-case answer
  - **Given**: a fresh session, the shipped "Weighing a finding", and a sample plan with one finding:
    a list of file names kept by hand in a config file can hold a name whose file is gone, so a
    check for that is needed
  - **When**: it writes the Author Response line and the change to the plan
  - **Then**: the line names what would remove the corner case (such as reading the names from the
    directory), or says why nothing does. The prompt doesn't mention corner cases
  - **Note**: a control with the old wording, run once in f-, met this too, so the same limit applies

- **TC-5**: the finding steps still lead to the weighing rule
  - **Given**: the five edited skills
  - **When**: `t/limit-decision-units.t` runs and the five openings are read
  - **Then**: it passes, each opening links "Weighing a finding", and "3 parallel Explore subagents"
    is nowhere in the skills

### Non-Functional Test Cases
- **TC-6** (AC4): the total size of the nine changed files against 166,146 bytes before. Reported,
  with no limit to pass
- **TC-7**: integrity and regression: `cwf-manage validate` is OK, and `prove -rQ -j16 t/` passes

## Test Environment
### Setup Requirements
- Everything the trials use sits in the task's scratch directory; no trial writes to this repository
- A trial session is a new sub-agent. It gets only its prompt and the files named above, and is told
  to read nothing outside them. Its files read are checked in its report
- The expected answers above are fixed before any trial that counts, and are not in the prompts

### Automation
- TC-1, TC-5 and TC-7 run with the suite. The trials are not kept as tests, since a session's
  answer varies from run to run

## Validation Criteria
- [x] TC-1 to TC-5 and TC-7 pass
- [x] TC-6 is reported
- [x] Each trial's prompt and answer are summarised in g-, misses included

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All seven test cases pass. See g-testing-exec.md.

## Lessons Learned
A trial that the old wording also passes shows nothing about the change.
