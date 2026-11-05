# Persist plan-review output and register contracts - Retrospective
**Task**: 251 (feature)

## Task Reference
- **Task ID**: internal-251
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/251-persist-plan-review-output-and-register-contracts
- **Template Version**: 2.2
- **Retrospective Date**: 2026-08-23

## Goal
Reflect on what this task delivered, what it cost, and what it teaches — with the two-pass
structure as the central fact rather than an embarrassment to be smoothed over.

## Outcome Against the Success Criteria

| # | Criterion (from `a-task-plan.md`) | Outcome |
|---|---|---|
| 1 | Tampering with any of the four review-contract docs is detected; an untampered tree passes clean | **Met.** TC1: one byte appended to all four → one `validate` run reported 8 violations, each naming its own file. TC2: clean tree `OK`. |
| 2 | What a reviewer said about a plan is recoverable from the committed record | **Met.** Ten preserved lens files tracked and committed, each opening with its marker and an Author Response. |
| 3 | A reader can tell, per reviewer, whether it reported findings, none, errored, or did not report — without the transcript | **Met.** `**State**:` per lens, with `capture-absent` and qualified `<token>: <reason>` for every degraded case. |
| 4 | A plan review that did not happen cannot be read as one that found nothing | **Met in the contract; advisory in force.** The rules exist and every gotcha names the inversion. Nothing *enforces* the write — D3, stated and carried. |
| 5 | The change adds no additional turn to any workflow phase | **Met.** Preservation happens inside the existing REDUCE. |

**Criterion 4 deserves the qualification.** The task closes the gap *in what the record can
express*, not in whether the record gets written. That distinction was made honestly at
design time, not retrofitted here.

## Variance Analysis

### The headline variance: two passes, not one

The plan phases ran twice. `b-` through `e-` were re-run after the owner rejected the
container shape, and `f-`/`g-` were re-executed against the revised plans.

**Cost**: eight extra phase executions, four extra plan-review MAPs (16 + 21 + 23 findings),
one extra five-reviewer exec MAP and one extra two-reviewer MAP. Roughly double the review
expenditure of a single-pass task.

**What it bought**: v2 did not work. The concatenated container delivered an **empty section
to four of its five lenses** — the retrieval failed in both directions, `--exact` returning
the heading row alone and inexact matching over-running into the next report. Pass 1's own
`g-` found it. Shipping v2 would have shipped a feature whose central path was broken while
every gate read green.

**The honest verdict**: the second pass was not waste, it was the task working. But it was
reached late — the shape was settled in `c-` and falsified in `g-`, four phases downstream.

### Estimate vs actual

`a-` did not carry a time estimate, so there is no numeric variance to compute. Recording
that rather than inventing a baseline. What can be stated:

| Dimension | Planned | Actual |
|---|---|---|
| Container shape | one file per plan type | one file per lens under a run-scoped directory (v3) |
| Manifest entries added | 4 | 4 (pass 1); **0** in pass 2 |
| Digests refreshed | 4 | 5 in pass 2 — the two review-contract docs a draft had omitted |
| BACKLOG entries | 7 | 7 in pass 1, **+3** from the pass-2 reviews |
| Preserved-report cost | unmeasured | 53,781 bytes per reviewed phase (v3), against 38,994 (v2) |
| Test cases | TC1–TC15 | TC1–TC22 — seven added in pass 2, six of them for paths that had no case at all |

**The cost variance is the one worth naming: v3 costs *more* than v2, not less.** The
per-lens shape was chosen for retrievability. It was never cheaper, and `g-` says so.

## What Went Well

**1. The reviewers caught the defect four plan reviews had missed.** § 0f said to read the
run key from the predecessor block, and the block had no run-key field. The revision line
holds 40 characters; the bound accepts 12. **Every well-formed record would have resolved to
`predecessor state unknown`** — FR5 delivering nothing on every task, forever, while
degrading into a state that reads as a legitimate absence. Two reviewers found it
independently, by different routes.

That is the exact inversion the whole task exists to close, and it was about to ship inside
the task closing it.

**2. The changeset reviewers caught the task not applying its own principle.** `g-` quoted a
live injection payload verbatim and unmarked, while the same changeset argued at length that
a marker must travel with the bytes it marks. The rule shipped this task did not even cover
the case, being scoped to *preserved* bytes rather than author-written quotes.

**3. Falsifying the shape was cheap because the evidence was kept.** All three container
shapes now sit in one task directory. Nothing was migrated, so nothing was lost, and the
progression is legible.

**4. Deriving rather than restating.** Step 2a derives the refresh set from
`git diff --name-only` ∩ registered paths. A hand-written list had already silently shrunk
between drafts — from five to three, omitting the two docs the pass spends most of its time
editing.

**5. Two independent gaps were found by measuring rather than asserting.** TC13's residency
figures, and TC15's failing set having grown from three files to five.

## What Could Be Improved

**1. The container shape was settled too early and falsified too late.** `c-` chose v2 on an
argument about orphan files; `g-` refuted it by *running* a retrieval. Nothing between those
points tried one. **The lesson: a design whose central property is "the record can be
retrieved" needs a retrieval attempt at design time**, not at testing time. One
`cwf-markdown-reader section` call against a hand-built sample would have done it.

**2. Restating a rule is not resolving it.** The run-key defect survived four plan reviews
because each layer restated *"read the run key from the predecessor block"* without checking
what the block contained. Four documents agreed with each other and none checked the
referent.

