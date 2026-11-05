# Correct Task 256 post-finish artefacts - Plan
**Task**: 257 (hotfix)

## Task Reference
- **Task ID**: internal-257
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/257-correct-task-256-post-finish-artefacts
- **Baseline Commit**: 4655d42749ff52940bcd8bb6ae8ca4c65798f345
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, j-retrospective.md

## Goal
Correct Task 256 post-finish artefacts.

**Why (intent):** Task 256 closed at 100% carrying a claim its own evidence
refutes. After `j-` was written and the branch squashed, the owner asked which
commands the live AC3 run had actually refused. Answering it produced an exact
result — **4 intent-level false negatives out of 14 Bash calls, in two causes** —
where `h-`, `j-` and the CHANGELOG all say the permitted set is "too narrow by an
unquantified margin". Worse, answering it required a route those same artefacts
declare does not exist: the subagent's own transcript. So the artefacts are not
merely imprecise, they assert a false impossibility, and the follow-up priorities
were derived from it. Four BACKLOG entries written during that exchange are also
still uncommitted.

**Explicit request:** the owner asked for *"a hotfix task to fix these post finish
issues (including the backlog updates, etc). we'll roll it all up in one quick
fixup task."* On the one open question put to them — whether `j-`'s wrong
conclusion should be corrected or recorded as wrong — the ruling was
*"the latter please"*: **record that it was wrong and why, do not silently correct
it.**

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
- [x] No committed Task 256 artefact still **concludes** the permitted-set gap is
      unquantified; each states the measured result and how it was measured. Where
      original wrong text is deliberately preserved, it is adjacent to an addendum
      stating the measured result.
      <!-- Restated in f- (was: "still describes … as unquantified"). As first
           written the criterion could not pass, because Step 4 preserves that exact
           phrase on purpose — and the only way to make it pass was to delete the
           preserved original, which is Risk 2 below. -->
- [x] `j-retrospective.md` **preserves its original wrong conclusion as text** and
      records what was wrong with it, why it was reached, and what the surviving
      half is — rather than replacing it with the right answer.
- [x] The four BACKLOG entries raised after Task 256 closed are committed, and
      BACKLOG validates.
- [x] Task 256's open gate is still open afterwards: AC9/FR8 remains recorded as
      unmet, and nothing in this task's edits reads as having closed it.
- [ ] A reader of Task 256 alone, without this conversation, reaches the corrected
      conclusions. *(Comprehension property — verified by read-through in `g-`,
      recorded as a judgement rather than a mechanical pass.)*

