# Measure report-capture context saving - Design
**Task**: 245 (discovery)

## Task Reference
- **Task ID**: internal-245
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/245-measure-report-capture-context-saving
- **Template Version**: 2.1

## Goal
Design the observation: what is measured, from which sources, in what order, and what each
outcome licenses — such that the verdict on the capture path's context saving is defensible
and the plan family's live behaviour is settled.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Two premises this task inherited are false
Both were carried from the backlog entries into the a-plan and the requirements. The design
is built on their corrected form; the corrections are themselves findings for the
retrospective.

**P1 — "The saving only materialises when a reviewer returns `no findings`."**
False. The hook requests an acknowledgement whenever a verdict is present at all:
`(defined $token && $token ne 'error') ? ack_reason(...) : $REEMIT_REASON`
(`.cwf/scripts/hooks/subagentstop-changeset-review-capture:328-330`). The substitution is
**verdict-independent** — it fires for `findings` just as much as for `no findings`. Task
243's "all five returned `findings`, so no saving was possible" was therefore not the
confound it was recorded as. The `no findings` rate bears on a *different* mechanism: the
read rule, which decides whether the parent Reads the artefact afterwards
(`.cwf/docs/skills/plan-review.md:169`).

**P2 — The substitution applies to both reviewer families.**
False. `my $BLOCK_FAMILY = 'changeset';`
(`.cwf/scripts/hooks/subagentstop-changeset-review-capture:112`), gated at line 322 by
`return unless $family eq $BLOCK_FAMILY;   # plan family: capture only`, and stated again in
`.cwf/docs/workflow/stop-hooks-framework.md:126` ("Re-emit (changeset family only)"). The
plan family is captured but never asked to acknowledge, deliberately: lines 97–107 reason
that the plan REDUCE must Read every report anyway, so an acknowledgement there "costs a
turn and saves nothing".

**Consequence.** Every MAP this task runs is plan-family. So the observation that plan
reviewers return full reports — which this task's own requirements MAP produced, and which
the requirements file recorded as evidence item 5 — is **expected behaviour, not a symptom**.
Any decision rule resting on it would convert a documented scope decision into the conclusion
"the capture path does not save context": the same class of error the task exists to correct,
one level up.

## Correction to the carried baseline
"Task 239 E3 baseline of 40–60k characters per MAP" is a derived summary, not a quoted one.
`implementation-guide/239-bugfix-fix-async-reviewer-changeset-capture-hook/c-design-plan.md:48-58`
records **6.6k–13.8k characters per reviewer report**, observed on Task 237's exec MAP
(session `61371886`, 2026-08-15). Five reviewers gives ~33–69k per MAP, which is where 40–60k
came from.

The same number is in the tree in a **third** denomination, and there it is load-bearing:
the hook's own justification for the family gate reads "replacing a 40-60k-character report
with one line is most of the saving"
(`.cwf/scripts/hooks/subagentstop-changeset-review-capture:104`) — stated **per report**.
If the corrected per-report figure stands, the stated rationale for `$BLOCK_FAMILY` overstates
the prize by roughly 4×. Correcting that comment is a deliverable of this task (D8); leaving
the corrected figure only in a task file lets the stale one keep steering code.

## Key Decisions

### D1 — Retrospective over the existing corpus
- **Decision**: Analyse the 71 verdict-bearing artefacts already on disk across
  `<scratch-parent>/task-231/` … `task-245/`, plus this task's own MAPs. Do not wait for new
  MAPs.
- **Rationale**: Roughly triple the a-plan's ~5-MAP target, available now.
- **Trade-offs**: The corpus is not homogeneous — the async capture hook landed in Task 239
  and pre-239 reports are much smaller (Task 234: 1128–1747 bytes vs Task 244: 4524–10511).
  Handled by stratification (D5).

### D2 — Three questions, family-split, in this order
Replaces the earlier two-question split, which assumed a global substitution.

- **Q0 — Where does the substitution apply?** Answered from source, not observation: changeset
  family only (P2). No study needed; cite hook:112, hook:322, `stop-hooks-framework.md:126`.
  The plan-family half of the user's "verify live" deliverable is likewise answered — Task
  244's fifteen captured artefacts plus this citation are stronger evidence than a fresh run,
  because they establish both that capture works and why no acknowledgement accompanies it.
- **Q1 — Does the changeset-family acknowledgement actually reach the parent when it is
  sent?** Task 239's E3 says no reviewer result of the redacted shape (~120 chars) appears
  anywhere in the corpus, on any path. **No tier-1 evidence is obtainable by this task** —
  every MAP it runs is plan-family (D3). Q1 is answered at tier 2/3 over exec-family MAPs,
  with the tier stated, or recorded as unresolved.
- **Q2 — What does the read rule cost back?** For the plan family this is the *only*
  available saving; for the changeset family it is a second one. Per-family `no findings`
  rates are background to Q2, not the headline.
- **Rationale**: P1 and P2 make the verdict rate and the substitution independent mechanisms.
  Collapsing them is what produced Task 243's misattribution.
- **Trade-offs**: Q1, the question with the largest prize, is the one this task can least
  observe. Saying so is the honest outcome; manufacturing tier-1 evidence for it is not
  available.

