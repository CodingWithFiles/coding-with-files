# Task nesting is a call stack with register windows

## Index Entry
- **Summary**: A subtask is a procedure call — the parent's context is saved, the child gets its own window with a slice of the parent visible — and the return path is the part CWF does not yet have.
- **Applies-to**: .cwf/docs/context/**, .cwf/scripts/command-helpers/**, .cwf/templates/**
- **Applies-when**: a change alters how context crosses a parent/subtask boundary, in either direction.

## What a system metaphor is

A **system metaphor** is an Extreme Programming idea: one shared story about how
the system works, used to name things and to predict what should exist. It is
not decoration and not documentation of the obvious — a metaphor earns its place
by being *generative*, meaning it tells you something about the system you had
not already written down. If it only restates the design, delete it.

## The metaphor

Creating a subtask is a **procedure call**. Completing one is a **return**.

The sharper version comes from the SPARC processor's register windows. There,
each procedure gets a window onto a large register file, arranged so that:

- **globals** are visible to everyone;
- the caller's **outs** are physically the same registers as the callee's
  **ins** — arguments are passed by *overlap*, not by copying;
- **locals** are private to the frame;
- `save` opens a new window on call, `restore` closes it on return;
- and when windows run out, an **overflow trap** spills them to memory.

CWF maps onto this closely enough to be useful:

| SPARC | CWF |
|---|---|
| globals | `CLAUDE.md`, the conventions, the glossary — visible in every task |
| caller's outs / callee's ins | the structural map a subtask receives of its parent |
| locals | the subtask's own wf files |
| `save` | `/cwf-new-subtask` — the parent's context is set aside and a new window opens |
| `restore` | **half present**: the status write that ends a subtask pops it off the task stack, returning control to the parent (the return address, Task 283); the return *value* is still absent |
| overflow trap | `/compact` and `/clear` — spilling context that no longer fits |

## What the metaphor predicts

That last row is the whole reason to write this down. The metaphor has a
`restore`, and CWF had only half of one — the control-flow half now lives in the
task stack (`.cwf/docs/context/state-tracking.md` § "The Task Stack"), whose frames
are the call chain — so the metaphor predicts a missing piece before any code is
inspected:

> When a subtask finishes, the parent should receive a **return value**: a
> declared, structured summary of what the child produced, in the same
> mechanical way the child received the parent's context on the way down.

Today the downward path is fully specified (`.cwf/docs/context/tools.md`) and
the upward path is not. A parent resuming after subtask work re-reads the
child's files and reconstructs the answer, which is the workflow equivalent of
a callee leaving its result on the floor for the caller to find.

`j-retrospective.md` is the natural place for that return value and is the wrong
shape for it today: its Executive Summary prescribes *duration*, *scope
variance* and *outcome* — schedule and impact, addressed to a human reviewing
how the work went — where a return register needs *deliverables*: what now
exists, where, and what the parent may now rely on. The interface is declared
and stable; the audience is wrong.

## Where the metaphor breaks

State the boundary, or a metaphor starts being used as an argument:

- **Windows are fixed-size and CWF's are not.** A SPARC window is 24 registers;
  a subtask's context is however much it turns out to be. Nothing bounds it, and
  nothing spills it automatically.
- **The overlap is not physical.** SPARC passes arguments by *sharing* the same
  registers. CWF derives a map and hands it over — a copy, however small. Change
  the parent afterwards and the child's view is stale; a SPARC callee's `ins`
  cannot go stale, because they are the caller's `outs`.
- **Returns are not guaranteed.** A procedure returns exactly once. A subtask can
  be abandoned, superseded, or left Blocked; the parent cannot end over it, since
  the task stack pops only its top and the subtask gate holds the parent's exec
  phases, so an abandoned subtask is returned from by ending it (Cancelled).
- **Recursion is bounded by patience, not by a trap.** The overflow trap fires
  deterministically; `/compact` fires when a human or the harness decides.

Use the metaphor to ask "what would `restore` look like?", not to argue that CWF
must behave like a CPU.
