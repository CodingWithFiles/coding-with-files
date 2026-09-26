<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 285
     Plan revision: c87ed61b493aa1d476bf1e4c6e93f18cd9474bde   Run key: c87ed61b493a-1790372388
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 cutover duplicates SubtaskGate's structural carve-out: applied — D2 now moves that carve-out into `compare()` and drops the cutover; 4 early tasks move, surfaced as D-A.
- 2 task-number reader takes a file path: applied by removal — no task-number read remains.
- 3 central-template-pool leak record: applied — added to Component Overview.
- 4 TaskLayout comments on the discriminator: applied — D3 "Comments updated with it".

Misalignment review of the Task 285 design plan: `/home/matt/repo/coding-with-files/implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/c-design-plan.md`.

**Inputs.** The predecessor marker names the misalignment lens (requirements phase). All four of its findings carried into this design: glossary terms are used, off-set reporting stays in validate, tasks are named by number, and D5 reuses the existing `%_warned_types` dedup set. None needs raising again. The alignment set records one defect, a truncated applies-when for central-template-pool. I read that source file in full, so the defect had no effect. The entries that apply here are central-template-pool, glossary, hash-updates, perl and decimal-hierarchical-numbering. I also checked the dead-code plan-time heuristics. The new knob has a reader (`_cutover`), and the export of `phase_accounting_applies` has an in-tree second caller (the aggregator), so neither heuristic fires. I read the plan-source history files only as far as needed; the assessment below is based on the current code.

**Reuse that is correct.** The design takes `missing` from `compare()` rather than re-listing the directory. It generalises `_preserve_cutover` into `_cutover` instead of copying it. It uses the existing warned-set, and it adds `PHASE_SET_CUTOVER` beside the precedent that FR8 names.

**Findings**

1. **A second, differently-shaped rule for the same Task-260 retroactivity, with no mention of the first** (D2; Constraints: "No change to SubtaskGate"). `.cwf/lib/CWF/SubtaskGate.pm` `_blocking_phases` (around lines 281–302, and the POD section "The legacy-directory carve-out") already handles exactly the problem D2's census describes: `b-` was added to bugfix/chore/hotfix in Task 260, which made the change retroactive. Its rule is structural. It skips a missing `b-requirements-plan.md` only when no `b-` entry exists at all (checked with `lstat`), and only for those three types. D2 answers the same question ("does this task predate 260?") with a task-number cutover in `TaskState`. Every phase is exempt below the cutover and none above it. The two rules will disagree. For example, a pre-260 bugfix task missing `j-` is blocked by the gate but scores 100 silently in status. D1/D4's claim that the view and the score "cannot disagree" (NFR3) is true, but it holds only between those two, not across phase-set consumers. FR8 permits the number-based cutover, so the choice itself is legitimate. Fix: cite the SubtaskGate carve-out in D2, state why a numeric cutover was chosen over the structural rule, and record the resulting gate-vs-status divergence (see finding 3).

2. **`phase_accounting_applies($task_dir)` cannot reuse the named reader as written** (D2, Interface Design). `_task_num_of_path` (`.cwf/lib/CWF/TaskState.pm` around line 1913) parses `basename(dirname($file_path))`: it takes a *file* path. `_wf_file_task_num` inherits that. Passing a task directory would parse the *parent* directory's name, which is `implementation-guide`, so the function would answer false for every task and FR8's gate would never open. Fix: state how the reader is reused. For example, factor the directory-level parse (`parse_dirname(basename($dir))` plus the dotted-number check) into one helper that `_task_num_of_path` calls, so there is still one checked reader. Do not add an inline parse, which would be the third reader that `_task_num_of_path`'s own comment forbids. A smaller point: "Pure: task number and config only, no filesystem" is inaccurate, because `load_config` reads the config file.

3. **The abstraction's leak record is not updated; only the glossary is** (Component Overview; central-template-pool entry). `.cwf/docs/abstractions/central-template-pool.md` § "Where it leaks" is the file reviewers are handed for phase-set consumers. Its bullet "A refusal is transient…" (around lines 142–145) already says `status-aggregator-v2.1` reports a task "as missing a phase file for the rest of its life". That is not true today, and after this design it will be true only at or above the cutover. The below-cutover silent drop, which the design accepts, breaks this abstraction's promise, so it belongs in that section beside the v2.0 exception. Fix: add that file to the Component Overview. Correct the bullet, and record both the cutover residual and the SubtaskGate divergence from finding 1.

4. **D3 changes the discriminator without updating the comments that describe it** (D3). `.cwf/lib/CWF/TaskLayout.pm` records the collision with `CWF::TaskPath::detect_format` "named rather than resolved" (lines 25–32: "detect_format also accepts e-testing-plan.md"). At line 162 it also says the rule is the "Same detection CWF::TaskState::phase_set carried". After D3, `resolve` accepts `a-task-plan.md`, which `detect_format` does not, and `detect_format` accepts `e-testing-plan.md`, which `resolve` does not. The collision gets wider in both directions, and the second comment becomes false. Fix: have D3 say that both comments are updated to state the new rule and the widened divergence from `detect_format`.

```cwf-review
state: findings
summary: numeric phase-set cutover duplicates SubtaskGate's structural Task-260 b- carve-out without citing it; the named task-number reader parses a file path so a task dir yields the parent; pool abstraction's leak record and TaskLayout's detect_format note not updated
```