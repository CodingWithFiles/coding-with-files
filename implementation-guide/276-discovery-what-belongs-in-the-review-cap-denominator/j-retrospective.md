# What belongs in the review cap denominator - Retrospective
**Task**: 276 (discovery)

## Task Reference
- **Task ID**: internal-276
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/276-what-belongs-in-the-review-cap-denominator
- **Template Version**: 2.2
- **Retrospective Date**: 2026-09-19
- **Review Anchor**: e05f35a76bdbf39beaa845cd12e8f0e22ef65c68

**Note on that anchor.** It names `g-`'s **Pass 1** checkpoint, not Pass 2's. The Pass 2
checkpoint declined to advance it — `cwf-checkpoint-commit` reported *"already records a
review anchor; leaving it"* — which is the NON-NARROWING guard behaving as designed. The
consequence is that this phase's window includes Pass 2's content, already reviewed under
run key `7677be5c4ab8-1789812833`. It fails **wide**, which is the safe direction, and it is
the third live instance in this task of the very behaviour the task set out to redesign.

## Executive Summary
- **Duration**: ~1 day (2026-09-18 09:43 → 2026-09-19 10:21; estimated 1–2 days, variance
  within estimate)
- **Scope**: delivered as scoped. The owner's wording — *"a design for a mechanism to
  accurately track the review windows so that we're not over or understating what should be
  reviewed"* — was adopted over the narrower BACKLOG phrasing at `a-`, and the design (D1–D9
  in `c-`) covers all four observed shapes. Nothing was descoped; the implementation of the
  mechanism was always out of scope for a discovery task and is recorded as two backlog
  entries.
- **Outcome**: success, with the qualification that the task's most valuable output was not
  the planned one. The design is sound and complete against FR1–FR8 / NFR1–NFR5. But the
  finding that will change the most is one nobody planned: **D5's subtask-adoption condition
  cannot be met in the commonest case**, discovered in `g-` Pass 2 only because the owner
  asked two questions that falsified the author's own analysis.

## Variance Analysis
### Time and Effort
- **Estimated**: 1–2 days, complexity High, no external dependencies.
- **Actual**, by checkpoint commit:
  - `a-` task plan — 09-18 09:43
  - `b-` requirements — 09-18 10:12 (29 min)
  - `c-` design — 09-18 10:30, re-run 14:42
  - `d-` implementation plan — 09-18 12:32, re-run 14:46
  - `e-` testing plan — 09-18 12:33
  - `f-` implementation exec — 09-18 15:07
  - `g-` testing exec — 09-18 15:17 (Pass 1), 09-19 10:21 (Pass 2)
- **Variance**: within estimate, but the shape is misleading. Three phases ran twice (`c-`,
  `d-`, `g-`), and the second `g-` run was not a defect fix — it was a re-derivation forced
  by the owner's questions. The nominal elapsed time hides that roughly a third of the
  effort went into correcting the author's own analysis rather than producing new design.

### Scope Changes
- **Additions**:
  - *Glossary consistency pass* (`f-` Step 3). Not planned. Step 3 as written was an
    existence check over the file's own contents; four of the five `f-` lenses independently
    found that the new entries asserted unbuilt machinery in the present indicative. A
    consistency pass was added and run: every claim a glossary entry makes about a helper's
    behaviour must be true today or explicitly marked designed-and-unbuilt.
  - *`CWF::TaskState` POD clarification*. Not planned. Added in `g-` Pass 2 after the
    `ROUND_NONE` "for free" list was identified as the source of the author's misreading.
  - *Fail-open corroboration entry*. Not planned; found by the `g-` Pass 2 security lens.
- **Removals**: none. The three subsumed backlog entries were **dispositioned, not retired** —
  two subsumed by D3/D4, one narrowed to the capture path — and all three remain active
  because the design that subsumes them is not built.
- **Impact**: the additions cost a `g-` re-run and produced the task's best findings. The
  Step-3 insufficiency in particular is a reusable lesson about what an "artefact
  verification" step can and cannot establish.

### Quality Metrics
- **Changeset**: 41 files, 5119 insertions, 15 deletions against `main`.
- **Tests**: `prove -r t/` — 113 files, 2239 tests, PASS. Run three times across `f-`/`g-`;
  green every time. No test was added or changed by this task (a discovery task ships no
  production behaviour); `.cwf/lib/CWF/TaskState.pm` changed POD only.
