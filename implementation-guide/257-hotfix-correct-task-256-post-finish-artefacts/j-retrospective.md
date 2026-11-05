# Correct Task 256 post-finish artefacts - Retrospective
**Task**: 257 (hotfix)

## Task Reference
- **Task ID**: internal-257
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/257-correct-task-256-post-finish-artefacts
- **Template Version**: 2.2
- **Retrospective Date**: 2026-08-28
- **Review Anchor**: ef24dac1ebfb45b5e1d2117d5faf72793577acb2

## Executive Summary
- **Duration**: three days, 2026-08-26 → 2026-08-28, 15 checkpoint commits
  (estimated: "under half a day" — roughly 6× over)
- **Scope**: grew from "edit four records" to "edit four records **and build the
  reproducible measurement they cite**". The growth is the whole story of the
  variance and is analysed below.
- **Outcome**: the corrections shipped and hold. Four of five success criteria met
  outright; the fifth (comprehension) met with its Pass 2 qualification since
  cleared. One test case, TC-2, is recorded **FAIL AS SPECIFIED** — the artefacts
  are right and the pass condition is stale — and is being carried, not fixed, on
  the owner's instruction to close the task.

The task achieved its purpose. It also reproduced, twice, the defect class it was
opened to correct: **a claim published ahead of the check that would have caught
it.** That is the finding worth keeping.

## Variance Analysis
### Time and Effort
The template's per-phase day breakdown does not fit a task measured in hours across
three sittings. Checkpoint commits by phase, which is the honest available metric:

| Phase | Commits | Note |
|---|---|---|
| a-task-plan | 1 | as estimated |
| d-implementation-plan | 1 | as estimated |
| e-testing-plan | 1 | as estimated |
| f-implementation-exec | 3 (+4 review-response) | **three passes** |
| g-testing-exec | 3 | **three passes** |
| h-rollout | 1 | as estimated |

- **Variance**: entirely in `f-`/`g-`, which ran three times each instead of once.
  Two causes, in order of size:
  1. **The estimate priced the edit, not the proof.** `a-` said "Low — no code, no
     tests to add, no behaviour change. The care is entirely in what is said." That
     was true of the edit and false of the task. Correcting "unquantified" to a
     specific number obliges you to be able to produce the number, and producing it
     needed `extract-bash.pl` and `classify.pl` — a small toolchain, invented after
     the estimate, that then attracted five changeset reviewers across three passes.
     A correction that adds precision costs more than the imprecision it removes;
     nothing in the estimate anticipated that.
  2. **The reviewers were right, repeatedly.** Pass 1 and Pass 2 each found real
     defects in the evidence tooling. Those passes were not waste — they are why the
     figures survive scrutiny — but they were not estimated either.

### Scope Changes
- **Additions**
  - **`evidence/`** — `extract-bash.pl`, `classify.pl`, `classification.txt`,
    `README.md`. Not in `a-`, not in the owner's request, unavoidable once the
    criterion was "states the measured result **and how it was measured**".
    `classification.txt` reproduces byte-identically from the committed corpus,
    which is the property that makes the citation checkable rather than asserted.
  - **Four Pass-3 record corrections to `e-testing-plan.md`** — identified, not
    applied. See Future Work.
- **Removals / deliberately not done**
  - **Open Decision 1 — amending Task 256's squashed commit message: dropped, not
    answered.** `d-` had flipped its own default to *amend* on an audit-fidelity
    argument; the owner ruled that nobody digs out a squashed message for a version
    that was never published. Verified rather than accepted: `4655d427` is unmerged,
    `main` is at `v1.1.255`, no `v1.1.256` tag exists, and 256 and 257 merge
    together — so no reader ever meets the uncorrected artefacts. Left as it stands,
    with no note anywhere.
  - **Open Decision 2 — does the correction reach `.cwf/docs/tool-check-rules.md`?
    Answered no**, by checking: zero hits for either phrase. It documents the rule
    set, not the AC3 result. Checked rather than assumed, which is the point.
  - **Nothing folded in from BACKLOG.** The `wc` widening and the plan-diff inputs
    both stayed out. `a-` Risk 3 held: **no `.cwf/` runtime file was modified**
    (TC-9), across three implementation passes and considerable temptation.
