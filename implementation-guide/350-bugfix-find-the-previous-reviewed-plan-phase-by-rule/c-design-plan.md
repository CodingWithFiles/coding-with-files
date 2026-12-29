# Find the previous reviewed plan phase by rule - Design
**Task**: 350 (bugfix)

## Task Reference
- **Tracker ID**: internal-350
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/350-find-the-previous-reviewed-plan-phase-by-rule
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for Find the previous reviewed plan phase by rule.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `plan-round-resolve`: changes; its table of which phase precedes which goes, with the comments that describe it
- `plan-review.md`: changes; the rule replaces the table, "a lookup in a fixed table" goes from step 0's introduction, the causes of `predecessor state unknown` gain the new one, and the sentence on the script's stderr takes in `CWF::TaskLayout`'s lines
- `t/v22-rounds.t`: gains the chore case. `t/plan-round-resolve.t`, which a- did not name, gains the v2.1 one; the first also gains a leftover `c-`
- the recorded hashes: refreshed for each changed file that has one
- `CWF::TaskLayout` (not named in a-): its code stays; the comment above `phases_before` that names its one caller loses that sentence

### Architecture Choice
- **Decision**: ask `CWF::TaskLayout`, which already owns "which phases does this task have" and has `phases_before`, for the phases before the one under review. The last of them that is a reviewed plan phase is the previous one. Both lookups, v2.2 and v2.1, ask the same one function.
- **Rationale**: the phase set is recorded when the task is created, so a later change to a type's phases does not change the answer for a task already open.
- **Trade-offs**: none between the objectives. Testing which files are there is about as much code, and gives the wrong phase when a file is missing or left over. A table row for each task type is more to maintain, and is a second copy of the phase sets.

### When the phase set gives no answer
The set can be undeterminable, or can lack the phase under review (a leftover `c-` in a chore). The reviewers of `c-` or `d-` are then told `predecessor state unknown`, in the words they get today. "No previous reviewed phase" would claim something nobody checked. A requirements plan is the first reviewed phase whatever the set says, so its reviewers are always told there is none.

### Which names may reach a path
The script builds each path from its own fixed list of plan types, never from a task file. That stays: a phase set comes from a file an author can edit, so its names are only looked up in the fixed list, and one that is not there is ignored.

## System Design
### Data Flow
1. The plan type under review → the script's fixed list → its file name; for a requirements plan, stop: none
2. The task's phase set → the phases before that file → the last one in the fixed list → the previous plan type, none, or unknown
3. A previous plan type → its rounds, as today; none or unknown → the present wording

## Interface Design
No option, output line or wording changes.

## Constraints
- When a task's record is malformed, `CWF::TaskLayout` falls back to the type's present templates and says so on stderr, in a line starting `[CWF]`. `plan-review.md` tells the caller to pass on only `warning:` lines, so it must name these too

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

None applies.

## Validation
- [ ] Design review completed
- [ ] `CWF::TaskLayout`'s answer checked for all five task types

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed.

## Lessons Learned
Ask what a step prints when it cannot tell, as well as when it can.
