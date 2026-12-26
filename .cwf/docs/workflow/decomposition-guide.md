# Task Decomposition Guide

Task decomposition breaks large tasks into focused subtasks, for risk isolation and manageable scope. The subtasks are done one at a time, after the parent's plans: see [Parent First, Then Subtasks in Turn](#parent-first-then-subtasks-in-turn). The CWF system supports infinite hierarchical nesting using decimal notation.

## Universal Decomposition Signals

Decompose a task when **2 or more** of these signals trigger:

### 1. Time Signal
- **Trigger**: Estimated >1 week for a phase OR >1 month for entire task
- **Why**: Long durations increase risk, reduce feedback speed, and delay value delivery
- **Action**: Break into subtasks that can complete in <1 week per phase

### 2. People Signal
- **Trigger**: Requires >2 people working on different parts simultaneously
- **Why**: Coordination overhead grows quadratically with team size; a task that needs so many hands is too large
- **Action**: Decompose along natural work divisions; the subtasks are still done in turn

### 3. Complexity Signal
- **Trigger**: Involves 3+ distinct technical concerns or architectural components
- **Why**: Mixing concerns increases coupling, reduces testability, and complicates understanding
- **Action**: Separate concerns into focused subtasks (e.g., data model, API, UI into separate tasks)

### 4. Risk Signal
- **Trigger**: Contains high-risk components that need isolation for mitigation
- **Why**: Risk isolation enables focused validation, easier rollback, and contained blast radius
- **Action**: Extract risky components into separate subtasks with their own validation

### 5. Independence Signal
- **Trigger**: Parts can be worked on separately without constant coordination
- **Why**: Independent parts are easier to review, test and undo on their own
- **Action**: Split into subtasks that have minimal inter-dependencies

## Parent First, Then Subtasks in Turn

**Unless there is a very strong benefit in doing otherwise:**

1. Finish all of the parent's planning phases (`a-` to `e-`).
2. Then create the subtasks and do them one at a time: create one, end it, merge it into the parent's
   branch, then create the next.
3. Only when all of them have ended, start the parent's exec phases (`f-` on).

**Why**: the parent's design decides what its subtasks are, so one created earlier is planned against a
guess. And CwF does not support concurrent tasks well: two subtasks side by side each miss the other's work.

**A very strong benefit** is, for example, a short trial whose answer the parent's design needs. "It would be
quicker" is not one. If you cannot name the benefit in a sentence, keep to the order.

### The list of planned subtasks

The parent's `d-implementation-plan.md` says which subtasks it plans, in the order they are to be done:

```markdown
## Planned Subtasks
- 7.1: move the reader into its own module
- 7.2: switch the callers over
```

or the single word `none`. CwF reads this section, so keep its form: each item starts with the subtask's full
number and a colon; indented lines under an item go on with it; nothing else belongs there.

### What CwF checks

- **The parent's exec** (`f-` on) is refused while a listed subtask is not in the checkout, while any subtask
  there has not ended, or while the list cannot be read. A plan without the section, made before CwF had it,
  lists nothing and is held only by the subtasks that exist.
- **`workflow-manager control`** names the next listed subtask before it names the parent's exec, and, once a
  subtask is complete, says what the parent does next.
- **Creating a subtask out of order** is refused until you give a reason: while a planning phase of the parent is
  not closed, or while another of its subtasks has not ended and been merged. Write the benefit to a file, as one line, and pass
  `--out-of-order-reason-file=<path>`; CwF warns, creates it, and records the reason in the subtask's
  `a-task-plan.md`. A subtask that the list does not name may be created once the planning is closed.

### Changing the list

Edit the section on the parent's branch, then commit the edit as exec work, so that `f-`'s review sees it:

```bash
.cwf/scripts/command-helpers/cwf-seal work <parent-num> f --co-developed-by='<Model> <model-id>'
```

During `g-` or `j-`, use that letter in place of `f`. To drop a subtask, remove its item, or write `none` if it was the
only one. This works between subtasks too, and leaves the parent's planning closed.

## Hierarchical Numbering System

Tasks use decimal notation showing parent-child relationships:

- **Level 1**: 1, 2, 3 (main tasks)
- **Level 2**: 1.1, 1.2, 1.3 (subtasks of task 1)
- **Level 3**: 1.1.1, 1.1.2, 1.1.3 (micro-tasks of subtask 1.1)
- **Unlimited depth**: 1.1.1.1, 1.1.1.1.1, etc.

Directory structure mirrors numbering:
```
implementation-guide/
  1-feature-authentication/
    1.1-chore-database-schema/
      1.1.1-feature-user-model/
      1.1.2-feature-auth-tokens/
    1.2-feature-password-reset/
```

## Context Inheritance

See `.cwf/docs/workflow/workflow-overview.md` for context inheritance details.

## When NOT to Decompose

Avoid decomposition when:
- Task is already focused (0-1 decomposition signals)
- Overhead of coordination exceeds benefit
- Natural boundaries don't exist (forced decomposition creates artificial coupling)
- Team lacks capacity to manage additional tasks

## Creating Subtasks

In the order above, use `/cwf-new-subtask <parent-num> <num> <type> "description"`:
```bash
# Create subtask 1.1 under parent task 1
/cwf-new-subtask 1 1.1 chore "Database schema setup"

# Create subtask 1.1.1 under parent task 1.1
/cwf-new-subtask 1.1 1.1.1 feature "User model"
```

Each subtask gets the workflow files its task type expects, with an explicit parent
reference for context inheritance. For which files that is, see
[Default Phase Sets](../skills/task-type-inference.md#default-phase-sets) — the table
under test, rather than a count restated here that goes stale the next time a type
changes shape.
