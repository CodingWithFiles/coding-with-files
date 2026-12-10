# Checkpoint Commit

After completing a workflow phase, create a checkpoint commit to preserve progress.

## Script (primary method)

Run `git status --untracked-files=all` first to see every untracked or unstaged
path — `git diff` alone misses untracked files and tracked-but-unstaged changes
that the commit will silently exclude. Stage any non-wf files changed in this
phase, then run:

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

The script handles: status update → stage wf file → formatted commit → `cwf-manage validate`.

If `validate` reports a **permission** violation, fix it on sight by running `cwf-manage fix-security` — do not defer it. A **sha256** violation is different: surface it, never smooth it. See `.cwf/docs/conventions/hash-updates.md#fix-permission-drift-on-sight`.

Example:
```bash
git add .cwf/scripts/command-helpers/new-script   # stage non-wf files first
# why.txt written with the Write tool: "Implement the checkpoint commit helper script"
.cwf/scripts/command-helpers/cwf-checkpoint-commit 102 f \
  --message-file=<scratch>/task-102/why.txt \
  --co-developed-by='<AI-Model-Name> <model-id>'
```

## The closure gate

**A phase whose review round produced no evidence at all may not be closed.**

This is the normative statement, and it lives here because closure is what this
document owns. Everywhere else cites it.

An **evidence-free round** is a round that *was launched* — the phase records a
`**Reviewers launched**` roster, or at least one lens carries a `**State**:` line
— and in which **no** lens recorded a terminal state (`no findings` or
`findings`). Five `capture-absent` sections is the canonical case; so is a mix of
`capture-absent` and `error`, and so is a roster with no sections at all. A round
that cannot be judged at all — an unreadable file, an unclosed fence, an unusable
roster — is refused on the same footing.

### An over-cap halt is refused here too, and that is the point

A phase halted over the review cap records `## Changeset Review — Code (Halted)`.
This gate refuses a halted phase **whatever else the file carries** — no lens
sections, as when no reviewer ran, or lens sections from an earlier round, which
would otherwise read as a partial round and close. `cwf-checkpoint-commit` exits
`4` and writes nothing, and `cwf-set-status … Finished` refuses.

A disposition record that **does not verify** — edited after it was written, or
not written for this file — is refused before its kind is read, as
`disposition-unverified`. Its remedy is a fresh halt over it, then a route.

**This is deliberate, and it is not a fault to route around.** It is the point at
which a human steps in, at exactly the place the process left the rails. A
halted phase is one whose review status is *undecided*; committing it as though
the phase were done would be recording a decision nobody made.

**The remedy is a route, never a hand-rolled commit.** Take one of the four
(`.cwf/docs/skills/security-review.md` § "The over-cap halt") and the gate opens
on its own terms: with no lens evidence, a `(Deferred)` record makes the round
`ROUND_PARTIAL` and a `(Waived)` record makes it `ROUND_COMPLETE`, because the
disposition **is** the round's evidence. Reviewing the code for real is the
fourth and best route: it produces ordinary lens sections, and `--clear` records
the bar as `(Reviewed)`, which is not itself evidence.

An off-record evidence marker does **not** clear this. The marker is for a round
that genuinely happened off the record; a halt is a round that did not happen.

Both `cwf-checkpoint-commit` and `cwf-set-status` refuse such a closure with
**exit 4**, *before* writing the status, and neither commits anything.

**The boundary, stated so it is not mistaken for an oversight**: one terminal lens
among four `capture-absent` **closes**. The rule is about a round that produced
*no* evidence, not one that produced *poor* evidence. A project that wants the
stricter reading configures it — see below.

### Content after the round, and unresolved findings (Task 302.4)

**A phase may not close over content no reviewer saw, nor over findings no one
resolved.** Above the evidence-free floor, three gates read the phase's latest
review round, in this order. Each refuses with **exit 4** from both entry points
and names the phase, the reason and the route out:

