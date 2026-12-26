# Finish parent plans first, then subtasks in turn - Design
**Task**: 344 (feature)

## Task Reference
- **Tracker ID**: internal-344
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/344-finish-parent-plans-first-then-subtasks-in-turn
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for Finish parent plans first, then subtasks in turn.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- The subtask gate (`.cwf/lib/CWF/SubtaskGate.pm`): changes. It also answers for planned subtasks, and for
  the order of creation, which its documentation rules out today. Its three callers print what it
  returns and stay as they are, which is why the rule goes here.
- `workflow-manager gate`: stays.
- `workflow-manager control`: changes. It asks the gate before it names a gated phase.
- The creation path: `template-copier-v2.1` changes (the order check and the reason); `task-workflow
  create` stays, as it passes its arguments on; `/cwf-new-subtask` changes to match.
- `.cwf/docs/workflow/decomposition-guide.md`: changes. It becomes the rule's one home, and its two
  arguments for parallel work go.
- The phase docs and skills that offer subtasks: change by one link each. The nine phase skills that
  share the `Next phase:` line change that line alike, and its test (TC-4.8) with it.
- The `d-` template: changes. It gains the record.
- Not named in a-: `.cwf/docs/glossary.md` (entries for "planned subtask" and "out-of-order subtask",
  and the `Next phase:` text) and `.cwf/docs/context/state-tracking.md` (when creation is refused)
  change. `CWF::TaskStack` stays: it keeps its rule and refuses first. `CWF::Seal` already says whether a
  phase is closed; it changes only so that a subtask's squash closes its last phase.

### D1: The record is a section of `d-`
- **Decision**: `## Planned Subtasks` in `d-implementation-plan.md`, after `## Trade-offs`. Its body is
  either the word `none`, or one item per planned subtask, in the order they are to be done:

  ```
  - 344.1: what it covers, in free words
  - 344.2: what it covers; a long item goes on
    in indented lines
  ```

  The template starts it as one placeholder line in angle brackets that shows both forms.
- **Rationale**: every task type has a `d-`; its review covers the record; a person can edit it. A subtask
  is matched by number only, since its description may change when it is created.
- **Trade-offs**: buys `Correct` with one line in every new `d-`, a small cost in `Simple`. A separate
  file, or a header key, would be easier to read by code, but further from the plan it belongs to.

### D2: How the record is read
- **Decision**: one reader in `SubtaskGate`, giving one of three answers:
  - **absent**: the plan has no such section, or the task has no `d-`. The present rule alone applies.
  - **a list**, perhaps empty (`none`).
  - **damaged**, with a cause from a fixed set of messages and at most a line number.
- Headings come from `CWF::MarkdownParser`, in one pass and outside code fences, as `cwf-exec-size`
  already reads another section of this file. Blank lines are ignored. Damaged is:
  - the section twice, or with nothing in it, or still holding its placeholder;
  - no exact level-2 heading, but one at any level whose text, with case, spaces and hyphens ignored,
    is `plannedsubtask` or `plannedsubtasks`;
  - a line that is neither an item, nor an indented continuation of one, nor `none` alone;
  - an item whose number is not a direct child of this task, or is listed twice;
  - no heading outside a code fence, but one, exact or near, inside one, whether or not the fences pair up:
    a later block can close a forgotten fence. The cause gives the heading's line. A plan that only quotes
    the heading is held too;
  - a line holding a control character;
  - a `d-` that is not a regular file, or that cannot be read.
- **Trade-offs**: `Correct` over `Simple`. Any other misspelling of the heading reads as absent, the same
  known limit as a record removed whole (b-). An old plan that has a `## Subtasks` section, as
  Task 302's has, is absent, not damaged; no `d-` in this repository has the new heading.

### D3: The gate waits for every planned subtask
- **Decision**: `nonterminal_children` returns one list, in one order:
  1. the damaged record, when it is, with its cause;
  2. the unfinished children in this checkout, as today, planned or not;
  3. the planned subtasks that are not in this checkout but have a local branch, or whose branch
     could not be looked up;
  4. the planned subtasks that have neither.

  `format_blocked` words them. The words for 3 are "end it on its branch, then merge it", since its
  status is not read; for a failed lookup, "merge its branch if it has one, otherwise create it", with
  the failure named; for 4, "create it, or drop it: remove its line from the record, or write
  `none` if it is the only one".