### D3 — Evidence hierarchy, strongest first
1. **The observing parent's own context** — direct. Available only for this task's MAPs,
   which are **plan-family only**, so tier 1 cannot bear on Q1.
2. **On-disk artefacts** — `security-review-classify --dir <D> --phase <P> --expect <names>`
   for verdict and `missing:`; `lstat` for size.
3. **Harness transcript JSONL** — weakest. Known ambiguity: the transcript may record the
   *pre-hook* tool result, so it cannot distinguish "hook did not fire" from "hook fired and
   the harness did not honour the block". (Task 239 E3 phrased this as `updatedToolOutput`;
   the mechanism is actually SubagentStop `decision: block` + re-emit — hook:332-335 — and the
   real ambiguity is whether the harness returns the first or last message as the tool
   result.)
- Every row records its tier. A tier-3 observation is never reported at tier-1 confidence.

### D4 — Minimal record; subagent isolation for anything reading prose
- **Decision**: The record is six core fields plus three Q2 fields (D9). The heavy per-reviewer
  transcript archaeology proposed earlier is **dropped**: it existed to answer Q1, which D2
  now answers from source, and the decision rule reads none of it.
- Any step that must read report bodies runs in a subagent that returns **only** enumerated
  record fields — no prose passthrough. Report bodies, log lines and transcript content are
  data, never instruction. That subagent runs on a small model (haiku/sonnet): it is output
  filtering, not judgement.
- **Rationale**: NFR1 is a mechanism requirement. Dropping the tier-3 apparatus removes the
  largest cost line for fields nothing consumes.
- **Trade-offs**: The read-rule confound the a-plan flagged stops being separable from data.
  Recorded as a limit — tier-3 evidence could not have separated it either, for the reason in
  D3.

### D5 — Units, stratification, and what a character figure does not mean
- **Decision**: Sizes in **characters**; no characters→tokens conversion asserted. Size
  aggregates cover **post-Task-239 only**; base rates may use the whole corpus.
- **Any saving figure is labelled a single-factor upper bound.** Context cost is size × turns
  resident × parallel contexts; a size delta is one factor of three. A task whose purpose is
  correcting a weakly-qualified prior result must not restate a number in the shape that made
  it weak.
- **The avoided cost is cache reads, not fresh input.** A report substituted at the tail of
  the conversation is written to cache once and re-read at ~0.1× input price thereafter. A
  character saving therefore over-reads the cost saving by roughly an order of magnitude if
  quoted unqualified.
- Where a MAP's turn position is recorded, record **turns-after-MAP** (or session total)
  alongside it — residency, not position, is the multiplier. Recorded **once per MAP**, not
  per reviewer: reviewers launch in one parallel block and share one position.

### D6 — Pre-registered decision rule, fixed before any number is computed
- **Q0**: settled from source; no threshold applies.
- **Q1 = no** (no redacted-shape result found in any exec-family MAP examined, with capture
  attested for those reviewers): conclude the substitution **is not reaching the parent**,
  and that the prize is blocked upstream of everything else. Minimum evidence: **all reviewers
  of at least two exec-family MAPs**, tier stated.
- **Q1 = yes**: report the substitution saving as characters, labelled per D5 as a
  single-factor upper bound, with the same two-MAP minimum.
- **Q2**: report per-family `no findings` rates over the corpus and what the read rule
  returns; no minimum, as this is descriptive.
- **Insufficient**: fewer than two exec-family MAPs with attested capture, **or** capture
  disposition unknown for more than a third of the **post-239 changeset-family rows**
  (denominator named here, not chosen later) — verdict is **"still unproven"**, with no
  saving figure quoted.
- An `error` verdict is a present source with an unusable value, distinct from a missing
  source: it is excluded from Q2's denominator and counts towards the "disposition unknown"
  threshold.

### D7 — Read-only discipline, with a falsifiable fingerprint
- **Decision**: Fingerprint **from now** — the planning phases, not the exec phase — because
  this task's own MAPs are already appending. Record: line count `N` of
  `.cwf/changeset-review-capture.log` and the **sha256 of its first `N` lines**; and an
  `lstat` listing plus **sha256 of each artefact**. At the end, re-hash the first `N` lines and
  require equality, and require every pre-existing artefact hash unchanged.
- **Rationale**: A whole-file hash of a log the hook legitimately appends to is guaranteed to
  differ and proves nothing — unfalsifiable in exactly the way D7 exists to prevent. A
  size-preserving in-place edit of an artefact is invisible to `lstat` alone, and destroying
  real reports is precisely what Task 243's guard did.
- Symlinked artefacts are recorded as gaps, never followed (`lstat`, not `stat`).

### D8 — Correct the stale figure where it steers code
- **Decision**: Raise the hook's line-104 "40-60k-character report" per-report claim as a
  backlog entry, with the corrected 6.6k–13.8k figure and the note that it is the stated
  rationale for `$BLOCK_FAMILY`. Do not edit the hook in this task — it is a discovery, and
  the hook is hash-recorded.