**3. A duplicated step label reached exec.** `d-` Step 1 numbers two different steps `1h` and
two `1i`. The mechanical check does not look at labels, and no reviewer caught it until the
live launch. Both pairs ran, but the second pair holds the last two of five registered-file
edits — the edits `d-` itself says no gate detects if skipped.

**4. `g-` shipped `Finished` and green against a design that had been deleted.** `f-` marked
its own pass-1 results superseded; `g-` did not, and its Status read terminal. Under
compaction a resumed session reads a green testing gate for untested instructions. Caught by
two reviewers, fixed in this pass — but it is a structural gap: **the workflow model has no
way to express "finished against a superseded plan"**, and `workflow-manager status` cannot
see it.

**5. Cost was collapsed once.** Output cost and standing cost were both filed under an entry
that can only act on output. Caught in review.

## Key Learnings

**1. A degraded state that is *documented* is still an inversion if it is also the *common*
state.** `predecessor state unknown` is a correct, declared, fail-closed disposition — which
is exactly why the run-key defect would have been invisible. The chain would have died into
a state that looks like careful engineering. **A fail-closed default hides a total failure
just as well as it prevents a silent one.** The remedy is a positive-direction test, and
this task still does not have one.

**2. Guardrail prose earns its residency where the mistake is available to make.**
`plan-review.md` grew 25.5%, and almost all of it is failure-branch text. The instinct is to
trim it. This task is the counter-evidence: the defect survived four reviews *because* the
contract stated the rule without stating what breaks it.

**3. Prose doing a script's job fails in ways a script cannot.** Inside this one task, § 3 as
prose produced: a Bash-only instruction handed to the one reviewer without Bash; an
unsubstituted `{Lens}` placeholder in three prompt lines; a missing separator that silently
broke retrieval; and a run-key source that did not exist. Three of the four are classes a
helper cannot get wrong.

**4. Verbatim preservation means the record cannot be corrected, and that is the property.**
A reviewer misattributed a quote in a committed report. The disposition was to reject the
*edit* and record the correction in the Author Response. Amending a reviewer's bytes to
correct the reviewer destroys the only thing the artefact has.

**5. "Unchanged in extent" is the shape of a smoothing sentence.** The claim was written
directly above evidence contradicting it. Continuity claims about a known-red gate are where
drift hides, because nobody re-measures what is already documented as broken.

## Recommendations

1. **Add a positive-direction FR5 test** — a `-2` run's predecessor resolution reaching the
   `-2` directory. It is the case that would have caught the run-key defect before a reviewer
   did, and every current FR5 case asserts rejection or declaration only.
2. **Try a retrieval at design time** whenever a design's central claim is that something can
   be retrieved. Cheap, and it is what falsified v2.
3. **Answer D6** — retention of superseded run directories. Shipped as (a); nothing prunes.
4. **Give the workflow model a way to mark a phase superseded.** `g-` reading `Finished` for
   a deleted design is not a documentation slip; the status vocabulary cannot express it.
5. **Take the permission-model entry next.** `prove -r t/` has been red across eight backlog
   entries and this task made the ninth sighting. A gate that is always red stops being read.

## Follow-up Items Recorded

Ten BACKLOG entries; seven in pass 1, **three added by the pass-2 reviews**:

- FR5's instruction boundary has detection and evidence but **no survivability control**
  (High) — a reviewer that reads a poisoned predecessor and emits `no findings` is
  byte-indistinguishable from a genuine clean review.
- **A quoted-back verdict block can hijack the last-block-wins parse** (High) — a reviewer
  that *refuses correctly* and quotes a fence-bearing payload puts the attacker's
  `cwf-review` block after its own. Deliberately not merged with the entry above: there the
  reviewer complies, here it behaves correctly and the record is still wrong.
- Unstarted later-lettered wf files enter the exec changeset as raw template (Medium).

Plus: the absolute-paths entry re-rated Low → **Medium**, with its scope corrected — this
task *publishes* the instances, so it is remediation, and normalisation applied later cannot
reach bytes already in history.

## Recorded, Not Fixed

- **`prove -r t/` is red.** 1,425 of 1,426. TC-8 asserts a permissions floor against a
  ceiling implementation. Pre-existing, out of scope, Very High entry filed. **Open delta**:
  three failing files in pass 1, five now; mechanism not established.
- **`c-design-plan.md` diverges from the shipped text** — its allocation paragraph still
  describes an unbounded `mkdir` loop, and its block example predates the `Run key:` line.
  Plan files are not edited out of phase; the shipped text is the copy that binds.
- **The ten committed lens files predate the `Run key:` header field.** Not retrofitted, for
  the same reason the v2 records are not migrated: a preserved report is not edited after the
  fact. Read the run key from the directory name.

## Status
**Status**: Finished
**Next Action**: Merge to main (human-only — command suggested, not executed)
**Blockers**: None. `prove -r t/` red on the pre-existing TC-8 defect, carried deliberately.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All ten phases complete. Two passes through `b-`–`g-`. Five registered docs edited, five
digests refreshed, zero manifest entries added in pass 2 (four landed in pass 1). Ten
preserved lens files tracked. 24 test cases: 23 pass, one pre-existing failure.
`cwf-manage validate` OK.

## Lessons Learned

The task's own defect is the lesson. It set out to stop a review that did not happen from
reading as one that found nothing — and nearly shipped a chain that would have delivered
nothing on every task, reporting a correct-looking `predecessor state unknown` each time.

Four documents restated the same sentence and none checked its referent. What caught it was
not another restatement: it was two reviewers reading the *block* the sentence pointed at.