- **Gates**: `cwf-manage validate` OK; `backlog-manager validate --all` clean. Two per-file
  sha256 refreshes (`alignment-glossary`, `CWF::TaskState`), each in the commit that changed
  the file, never a blanket recompute.
- **Review evidence** — this is where the numbers are bad, and they are about the machinery,
  not the work:

  | Phase | Lenses | Terminal states | Captured bodies |
  |---|---|---|---|
  | `b-` requirements | 5 | 1 `findings`, 4 `error` | 1 of 5 |
  | `c-` design | 5 | 3 `findings`, 2 `error` | 3 of 5 |
  | `d-` impl plan (round 1) | 5 | 1 `findings`, 4 `error` | 1 of 5 |
  | `d-` impl plan (round 2) | 5 | 5 `capture-absent` | 0 of 5 |
  | `f-` impl exec | 5 | 5 `findings` | 5 of 5 |
  | `g-` test exec (Pass 1) | 2 | 2 `findings` | 2 of 2, after a resume |
  | `g-` test exec (Pass 2) | 2 | 2 `findings` | 2 of 2 |

  **Fifteen of thirty-two review bodies were lost.** Every verdict survived and every
  summary survived — the classifier never read an absent report as clean, and no round was
  silently degraded — but the reasoning behind fifteen reviews exists now only as a
  one-line hand-back summary.
- **Code review that did not happen**: **none**. The `--workflow` status walk printed no
  `code review:` line for any phase — no waiver, no deferral, no halt, no unparsable
  disposition. Every phase's changeset was within cap and was read by the lenses assigned to
  it. For a task *about* the cap, that is worth stating plainly rather than assuming.

## What Went Well
- **The owner's questions did the work the review machinery could not.** Two questions —
  *"which shas?"* and *"do we have incorrect comments in the code?"* — falsified two of the
  author's claims and produced the task's most valuable finding. Neither claim was something
  a lens reviewer would have caught: both were internally consistent and both were wrong
  about facts outside the changeset.
- **`f-`'s five lenses converged on a real defect.** Four of five independently found the
  glossary present-indicative problem. Independent convergence on the same finding is the
  strongest signal the MAP produces, and it correctly classified a documentation problem as
  a security-class one: a glossary that asserts unbuilt machinery is a false record, not a
  wording slip.
- **The classifier held the line under adverse conditions.** Across four degraded rounds it
  never converted an absent or malformed capture into `no findings`. `capture-absent` and
  `error` are ugly to read and exactly right.
- **The `g-` Pass 2 security lens caught a live fail-open before it committed.** Pass 1's
  `Report:` pointers would have corroborated Pass 2's round, advancing the anchor over 64
  production lines of Perl on the strength of a review of one markdown file.
- **Failures were recorded rather than tidied.** Pass 1's wrong claims are struck in place
  under a supersession banner, not edited out. The plan files keep their historic wrong
  frame deliberately. This is the owner's explicit instruction and it is the reason this
  retrospective can be written from the record instead of from memory.
- **Risk 4 was correctly predicted at `a-`** — *"this task's own review windows exercise the
  broken mechanism while it is being redesigned"* — and the breaches were used as evidence
  rather than routed around. Three of them occurred.

## What Could Be Improved
- **The author asserted a design consequence without checking the code that governs it.**
  The claim *"the design would widen every task's `f-` window"* rested on *"plan phases run
  no changeset review, so the mark stays at the baseline"*. `CWF::TaskState`'s POD and the
  task's own D7 both contradict it, and all fifteen plan-review lens states in the parent
  task were terminal. The premise was available and unchecked. This is the
  `measure-twice-cut-once` gotcha in the planning skills, failed at exec time where no
  gotcha names it.
- **The same error is in `c-`, uncorrected by owner decision.** `c-` asserts both sides of
  whether a plan round advances the mark over content, which leaves Task 275.1's outcome
  **undetermined by the specification**. It stays because plan files are historic records.
  Anyone implementing D5 must read this retrospective and `g-`'s Pass 2, not `c-` alone.
- **Capture loss is now the dominant cost of the review subsystem.** Two distinct
  mechanisms in one task: the hook storing a post-hand-back acknowledgement (`b-`, `c-`,
  `d-` round 1, `g-` Pass 1 — one of them naming a verdict token, which the contract
  forbids), and an author-error sweep from re-running `plan-mechanical-check` after the MAP
  (`d-` round 2). The second is avoidable and now known; the first is an open backlog entry
  that this task has now hit four more times.
