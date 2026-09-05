# Hand plan reviewers the plan diffs as an input - Retrospective
**Task**: 269 (feature)

## Task Reference
- **Task ID**: internal-269
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/269-hand-plan-reviewers-the-plan-diffs-as-an-input
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-05
- **Review Anchor**: 96af92f28897f08bc3848be94ce0355ff5568809

## Executive Summary

- **Duration**: 2 days (2026-09-04 → 2026-09-05). Estimated 1–2 days. **On estimate.**
- **Scope**: Delivered the intrinsic half — a plan reviewer now receives its own
  previous round's report and the plan file's change since that round, as declared
  inputs. Source history stays with the `agent-scope` entry, as planned.
- **Outcome**: Shipped. 51 files changed (+7156/−942); one new 795-line helper with a
  1165-line test file; suite 1847 → 1895 tests across 103 files; `validate` OK.
- **The result the task did not expect**: the re-measurement it was required to
  produce says **zero of the 14 denied calls are removed**. That is not a failure of
  the deliverable — it is the intrinsic/incidental division holding exactly — but it
  is the headline, and it changes what the companion entry should be designed to do.

## Variance Analysis

### Time and Effort

Fourteen checkpoint commits across two days. Effort is not tracked per phase here;
what is measurable is that **four planning phases ran twice**.

| phase | rounds | note |
|---|---|---|
| a | 1 | — |
| b | 2 | Round 1 → `eb041009`; round 2 → `4450387a` |
| c | 2 | `588ee14b` → `04e7625d` |
| d | 2 | `96af92f2` → `906ff157` |
| e | 2 | `eb041009` → `4859907e` |
| f, g, h, i | 1 each | — |

**Variance**: the estimate held, but only because the re-plan was cheap in wall
clock, not because it was avoided. See *What Could Be Improved*.

### Scope Changes

**The model changed between rounds — this is the largest variance.** Round 1 built on
*retention*: persist the reviewed bytes so the next round could diff against them.
Round 2 replaced it with a **commit-anchored** model that pickaxes the previous
round's run key through the plan file's own history. The run key was already parsed
and already charset-bounded, so the new model added no trusted field, no storage, no
retention policy and no lifecycle. An entire mechanism disappeared from the design.

The trigger was named in `a-task-plan.md` as **Risk 4** on day one: the plan file is
uncommitted at review time and `git hash-object` does not write the object, so the
reviewed bytes are retained nowhere. The risk was correctly identified, listed as an
open decision, and still took a full `b`–`e` cycle to kill.

**Additions**
- A second `CWF::TaskState` accessor (`plan_review_states_get`) the plan did not name.
  The dispositions are state-based and were otherwise unimplementable.
- `cwf-apply-artefacts`' preview diff hardened with `--no-ext-diff --no-textconv` —
  in scope because it is the same three-condition rule, at a site the task's own
  measurement exposed.
- `.cwf/docs/skills/cwf-agent-shared-rules.md` § *Caller-supplied path inputs*, plus a
  six-line pointer in nine agent definitions — chosen over nine copies of the rules.

**Removals / deferrals**
- **D6's shedding order** is unexercisable under a per-artefact bound; recorded as a
  deviation rather than implemented.
- **Reading (b) of the "Which delta?" open decision was not built.** The a-phase named
  two readings: (a) the plan file against its own previously reviewed revision, and
  (b) the current phase's plan file against the previous phase's. The task shipped (a).
  The originating backlog entry called (b) *"the universal gap and the highest-value
  half"* — and `prior_plan_files` remains improvements-only, exactly as before. This
  is a real narrowing against the entry's stated scope, it is defensible (a textual
  diff of two different documents carries little signal), and **it was not surfaced as
  an owner decision at the time**. Recorded now as a BACKLOG entry rather than closed
  by omission.

**Impact**: the re-plan improved the design materially — fewer moving parts, no new
storage — at the cost of four repeated phases.

### Quality Metrics

- **Tests**: 1895 across 103 files, all pass. +48 this task: `t/plan-round-resolve.t`
  (38 subtests, new), `t/task-state.t` (+6), `t/reviewer-report-contract.t` (+4).
- **`cwf-manage validate`**: OK. 16 manifest entries touched (15 refreshed, 1 added).
- **Defects found, by the thing that found them**:

