# Checkpoint Commit

After completing a workflow phase, create a checkpoint commit to preserve progress.

## Script (primary method)

Run `git status --untracked-files=all` first to see every untracked or unstaged
path — `git diff` alone misses untracked files and tracked-but-unstaged changes
that the commit will silently exclude. Stage only the f- to j- phase files, round
output and `BACKLOG.md`, the paths outside the exec chain
([seal](../glossary.md#seal), **Chains**); anything else is work under review, already committed with
`cwf-seal work` before the round ([The closure gate](#the-closure-gate)).
(v2.1 only) A v2.1 task stages its non-wf files before the script. Then run:

```bash
mkdir -m 0700 -p <scratch>/task-{task-num}
# Write the why-message to <scratch>/task-{task-num}/why.txt with the Write tool, then:
.cwf/scripts/command-helpers/cwf-checkpoint-commit {task-num} {phase-letter} --message-file=<scratch>/task-{task-num}/why.txt --co-developed-by='<AI-Model-Name> <model-id>'
```

`<scratch>` is the `scratch` path in the `CWF PATHS` block. The message is free
text, so it goes in a file, per "Free text goes in a file" under
[Prompt-free, portable command idioms](../conventions/shell-hygiene.md#prompt-free-portable-command-idioms).
The script reads it before any other step, removes it once the commit lands, and
wraps it at 72 characters, keeping your line breaks.

### Attribution

`--co-developed-by` is required, and names *you*: your model name and
exact model id as your system prompt states them.
If you do not know them, ask the owner — never guess or copy one from an earlier commit.
Every commit you write by hand ends with the same `Co-developed-by: <AI-Model-Name>
<model-id>` trailer as its sole final paragraph.

The script handles, in order: the already-closed refusal (a phase whose checkpoint
commit exists is refused with exit 4; a later edit to it is committed with the
current phase's work) → privacy fix of the phase file → the closure gate → stage the
wf file → privacy check → status update → commit with the exact subject `Task <num>:
Complete <phase stem, dashes as spaces> phase` → subject read-back (a hook that
rewrote the subject leaves the phase unclosed, with the subject to amend back to) →
`cwf-manage validate`.

If `validate` reports a **permission** violation, fix it on sight by running `cwf-manage fix-security` — do not defer it. A **sha256** violation is different: surface it, never smooth it. See `.cwf/docs/conventions/hash-updates.md#fix-permission-drift-on-sight`.

Example:
```bash
# why.txt written with the Write tool: "Implement the checkpoint commit helper script"
.cwf/scripts/command-helpers/cwf-checkpoint-commit 102 f \
  --message-file=<scratch>/task-102/why.txt \
  --co-developed-by='<AI-Model-Name> <model-id>'
```

## The closure gate

**A phase may not close over work no review or waiver covers, nor over findings no
one resolved.**

This is the normative statement, and it lives here because closure is what this
document owns. Everywhere else cites it.

The gate applies to the phases that keep rounds: `b`, `c`, `d` (the plan chain) and
`f`, `g`, `j` (the exec chain). For `j` it also refuses unread bookkeeping and any change
after the `j` seal but `j-`'s masked lines, and every `j` finding goes to the owner
([seal](../glossary.md#seal)). At the [round limit](../glossary.md#round-limit) the
gate takes `control`'s limit decision: an agent close commits, an owner condition
refuses with its text and the waiver line. It reads the chain's tip [seal](../glossary.md#seal) — git
commits, not phase-file records. Both `cwf-checkpoint-commit` and `cwf-set-status`
refuse with **exit 4**, *before* writing the status, and neither commits anything.

### Content after the round, and unresolved findings (Task 302.4)

The gate refuses when:

- **any work under review differs from the tip**, in the working tree or the index,
  or is untracked: a symlink or non-empty file below the top level that git does not
  ignore. An untracked file is committed with `cwf-seal work --add=<path>`, or removed
  or ignored; no waiver clears it. For the plan chain the work is the task's `a-`…`e-`
  phase files; for the exec chain, every tracked path except the task's `f-`…`j-`
  phase files, round output (`plan-reviews/`, `changeset-reviews/`) and
  `BACKLOG.md`; or
- **the tip review seal has unresolved findings**: every finding of a `findings`
  lens needs a flag (`cwf-record-finding-resolution`), and a `raised` flag goes to
  the owner.

Each refusal prints its cause and one route:

- commit the work with
  `.cwf/scripts/command-helpers/cwf-seal work <num> <letter> --co-developed-by='<Model> <model-id>'`
  (name a new file with `--add=<path>`) and run a review round; or
- the owner waives the range from their own terminal, with the `!` line the refusal
  prints ([Putting an owner choice](security-review.md#putting-an-owner-choice)).

If the owner does not answer, stop and wait for their own reply; do not carry on (`.claude/rules/cwf-owner-questions.md`).

**An unchanged phase closes with no round and no question.** A phase whose only
records are pre-seal ones (Review Anchor fields, `## Review:` blocks, disposition
records) has tip = baseline, and closes through one waiver.

**At the round limit** ([round limit](../glossary.md#round-limit)), in a v2.2 task,
when every finding is flagged and no owner condition holds, the commit is an [agent
close](../glossary.md#agent-close): commit the phase first, then make the fixes; the
next reviewed phase's review covers them. A fix made before the commit is work after
the tip, and the gate refuses it. Otherwise the owner's route is a waiver.
`workflow-manager control` turns all of this into its two lines; follow them.

If the owner does not answer, stop and wait for their own reply; do not carry on (`.claude/rules/cwf-owner-questions.md`).

**Do not route around it.** Writing a seal by hand because the gate is in the way is
the failure this gate exists to make visible; no phrasing of "the reviewers probably
would have been clean" makes it something else.

### The privacy check (Task 317)

Before the closure gate, `cwf-checkpoint-commit` replaces private locations in the
phase file and in its reports' Author Response regions (and, with a privacy scanner
configured, each listed term with its label). A broken scanner, or a location set
it cannot determine, refuses with **exit 1**. After the closure gate and staging, and
before the status is written, `cwf-privacy-check` scans the staged changes and the
composed message; a finding refuses with **exit 5**, leaving the phase In Progress and
the task stack as they were. Fix each finding it names; one the owner judges generic
they accept with `cwf-privacy-accept`, in their own terminal, and the checkpoint is
re-run. A check that is itself broken (a broken scanner, privacy code that fails its
recorded hashes, or one that cannot run) refuses with **exit 1**, as nothing there is a
finding to fix. With the sandbox off, the acceptance ledger is not trusted and every
new `.privgrep-allow` line refuses: enable the sandbox and run
`cwf-claude-settings-merge` first. A failure after the status is written (a git hook
part's refusal, or the re-staging) shows as **exit 1** with its own message; the
status, the task stack and the staged phase file are put back first.

The review rounds run the [privacy step](../glossary.md#privacy-step) before they open:
the changeset producer's exit 5 (`privacy-ask`) and 6 (`privacy-stop`) open no round.
A privacy refusal when preserve seals a round leaves it unsealed; the owner deletes the
unsealed round directory with `cwf-review-round-discard` and the round is redone.

## Manual Procedure (reference)

If the script is unavailable or you need finer control:

1. **Update status** in the current phase's workflow file, **through the helper**:
   ```bash
   .cwf/scripts/command-helpers/cwf-set-status \
       implementation-guide/{task-dir}/{workflow-file}.md Finished
   ```
   Not by hand. Editing `**Status**: Finished` directly walks past the closure
   gate above — which would make this "reference" procedure the documented way
   around it. `cwf-set-status` applies the same gate `cwf-checkpoint-commit` does.
   Update `**Next Action**` too if needed; that keeps `cwf-status` accurate
   throughout the task.

2. **Stage** the workflow file for the current phase:
   ```bash
   git add implementation-guide/{task-dir}/{workflow-file}.md
   ```

3. **Commit** with a "why"-focused message. Write it with the Write tool to
   `<scratch>/task-{N}/commit-msg.txt`, never on the command line (see "Free text
   goes in a file" in `.cwf/docs/conventions/shell-hygiene.md`):
   The subject must be exact: `CWF::Seal` finds a closed phase by it. `{phase}` is the phase file's stem with dashes as spaces, e.g.
   `Task 102: Complete implementation exec phase`.
   ```
   Task {N}: Complete {phase} phase

   <Brief explanation of why — what problem does this solve>

   Co-developed-by: <AI-Model-Name> <model-id>
   ```
   then:
   ```bash
   git commit -F <scratch>/task-{N}/commit-msg.txt && rm -f <scratch>/task-{N}/commit-msg.txt
   ```

4. **Validate** (post-commit guard):
   ```bash
   .cwf/scripts/cwf-manage validate
   ```
   If violations are reported, fix them before proceeding to the next skill. A
   **permission** violation is fix-on-sight — run `cwf-manage fix-security` now,
   do not defer it; a **sha256** violation must be surfaced, never smoothed. See
   `.cwf/docs/conventions/hash-updates.md#fix-permission-drift-on-sight`.

## Rationale

Checkpoint commits preserve incremental progress and enable retrospective squashing workflow (Step 10 in retrospective).

See `.cwf/docs/workflow/phases.md` for phase-specific commit guidance.
