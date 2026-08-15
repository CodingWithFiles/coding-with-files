# Structural-map context inheritance

## Index Entry
- **Summary**: A subtask receives its parent's context as a structural map — headings, line ranges and Read parameters — rather than the parent's text, so the agent decides what to read in full.
- **Applies-to**: .cwf/scripts/command-helpers/**, .cwf/docs/context/**, .cwf/templates/**
- **Applies-when**: a change alters what a subtask is told about its parent, or how that information is produced.

## What it is

Inheritance passes a **description of** the parent's workflow files, not their
contents. The child receives each parent file's headings, the line range each
occupies, and the arguments needed to read any of them — roughly 50-100 tokens
per parent, against 500-1000 for the text itself.

The abstraction is *addressing, not copying*. The parent file remains the single
place the content lives; the child gets a way to reach it and an agent's
judgement about whether it needs to.

## Where it is realised

- `.cwf/scripts/command-helpers/context-inheritance-v2.1` builds the map.
- `.cwf/docs/context/tools.md` states the downward contract.
- The workflow templates carry the `**Parent Task**` field the map hangs off.

## Where it leaks

Three places, and each is a real cost rather than a wart to tidy away:

1. **It is one-directional.** The map describes a parent to a child. There is no
   corresponding map describing a completed child to its parent, so a parent
   resuming after subtask work re-derives what happened from files rather than
   receiving it. See `.cwf/docs/system-metaphors/task-nesting.md`, which is where
   that asymmetry is named and reasoned about.
2. **Line ranges are positional.** They are computed when the map is built. Edit
   the parent afterwards and the ranges are stale — correct as addresses into a
   file that has moved on. Nothing detects this; the reader notices or does not.
3. **"Decides what to read" is a judgement, not a contract.** An agent that
   reads every mapped range costs more than one that read the parent whole, and
   nothing in the mechanism prevents it. The saving is behavioural, so it is
   real on average and not guaranteed in any single run.
