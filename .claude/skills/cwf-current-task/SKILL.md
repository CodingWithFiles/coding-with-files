---
name: cwf-current-task
description: Manage the current task stack for context tracking
user-invocable: true
allowed-tools:
  - Bash
---

## Your task

This skill manages the task stack in `.cwf/task-stack` which tracks the current working context.
Its rule (format, order, `DETACHED`, what changes it) is stated once, in
`.cwf/docs/context/state-tracking.md` § "The Task Stack"; read it before repairing a stack.

Parse user arguments and delegate to the task-stack script:

- **No args**: Show current stack and what is wrong with it → call `task-stack list`
- **push <task>**: Push a task where creation would put it (a top-level task onto an
  empty stack, a subtask onto its parent) → call `task-stack push <task>`
- **pop**: Pop the top line, whatever it is (a repair) → call `task-stack pop`
- **peek**: Show current task → call `task-stack peek`
- **clear**: Clear entire stack (a repair) → call `task-stack clear`
- **size**: Show stack size → call `task-stack size`
- **sync**: Make the stack what the checked-out branch implies → call `task-stack sync`

`push`, `peek` and `size` refuse a corrupt stack, naming the line; `pop`, `clear`,
`list` and `sync` are how it is repaired.

Use the Bash tool to call:
```bash
.cwf/scripts/command-helpers/task-stack {operation} [args]
```

Display the output to the user.

## Examples

**Show current stack:**
```
User: /cwf-current-task
→ Displays the stack, bottom first, and reports what is wrong with it
```

**Push a task:**
```
User: /cwf-current-task push 34
→ Pushes 34-feature-add-task-stack-script onto an empty stack
```

**Pop a task:**
```
User: /cwf-current-task pop
→ Removes and displays top task from stack
```

**Clear stack:**
```
User: /cwf-current-task clear
→ Empties the entire stack
```

## Notes

- Stack is stored in dirname format (e.g., `34-feature-add-task-stack-script`), bottom
  first; the top-level task, then each subtask down to the current one
- Creating, ending and deleting a task, and switching branch, keep it in step; see
  `.cwf/docs/context/state-tracking.md` § "The Task Stack"
- Task context inference reads the top; a corrupt stack gives `confidence: error`
- DO NOT directly edit `.cwf/task-stack` - always use this skill
- File is gitignored (user-specific workspace state)