## Original Estimate
**Effort**: under half a day
**Complexity**: Low — no code, no tests to add, no behaviour change. The care is
entirely in what is said, not in what is built.
**Dependencies**: Task 256 at `4655d42` (this task's baseline); the four BACKLOG
entries already present in the working tree.

## Major Milestones
1. **Commit the pending BACKLOG state**, so the follow-up record is durable before
   anything else is touched.
2. **Correct the two factual artefacts** — `h-rollout.md` and the Task 256
   CHANGELOG entry — to the measured result.
3. **Amend `j-retrospective.md` in the recorded-not-corrected form**, per the
   owner's ruling.
4. **Verify the gate survived**: AC9/FR8 still unmet, `h-` § Outstanding Gate
   intact.

## Risk Assessment
### High Priority Risks
- **Risk 1 — Tidying away the open gate while correcting the text around it.**
  The AC3 correction sits inside `h-` § Outstanding Gate and `j-`'s executive
  summary, both of which also carry the *unmet* AC9/FR8 record. An edit that
  improves the AC3 sentence and quietly softens the gate would convert a task that
  honestly says "do not merge on this recommendation alone" into one that reads as
  finished. That is the failure this whole task exists to prevent, repeated.
  - **Mitigation**: make the gate's survival a success criterion (it is), and diff
    the gate sections specifically before the checkpoint commit rather than
    trusting a whole-file read.

- **Risk 2 — Correcting the conclusion instead of recording it, by reflex.**
  The owner ruled explicitly, and the reflex when editing a wrong sentence is to
  make it right. A retrospective that silently acquires the correct answer loses
  the only thing that made it worth keeping: that an enumeration was declared
  complete when it was not, and the follow-up priorities were derived from it.
  - **Mitigation**: the original text stays on the page. New material is additive
    and marked as such, not a substitution.

### Medium Priority Risks
- **Risk 3 — Scope creep into the four follow-up tasks.** Two of the BACKLOG
  entries (the `wc` widening; the plan-diff inputs) are small enough to be
  tempting to just do here. Doing either would put an untested behaviour change
  inside a documentation hotfix.
  - **Mitigation**: this task changes no `.cwf/` runtime file. If that constraint
    needs breaking, it is a decision for the owner, not a convenience.

- **Risk 4 — The squashed 256 commit message also carries the wrong claim.**
  Rewriting it means rewriting an already-squashed commit, which is a different
  and larger action than editing files.
  - **Mitigation**: named as an open decision below rather than assumed either way.

## Dependencies
- None external. Everything needed is in the repo and the working tree.

## Constraints
- **No `.cwf/` runtime file is modified by this task** — no helper, hook, library
  or rule set. It is a record-correction task.
- **No workflow-file edits outside the `/cwf-{step}` skills**, including the Task
  256 files being corrected.
- Merging and tagging remain human-only.

## Open Decisions
- **Does Task 256's squashed commit message get rewritten too?** It repeats the
  "too narrow by an unquantified margin" claim. Rewriting it means amending an
  already-squashed commit on an unmerged branch — cheap now, impossible after
  merge. Leaving it means the commit log and the task files disagree. Owner's
  call; the default if unanswered is to leave it and note the divergence in `j-`.
- **Does the correction reach `.cwf/docs/tool-check-rules.md`?** Task 256 corrected
  five false statements there. Nothing in it is falsified by this finding, so the
  current answer is no — but it is the one shipped doc in the blast radius and
  should be checked rather than assumed.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: No — hours, not a week.
- [x] **People**: No — single maintainer.
- [x] **Complexity**: No — one concern (the record is wrong in four places).
- [x] **Risk**: No high-risk component needing isolation; the risks above are
      about care in editing, not about isolating a dangerous change.
- [x] **Independence**: The four artefacts could be split, but they share one
      finding and splitting them would multiply the chance of them disagreeing.

**0 of 5 signals triggered — no decomposition.** This is the "quick fixup task"
the owner asked for and should stay that size.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 257
**Blockers**: None. Two open decisions recorded above; neither blocks planning.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Four of five success criteria met outright; criterion 5 (comprehension) met, with
its Pass 2 qualification — `h-:364` naming the wrong measurement method — cleared in
Pass 3. Both open decisions resolved by checking rather than assuming: the
`tool-check-rules.md` question answered **no** (zero hits; it documents the rule
set, not the AC3 result), and the squashed-commit-message question **dropped** on
the owner's ruling that a message for an unpublished version has no reader.

All four risks held. Risk 1 (tidying away the open gate) did not fire — AC9/FR8 is
still recorded unmet. Risk 2 (correcting instead of recording) did not fire — Task
256's `j-` still carries its original wrong conclusion as text. Risk 3 (scope creep
into the follow-ups) did not fire — no `.cwf/` runtime file was modified across
three implementation passes. Risk 4 was dropped rather than mitigated.

The estimate did not hold: "under half a day" against three days and 15 checkpoint
commits.

## Lessons Learned
- **The estimate priced the edit, not the proof.** "Low — no code, no tests to add"
  was accurate about the diff and wrong about the task. Replacing "unquantified"
  with a number obliges you to be able to produce the number, and producing it grew
  an `evidence/` toolchain that then drew five changeset reviewers across three
  passes. The category change was visible when the first script appeared; nothing
  re-opened the estimate at that point.
- **Naming a reflex risk in writing is what stops it.** Risk 1 is not a decision
  anyone makes, it is what happens when you improve a sentence next to a gate. It
  held because it was written where it would be read during the edit *and* made a
  success criterion.
- **A success criterion can be unpassable by construction.** Criterion 1 as first
  written required that no artefact still *describe* the gap as unquantified, while
  the plan deliberately preserved that exact phrase — so the only way to pass was to
  commit Risk 2. Restated to *conclude*, original wording kept beside it.