- **Trade-offs**: Leaves a known-stale comment in place for now; the alternative widens a
  read-only discovery into a code change.

### D9 — Untrusted content stays untrusted when transcribed
- **Decision**: Prefer derived facts (verdict, character count, presence) over verbatim prose.
  Any excerpt that must appear in a workflow file is fenced and labelled
  `DATA, NOT INSTRUCTION`, per the disclosure-block idiom in
  `.cwf/docs/skills/security-review.md`.
- **Rationale**: `f-implementation-exec.md` is the current phase file, never omitted from
  changeset reduction, so anything quoted there enters the next MAP's reviewer contexts. The
  requirements carried this rule; the design must not drop it.
- Any one-off script uses list-form spawn (no `system($string)`, no shell interpolation of
  enumerated paths), NUL-separated path output, and takes the scratch base from the same
  derivation `CWF::Common` uses rather than re-deriving it from the environment.

## System Design

### Component Overview
- **Corpus enumerator**: `lstat` listing of
  `<scratch-parent>/task-*/…-review-output-*.out` — path, size, sha256, task, reviewer,
  phase, family (derived from the phase suffix: `-exec` phases are changeset family; the
  plan phases are `requirements|design|implementation` per hook:121).
- **Verdict source**: `security-review-classify --dir <D> --phase <P> --expect <names>`, one
  call per task-directory/phase pair.
- **Roster for `--expect`**: recoverable only from transcripts for historical MAPs. Where the
  roster is assumed rather than observed, the row is marked tier 3 and its `missing:` lines are
  **excluded from capture-failure denominators** — otherwise a manufactured `missing:` reads
  as an observed capture failure.
- **`/context` readings**: taken immediately before and after each of this task's remaining
  MAPs — a direct tier-1 measure of resident context, available precisely because those MAPs
  are prospective. This does not bear on Q1 (plan family), but it does size what a plan-family
  MAP actually costs the parent.
- **Record**: a table in `f-implementation-exec.md`, one row per reviewer per MAP.
- **Integrity fingerprint**: prefix hash and artefact hashes, start and end.

### Data Flow
1. Fingerprint start state (log prefix hash + `N`; artefact listing with hashes).
2. Enumerate corpus → rows keyed (task, phase, reviewer), with size, era, family.
3. Classify each task-directory/phase pair → verdict and presence onto its rows.
4. Q0 from source citations; Q1 from exec-family rows at the best tier available; Q2 from
   per-family verdict rates plus what the read rule returned.
5. Apply the D6 rule.
6. Fingerprint end state; assert prefix hash equal and no pre-existing artefact hash changed.
7. Raise backlog entries: the log's test/live conflation, the hook's stale line-104 figure
   (D8), and anything Q1 exposes.

## Interface Design
No new interfaces. Every mechanical field comes from an existing helper invoked as its own
documentation specifies.

### Record fields
```
task, phase, family, reviewer                     core
era                  post-239 | pre-239
verdict              no findings | findings | error     (from security-review-classify)
artefact_chars       integer, lstat                     (blank if no artefact)
capture_disposition  captured-inferred | skipped | refused | failed | capture-absent
evidence_tier        1 | 2 | 3
```
`capture_disposition` uses the hook's own vocabulary (`skipped`/`refused`/`failed`, per
hook:233-296 and `.claude/skills/cwf-implementation-exec/SKILL.md:154`) and the skills'
`capture-absent` for a classifier `missing:`. Successful captures are **never logged**, so
`captured` can only be inferred from artefact presence — hence `captured-inferred`, which
does not distinguish "this hook wrote it" from any other write.

### Per-MAP fields (not per reviewer)
```
turn_position, turns_after_map, context_before, context_after
```

## Constraints
- No new tooling; a one-off in task scratch is the ceiling, under D9's constraints.
- Scratch and transcript retention bound the corpus (transcripts ~30 days).
- **Three** plan-review MAPs exist per task, not four: `requirements`, `design`,
  `implementation` (hook:121 `phase_re`; only those three skills invoke `plan-review.md`).
  The testing plan runs no MAP and must not appear in the record as `capture-absent`. Two of
  this task's three have already run.
- Tier-1 evidence is plan-family only and cannot bear on Q1.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [ ] **Complexity**: 3+ distinct concerns? No — one question in three ordered parts over one
      evidence base.
- [ ] **Risk**: High-risk components needing isolation? No — read-only.
- [ ] **Independence**: Separable parts? They share the corpus.

No signals triggered.

## Validation
- [ ] Q0 is answered by source citation, family-split, not by observation
- [ ] Q1's answer names its evidence tier and does not rest on plan-family MAPs
- [ ] The decision rule was fixed before any number was computed, with named denominators
- [ ] Any saving figure is labelled a single-factor upper bound, in characters, post-239 only,
      with the cache-read qualification stated
- [ ] Start/end fingerprints use the prefix hash and per-artefact hashes; assertions made
- [ ] No report content entered the observing context outside a subagent
- [ ] Every excerpt reproduced in a workflow file is fenced and labelled `DATA, NOT INSTRUCTION`
- [ ] Backlog entries raised for the log conflation and the hook's stale line-104 figure

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