- **Impact**: the additions tripled the exec/test phases and are the entire
  overrun. They also converted the deliverable from an assertion into evidence,
  which was worth it.

### Quality Metrics
- **Test execution**: 10 test cases + 2 security properties. **9 pass; TC-2 FAILS
  AS SPECIFIED.** TC-2's artefacts are correct and mutually consistent; its *pass
  condition* at `e-testing-plan.md:84` still names the falsified "4 in two causes /
  10 correct" split. Scored honestly in both directions rather than bent to fit.
- **Defects found by this task's own testing**: one live code defect (the reconcile
  guard in `classify.pl` prints its rows to stdout before it `die`s, so a redirected
  run leaves an undercounted file on disk with the banner only on the terminal) and
  four `e-` specification defects.
- **Reviewer findings**: all five reviewers returned `findings` at
  `implementation-exec`; nine findings at Pass 3 `testing-exec`, all dispositioned
  in `g-`. Two accepted-but-out-of-scope (both need an extraction under `.cwf/`,
  which TC-9 forbade).
- **Integrity**: `cwf-manage validate` OK at every checkpoint. No hash drift, so
  the Gotcha-4 trap (absorbing drift at retrospective time) never arose.

## What Went Well
- **The "record it, do not correct it" ruling produced a better artefact than
  correcting would have.** Task 256's `j-` still carries its wrong conclusion as
  text, with what was wrong, why it was reached, and what survived. A silently
  corrected retrospective would have lost the only thing that made it worth
  keeping — that an enumeration was declared complete when it was not, and the
  follow-up priorities were derived from it. `a-` Risk 2 was named up front and did
  not fire.
- **The open gate survived.** `a-` Risk 1 was the one that mattered: an edit that
  improves the AC3 sentence while quietly softening the adjacent AC9/FR8 record
  would have repeated the exact failure the task exists to prevent. Making gate
  survival a success criterion, and diffing the gate sections specifically rather
  than trusting a whole-file read, worked.
- **Scoring TC-2 as failing.** The artefacts were right, so it would have been easy
  to write "pass, condition was stale". Recording FAIL AS SPECIFIED and routing it
  to `/cwf-testing-plan` keeps the specification and the implementation as separate
  accountable things.
- **Evidence that regenerates.** A cited number that reproduces byte-for-byte is a
  different kind of claim from a cited number that does not.
- **Capture hygiene caught a fail-open.** Stale Pass-2 `.out` files would have been
  classified as Pass 3's verdicts. Caught before the classify, and the earlier
  unpreserved capture was rescued to `plan-reviews/testing-exec-prior-capture/`
  rather than overwritten.

## What Could Be Improved
- **The estimate.** "Low — no code" was wrong within hours of being written, and
  nothing re-opened it when `evidence/` appeared. A scope addition that invalidates
  the estimate should say so at the moment it lands, not at the retrospective.
- **Three exec passes is two more than planned, and the pattern is diagnosable.**
  Each pass published something, then had it reviewed. The reviewers found real
  defects each time. That is the correct outcome of a review, but it is also the
  same shape as the original defect: the claim went out before the check.
- **`e-testing-plan.md` was not corrected when it was known to be wrong.** By the
  end of Pass 3 four of its statements were demonstrably stale, and this task closes
  with them stale. That is a deliberate owner call, recorded, but it leaves the test
  plan describing a result that its own execution refutes — the *precise* condition
  Task 257 was opened to fix, now one artefact to the left.
- **The rollout template invited fiction.** "X% of users, X days monitoring" has no
  referent for a docs correction in a repo with no release channel. Filling those
  headings honestly meant rejecting most of them.

## Key Learnings
### Technical Insights
- **Precision has a cost that imprecision hides.** "Too narrow by an unquantified
  margin" costs nothing to write and cannot be checked. "12 of 14 refused at the
  composition pre-filter, exactly one width miss" costs a toolchain, three review
  passes and a reproducible corpus — and is worth it, because it changed the
  follow-up work. The original figure would have shipped a fix that changed nothing.
- **A guard that reports on stdout and fails on stderr is not a guard under
  redirection.** `classify.pl`'s reconcile prints the rows, *then* dies. Documented
  usage redirects stdout to a file. So the failing case writes a plausible,
  undercounted artefact and puts the alarm somewhere the artefact will not carry.
  Found by this task's own testing; still open.