- **`f-`/`g-` — content after the round.** The probe
  (`security-review-changeset --probe`) measures what differs from the round's
  reviewed end: the working tree, and what is staged. Recording the round itself
  (its lens sections, `Run key:`, roster and status — each only in its strict
  form) is not a change; any other edit is.
  - `post-round-change` — re-run the review step (the **fix round**, which reviews
    only what changed), or the owner waives the round
    ([Putting an owner choice](security-review.md#putting-an-owner-choice)).
  - `round-end-unusable` — the round's record is missing, edited, unstaged, or not
    the one the phase file names: re-run the review step.
  - `post-round-probe-failed` — the check itself failed. Fix a cause it names (for
    example a clean filter); otherwise put the waiver to the owner and wait. Do not
    retry closure.
    If the owner does not answer, stop and wait for their own reply; do not carry on (`.claude/rules/cwf-owner-questions.md`).
- **`d-` — the plan as reviewed.** The implementation plan, its review record
  masked, must equal the plan the latest round reviewed. An edit after the round
  refuses `post-round-change`; an unusable or stale round record refuses
  `round-end-unusable`. A `d-` with no plan round recorded is governed by the gates
  above only.
- **`d-`/`g-` — findings.** Every `findings` lens needs at least one flag
  (`cwf-record-finding-resolution`) — one per finding is the procedure, not
  something the code counts — and every flag must be `backlog` with its
  `BACKLOG.md` entry. Otherwise `finding-unresolved`, whose route is one of:
  record the flags; the owner (a `raised` flag — waive or re-review); or the fix
  round (every open flag `applied`). In `g-`, a launched lens that is not terminal
  refuses `round-not-terminal`.

The owner's waiver of the round clears all of these except `round-end-unusable`.
A third review round opens only at the owner's choice: the run-boundary helpers
stop with exit 3 (`third-round-needs-owner`) or exit 4 (the count failed) until a
re-review record names the latest round. The owner gives either answer through
[Putting an owner choice](security-review.md#putting-an-owner-choice). `workflow-manager control` turns all of this into its two
lines; follow them.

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
A round discarded by the owner (`cwf-review-round-discard`) leaves the phase file naming
a run that no longer exists, which closure refuses as `round-end-unusable` until the
round is redone.

**A round with no record** (Task 322). Every round of the phase must have a record, so
a run directory whose `round` file was never written refuses closure with exit 1,
`round <key> has an unusable record (record-absent)`:
- **The latest round:** re-run the review step; the new round writes a usable record.
  If that halts over the cap, the owner waives the window as for any halt; the next
  round then opens after it, and that round's waiver covers the one with no record.
  A round with no record is never waived itself.
- **Any earlier round:** no re-run can write its record. The owner's waiver of the
  latest round covers it: a [waiver](../glossary.md#code-review-waiver) of a recorded
  round settles every earlier round with no record, findings included, and nothing
  after it.

A waiver settles only a missing record. A record that is present but does not parse or
verify stays an integrity refusal, and so does a missing record that git still holds in
the index, `HEAD` or any commit since the task's baseline (`record-deleted`): the
refusal prints the `git show` and `git checkout` commands that show and restore it.
Every closure of a waived phase prints one line per covered round:
`round <key>: no record; covered by the owner's waiver of round <latest key>`. The
privacy check reads a covered round's reports whole and rewrites none; private text
there is fixed by hand, or the owner discards that round.

**At the round limit** ([round limit](../glossary.md#round-limit)), in a v2.2 task,
one decision replaces the post-round and findings gates. When every finding is
flagged and no owner condition holds, the commit is an [agent
close](../glossary.md#agent-close): it succeeds with the fixes unreviewed in this
phase, and the next reviewed phase reviews them. Labels still unflagged refuse
`finding-unresolved` (record the flags). An owner condition refuses
`limit-needs-owner`, naming it: put waive or re-review to the owner and wait.
A round at the limit with no findings keeps the gates above.

### When the gate fires, stop and ask

Read the last lines of `.cwf/changeset-review-capture.log`: it records why each
capture was skipped, refused or failed. Then either re-run the review round, or
**ask the owner**.
If the owner does not answer, stop and wait for their own reply; do not carry on (`.claude/rules/cwf-owner-questions.md`).

**Do not self-certify.** Recording the marker yourself because the gate is in the
way is the failure this gate exists to make visible, and no phrasing of "the
reviewers probably would have been clean" makes it something else.

### The off-record evidence marker

The one documented way past an evidence-free refusal, for the case where the
round genuinely happened and its evidence lives somewhere the wf file cannot show:

```bash
.cwf/scripts/command-helpers/cwf-mark-off-record-evidence \
    --file=implementation-guide/{task-dir}/{wf-file}.md --phase={a-j} --reason="…"
```

It writes `- **Off-record evidence**: <digest> <reason>` into `## Task Reference`.

- It is a **self-certification**. What it buys is a record — a stated reason, in
  the file — not assurance.
- It is **bound to the file as it stood**. The digest covers the wf file's lines,
  so *any* later edit to that file invalidates it and it must be recorded again.
  A marker is effectively single-use, and a **stale** marker is inert: it does
  not clear the refusal, and it is reported as unusable rather than ignored.
- It **does not advance the review anchor**. The phase closes; its content stays
  in the next reviewer's window, which is the whole point.
- It clears the **evidence-free** refusal only. It does **not** clear a
  `configured-state` refusal.

### Configuring strictness — `workflow.closure.refuse-on-states`

A project may raise the gate above its floor, and may never lower it. In
`cwf-project.json`:

```json
{ "workflow": { "closure": { "refuse-on-states": ["findings", "capture-absent"] } } }
```

Every listed state, recorded by any lens the phase's denominator covers, refuses
closure. The vocabulary is `findings`, `error`, `capture-absent` and `deferred`
— every recorded state except `no findings`, which may never refuse. `deferred`
matches the `## Changeset Review — Code (Deferred)` heading, which is where a
deferred code review is actually recorded; it is never a lens state.

The default is `[]`: floor only, today's behaviour exactly.

**A bad entry costs that entry, not the list.** An unrecognised or non-string
entry is dropped **with a warning naming its position**, and every valid entry
still applies — a typo costs you the typo, not your policy. A non-array value,
or a `cwf-project.json` that does not parse, has no entries to keep and degrades
to `[]`, also with a warning. The floor is never affected either way: it is
computed from terminality and never read from this list.

**One list, one place.** Today the setting is a flat list read from this
project's `cwf-project.json` and nothing else. If it later gains tiers or
dimensions, they will only ever *add* to what is refused — but there is nothing
to observe about that yet, and the design record rather than this document is
where that commitment lives (`c-design-plan.md` D9, task 267).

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