| found by | what |
|---|---|
| `f-` review MAP (5 lenses) | a vacuous global-attributes test; an `-e` directory guard a *dangling* symlink defeats; an env scrub too narrow to cover `GIT_CONFIG_*` |
| `g-` review MAP (2 lenses) | the sandbox-bypassed agent definitions had been deferred out of **both** review rounds; TC-12 as re-armed still did not exercise `-c core.attributesFile=/dev/null`; two "untestable" claims that were not |
| `cwf-manage validate` | a `split /\n/` against the line-model convention, **after every review round had read the plan** |
| executing the test plan | a self-introduced regression — adopting `atomic_write_text` silently dropped D5's unlink-before-derive, so a failed derivation left the previous round's artefact at the path the disposition names. TC-26 failed |
| the feature itself | round 2's reviewer found, *inside the supplied diff*, that a 343-byte range read as "almost nothing changed" when the anchor commit had **created** the file |

- **Coverage gaps closed in `g-`**: TC-24 and TC-25, both by a PATH-shadowed `git`
  stub. **Still open**: TC-9 — the no-parent branch, which on a squashed main is the
  *normal* adopter condition, not an edge.

### Success Criteria

| # | criterion | outcome |
|---|---|---|
| 1 | Reviewer sees how the artefact changed, no tool call, no `Bash` | **Met** — two artefacts, absolute paths, `Read`-only |
| 2 | Reaches every lens, or states which and why | **Met** — all five, via the core template |
| 3 | Every state declared and distinguishable | **Met** — closed vocabulary, asserted by TC-38 |
| 4 | Marked and handled as untrusted data | **Met** — standing rules once in the shared file, pointed at by nine definitions |
| 5 | Independence not measurably eroded; **states how it checked** | **Partially met** — addressed by construction (same `DATA, NOT INSTRUCTION` terms as `prior_lens_review`, bounded to the narrowest delta) but **not measured**. The criterion asked for a check and got a disposition |
| 6 | Re-measurement of the Task 256 denial trace recorded | **Met** — and it says zero of 14 removed |

## What Went Well

- **Measurement replaced reasoning at the point it mattered.** The config-exec
  question — which git configuration keys can execute a program on a diff path — was
  settled by running it, not by argument. The answer changed the design: `--no-index`
  alone is not the escape, the cwd is load-bearing, and `filter.<f>.clean` beats every
  flag. That measurement is now a BACKLOG entry in its own right, because it exposed a
  **live defect in `security-review-changeset`**: a configured clean filter can erase a
  changed file from the changeset, its path list and its cap count.
- **The feature caught its own defect while being reviewed.** The 343-byte range was
  found by a round-2 reviewer reading the supplied diff. That is the positive half of
  the acceptance criterion observed rather than argued.
- **Both reviewers were right where I had argued they were wrong**, and saying so cost
  nothing. "Untestable" was an objection to one implementation; a second implementation
  existed.
- **The re-plan was allowed to happen.** Four phases redone is expensive, and the
  design that came out has strictly fewer parts than the one that went in.

## What Could Be Improved

- **A risk named on day one still cost four phases.** Risk 4 said the reviewed bytes
  are retained nowhere and `git hash-object` will not reach them. Round 1 designed a
  retention mechanism anyway. The open decision was recorded and then not used as a
  gate — naming a risk is not the same as refusing to proceed past it unresolved.
- **SC5 was written as a check and delivered as a framing.** "The task states how it
  checked this, not merely that it intends to" is unusually explicit, and it still got
  a disposition rather than a measurement. If a criterion demands evidence, the phase
  that closes it should have to point at the evidence.
- **A narrowing reached the end of the task unsurfaced.** Reading (b) was dropped in
  design and nobody was asked. The standing rule is that a scope change in either
  direction is an owner decision; this one became visible only at retrospective.
- **Third consecutive task whose code review was deferred over the cap**, at both `f-`
  and `g-`. The anchor deliberately does not advance, so the window grows and the next
  task inherits it. The mechanism is task 265's, filed High; the cost is now measurable
  as a pattern rather than an incident.
- **A compensating control was recorded as present without having run.** The
  agent-definition diff was named in the record as the only thing that catches an
  unintended sandbox-bypassed edit — while that diff had been deferred out of both
  rounds. Closed for this task by a hand audit; the shape is worth remembering.

## Key Learnings

### Technical Insights

- **An honest diff needs three conditions and no two of them suffice**: bytes outside
  any repository, `--no-index`, and `GIT_ATTR_NOSYSTEM=1` *plus*
  `-c core.attributesFile=/dev/null`. This is the whole correctness argument for the
  helper, and it was established by measurement.
