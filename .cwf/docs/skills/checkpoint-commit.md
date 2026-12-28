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

The script handles, in order: the already-closed refusal (a phase that reads as closed,
see [Where the gate runs](#where-the-gate-runs-task-333), is refused with exit 4; a later
edit to it is committed with the current phase's work) → privacy fix of the phase file → the closure gate → stage the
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
([seal](../glossary.md#seal)). The gate takes the same decision as `control`: an [agent
close](../glossary.md#agent-close) commits, and at the [round
limit](../glossary.md#round-limit) an owner condition refuses with its text and the
waiver line. It reads the chain's tip [seal](../glossary.md#seal) — git
commits, not phase-file records. Both `cwf-checkpoint-commit` and `cwf-set-status`
refuse with **exit 4**, *before* writing the status, and neither commits anything.

### Where the gate runs (Task 333)

1. **The helpers**, before they write the status: `cwf-checkpoint-commit` and
   `cwf-set-status`.
2. **At commit time**, whichever command commits: CwF's `commit-msg` part
   `16-cwf-closure`. It refuses a commit whose subject is a reviewed phase's checkpoint
   subject (any line of the message that starts one counts, as the hook cannot know which
   lines git will strip) when the gate refuses the work in that commit, or when the phase file or its
   review records differ between the commit and the disk (a finding deferred to
   `BACKLOG.md` needs its entry in the commit); a top-level task's squash that
   does not verify against its checkpoints branch; and a change of a v2.2 phase file's
   `Template Version` to one that keeps no rounds. A refusal reads
   `cwf-commit-closure-check: refusing to close 'f' — <cause>`, then `route: <what to do>`.
3. **Afterwards**: `workflow-manager control` and `cwf-checkpoint-commit` read a phase as
   closed only where the gate accepts its newest checkpoint commit, with the review
   records as they stand now. `control` prints why when it does not. A later passing seal
   of a closed phase reopens it, until it is closed again.

CwF has no option, variable or config key that skips the gate. Git has ways past the
commit-time check: `--no-verify`; `core.hooksPath` changed, unset or overridden with `-c`;
`commit-tree` with `update-ref`; `rebase`, `cherry-pick` and `am`; a fast-forward to a
commit made elsewhere; an `--amend` that rewords a commit into a checkpoint subject, or
that amends a squash; a checkpoint subject on a commit that does not hold the task's
directory; and a comment line inside a folded subject whose comment character
is given with `-c` or chosen by git. The third reading catches
each of them, or the next task's start does, for a squash. Two gaps nothing catches: a
checkpoints branch replaced by one whose headers never read 2.2, which looks like a task
from before v2.2; and an edit to the gate that also rewrites its recorded hashes, which
only a review of the diff shows. A subtask's squash is not judged: its parent's exec
chain reviews its work. `j-`'s own commit is not judged either: the squash closes `j-`.
Renaming a finished task's directory looks like a squash, and is
refused.

### Content after the round, and unresolved findings (Task 302.4)

The gate refuses when:

- **any work under review differs from the tip**, in the working tree or the index,
  or is untracked: a symlink or non-empty file below the top level that git does not
  ignore. An untracked file is committed with `cwf-seal work --add=<path>`, or removed
  or ignored; no waiver clears it. For the plan chain the work is the task's `a-`…`e-`
  phase files; for the exec chain, every tracked path except the task's `f-`…`j-`
  phase files, round output (`plan-reviews/`, `changeset-reviews/`) and
  `BACKLOG.md`. A plan phase's own file, and `j-`'s after its seal, may still differ in
  its **masked lines**: its Status and Next Action values and its review records. An
  entry the owner has just added to `.privgrep-allow` is not work to review (Task 347),
  so the refused commit it answers goes through: nothing else in that file may change, and
  the owner's [acceptance ledger](../glossary.md#acceptance-ledger) must hold the whole
  line, reason included; or
- **the tip review seal has unresolved findings**: every finding of a `findings`
  lens needs a flag (`cwf-record-finding-resolution`), and a `raised` flag goes to
  the owner.

Each refusal prints its cause and one route:

- commit the work with
  `.cwf/scripts/command-helpers/cwf-seal work <num> <letter> --co-developed-by='<Model> <model-id>'`
  (name a new file with `--add=<path>`) and run a review round; or
- the owner waives the range: ask them by
  [Putting an owner choice](security-review.md#putting-an-owner-choice).

If the owner does not answer, stop and wait for their own reply; do not carry on (`.claude/rules/cwf-owner-questions.md`).

**An unchanged phase closes with no round and no question.** A phase whose only
records are pre-seal ones (Review Anchor fields, `## Review:` blocks, disposition
records) has tip = baseline, and closes through one waiver.

**An [agent close](../glossary.md#agent-close)** (v2.2 tasks): when every fix of the
round is minor, or at the round limit, commit the phase first, then make the fixes; the
next reviewed phase's review covers them. A fix made before the commit is work after
the tip, and the gate refuses it. `workflow-manager control` says when this applies.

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
the task stack as they were. Fix each finding it names that is private; put one that is
generic to the owner by [Putting a privacy finding to the
owner](security-review.md#putting-a-privacy-finding-to-the-owner), then re-run the same
command, unchanged. A check that is itself broken (a broken scanner, privacy code that fails its
recorded hashes, or one that cannot run) refuses with **exit 1**, as nothing there is a
finding to fix. With the sandbox off, the acceptance ledger is not trusted and every
new `.privgrep-allow` line refuses: enable the sandbox and run
`cwf-claude-settings-merge` first. A failure after the status is written (a git hook
part's refusal, or the re-staging) shows as **exit 1** with its own message; the
status, the task stack and the staged phase file are put back first.

**A finding in a commit message.** Rewording is usually less work than asking:

- **Nothing is committed yet**: reword the message and commit again.
- **It is in the last commit**, not pushed: reword that commit with `--amend`.
- **It is further back, or pushed**: ask the owner, and suggest a history rewrite with
  `cwf-history-scrub`.

Where the words are generic and worth keeping, the owner may accept them instead, always
or for that one message. An entry for one message holds for its exact text: the same
commit made again, or amended with the text unchanged, passes; a reworded message is
checked afresh. A note of the findings of the last ask, with no private text in it, is
kept in the repository's git directory (`cwf-privacy-findings`) until the next ask.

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
