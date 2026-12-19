# The wf phase

## Index Entry
- **Summary**: A lettered unit of work (a-j) that owns one file, one skill and one question, and hands over by writing that file — not a stage in a pipeline that must run in order.
- **Applies-to**: .claude/skills/cwf-*/**, .cwf/docs/workflow/**, .cwf/templates/**
- **Applies-when**: a change adds or alters a workflow phase, the skill that drives one, or the phase file one produces.

## What it is

A phase is the triple **(letter, file, skill)**: `c` owns `c-design-plan.md` and
is driven by `/cwf-design-plan`. It answers one question — what should this be?
how will we test it? what happened when we built it? — and it hands its answer
on by *writing its file*, never by passing state in a conversation.

The consequence worth naming: the file **is** the interface. A phase can be
resumed in a new session, reviewed by a subagent that never saw the previous
phase, or re-run after a correction, because everything it produced is on disk
in a known place under a known name.

Phases are *not* a linear pipeline. The workflow is a state machine with
outcome-dependent transitions: testing can return to implementation, design can
return to requirements, and a phase whose task type does not include it is
simply absent rather than skipped.

## Where it is realised

- `.claude/skills/cwf-<phase>/SKILL.md` — one skill per phase.
- `.cwf/docs/workflow/phases/` — the per-phase guidance the skills point at.
- `.cwf/templates/pool/<letter>-<name>.md.template` — the file's shape.
- `.claude/rules/cwf-workflow-files.md` — the rule that a wf file is written
  through its skill and not edited directly.

## Where it leaks

- **The letter encodes an expected order that the state machine does not
  enforce.** `a` through `j` reads as a sequence, and most tasks do run it as
  one, so a genuinely non-linear route looks like a mistake to a reader
  scanning the directory.
- **"One phase, one file" does not hold for any reviewed phase.** `f` and `g`
  produce a file *and* a changeset in the working tree; the file records what
  happened, but the actual product of the phase is the diff. Since Task 251 the
  reviewed **plan** phases leak the same way for a different reason: each
  produces a sidecar `<plan_type>-review-reports.md` in the task directory
  alongside its wf file, holding what the reviewers said. So a downstream
  consumer that treats the wf file as the whole output of a phase is incomplete
  for `b`, `c` and `d` as well as `f` and `g` — and the two leaks have different
  shapes, a tracked sidecar for the plan reviews against in-file sections for the
  exec ones. The three consumers that select task files by letter
  (`cwf-checkpoint-commit`, and both `Stop` hooks, via `[a-j]-*.md`) see the wf
  file and not the sidecar.
- **An agent-closed phase leans on the next reviewed phase.** A phase closed by
  [agent close](../glossary.md#agent-close) has fixes no round of its own reviewed,
  made after its checkpoint commit; the next reviewed phase's changeset names them
  (`note agent-closed`), so that phase's review completes the earlier one. Skipping
  or reordering the later phase leaves those fixes unreviewed.
- **Phase state lives in two places**: the `**Status**` field inside the file and
  the file's existence. They can disagree, and `workflow-manager status` exists
  partly to notice when they do.
