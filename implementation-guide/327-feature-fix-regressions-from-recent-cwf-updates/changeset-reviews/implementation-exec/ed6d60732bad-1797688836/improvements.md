<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 327
     Window start: ed6d60732bad1ba079db5ddf20e0e1871f8e7c27   Run key: ed6d60732bad-1797688836
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; as misalignment-3 (Simple)
- improvements-2: declined — minor; `_squash_mark` already is the one statement of a squash's shape and is reused; find_squash would add a second log walk over the same range for the same answer (Efficient)
- improvements-3: applied — minor; the empty branch becomes one `//` expression (Simple)
- improvements-4: applied — minor; as misalignment-5 (Simple)
- improvements-5: applied — minor; the entry's problem (a task-number cutover) no longer exists once the cutover is deleted; retired under 327 with a note, and reported to the owner (Useful)
- improvements-6: declined — minor; FR1 chose agreement over consolidation: agents follow inline skill text more reliably than a link, and the regression came from copies disagreeing, which FR1 fixes (Useful)

## What I checked

I read the whole changeset. I compared each new helper and call site with what the repo already has:
- `CWF::Seal`: `locate`, `_origin`, `task_context`, `records`, `tip`, `find_squash`, `_squash_mark`
- `CWF::WorkflowFiles`: `phase_stem_of`, `phase_letter_of`, `$PHASE_NAME_RE`
- `cwf-checkpoint-commit`: `phase_files` / `of_phase`
- the seal-context code `security-review-changeset` already has (lines 507–509)
- the existing `CWFTest::Fixtures` helpers

Most of the diff reuses what exists:
- D7 replaces three hand-written copies of the checkpoint subject with one builder/matcher pair.
- D2 measures through the existing `task_context` / `records` / `start_of` / `tip` API. `records` is memoised, so the pre-check costs nothing extra.
- D1 threads one option through two functions.
- FR4b is a clean deletion, with no orphaned import left in `cwf-manage`.

The findings are small.

## Findings

1. **`phase_closed` finds the phase file again, with a new copy of the phase-file pattern**
   `CWF::Seal::phase_closed` (Seal.pm, new sub) runs `opendir`/`readdir` and greps `/\A\Q$letter\E-[a-z-]+\.md\z/` to get the stem. Both callers already have it:
   - `cwf-checkpoint-commit` holds `$wf_file`, from `of_phase` at line 94, and works out `$stem` with `phase_stem_of` at line 153.
   - `control` holds `$current_phase` / `$workflow_file`, and `phase_stem_of` accepts the name without `.md`.

   The comment above `$PHASE_NAME_RE` in `.cwf/lib/CWF/WorkflowFiles.pm` (lines 182–208) says hand-written re-derivations of this naming rule are the defect it was written to remove. The new grep adds another one.

   Fix: pass the stem, or the file name, into `phase_closed`. That removes the readdir block and the `require CWF::WorkflowFiles`. It also removes a silent branch: today, if no phase file is found, the phase reads as not closed.
   Grade: Simple, minor

2. **The squash check in `phase_closed` repeats the rule `find_squash` already states**
   The check is: the origin is the oldest commit, no newer `Task <num>: ` commit, and `_squash_mark` names the task. `CWF::Seal::find_squash($root, 'HEAD', $num)` (Seal.pm:495) already returns the newest first-parent `Task <num>: ` commit, provided it carries the mark.

   Equivalent: `(find_squash($root, 'HEAD', $num))[0] eq $ctx->{origin}`, plus the `checkpoint_stem` exclusion, which is still needed because a-'s checkpoint commit also passes the mark. That leaves one statement of "what a squash is". The cost is one more `git log` when the origin is not a checkpoint subject.
   Grade: Simple, minor

3. **Empty `if` branch in `parse_boundaries`**
   `.cwf/lib/CWF/ActiveHours.pm` now reads `if (defined $stem) { } elsif ($subject =~ $retro_re) {...} else { next }`. A single expression says the same and reads more directly:
   `my $stem = checkpoint_stem($num, $subject) // ($subject =~ $retro_re ? 'retrospective' : next);`
   Grade: Simple, minor

4. **The leftover "vintage rule" text still names both dead keys**
   In `.cwf/docs/skills/security-review.md`, § "The vintage rule, and its limit" now exists only to say the two `workflow.closure.*-cutover-task` keys are no longer read. It names both keys and cites "(Task 327)" in a shipped doc.

   The only live content is the last sentence, about an unreadable `**State**:` line. Moving that sentence to the section's neighbour and deleting the heading and the history removes text an adopter does not need. It also makes FR4a's acceptance search pass: as the doc stands, a search of shipped files finds both keys there. No other file links to the section's anchor; I grepped.
   Grade: Simple, minor

5. **A High backlog entry describes the mechanism this task deletes**
   `BACKLOG.md` ~10007, "Preserved-evidence gate: replace the task-number cutover with a CwF version stamp", proposes replacing the task-number cutover. Task 324 already made the gate read seals, and this changeset deletes the cutover. The entry is now moot, in the same way as "cwf-manage validate suggests a later preserve-cutover-task than the documented rule", which FR6 does retire.

   Retiring it widens FR6's named list, so it is the owner's decision, not the author's.
   Grade: Useful, minor

6. **The agent-close rule is now written out in about ten places**
   The same rule appears in:
   - the same paragraph in four phase skills
   - two glossary entries
   - `checkpoint-commit.md`
   - `plan-review.md`, twice
   - `wf-phase.md`
   - `control`'s output line

   The regression this task fixes came from copies like these drifting away from the gate. The skill paragraphs already link `glossary.md#round-limit`. They could defer to the glossary's agent-close entry for what `applied` means at the limit, instead of restating it.

   Trade-off: agents follow inline skill text more reliably than links, and FR1 chose making every copy agree over consolidating them. This is offered for the owner to weigh, not as a defect.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 6
summary: phase_closed re-finds the phase file callers already hold and restates find_squash's squash rule; minor doc/backlog leftovers for the deleted cutover keys
```