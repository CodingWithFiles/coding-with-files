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

### When the gate fires, stop and ask

Read the last lines of `.cwf/changeset-review-capture.log`: it records why each
capture was skipped, refused or failed. Then either re-run the review round, or
**ask the owner**.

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

See `.cwf/docs/workflow/workflow-steps.md` for phase-specific commit guidance.
