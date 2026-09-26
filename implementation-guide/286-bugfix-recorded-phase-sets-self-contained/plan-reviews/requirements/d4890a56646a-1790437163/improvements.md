<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: requirements   Task: 286
     Plan revision: d4890a56646ae2a3f3da68e4e675d9aa27630567   Run key: d4890a56646a-1790437163
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 drop the recorded type: rejected — the owner decided it (D-H): two parallel, self-consistent methods, with the cheap one taking the type from the plan doc. It also decides the fallback set when the phase set is absent, which the history type check now covers (security 1).
- 2 two counts: applied — folded into the existing unrecorded count.
- 3 D-H restates: applied — now a pointer.

**What I read:** I read `a-task-plan.md` in full. I read the previous-round improvements report whole, and its marker names this lens. I read both change records whole: the committed one (1 commit) and the worktree one. I didn't read any per-source histories, because none of my findings depend on one. Source #1 was refused for its path shape, and 6 sources were cut by the path cap. None of my findings needs any of them.

**Last round's findings, checked against the current file:**
1. D-* entries reduced to pointers: applied for D-A to D-G. The new D-H breaks the pattern (finding 3).
2. AC3a now describes outcomes, not a mechanism: applied.
3. Per-task git failure: applied. FR5's closing paragraph and FR8 both make it a failed-check violation.

**What I checked in the code:**
- `CWF::TaskLayout::resolve` (`.cwf/lib/CWF/TaskLayout.pm:150-252`): when a well-formed record exists, `$type` goes only into `_record_well_formed` and the returned `type` field. The type's template set is read only in the no-record fallback, and the Task 260 carve-out applies only to unrecorded tasks.
- `context-manager.d/hierarchy` and branch formatting take the type from the directory name, not from `resolve`.
- 46 carrier docs lack a `**Task**: N (type)` header, which matches the plan's count.
- `.cwf/scripts/migrations/record-phase-sets` already has report-only and `--write` modes, so FR1a extends an existing tool. That part is sound.

**Findings:**

1. **The recorded type and its backfill (FR1, FR1a, AC1, AC1a, part of AC6, D-H) add a third source of the task's type, and it protects less than it seems to (R3). This is a decision for the owner, not a cut I am making.**
   - **Cheap method:** after FR1, the only thing the recorded type decides is whether the type is supported (`supported_types()`). The directory name answers that question just as well, and every other type consumer in the codebase still reads the directory name.
   - **Exhaustive method:** FR4 already takes the historical set from the historical type. So renaming a directory to a type with fewer phases, over a narrowed record, is already caught as a narrowed `differs`. That was the attack last round's security review raised.
     - `type-changed` adds a signal only when the type changed but the recorded names still match history. In that case nothing is gated wrongly, because status measures the task by its record.
   - **New cost:** a header-vs-directory disagreement becomes a state that nothing reports. Consumers would then see two different types for one task. On top of that: a migration extension, a second validate count, and three extra acceptance criteria and fixture bullets.
   - **Named alternative:** keep FR4's historical type. Compare it to the directory name as the previous revision did, or drop `type-changed` entirely, since set comparison already covers narrowing. This removes FR1a, AC1a, the header clauses in FR1 and AC1, and the header part of AC6.
   - **Trade-off:** the alternative gives up a record that doesn't depend on the directory name. That is worth having only if some consumer will later read the type from the record, and none does today. D-H is owner-stated, so put this to the owner as a decision. Don't drop it silently.

2. **FR1 and FR1a disagree on how a doc with no type header is counted (R2).**
   - FR1 says it "is counted as unrecorded, as Task 285 does for a missing phase set".
   - FR1a says validate counts it "beside" Task 285's unrecorded count, which means a separate count.
   - After AC6's backfill the count is zero here, so it only matters for projects that install CwF before running the backfill.
   - Fix: choose one. The smaller option is to fold missing headers into the existing unrecorded count, which needs no new line in validate.

3. **D-H restates its rule instead of pointing to it (R2; last round's finding 1 again).** Its body repeats the Goal's "two parallel methods" paragraph and FR1a's backfill. Cut it to "D-H: two parallel methods. See Goal, FR1, FR1a, FR4", like D-A to D-G.

**Premise:** otherwise the plan is right-sized. Reusing `record-phase-sets` and the existing template classifier is the smaller option.

```cwf-review
state: findings
summary: the new recorded-type header and its backfill protect mainly a type check that is already covered, because comparing against the historical type's phase set catches narrowing; put it to the owner. The count for docs with no type header is specified two conflicting ways, and D-H restates its rule instead of pointing to it
```