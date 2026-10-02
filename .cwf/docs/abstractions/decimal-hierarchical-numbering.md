# Decimal hierarchical numbering

## Index Entry
- **Summary**: A task's number *is* its position in the hierarchy — `1.2.1` is the first child of the second child of task 1 — so parentage is derived by string arithmetic, never stored.
- **Applies-to**: .cwf/lib/CWF/TaskPath.pm, .cwf/scripts/command-helpers/**
- **Applies-when**: a change touches task identity, numbering, branch or directory naming, or hierarchy resolution.

## What it is

Task numbers are dotted decimals of unbounded depth. The number carries the
structure: drop the last component and you have the parent; share a prefix and
you are siblings; extend it and you are a child.

The abstraction is *identity as address*. Because parentage is derivable, there
is no parent pointer to maintain, no index to rebuild, and no way for the
recorded hierarchy to disagree with the directory layout — the two cannot drift
because there is only one of them.

The invariant that makes the address unambiguous is **enforced**: at every task
level each task directory has a valid name, a number one level below its
parent's, and a number no sibling shares, and no task is a symlink. Every
enumeration checks the levels it reads (`CWF::TaskPath::check_task_level`), and a
breach stops the command with exit 65 (glossary: "broken task tree").

## Where it is realised

- `.cwf/lib/CWF/TaskPath.pm` — `get_parent`, `get_depth`, `find_children`,
  `find_siblings`, `find_ancestors` are all string operations on the number.
- Directory names `<num>-<type>-<slug>` and branch names `<type>/<num>-<slug>`,
  which is what lets a branch name resolve back to a task.
- `.cwf/task-stack`, which stores dirnames, the top task's task-path from the
  top-level task down, and checks each line against that path
  (`.cwf/docs/context/state-tracking.md` § "The Task Stack").

## Where it leaks

- **Numbers are positions, so they cannot be reordered.** Deciding that subtask
  `1.3` should have come before `1.2` means renaming a directory, a branch and
  every reference to it. In practice the order is append-only, which is a real
  constraint that the numbering never announces.
- **Depth is unbounded but the filesystem is not.** Nesting is limited by path
  length, and nothing checks it; a pathological depth fails somewhere far from
  the numbering code.
- **A number is not a name.** `1.2.1` says where a task sits and nothing about
  what it is, so every human-facing surface has to pair it with the slug — and
  the slug is capped at 50 characters, which is why a directory name sometimes
  cannot carry the task's full subject.
- **A broken tree stops everything, not just the broken task.** The check runs on
  every level an enumeration reads, so one misnumbered directory anywhere halts
  resolution of any task until it is renamed. That is deliberate (a guess about
  "task N" is worse than a stop), but it means the repair is a precondition of
  all other work.