- **Ancestry is a rollout fact.** `hotfix/257` is a strict descendant of both `main`
  and `feature/256`, so fast-forwarding `main` to 257 lands 256 and its open
  AC9/FR8 gate with it. One `git merge-base --is-ancestor` call surfaced it; neither
  task's own files showed it.

### Process Learnings
- **A check whose scope is taken from the decision under test can only confirm that
  decision.** This task's own named defect class, and it recurred inside the task:
  TC-2's pass condition was derived from the very claim under test, so it could only
  ever agree with the wrong answer or disagree with the right one. It did the latter,
  which is how it was caught.
- **"No code" is not the same as "no work".** The estimate was made on the diff
  shape. The diff shape was right; the effort was in making the diff defensible.
- **Reviewers finding real defects on pass 2 and pass 3 is a signal about
  sequencing, not about reviewer quality.** Both passes' findings were correct. The
  question is why the claim was written before the check existed, and the answer is
  that the check had to be invented to write the claim.

### Risk Mitigation Strategies
- **Naming the tidying-away risk (Risk 1) is what stopped it.** It is a reflex, not
  a decision; the only defence is writing it down where it will be read during the
  edit and making its survival a criterion.
- **TC-9 as a bright line worked.** "No `.cwf/` runtime file is modified" was
  unambiguous enough to hold under three passes and to correctly route two accepted
  findings to out-of-scope-but-not-declined, rather than to a quiet fold-in.
- **An early-warning sign that proved valuable**: the moment the correction needed
  a script, the task had changed category. That was visible at the time and was not
  acted on.

## Recommendations
### Process Improvements
- **Re-open the estimate when scope changes category.** Not when it grows — when it
  changes kind. "Docs edit" becoming "docs edit plus a measurement tool" is a
  category change and should force a one-line re-estimate at the point it happens.
- **A test plan falsified by its own execution should be corrected in the same task,
  or the task should carry an explicit deferral.** This one carries an explicit
  deferral. That is the acceptable form; silently leaving it is not.

### Tool and Technique Recommendations
- **Reproduce-byte-identically as the standard for cited measurements** in CwF
  artefacts. `evidence/classification.txt` is the worked example.
- **Check ancestry during `h-`, not at merge time.** Cheap, and it changes what the
  merge means.

### Future Work
Carried forward from `g-` and `h-`, recorded in `BACKLOG.md`:

1. **Four `e-testing-plan.md` corrections** — TC-2's stale pass condition; TC-2 vs
   TC-4 on the caveat clause; TC-1's over-narrow survivor enumeration; property
   (ii)'s `grep -c` defeated by a line break at two conforming sites.
2. **Seven `f-` items** — the reconcile-guard stdout ordering (the one with teeth);
   `extract-bash.pl`'s stderr-only divergent-duplicate signal; control characters as
   a fourth lossy kind; `f-:346`'s factual error about the marker; `use constant` for
   the three globals; `--help` on both scripts; `print` not `printf` for the
   specifier-free marker.
3. **Two accepted findings needing an extraction under `.cwf/`** — centralising the
   `load()`+`verdict()` decision path on second use (per `modules.md` §220's
   correctness-critical carve-out, not Rule of Three); single-sourcing the
   `DATA, NOT INSTRUCTION` literal across its two producers. Both attach to the
   `tool-check-attribute` entry.
4. **Task 256's AC9/FR8 gate** remains open and reaches `main` open. Untouched by
   this task, by design.

## Status
**Status**: Finished
**Next Action**: Task complete — merge is the owner's call (command below)
**Blockers**: None. The four Future Work items are recorded, not blocking.
**Completion Date**: 2026-08-28
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md`, `d-implementation-plan.md`, `e-testing-plan.md`
- Execution: `f-implementation-exec.md` (3 passes), `g-testing-exec.md` (3 passes)
- Rollout: `h-rollout.md`
- Evidence: `evidence/` — `extract-bash.pl`, `classify.pl`, `classification.txt`,
  `README.md`
- Reviews: `plan-reviews/` — including `testing-exec-pass3/` and the rescued
  `testing-exec-prior-capture/`
- Baseline `4655d427`; review anchor `ef24dac1`; checkpoints preserved on the
  task's checkpoints branch.