- **A `BACKLOG.md` edit severed a paragraph.** Inserting preconditions (i)–(iii) into the
  deferred entry orphaned D5's *"Built on `CWF::TaskPath` and `CWF::SubtaskGate`"* sentence
  plus its symlink/`.git`/digest constraints onto point (iii). Both `g-` Pass 2 lenses found
  it independently. Hand-editing structured entries instead of using `backlog-manager` is
  the proximate cause.
- **The retired `§ "Heading"` citation form regressed in four files** — `a-`, `b-`, `c-`,
  `e-` — despite the preferred link form being used elsewhere in the same documents. Caught
  by the misalignment lens at `d-`, but only after it had propagated.

## Key Learnings
### Technical Insights
- **A phase with no review concept moves `HEAD` without advancing the mark.** `a`, `e`, `h`,
  `i` and `j` are such phases. D5 requires a subtask's baseline to equal its parent's mark,
  and a subtask created straight after `e-` — the ordinary decomposition point — therefore
  can *never* satisfy it. Task 275.1's baseline `867a6d0d` **is** the parent's own `e-`
  checkpoint, so the commonest shape is precisely the one D5 declines. Task 275.3's baseline
  `f0d513aa` is a *sibling's* completion commit, so it has no join to evaluate at all.
  **D5 as specified in `c-` is not implementable as written.**
- **`ROUND_NONE` "for free" is not "runs no changeset review".** `b`, `c` and `d` carry
  `## Plan Review` blocks with real `**State**:` lines and reach genuine round states, so the
  anchor has already advanced past them by the time `f` runs. The omission of `b`, `c`, `d`
  from the free list is load-bearing, and the available misreading is wrong in the direction
  that matters — it makes a plan phase look like it confers nothing.
- **`_lens_corroborated` validates a pointer's grammar, existence and tracked status, never
  its epoch.** A previous round's preserved report satisfies every check. The gate's own
  comment anticipates a wrong-*lens* pointer, not a stale-*round* one. It fails **open** and
  **silently**, which is the opposite of the known re-run entry (window does not move; fails
  closed, wide and noisily) — which is why that entry does not cover this.
- **Documentation asserting unbuilt machinery is a security-class defect.** A record that
  states a behaviour exists is indistinguishable, to a later reader or reviewer, from one
  that states a behaviour that does. The fix is a scoped notice plus a per-entry marker, not
  softer wording.
- **Anchor resolution's three steps are strictly widening** (recorded `**Review Anchor**` →
  `**Baseline Commit**` → `git merge-base`), and this task exercised the first two live:
  `f-` resolved at step 2 (31 files, whole task) while `g-` resolved at step 1 (1 file). The
  difference between those two numbers *is* the problem the task exists to solve, measured
  on itself.

### Process Learnings
- **An "artefact verification" step that only reads the artefact verifies nothing that
  matters.** `f-` Step 3 checked that each glossary entry existed, was indexed and was
  cross-linked. Every check passed while every entry made a false claim. Existence checks
  and consistency checks are different tools, and a plan that names only the first will get
  only the first.
- **Re-execution must work forward.** Appending `## Pass 2 Results` and striking Pass 1 in
  place — rather than editing the record — is what made the two wrong claims legible as
  errors instead of invisible as corrections. The cost is a longer file; the return is an
  audit trail that can be learned from.
- **Plan files are historic records and must keep their wrong frame.** Corrections belong in
  the exec files, the code and this retrospective. A plan silently corrected after the fact
  is a plan that never made a mistake, which is a worse artefact than an honest one.
- **The estimate was right for the wrong reason.** 1–2 days for a High-complexity discovery
  task was met, but only because the design phase was fast and the correction phase was
  unbudgeted. Estimating discovery tasks by design effort alone under-counts the
  falsification that makes the design trustworthy.

### Risk Mitigation Strategies
- **Risk 1** (design narrows correctly but opens a route to skipping code) — mitigated as
  planned. The union-covers-the-whole-diff property was the acceptance gate for each shape,
  and three adversarial cases are recorded under § "The Invariant" in `c-`. Held.
- **Risk 2** (discovery ends as unactionable prose) — mitigated. D1–D9 name records, helpers
  and exit states; two implementation backlog entries carry the work forward with stated
  preconditions. **But** the D5 defect means one of those two entries is not yet
  implementable, which is exactly the failure this risk describes arriving by a different
  route. Partially held.