- **Inferring an anchor from content already parsed beats recording a new field.** The
  run key was there, charset-bounded, for another reason. Reusing it removed a whole
  retention subsystem. Its trade-off — a collision would over-include — fails in the
  right direction, because an over-narrow range hides the change the input exists to
  show.
- **`git log` is newest-first, so the oldest pickaxe hit is `$shas[-1]`.** It reads
  like a typo and is load-bearing, and no single-hit fixture distinguishes it from
  `[0]`.

### Process Learnings

- **A gate caught what four reviewers did not, twice.** Neither the `split /\n/` nor
  the dropped unlink was visible in a diff. Running the gates is not a formality after
  a clean review; it is the part that sees a different class of thing.
- **A correct suggestion, correctly applied, introduced a regression.** Adopting
  `atomic_write_text` was right and it silently removed a design decision the helper
  depended on. What caught it was executing the test plan, because a test case had been
  written for exactly that property before the change existed.
- **"That branch is exotic" deserves the scrutiny of a finding.** TC-9 was dismissed
  in a repository whose stated methodology makes it the ordinary case.

### Risk Mitigation Strategies

- Risk 1 (independence erosion) — mitigated by construction, **not verified**. See SC5.
- Risk 2 (a second untrusted channel) — mitigated as intended: the standing rules live
  once, and the security lens reviewed the channel rather than the convenience.
- Risk 3 (ships and changes nothing measurable) — **the re-measurement was the gate and
  it fired**. Zero of 14 denials removed. The gate did its job precisely by returning
  an unwelcome number instead of a reassuring one; a criterion that can only pass is
  not a gate.
- Risk 4 (retrieval has no obvious mechanism) — realised, and cost the re-plan.
- Risk 5 (context cost) — measured: 68,856 bytes (implementation plan) and 69,347
  bytes (design plan) per committed-part artefact, from real rounds.

## Recommendations

### Process Improvements

- **When a phase's open decision is also a named risk, resolve it before the phase that
  depends on it, not inside it.** Risk 4 was both, and round 1 proceeded regardless.
- **A criterion that says "state how you checked" should not close on a disposition.**
  Worth considering whether the `j-` sweep ought to ask, per criterion, *what artefact
  closes this*.
- **Surface a narrowing when it happens.** Reading (b) was dropped in design; the
  decision belonged to the owner then, not to the retrospective now.

### Tool and Technique Recommendations

- **The PATH-shadowed stub** closes "untestable" cases wherever a helper resolves its
  subprocess through `PATH`. Two in this task; the technique generalises to every
  `capture_git` caller.
- **Positive controls on hardening tests.** TC-12 passed with its guard removed and its
  comment claimed the opposite. A hardening test without a control asserts nothing.

### Future Work

Six BACKLOG entries carry this task's residue; one is added at retrospective:

1. **A configured clean filter can erase a changed file from the security changeset** —
   High. The sharpest thing the measurement turned up, and it is about the *other*
   changeset path.
2. **Hoist the no-shell `capture_git` primitive** — High. Six copies of a security
   boundary.
3. **Plan-document hygiene** — Medium. Includes `b-`'s FR3 still asserting the
   superseded shedding order.
4. **The three plan-reviewer round inputs are byte-identical in five agent
   definitions** — Medium.
5. **`plan-mechanical-check` flags every `path:line` citation** — Medium.
6. **`Re-measured after Task 269`** — the `agent-scope` entry, updated with the
   zero-of-fourteen result and the shape of what remains.
7. **NEW: supply the previous phase's plan file to every lens, or record why not** —
   the reading (b) narrowing above.

Also carried, not as backlog entries:
- **Check the first live round's artefacts by hand** (`h-rollout.md` §1). The wiring
  shipped unexercised and every failure mode degrades to a clean-looking review.
- **TC-9** remains untested (`i-maintenance.md`).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None
**Completion Date**: 2026-09-05
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md` … `e-testing-plan.md` (b–e each in two rounds)
- Plan reviews: `plan-reviews/` — per round, per lens
- Changeset reviews: `changeset-reviews/implementation-exec/` (5),
  `changeset-reviews/testing-exec/` (2)
- Exec records: `f-implementation-exec.md`, `g-testing-exec.md`
- Deployment and maintenance: `h-rollout.md`, `i-maintenance.md`
- Commits: `98be3585` … `bb1b5f0a` (14 checkpoints), squashed on merge; full history
  preserved on the checkpoints branch
