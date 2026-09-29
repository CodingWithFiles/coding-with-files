<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: requirements   Task: 288
     Plan revision: 4177de324a65de7da8936135097871a260edb894   Run key: 4177de324a65-1790516200
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- FR2 and AC6 contradict each other on unparseable names: applied. FR2 now states the rule: a direct child whose name starts with a digit, with no `parse_dirname` gate, descended at every depth. AC3 tests an unparseable subtask and a subtask nested inside it.
- Clamping the whole task-path withholds every subtask: n/a after the scope change. Off-set rows are no longer extended to subtasks (owner chose Status only).
- FR5 baseline ambiguous: applied. FR3 now states the observable outcome (a violation naming the directory, and a non-zero exit) and names Consistency's existing violation as possibly sufficient, with the coverage gap for design to confirm.
- update-phase-baseline refusal untested, and the unchecked side effect: n/a after the scope change. `update-phase-baseline` is excluded, and FR4/AC6 assert the scan is unchanged.
- NFR4 containment covers subtask dirs only: applied, together with the security finding. The top-level and file cases are recorded as known limits.
- FR4 output wording untestable: n/a after the scope change. The wording is left unchanged.

Robustness review of the requirements plan for Task 288 (`b-requirements-plan.md`).

What I checked: the plan against `.cwf/lib/CWF/Validate/Workflow.pm`, `CWF::PhaseBaseline`, `CWF::Validate::Consistency::_collect_nodes`, `CWF::TaskPath::list_task_dirs`, `CWF::TaskLayout::clamp_name` / `clamp_task_path`, the `cwf-manage` validate rendering (lines 728-854), and the real subtask layout under 275 and 283. The plan-source history artefact was not needed. The scope is sound and the failure surface is mostly identified. These findings need fixing before design:

1. **FR2 and AC6 contradict each other on which subdirectories count as subtasks.** FR2 says directories that are not task directories are neither descended nor checked. AC6 says a subtask with an unparseable name is still Status-checked. If a name does not parse, the name cannot be what tells it apart from `plan-reviews/`. NFR3's preferred reuse of `list_task_dirs` makes this worse: it gates on `parse_dirname`, so it would drop exactly the directories AC6 protects.
   - Fix: state the classification rule in FR2. For example, the top-level rule of a leading digit (`/^\d/`, Workflow.pm:86) applied at every depth. Also say whether an unparseable subtask directory is itself descended into for sub-subtasks. That makes AC2 and AC6 testable together.

2. **"Clamped exactly as today" (NFR4) would withhold every subtask, which breaks FR3 and NFR2.** Today the off-set row is labelled with `clamp_name($task_dir)`, and `clamp_name` refuses `/`. A subtask task-path like `275-…/275.1-…` would then get `path => undef`. The row would read "(unprintable task directory)" and could never be baselined, so AC3 could not pass.
   - Fix: require that task-path identifiers are clamped per segment, with `clamp_task_path`'s never-echo contract, and that names are clamped as today.

3. **FR5's baseline is ambiguous, so AC5 cannot be pinned down.** In `Workflow::validate` today, an unreadable top-level directory only goes into `$SCAN{unchecked}`. That is never rendered and does not affect the exit status. Separately, `Consistency::_collect_nodes` already reports an unreadable directory at any depth as a `**Readable**` violation. So "as visibly as today" is met by the current code or by nothing, depending on which module you count.
   - Fix: state the observable outcome: an unreadable subtask directory produces a violation naming it and `validate` exits non-zero. Also state whether Consistency's existing violation satisfies this, so design neither double-reports nor relies on it silently.

4. **The FR5 half about `update-phase-baseline` refusing has no acceptance criterion.** AC5 covers only the validate side.
   - Fix: add an AC that `update-phase-baseline` refuses, names the unreadable subtask by clamped task-path, and writes nothing.
   - Related side effect: recursion adds every subtask to `$SCAN{unchecked}`. That includes subtasks that are readable but whose type cannot be determined (Workflow.pm:140), and any one of them now makes `update-phase-baseline` refuse for the whole repo. AC7 should add that `update-phase-baseline` still runs on this repo, or the plan should accept that refusal as intended.

5. **NFR4 containment only covers symlinked subtask directories.**
   - The top-level loop (`-d` follows symlinks, Workflow.pm:86) still enters a symlinked top-level task directory, and recursion now walks out-of-tree subtasks beneath it at any depth.
   - A symlinked phase file passes `-f` and is read by `status_get`.
   - Fix: say whether the top-level and file cases are in scope. If not, record them as a known limit rather than stating "traversal stays inside `implementation-guide/`" as a guarantee.

6. **FR4's output-wording clause cannot be tested as written.** `cwf-manage`'s printed unrecorded-count line does not say "top-level"; only the comments do (cwf-manage:842, Workflow.pm:53). The comment at cwf-manage:842 also says the output wording is the owner's (Task 285 FR15), kept verbatim.
   - Fix: limit FR4 to the comments. Strengthen AC4 so the count equals what the `record-phase-sets` migration reports for the same tree; Workflow.pm:53-55 already calls the migration's count authoritative.

```cwf-review
state: findings
summary: subtask classification contradicts itself for unparseable names; clamping the whole task-path would withhold every subtask row; unreadable-subtask outcome and update-phase-baseline refusal are unpinned or untested; symlink containment covers subtask dirs only
```