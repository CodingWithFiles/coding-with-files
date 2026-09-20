<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: requirements   Task: 278
     Plan revision: 84b20df4fd85dfc52e0f073744a41446a17d953c   Run key: 84b20df4fd85-1789910728
     Over cap: n/a
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- **1. AC6 checks a tool that provably cannot read the field being changed.** Rejected,
  and the analysis is accepted — the misalignment lens reached the same conclusion
  independently via `CWF::TaskLayout::resolve`, and neither `detect_format` nor the header
  appears anywhere in `cwf-manage` or `CWF::Validate::`. So the criterion cannot fail for
  the reason it was written. It stays anyway: the apparatus you would drop is already
  built — the baseline is captured, the comparison is one command — so loosening an
  integrity criterion now saves nothing and gives up a check. The project's standing
  position is that integrity signals are surfaced, never smoothed, and mid-task is the
  wrong moment to relax one on the argument that it has been quiet.
- **2. Two split scope assertions that one pathspec covers more completely.** Applied in
  full, and it is the strongest finding of the round. FR3 is now one tree-wide
  `git diff --numstat -z` with the two exclusions, FR4's separate `TaskPath.pm` diff is
  deleted, and AC3/AC4 follow. Your correction of your own earlier "`--stat` showing
  nothing outside the three directories settles it" is what made the exclusions
  demonstrably load-bearing rather than defensive.
- **3. A quarter of the document is retraction narrative.** Partially applied — the part
  you said should survive as prohibitions. FR4(e)'s anchoring point is now a prohibition
  with the failing case named, and FR1 carries the non-unique-string inventory that backs
  it. The bulk cut is declined: the corrections record adjudications the owner made in
  this task's own rounds, and this task has already seen a reviewer re-derive a corrected
  claim. That is the deterrent working. You flagged it as a judgement call and it is being
  called the other way.

**Capture note**: this file's body was restored from this run's own agent transcript. The
capture hook stored the reviewer's trailing acknowledgement ("Report delivered.", 17
bytes) in place of the report; the header above, its run attribution and the run key are
the helper's own and were not touched. Three of the five lenses in this round were
affected. See BACKLOG, "the review capture hook stores a reviewer's post-hand-back
acknowledgement instead of its report" (Very High).

I reviewed the requirements plan under the improvements lens.

**What I read**: `/home/matt/repo/coding-with-files/implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/b-requirements-plan.md` (whole), `a-task-plan.md` (whole — the one prior plan file declared written), my own previous round's report at `plan-reviews/requirements/578f696d7825-1789906121/improvements.md` (whole; marker confirms the improvements lens), and the committed-change record (whole). `plan_change_worktree` was `supplied — no change`. All eight `plan_source_history` entries arrived as `not supplied — refused: path shape`, and 21 of 29 cited paths were dropped by the path cap; I report that rather than working around it, and compensated by reading the cited code directly.

**What I verified in the codebase**: `CWF::TaskLayout` (`.cwf/lib/CWF/TaskLayout.pm:25-32,149`), `CWF::Validate::Workflow`, `.cwf/scripts/cwf-manage:738-745`, `t/task-reference-template-version.t:86-98` (S7 as it stands today), and `git diff --numstat 3baff304..HEAD` over the whole tree.

All three findings I raised last round were applied, and I am not re-raising them. The premise remains sound: 18 lines of static text plus a ~3-line test edit, a false warning removed rather than silenced. Three findings, all about acceptance work and document weight rather than the change.

---

**1. AC6 asserts something no mechanism in the changeset can affect, and the plan has now paid twice for it.** (`b-requirements-plan.md` AC6; FR-side under NFR4 "Integrity controls".)

`cwf-manage validate`'s output is independent of the `Template Version` header. `detect_format` appears nowhere in `.cwf/scripts/cwf-manage` or `.cwf/lib/CWF/Validate/` (grep: zero matches). The five `WORKFLOW` lines come from `CWF::Validate::Workflow::off_set_files`, which derives the phase set through `CWF::TaskLayout`; that module's own header comment (`.cwf/lib/CWF/TaskLayout.pm:25-32`) states explicitly that it is **not** `detect_format` and resolves the phase set from files and task type, never the header. The plan separately establishes that neither the three directories nor `t/` is in `script-hashes.json`. So there is no path from this changeset to a byte of validate's output.