- **Rationale**: the gate entry, the phase commit and the squash all call this one function. With this order
  the first item is always the next thing to do: a subtask that exists comes before one to create.
- **Trade-offs**: the function's name now says less than it does. Renaming it touches every caller and
  test for no gain in behaviour, so its documentation says what it covers.

### D4: The named next step is the gate's first item
- **Decision**: `workflow-manager control`, about to name a phase that the gate guards, first asks the gate,
  if the plan has a record. When the gate holds the parent, it prints the first item instead:

  | First item | First line | Second line |
  |---|---|---|
  | damaged record | `ask-user` | the cause, and no phase |
  | unfinished, in this checkout | `continue` | `Next subtask: 344.1 is unfinished: go on with it on its branch` |
  | on its own branch only | `ask-user` | `Next subtask: 344.1 is on its own branch: end it there, then merge it` |
  | branch lookup failed | `ask-user` | `Next subtask: 344.1: merge its branch if it has one, otherwise create it`, and that the branches could not be read |
  | no branch | `continue` | `Next subtask: /cwf-new-subtask 344 344.1 (described under "Planned Subtasks" in the parent's d-)` |

- After a subtask's last phase the first line is always `ask-user`, as today, since the merge comes first
  and is the owner's. If the parent's plan has a record, the message line goes on after "Task
  complete": "once it is merged into 344, next:", then the parent's step. That is the first bullet's rule
  applied to the parent's first phase that is not terminal: if the gate guards that phase and holds the
  parent, the table's item; otherwise that phase. So a parent still being planned gets its open planning
  phase. The subtask's own checkout holds the parent's plan and the
  earlier siblings, so nothing is read from another branch.
- The shared line of the nine phase skills follows `Next subtask:` as it follows `Next phase:`; the printed
  line itself says where the subtask's description is. `/cwf-retrospective` runs `control` after
  it suggests the merge, and reports its line.
- **Trade-offs**: `Correct` over `Efficient`: one more read of the plan when a guarded phase comes next.
  With no record nothing changes, although the gate may then refuse the phase that is named, as today.

### D5: Creation judges the order after the stack does
- **Decision**: in `template-copier-v2.1`, straight after the stack's own check and before anything is
  written, a subtask is checked for order. The causes are, in this order:
  - each planning phase of the parent that is not closed. Closed is what `CWF::Seal` says, or a
    status of Skipped or Cancelled. One that cannot be judged counts as open: the message says only
    that, names the file, and points to `workflow-manager control` for the detail. A parent whose phase
    set cannot be determined is one such cause, and is not read as having no open phase;
  - each sibling that is in this checkout and unfinished;
  - each sibling that has a local branch and is not in this checkout;
  - the sibling whose own branch is checked out, ended or not: it is not merged yet, and the new
    subtask would start from it;
  - that the local branches could not be read.
- With no cause nothing changes. With one, and no reason, it prints the causes and the way to give a
  reason, writes nothing, and exits with a code of its own (5). With a reason it warns and creates.
- **Trade-offs**: up to five phase judgements for each subtask created, a cost in `Efficient` that comes
  once per subtask.

