<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 288
     Plan revision: 98a78f96957a5032ccc1d77d6ce1ffa41e60ebd5   Run key: 98a78f96957a-1790520952
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- Two unreadable channels: applied (single prefixed croak).
- AC12 placement left open: applied. It goes in `t/cwf-manage-phase-set-history.t`, reusing its fixtures and the TC-30 shape.

**Improvements review: d-implementation-plan.md (Task 288), implementation**

**Inputs**
- I read `a-task-plan.md` in part (Goal through Open Decisions), `b-requirements-plan.md` in part (Goal through Acceptance Criteria, lines 12–305), and `c-design-plan.md` in full.
- `prior_lens_review` is the design-phase improvements report. Its marker names this lens. Its one finding (drop the re-`lstat` branch and document the list as a snapshot) was applied in c- D2, and d- does not bring the branch back.
- `prior_round_lens_review`: none, first round. `plan_change_*`: none or not supplied, as declared.
- Source histories: two were refused on path shape. I did not read the six that were supplied, because none of my findings depends on how those files changed. I read the current `Workflow.pm`, `TaskPath.pm` (lines 90–210), the `Consistency.pm` trap sites and `t/cwf-manage-phase-set-history.t` directly.

**Assessment**
The plan is mostly as small as it can be:
- It adds no new module and one new public function.
- The top-level loop is left alone.
- The trap copies the `Consistency.pm` pattern.
- The file list matches what the design's stale-text list forces.

There are two findings, both advisory.

1. **`_walk_level` reports "unreadable" through two channels (R3, R2).** Code Changes § `walk_task_tree`.
   - **What is wrong:** the sketch has a failed entry `lstat` return `undef`, while a `_list_dir` failure croaks with `$UNREADABLE_PREFIX`. That forces three extra pieces:
     - a `{ nodes => [...] }` wrapper return value;
     - a separate `croak … unless $top` in `walk_task_tree`;
     - an "or an undef return" branch in the parent's handling.
   - **Divergence from the design:** c- D2 already says the lstat-failure case "croaks with `$UNREADABLE_PREFIX` too".
   - **Fix:** have `_walk_level` croak with the prefix on a non-ENOENT entry `lstat` failure, and return the node list directly. Then:
     - the start's error reaches the caller through the same croak, so the `unless $top` line goes;
     - the parent's handling has one test: a prefixed `$@` goes to `on_unreadable`, and anything else is rethrown.
   - **Trade-off:** none that counts. An `eval`/croak on a rare error path costs nothing measurable. You get one unreadable signal instead of two, and one less return shape in a function three follow-up callers will inherit.

2. **AC12 placement is left open when an existing file already fits (R3).** Supporting Changes, the `t/cwf-manage-phase-set-history.t` "or a new `t/cwf-manage-validate-walk.t`" line.
   - That file already has `fixture()`, `task()` and `manage($repo, 'validate')`.
   - Its TC-30 already asserts the AC12 shape: a `WORKFLOW` violation, exit 1, and "the security report still prints".
   - **Fix:** commit to that file and drop the new-file alternative. That settles it now instead of at f-, and avoids a second copy of the fixture plumbing.
   - **Trade-off:** the file's name is about phase-set history, so an AC12 subtest there is slightly off-topic. That costs less than a duplicate fixture harness.

Relevant files:
- /home/matt/repo/coding-with-files/implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/d-implementation-plan.md
- /home/matt/repo/coding-with-files/implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/c-design-plan.md
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskPath.pm
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Workflow.pm
- /home/matt/repo/coding-with-files/t/cwf-manage-phase-set-history.t

```cwf-review
state: findings
summary: the planned tree walker signals an unreadable directory two ways (an undef return and a prefixed croak), which needs a wrapper return and extra branches; croak uniformly as the design says. The end-to-end validate test should go in the existing phase-set-history test file, which already has the needed fixture and assertion shape, not in a possible new file
```