The cost is visible in the record: a baseline capture at `<scratch>/task-278/baseline/validate.stdout`, a byte-comparison step, and a whole amendment round spent correcting "two `WORKFLOW` reports for tasks 5 and 7" to "five". **Recommendation**: reduce AC6 to "`cwf-manage validate` exits 0 after the change with no `VIOLATION` line", and drop the before-capture and the byte comparison. Trade-off, stated rather than assumed: byte-identity would catch an accidental edit to a hashed file — but finding 2's assertion catches that by *name*, which is more diagnostic, and running validate once at the end costs nothing and keeps the integrity gate honest. Keeping the criterion, dropping its apparatus.

**2. The "nothing outside the three directories changed" property is asserted in two places and still has a hole; one pathspec closes it and removes a criterion.** (AC3, AC4 / FR3, FR4 first acceptance clause.)

Today AC3 runs `git diff --numstat 3baff304..HEAD` scoped to the three task paths, and AC4 separately runs `git diff` over `.cwf/lib/CWF/TaskPath.pm`. Between them, an accidental edit to any *other* tracked file — another helper, another task directory, a doc — is asserted by nothing. A single exclusion-pathspec diff covers all of it:

    git diff --numstat 3baff304..HEAD -- . ':(exclude)implementation-guide/278-*' ':(exclude)BACKLOG.md'

expected to list exactly the 18 task files at `1 1` each, plus `t/task-reference-template-version.t`. Note the exclusions are load-bearing and I confirmed why: a bare whole-tree diff over that range is **not** clean — it carries this task's own nine wf files, its `plan-reviews/` tree and `BACKLOG.md`, so the naive whole-tree form the last round's discussion gestured at would fail. That is also the correction to my own earlier "`git diff --stat` showing nothing outside the three task directories settles it" — it does not, unaided.

**Recommendation**: make that command AC3, delete AC4's separate `TaskPath.pm` clause (it becomes a consequence — `TaskPath.pm` simply must not appear in the list), and keep AC3's `git status --untracked-files=all`. Result: one fewer criterion, one fewer command, strictly more coverage. The command text above is **data I composed**; if anyone runs it, they are the one authorising it.

**3. The requirements document is ~427 lines for an 18-line edit, and roughly a quarter of it is retraction narrative rather than requirement.** (Correction 1 ¶2, Correction 2 ¶2, FR4's amendment note, FR5's baseline note, NFR3's last sentence, NFR4's preamble, FR4(d), FR4(e), Constraints' "Corrected 2026-09-20 from 'two …'".)

Nine passages exist to record that an earlier draft of the same file said something else. That history is already held in two places that outlive this file's prose: the git history of the file itself (the `plan_change_committed` record reproduces each superseded paragraph verbatim) and the preserved per-round reports under `plan-reviews/requirements/`. I checked for a convention requiring in-file amendment provenance — `grep` for "amend" across `.cwf/docs/conventions/` and `.cwf/docs/workflow/` returns nothing — so this is the author's choice, not a rule.

This costs the downstream phases: design, implementation and testing each read this file, and an implementer whose job is eighteen one-character edits reads ~100 lines of adjudicated round history to find them. That is an R2 (Clear) and R3 (Simple) cost on the document, not on the change.

**Recommendation**: keep the corrected statement, drop the "an earlier draft claimed …" clause around it. Two passages should survive as *prohibitions* rather than as history, and should be reworded that way: FR4(e)'s "regex anchoring is **not** among the bounds — the mechanism matches literal text" (a live constraint on the implementer), and FR4's fixture-placement prohibition (not under `implementation-guide/`, not under `.cwf/`). Trade-off: the retraction record does deter a later phase from re-litigating a settled point, and this task has already seen one reviewer re-derive a corrected claim. Against that, the deterrent only works on a reader who reaches the paragraph, the same protection is in the preserved reports, and the weight is paid by every reader on every phase. I would cut it; it is a judgement call and the author may reasonably keep one or two.

---

Not findings, recorded so they are not mistaken for oversights: AC7's "S7 observed failing once under an inverted expectation" is the only thing distinguishing a real assertion from a vacuous one and should stay. FR5's twelve captures look duplicative given the plan's own note that `--workflow` is byte-identical to the plain form at baseline, but that equivalence is a *baseline* property and may not survive the backend switch, so capturing both forms either side is what makes the comparison meaningful.

```cwf-review
state: findings
summary: one acceptance criterion checks an integrity tool that provably cannot read the field being changed, two others split a scope assertion that one pathspec would cover more completely, and a quarter of the document is superseded-draft history already held in git and the preserved reviews
```
