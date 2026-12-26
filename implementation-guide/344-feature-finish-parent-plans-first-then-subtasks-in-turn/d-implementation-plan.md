# Finish parent plans first, then subtasks in turn - Implementation Plan
**Task**: 344 (feature)

## Task Reference
- **Tracker ID**: internal-344
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/344-finish-parent-plans-first-then-subtasks-in-turn
- **Template Version**: 2.2

## Goal
Implement Finish parent plans first, then subtasks in turn following the approved design and requirements.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends `Simple` (one more section in every `d-`, one more creation option) and a little `Efficient`; buys `Correct` (no exec on part of the subtasks)
- **Expected size**: 330
- **Existing code (from a-)**: see c-

## Planned Subtasks
none

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/SubtaskGate.pm` - the record's reader, the planned items in the gate's list, the order check, the wording (D2, D3, D5)
- `.cwf/scripts/command-helpers/workflow-manager.d/control` - the gate's first item as the next step (D4)
- `.cwf/scripts/command-helpers/template-copier-v2.1` - the order check and the reason (D5, D6)
- `.cwf/lib/CWF/Seal.pm` - a subtask's squash closes its last phase, as a top-level task's does (D4)
- `.cwf/templates/pool/d-implementation-plan.md.template` - the record's section, unfilled (D1)
- `.cwf/docs/workflow/decomposition-guide.md` - the rule (D8)

### Supporting Changes
Skills:
- `.claude/skills/cwf-new-subtask/SKILL.md` - the order, exit 5, the reason file
- `.claude/skills/cwf-new-task/SKILL.md` - exit 5 for a subtask number, by a link to the skill above
- `.claude/skills/cwf-task-plan/SKILL.md`, `.claude/skills/cwf-requirements-plan/SKILL.md`,
  `.claude/skills/cwf-implementation-plan/SKILL.md` - the `Alt` line plans the subtasks; the last also fills the record
- `.claude/skills/cwf-design-plan/SKILL.md`, `.claude/skills/cwf-testing-plan/SKILL.md`,
  `.claude/skills/cwf-implementation-exec/SKILL.md`, `.claude/skills/cwf-testing-exec/SKILL.md`,
  `.claude/skills/cwf-rollout/SKILL.md`, `.claude/skills/cwf-maintenance/SKILL.md` - with the three above, the shared `**Primary**` line
- `.claude/skills/cwf-retrospective/SKILL.md` - run `control` after the merge suggestion

Docs:
- `.cwf/docs/workflow/phases/planning.md`, `.cwf/docs/workflow/phases/requirements.md`,
  `.cwf/docs/workflow/phases/implementation-planning.md` - the decomposition transition; the last also describes the record
- `.cwf/docs/workflow/phases/testing-planning.md` - what comes after `e-`
- `.cwf/docs/workflow/workflow-overview.md`, `.cwf/docs/workflow/blocker-patterns.md` - one link each, and the mentions that go against the order
- `.cwf/docs/context/state-tracking.md` - when creating a subtask needs a reason
- `.cwf/docs/glossary.md` - "planned subtask", "out-of-order subtask", and the `Next phase:` text
- `.cwf/docs/reference/cwf-markdown-reader.md` - a row for the record's reader in the fence-rule roster
- `COMMANDS.md` - the order in "Typical Progression", and one link at `/cwf-new-subtask`

Recorded hashes and tests:
- `.cwf/security/script-hashes.json` - each recorded file above, in the commit that changes it, and an entry for the guide
- `t/planned-subtasks.t` (new), `t/workflow-manager-control.t`, `t/template-copier-stack.t`,
  `t/template-copier-branch.t`, `t/template-copier-collision.t`, `t/template-copier-base-path.t` - new
  cases, and parents whose planning is closed where a subtask is created
- `t/lib/CWFTest/Fixtures.pm` - one helper that makes such a parent

## Implementation Steps
### Step 1: Before any change
- [x] Write a scratch script that prints the gate's answer for every task directory in this repository, and
      keep its output, to compare at the end (AC4)

### Step 2: The gate (`SubtaskGate.pm`), tests first
- [x] `planned_subtasks($task)`: `CWF::IO::read_text` on the `d-` file, one `fence_map` and one `headings` pass,
      then D2's cases. `read_text` already refuses a symlink or a special file and says why: `absent` is no
      record, any other reason is damaged. A v2.0 task is absent. Causes are a fixed list; only a line
      number is added
- [x] `_branch_nums()`: a set of task numbers, or `undef` when git fails. Asked once per call, and only when a planned
      subtask is not in this checkout, so a task with no record starts no new process
- [x] `nonterminal_children`: the damaged item first, today's children next, then the planned ones not in this
      checkout: with a branch or unknown, then with none, each in the record's order
- [x] `format_blocked`: today's block (heading, child lines, closing text) stays word for word and is printed
      only when a child in this checkout blocks. The damaged record and the planned subtasks not in this
      checkout get a block of their own, with its own heading and D7's route
- [x] `out_of_order($num, $base)`: D5's causes in order. `CWF::Seal` is loaded inside it, as only creation
      needs it. A parent whose phase set is not `determined` gives one fixed cause, checked before the loop:
      an empty loop would find no cause. Each phase is judged in its own `eval`; a failure or an unclear
      answer is "cannot be judged". The subtask being created is left out of its siblings
- [x] The branch checked out counts when its number is a sibling's or lies beneath one
- [x] The module's documentation: what the gate now covers, and that creation is judged for order but refused
      only for want of a reason

### Step 3: Creation (`template-copier-v2.1`)
- [x] Parse `--out-of-order-reason-file` with the other options: `read_free_text_file(single_line => 1)`, then
      `record_free_text_ok`; a failure is exit 1, before anything is written
- [x] After `create_allowed`, for a number with a parent: no cause, go on; causes and no reason, print them,
      the rule's place and the option, exit 5; causes and a reason, print them as a warning
- [x] Only when a reason is to be recorded, and in `main`, before `copy_templates` makes the directory: the
      `a-` template must be in the selected set and `CWF::WorkflowFiles::task_reference_locate` must give it
      an `insert` and no `cut`; otherwise exit 2 with nothing written
- [x] In `copy_templates`, after `substitute_variables`, insert the reason line in `a-` where the same
      function says
- [x] Remove the reason file beside the description file; say so when the reason was not needed
- [x] Usage text and header comment: the option, and exit codes 4 and 5

### Step 4: The next step (`control`)
- [x] One function, called only for a task whose plan has a record (a damaged one counts): given the phase
      about to be named, the two lines of D4's table, or nothing when the gate lets the parent in
- [x] Use it where `Next phase:` is printed, and, after a last phase, for the parent's first phase that is not
      terminal. With no record, both print what they print today. A gate that dies, or a parent whose phase
      set is not determined, asks the owner, with fixed words
- [x] The header comment: the new second lines

### Step 5: Template, skills and docs
- [x] The `d-` template: `## Planned Subtasks` after `## Trade-offs`, with
      `<none | one line per subtask, in order: - {{taskNum}}.1: what it covers>`
- [x] The guide's section, then the links and the changed mentions listed above
- [x] The shared line, the same in nine skills: "Run the skill `workflow-manager control` names
      (`Next phase: …`) with `<task-num>`, or do as its `Next subtask: …` line says; if it names none, report
      its line to the user — do not guess a successor". TC-4.8 checks both names
- [x] AC1's search over docs, skills, templates and printed messages, its result kept in f-

### Step 6: Validation
- [x] Refresh the recorded hashes; `cwf-manage validate`
- [x] Repeat Step 1's script and compare
- [x] The full test suite, in the background

## Code Changes
The one part with a trap is the order inside `control` after a subtask's last phase: a parent with no record
adds nothing, and the parent's open planning phase comes before the record's content is judged, so an early
subtask does not report an unfilled record.

```
no record in the parent's plan: add nothing, stop            (unfilled or damaged is a record)
phase set not determined: say so, in fixed words, stop
phase  = parent's first phase whose status is not terminal   (none: add nothing)
lines  = gated(phase) ? gate's first item, by the table : none
answer = lines, or that phase's skill
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All steps done. The code of Step 2 was written before its tests. 574 production edit-lines against 330 expected.

## Lessons Learned
Count messages, module documentation and guide text in the expected size: here they were a large part of it.
