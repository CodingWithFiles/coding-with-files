<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 312.4
     Window start: 873e4cf1053de53a90f9bfa965625bbc4f3f3184   Run key: 873e4cf1053d-1795609022
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — DD3 calls `CWF::TaskPath::validate` instead of an inline pattern (Simple)
- misalignment-2: applied — the cut-short case keeps the shared sub's exit 1, unchanged; the caller's token for any non-zero exit is renamed `helper error`, which describes it correctly (Correct)

## Misalignment review: 312.4 c-design-plan (round 2)

I read the plan, the alignment set (18 entries; 1 defect, the `central-template-pool` applies-when is truncated, so I weighed that entry on its summary), the design changeset and my previous-round report. I checked the code the plan names in `security-review-changeset` (`resolve_anchor_recorded`, `probe_measure`, the `--task-num` guard), `CWF::TaskPath` (`validate`, `resolve_num`), `CWF::MarkdownParser` (`fence_map`, `section_bounds`, `find_field_line_lines`), `CWF::IO::capture_cmd`, and how `CWF::TaskState` spawns `--probe`.

All three round-1 findings are applied in the current file:
- DD4 now makes the g- template slot the prompt, and the Existing-code list names `cwf-testing-exec`.
- DD3 names its reused building blocks, and all of them exist.
- DD2 is modelled on `--probe` and records its two departures with reasons.

The anchor-note tokens map cleanly onto `missing` and `rejected`. Two new points remain.

## Findings

1. **DD3 hand-rolls a task-number check that `CWF::TaskPath::validate` already makes, and the hand-rolled one is looser**
   DD3 checks `--task-num` against `\A[0-9]+(?:\.[0-9]+)*\z`. `CWF::TaskPath::validate` (`.cwf/lib/CWF/TaskPath.pm:132`, via `$TASK_NUM_RE`) is the documented strict check "for any surface that accepts a raw, externally-supplied number". It also rejects leading zeros and non-ASCII digits (`/aa`), which the plan's pattern does not. That makes it a second copy of the rule that can drift from the first, which is the plan-time heuristic "parallel implementation". Fix: call `CWF::TaskPath::validate` before `resolve_num` and drop the inline pattern.
   Grade: Simple, minor

2. **DD2 attributes behaviour to the reused `resolve_anchor_recorded` that it does not have**
   DD2 lists a cut-short Task Reference under `measurement failed: anchor rejected` and says both ends are resolved "with the existing `resolve_anchor_recorded`". That sub does not reject a cut-short Task Reference with a note. It prints to stderr and exits 1 (`security-review-changeset:1408-1417`), and a comment there explains that this case is deliberately not a fallback trigger. If the sub is reused unchanged, DD3 turns that exit 1 into `measurement failed: git error`, which is the wrong label. If the plan intends `--measure` to treat this case differently, it needs a change to the shared sub or a wrapper, and DD2's "Departures" list should record it. Fix: either list the cut-short case under exit 1 (so it reads as a git error, and say so), or state the change to the reused sub and why the normal run keeps its exit.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the size helper re-implements the task-number format check with a looser pattern instead of calling the shared validator; the measure mode lists a cut-short task reference as a rejected anchor, but the reused anchor resolver exits 1 on it, so it would surface as a git error
```