### D6: The reason goes in the subtask's own plan
- **Decision**: `--out-of-order-reason-file=<path>`, read as the description file is (one line, from the
  task's scratch directory) and checked with `record_free_text_ok`. It is written as one line in the
  new subtask's `a-`, under `## Task Reference`: `- **Out-of-order Reason**: <reason>`, after the template's
  own variables are filled in, so that nothing in the reason is taken for one. A subtask in order has
  no such line; a reason given for one is not recorded, and the output says so.
- The file is removed after every creation, recorded or not, and kept on a refusal, so an old reason
  cannot serve a later subtask and a retry still works.
- The agent may give the reason. The skill tells it to state the benefit, and to create the subtask in
  order when it cannot name one.
- **Rationale**: the subtask's plan is committed with it, and is what its reviewers read. A copy in the
  parent would be a second record of one fact.
- **Trade-offs**: `Simple` over a stricter control. The owner chose a warning, not an approval.

### D7: The record is changed by editing it
- **Decision**: no new command. After the planning is finished, the line is edited in `d-` on the parent's
  branch and committed with `cwf-seal work <parent> f`, or with the letter of the exec phase under way.
  That works between subtasks too: it needs no open phase, only one whose review range covers `d-`, and
  f-'s does, so f-'s review sees the edit. FR3's refusal and the guide name this route.
- **Trade-offs**: `Simple` and `Efficient` over a helper for a one-line edit. An uncommitted edit opens the
  gate, but the phase cannot close over it.

### D8: One home for the rule
- **Decision**: a section `## Parent First, Then Subtasks in Turn` in the decomposition guide: the order,
  the two reasons, an example of a strong benefit (a short trial whose answer the parent's design needs),
  what CwF checks, and how the record is changed. Every other file links to it once, the two glossary
  entries included.
- Shipped text says "ended and in this checkout" where b- says "settled", since the glossary already
  uses that word of a finding.
- The People and Independence signals stay as signals that a task is too large, and no longer promise
  parallel progress. `COMMANDS.md` moves "Decompose" after the planning phases. The `Alt` lines of the
  planning skills say to plan the subtasks and record them in `d-`.
- **Trade-offs**: `Simple`: links, not copies.

## System Design
### Component Overview
- **`CWF::SubtaskGate`**: reads the record; says what holds a parent; says what makes a creation out of
  order; words the messages.
- **`workflow-manager control`**: turns the gate's first item into a next step.
- **`template-copier-v2.1`**: refuses or records an out-of-order creation.
- **The `d-` template**: starts the record.
- **The decomposition guide**: states the rule.

### Data Flow
1. The parent's `d-` names its planned subtasks; its review covers them.
2. `control` after `e-`: record → gate → `Next subtask: /cwf-new-subtask …`.
3. Creation: stack check → order check → files, with the reason line if one was needed.
4. The subtask ends; `control` in its checkout names the parent's next step; the owner merges.
5. When none is left, `control` names the parent's exec, and the gate lets it in.

## Interface Design
### `CWF::SubtaskGate`
| Function | Returns |
|---|---|
| `planned_subtasks($task)` | `undef` when absent; else `{ nums => [...] }` or `{ damaged => $cause }` |
| `nonterminal_children($num, $base)` | as today, plus items `{ num, absent => 1, branch => 1, 0 or undef }` and `{ damaged => $cause }`, in D3's order |
| `out_of_order($num, $base)` | the list of causes, as text ready to print; empty when in order. Its unfinished siblings are judged by `task_is_terminal`, as the gate judges them |

One private helper lists the task numbers that have a local branch, for D3 and D5: names from
`for-each-ref` over `refs/heads/`, numbers from `CWF::TaskPath::parse_branch`. Checkpoints
branches count: one alone means that the subtask was made and is not merged.

### Text that is printed
Only task numbers that passed the number pattern, phase file names from the task's own phase set, line
numbers, and fixed words. No description, branch name, raw record line or message of `CWF::Seal` is
printed by the new code, so there is nothing to withhold. A test uses a commit subject, a file name and
a record line that read as instructions.

## Constraints
- A v2.0 parent has no `d-` that CwF reads, and behaves as today.
- `script-hashes.json` is refreshed in the commit that changes each recorded file.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes, all small and sharing one module
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

One signal: no decomposition.

## Validation
- [x] Design review completed
- [x] The three callers of the gate need no change (checked by their tests)
- [x] The gate's answer for every task directory in this repository is the same before and after

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed, with two corrections found by f-'s review: a heading inside any fence is damage, and a checkpoints branch counts as the subtask's branch. `CWF::Seal` also had to change.

## Lessons Learned
A reader that opens a gate must say what it does with text it cannot place, not only with text that is malformed.
