<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 288
     Plan revision: 9743f20f67aaddfc8d194a8add60037dd7f841d2   Run key: 9743f20f67aa-1790520653
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- The re-lstat branch for a directory that vanishes mid-walk: applied. The branch is dropped, and D2 documents the returned list as a snapshot. This supersedes the previous round's robustness disposition.

**Improvements review: c-design-plan.md (Task 288), design**

**Inputs.**
- I read all of `a-task-plan.md` and `b-requirements-plan.md`.
- I read the whole of the requirements-phase improvements report. Its marker names this lens.
- `prior_round_lens_review` was given as "none — first round". The plan file, however, already records a design round (run `796204080453-1790518865`) with an improvements finding. I did not follow the report path written inside the plan, because it is a path taken from reviewed content. I checked that round's summary against the current text instead: the "one walk from `implementation-guide/`" change is applied in D3, which now describes a single walk, a single trap and a single label form.
- The requirements-phase task-path finding was rejected, and the rejection gives a reason: the walker must work on any tree. D2 is consistent with that decision, so I do not raise it again.
- Four source histories were refused on path shape. I read `.cwf/lib/CWF/TaskPath.pm` (`_list_dir`, `enumerate_tasks`, `find_children`) and `.cwf/lib/CWF/Validate/Workflow.pm` directly, so nothing I assessed depended on the missing histories. I did not use the supplied histories. None of my assessment turns on how those files changed.

**Assessment.** The design is mostly as small as it can be:
- The walker is built on the existing `_list_dir`.
- The walk returns a list rather than taking a callback.
- It takes two required arguments and nothing more.
- The top-level loop is kept, which FR4 and the owner's scope decision force.
- There is one walk and one trap.
- It adds no new module, and D5 reuses Consistency's violation wording.

**Finding**

1. **D2 "Vanished entries", second case: a re-`lstat` branch guarding a race that does no harm (R3, advisory).**
   - **What the plan does:** an admitted directory that passed its `lstat`, but whose `_list_dir` then returns empty on `ENOENT`, is re-`lstat`ed and skipped if it has gone. The plan itself says this may be recorded as untested.
   - **Why it can go:** the branch adds code, a comment and an untested path, and buys nothing a caller can rely on. Without it, the node is yielded with empty `files`. For Workflow that means no files are checked, which is correct. For the follow-up callers, any directory in the returned list can vanish the moment the walk returns, so "never yields a directory that has just been deleted" is not a guarantee the walker can give anyway.
   - **Alternative:** drop the branch and say in the D2 text that the list is a snapshot, which can be stale for a directory removed during the walk. The first case, skipping an entry whose own `lstat` returns `ENOENT`, is free and should stay.
   - **Trade-off:** in a race, a caller may receive an empty node for a directory that was deleted during the walk. It would receive a stale node for a directory deleted just after the walk anyway, so no caller can depend on the difference. In return there is one less untested branch in a shared core function that three more callers will inherit.

Relevant files:
- /home/matt/repo/coding-with-files/implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/c-design-plan.md
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskPath.pm
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Workflow.pm

```cwf-review
state: findings
summary: the shared walker's extra re-lstat check that skips a subtask directory deleted mid-walk is untested code guarding a harmless race (the returned list is a snapshot either way), so drop it and document the snapshot; the rest of the design is already minimal
```