- **Risk 3** (mechanism accretes) — held. The design reuses the git object model, existing
  disposition records and preserved run keys; D3 retires the `git add -N` sweep rather than
  adding to it. No new ledger, no new file format.
- **Risk 4** (this task's windows exercise the broken mechanism) — **occurred three times, as
  predicted, and each was recorded as evidence**: `f-` resolving at step 2 over the whole
  task; `g-` Pass 2 re-reviewing Pass 1's content because the anchor stayed at `f-`'s
  checkpoint (shape 1, live); and `j-`'s anchor left at Pass 1's checkpoint by the
  non-narrowing guard. The mitigation — *"record any breach as a fifth data point rather
  than routing around it"* — was followed, and the data points are the strongest empirical
  case the design has.

## Recommendations
### Process Improvements
- **Add a falsification step to exec phases that assert design consequences.** When an exec
  file states what a design *would* do to a mechanism, the claim must cite the code or
  record that governs it. Both of this task's withdrawn claims would have failed such a
  check in seconds.
- **Never re-run `plan-mechanical-check` after the review MAP.** It owns a run boundary and
  the re-run swept five reports. Unlike `security-review-classify` — read-only, safe to
  re-run — this one is destructive. Worth a gotcha in the plan skills.
- **Edit structured `BACKLOG.md` entries through `backlog-manager`, not by hand.** The
  paragraph splice in this task was a direct consequence of hand-editing, and the helper's
  inability to edit entry *bodies* (found independently by three `d-` lenses) is the real
  gap to close.

### Tool and Technique Recommendations
- **The owner's adversarial questioning is the highest-yield review technique this task
  used**, and it is not automatable as currently framed. What *is* transferable: a question
  that asks "which specific values?" against a claim stated in aggregate ("the wrong shas")
  forces the claim to be re-derived from the record, and that re-derivation is where both
  errors surfaced.
- **Keep per-file hash refreshes.** Two refreshes, each in the commit that changed its file.
  A blanket recompute would have signed whatever shape the tree had; the integrity signal is
  only worth having if it can still fire.

### Future Work
Recorded in `BACKLOG.md`; not created by this retrospective beyond what `f-`/`g-` already
added.

1. **Implement the review-window mechanism: one producer, recorded ends** (feature, High) —
   D1–D4, D6–D9. Added in `f-`.
2. **Adopt a subtask's review end, and record a manual attestation** (feature, Medium) — D5,
   deferred behind preconditions (i)–(iii). **This entry now needs revision before it can be
   started**: D5's baseline-equals-mark condition is unsatisfiable for a subtask created at
   the parent's `e-` checkpoint, which is the ordinary case. See § "The structural finding
   this surfaced" in `g-`.
3. **Lens corroboration accepts a previous round's report** (bugfix, High) — added in `g-`
   Pass 2. Three candidate fixes recorded; the cheapest is to have the exec skills rewrite
   every `Report:` line from `review-report-preserve`'s stdout.
4. **The three subsumed entries stay active** — the re-run narrowing bugfix (subsumed by D3),
   the manual-review capture gap (subsumed by D4) and Task 231 (narrowed to the capture
   path). All three are dispositioned against the design but none is fixed, because the
   design is not built. `backlog-manager retire` was deliberately not run.
5. **`c-` retains three defects by owner decision** — a mislabelled `Baseline Commit`, the
   "plan phases advance nothing" premise contradicting D7, and `[baseline, now)` where
   `[anchor, now)` is meant. Historic record; not to be corrected in place.

## Status
**Status**: Finished
**Next Action**: Task complete — suggest merge to the owner
**Blockers**: None identified
**Completion Date**: 2026-09-19
**Sign-off**: Task owner (retrospective authored under `/cwf-retrospective`)

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md`, `b-requirements-plan.md`, `c-design-plan.md`,
  `d-implementation-plan.md`, `e-testing-plan.md`
- Execution: `f-implementation-exec.md`, `g-testing-exec.md` (Pass 1 and Pass 2)
- Preserved review reports: `plan-reviews/**` and `changeset-reviews/**` under this task
  directory. Fifteen of the thirty-two hold an acknowledgement string plus an
  `# Author Response` annotation rather than a report body — see § "Quality Metrics".
- Checkpoint commits: `80044853` (a) … `7ac7607c` (g Pass 2), preserved on the checkpoints
  branch.
