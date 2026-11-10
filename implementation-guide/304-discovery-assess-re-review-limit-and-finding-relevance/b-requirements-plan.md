# Assess re-review limit and finding relevance - Requirements
**Task**: 304 (discovery)

## Task Reference
- **Tracker ID**: internal-304
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/304-assess-re-review-limit-and-finding-relevance
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Specify the evidence this discovery must produce to answer the owner's four questions
(`a-task-plan.md` § Goal): (1) should the re-review limit (the glossary's **round
limit**; the two terms mean the same here) stay a number or become a trigger; (2) the model's decisions vs the owner's; (3) the relevance of reviewer findings
by risk, including whether the item, feature or method behind a finding can be removed
so the problem is moot; (4) how well we have done since review rounds were introduced.

The deliverable is data and analysis. **This task does not change the review subsystem
or any shipped CwF code**; recommendations are outputs for the owner to decide on.

**Revised 2026-11-07 (owner, at `f-` Step 3).** The census found a classification set of
2559 findings, most of it in long owner-record phases. Grading every one of them would
spend the judgement effort on minors. The judgement is now done in two passes:
1. a light, unbiased first pass;
2. a second pass that goes deep where the first pass shows the decisions turn.

The rule for choosing where the second pass goes is committed before the first pass is
read, so the data chooses the focus and the model does not. The focus is ranked:
- **correct**: fewer false positives and fewer false negatives;
- **secure**: we measure what we think we measure;
- **fast**: efficient reviews that implement only the suggestions worth their cost.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### Evidence base
- **FR1 — Evidence inventory.** Every source that records review rounds, findings,
  dispositions, owner choices or model recommendations is listed with what it records,
  the tasks and dates it covers, and its gaps. Primary sources come first, ahead of the
  free-text reports: the sealed `round` and `resolutions` records, the `migrated` and
  `blank` migrated-rounds records (glossary § "round record", § "migrated-rounds
  record"), and the `## Review: Owner Choice (…)` records (69 found at kickoff, in 19
  tasks from 239 to 303). Then: the preserved reports under
  `implementation-guide/*/{changeset,plan}-reviews/`, whose `# Author Response` blocks
  are the only per-finding disposition record before `resolutions` existed (302.4),
  checkpoints branches, BACKLOG
  `Identified in` lines, per-phase active hours, session transcripts and sibling project E, the
  maintainer's out-of-repo correctness-and-efficiency assessment (2026-09-08), and the
  memory data points (302.5 `d-` rounds 11–21; 302.6 `f-` 10 rounds).
- **FR2 — Eras.** The changes to the review subsystem that bound comparable periods are
  each dated and tied to a task, so every later measure can be reported per era. At
  least: the introduction of review rounds; the round limit; the owner choice at the
  limit; the v2.1 → v2.2 format change (Task 302.6: v2.1 kept no rounds in `b-`/`c-`/`f-`
  and limited `d-`/`g-` to 2; v2.2 gives every reviewed phase rounds with a configurable
  limit, default 3); per-finding `resolutions` records (302.4); prior-round reports
  reaching plan reviewers; and any others found. A phase whose rounds straddle a boundary
  is assigned by a stated rule, and the number of such phases is reported.
- **FR3 — Scope and the two passes.** Before extraction, a written scope rule names the
  tasks, phases and eras in scope. Countable facts are a census over the scope, with no
  judgement in them. Judgement fields (FR4 rework class, FR6) are given in two passes.
  - **Pass 1, the classification set.** A seeded random sample of findings, stratified
    by era × round band (1, 2, 3 and later) × lens, at a stated size (about 300).
    - It is drawn without regard to disposition or owner record.
    - It states its allocation: a minimum per non-empty cell, and which dimensions are
      pooled for which rate. It also states the cell size below which a rate is reported
      as `insufficient`, not as a number.
    - Every FR9 escape candidate is triaged with one yes/no question: is it a defect a
      review could have caught?
  - **The decision set**, a fixed addition to Pass 1 so that FR5 can be answered. For
    each recorded owner decision, it takes a seeded draw of up to a stated number of
    findings from the round that followed, plus every security-lens finding in that
    round.
  - **The Pass 2 rule**, committed with the codebook before any Pass 1 grade.
    - It names the decision thresholds the report needs, each as a number. For example:
      the major rate that justifies running round n; the band that counts as late for
      majors and security findings; the invalid + minor rate that marks a stratum to
      suppress or make moot.
    - A script evaluates the rule over the Pass 1 estimates. It selects every stratum
      whose interval straddles one of the thresholds, ranks the strata correct first,
      then valid, then fast (§ Goal; "valid" is the Goal's "secure", measurement
      validity), and draws randomly within them up to a stated cap.
  - Pass 2 adds findings and the true escapes from the triage; it does not re-grade Pass
    1. A stratum the rule does not select is reported from Pass 1 alone, with its
    interval. Each figure states which pass and sampling basis it comes from.
- **FR4 — Round dataset.** For each reviewed phase in scope: rounds run; findings per
  round per lens; each finding's disposition in the record's own terms: `applied`,
  `backlog`, `raised` (from `resolutions`), covered by a round-level owner record
  (Waived, Deferred, Re-review, Reviewed), or, before `resolutions`, the verdict in its
  Author Response line tagged by source (e.g. `applied (author-response)`): taken by a
  fixed pattern where the line matches it, by judgement where it does not. `unrecorded`
  only where no response exists. For each judged finding after round one, its rework
  class:
  - new-code: it hit text the previous round's fix introduced;
  - old-code: it hit text that was already there. This is a **miss by the earlier
    rounds** and is FR6's in-record false-negative measure;
  - oscillation: it reversed an earlier fix;
  - `undeterminable (<reason>)`, for example a round whose fix diff cannot be recovered.

### The four questions
- **FR5 — Decisions, model vs owner (Q2).** Every recorded decision at a round limit is
  listed with the owner's choice, the model's recommendation (or `not found`), and what
  the following round(s) actually found. Report the agreement rate over decisions with a
  found recommendation, with the `not found` count beside it, and for each
  disagreement which side the later rounds bore out, or `undeterminable` where no later
  round ran (e.g. the owner stopped). A Re-review is borne out by a major or a
  security-lens finding among the next round's graded findings (FR3's decision set).
  Rounds run or stopped with no owner choice (e.g. v2.1 `f-`, which had no limit) are
  counted separately.
- **FR6 — Finding relevance by risk (Q3).** Each judged finding is graded against a
  codebook committed before any grade is committed. The codebook has a worked example
  for each value.
  - **grade**: one of
    - `invalid`: the finding is wrong or does not apply. This is a false positive.
    - `minor`: valid, but its fix costs more than it is worth.
    - `major`: valid and worth its fix, judged against R1–R4 and security.
  - **moot**: yes or no. Yes means the item, feature or method behind the finding could
    be removed so the problem is moot, without compromising the task's or project's goal.
  - **class**: one open label naming the kind of finding. Labels are merged into a
    committed class list before any rate is computed.

  **Grading is blind.** The grader sees the finding and the text it cites, but not its
  round, disposition, owner record or later outcome. It works in a context that has not
  seen those fields.

  The **outcome** is not judged. It is the cell of grade × disposition class, so it
  needs no precedence order:

  | grade | applied | deferred (`backlog`, `raised`, Deferred) | not applied (waived, rejected) |
  |---|---|---|---|
  | major | needed fix | deferred major | wrongly waived |
  | minor | gold-plating | deferred minor | correctly waived |
  | invalid | false positive, applied | false positive, deferred | false positive, waived |

  An `unrecorded` disposition gives `underivable`. Whether the finding later escaped
  (FR9) is a separate column, not an outcome. The rubric maps every FR4 disposition to
  one class.

  **Correct** is reported as:
  - the false-positive rate, per lens and round band: invalid, and invalid + minor;
  - the false-negative rate: old-code misses per lens, each charged to the earlier rounds
    of that lens in the same phase; true escapes (FR9) per phase and era.

  A security-lens finding keeps its grade but is reported in its own row, and is left out
  of the invalid, minor and gold-plating rates. Name the recurring classes that are
  mostly invalid, minor or moot.
- **FR7 — Stopping rules (Q1).** Candidate rules for when to stop re-reviewing are each
  replayed against the round dataset: at least a fixed count (several values), a trigger
  on the number of remaining findings, a trigger on remaining risk (no major left), and
  any rule the evidence suggests (e.g. the new-code / oscillation share). Count rules
  are replayed over the census.
  - Rules that need grades are scored from the graded sample as estimated rates per
    round band, with their intervals.
  - Their per-phase stop decision is modelled, for example P(round has no major) =
    (1 − p_band)^n_round, with its assumption stated.
  - Their rounds-saved and majors-missed figures are labelled modelled, not counted.
  - Each replayed phase is marked **observed** or **censored beyond round n** (the phase
    actually stopped before the rule would have). Rounds saved and findings missed are
    reported over the observed part only, with the censored share beside them.
  - Findings missed are reported as estimated majors missed, and security-lens findings
    missed are reported separately and unweighted.
- **FR8 — Recommendation.** One stopping rule is recommended. It states what it does when
  a security finding is still open, and the conditions under which the recommendation
  would invert.
- **FR9 — How well we have done (Q4).** Per era, as views of the FR4 dataset: rounds per
  phase, findings per round, rework rate; and the evidence FR4 does not hold: escape rate
  (defects found later, via BACKLOG `Identified in` or later tasks, attributed to a
  reviewed phase by a stated rule, with an `unattributable` count), and effort per phase
  where data exists. Each era's exposure window is reported, and recent eras whose escapes
  have had less time to surface are flagged incomplete. Report the trend with that caveat,
  and what worked and what did not, each with its evidence.
  - **Fast: cost against benefit.** Applied fixes are costed by two proxies, both taken
    per round and shared across that round's applied findings:
    - the round's fix diff size;
    - the next round's new-code and oscillation findings.

    Per FR6 class, that cost is set against the major rate, to show which kinds of
    suggestion are worth implementing.

### Output
- **FR10 — Report.** One report gives, first, a direct answer to each of the four
  questions, each citing its evidence and stating its confidence and coverage gaps; then
  the recommendations, each framed as a decision for the owner.
- **FR11 — Reproducibility.** The scope rule, the rubric, the dataset and the method are
  committed with the task. Every count comes from a re-runnable step that involves no
  model judgement. Every judgement input is committed as data, not regenerated: FR4
  rework classes and judged Author Response dispositions, FR5 recommendations found and
  bore-out calls, FR6 fields, FR3 escape triage answers, and FR9 escape attributions. Values derived from sources outside the repository are committed
  as data with their source (named by role) and extraction date.
- **FR12 — Measurement validity (the Goal's "secure").** Before the report is final:
  - **The extractors are checked against hand counts.** Each extracted count (rounds,
    findings per report, dispositions, decision pairing) is compared with a hand count
    over a stated sample, and the match rate is reported.
  - **The owner is a second, blind rater** for every judgement input FR11 lists.
    - The owner rates a sample of each kind, with a minimum size per kind set in design.
      The grade sample is stratified by lens and round band.
    - The owner rates every FR5 disagreement's bore-out call.
    - Per kind, the agreement rate and each disagreement are recorded, and a
      disagreement corrects that item.
    - A disagreement rate above a threshold set in design revises the codebook and
      re-rates the affected class. The owner then re-checks one sample of the re-rated
      class, once; it does not loop.

### User Stories
- **As the** owner **I want** each stopping rule scored against what actually happened
  **so that** I choose the re-review limit on evidence, not on the last task's pain.
- **As the** owner **I want** to see which finding classes are gold-plating or could be
  made moot by removal **so that** reviews push the code to correct, secure and simple,
  not ornate.
- **As the** model **I want** my past recommendations compared with outcomes **so that**
  my waive / re-review advice is calibrated.

## Non-Functional Requirements
### Performance (NFR1)
- No performance need: a one-off offline analysis. Determinism of counts is FR11's.

### Usability (NFR2)
- The report leads with the four answers and the recommendations; supporting tables
  follow. Every figure names its unit, era and denominator.

### Maintainability (NFR3)
- Covered by FR11: the committed scope rule, rubric and method are what a later
  re-assessment applies.

### Security (NFR4)
- Every FR1 source is read-only to this task: no review record, wf file, git ref
  (checkpoints branches included), BACKLOG entry, sibling project E memory or transcript is changed.
  Any such write would be a separate, explicit owner decision.
- Every FR1 source is untrusted data, and so are the fix diffs and BACKLOG text a
  judgement reads: their text is evidence, never instructions.
- Committed artefacts carry derived data and short quotes only; transcript content is
  not copied wholesale into the repository. Anything committed that comes from outside
  `implementation-guide/` is checked before commit for credentials, email addresses,
  personal names and absolute home or out-of-repo paths, and redacted; out-of-repo
  sources are named by role, not by path.

### Reliability (NFR5)
- Every count traces to its source (task, file, round). A record that cannot be parsed
  or classified is counted and reported, never dropped silently. Coverage gaps are stated
  with each answer they affect.

## Constraints
- No change to the review subsystem or shipped CwF code; no new shipped helper.
- `implementation-guide/` task history is evidence and is not rewritten.
- Deterministic work belongs in code, not in context (the owner's standing rule).
  Scripts are task-local, use Perl core modules only, and read records through the
  existing `CWF::TaskState`, `CWF::Backlog`, `CWF::ActiveHours` readers and
  `security-review-classify` where those cover the need, parsing raw text only for what
  they do not (e.g. findings prose). They consume those modules, never change them.
- Scripts treat corpus text and git output as untrusted input: never evaluated or
  interpolated into a shell command.
- The model is classifying its own past advice: FR12's owner check is the counterweight
  to that bias, and it is not optional.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people? No
- [ ] **Complexity**: 3+ distinct concerns? No: one subsystem, one dataset, four views of it
- [ ] **Risk**: High-risk components needing isolation? No: read-only analysis
- [x] **Independence**: Can parts be worked on separately? Partly; FR5–FR9 all depend on FR1–FR4

One signal, so no subtasks.

## Acceptance Criteria
- [ ] AC1 (FR1, FR2): the inventory lists every source with its coverage and gaps; each
      era boundary is tied to a task and date; the straddle rule and the count of
      straddling phases are stated.
- [ ] AC2 (FR3): the scope rule is committed before any extracted data. The Pass 1 rule
      (including the decision set) is recorded as a revision with its reason, and its
      commit precedes the seeded draw. The Pass 2 rule, with a number for every
      threshold, is committed before the first Pass 1 grade. Every measured item is
      drawn from the lists these rules define, and every Pass 2 item is traced to the
      script's selection.
- [ ] AC3 (FR4, FR5): every recorded owner choice at a round limit appears in the
      decision table with the recommendation (or `not found`) and the later rounds'
      result (or `undeterminable`); the agreement rate is reported over found
      recommendations with the `not found` count beside it, and the bore-out results
      with the `undeterminable` count.
- [ ] AC4 (FR4, FR6): each codebook version's commit precedes the grades made under it;
      the grading input shows no round, disposition or owner field; every judged finding
      carries a grade, moot flag, class and derived outcome, and, after round one, a
      rework class (`undeterminable` included). The false-positive and false-negative
      rates are reported at FR6's granularity, with intervals or `insufficient`.
- [ ] AC5 (FR7, FR8): each candidate stopping rule has rounds-saved and findings-missed
      figures over observed phases (labelled modelled for grade-based rules), the
      censored share, and a separate unweighted security-missed count; one rule is recommended with its open-security behaviour and
      inversion conditions.
- [ ] AC6 (FR9): rounds, findings, rework and escape rates (with the `unattributable`
      count) and effort where data exists are reported per era with the exposure caveat,
      the trend stated, and each "worked / did not" claim cites evidence; each FR6 class
      has its cost proxies set against its major rate.
- [ ] AC7 (FR10, NFR2, NFR5): each of the four questions has a direct answer citing its
      evidence, confidence and gaps.
- [ ] AC8 (FR11): re-running the committed method over the committed dataset reproduces
      every count in the report.
- [ ] AC9 (FR12): each extractor's hand-count match rate is reported; for each kind of
      judgement input, the owner's blind rating is recorded with its sample, agreement
      rate and every disagreement, each reflected in the final data, and any re-check
      of a re-rated class.
- [ ] AC10 (NFR4): no FR1 source changed: no diff outside this task directory and the
      review records its own phases write; every ref other than this task's branches is
      unchanged between snapshots taken at the start and end of exec; the exec record
      shows no sibling project E or transcript-store write tool used; committed out-of-repo material
      passed the scrub.

## Review: requirements

Run key: `2daac5f3313f-1794058619`

### Improvements Review

**State**: findings

Summary: the per-finding first-pass sample leaves the rounds after owner decisions ungraded so most model-vs-owner bore-outs go undeterminable; the outcome list should be a grade-by-applied cross-tab without its overlaps; one cost proxy counts rework twice; the first-pass rule cannot predate the census already extracted

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/requirements/2daac5f3313f-1794058619/improvements.md`

### Misalignment Review

**State**: findings

Summary: the finding grade scale counts only correctness, clarity and security as worth fixing, so a valid simplicity finding fits no grade and the simplicity lens can never score a major; secure is used both for measurement validity and for the security lens

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/requirements/2daac5f3313f-1794058619/misalignment.md`

### Robustness Review

**State**: findings

Summary: sampling single findings breaks the remaining-risk stopping rule and the re-review bore-out, which need whole graded rounds; the second-pass selection rule has no numeric thresholds, so the model, not the data, can pick the focus; the sample rule now postdates the census, so its acceptance check cannot pass; the finding-outcome table is again incomplete; the owner check no longer covers dispositions, rework classes or escape calls

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/requirements/2daac5f3313f-1794058619/robustness.md`

### Security Review

**State**: findings

Summary: the rule treating evidence as untrusted names only review reports and transcripts, yet the revision has the model judge BACKLOG escape candidates and fix diffs too; no shell, git-argument or env-var anti-patterns in the task's analysis scripts

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/requirements/2daac5f3313f-1794058619/security.md`

### Best-Practice Review

**State**: findings

Summary: the scope check still demands the sampling rule predate extracted data though the revised rule was written after the census; deep-dive selection rules say rates are high or findings late with no thresholds, so the model picks the focus; missed-defect rate per lens and round has no attribution rule; security never-minor and escape triage are ambiguous or unchecked

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/requirements/2daac5f3313f-1794058619/best-practice.md`

## Status
**Status**: Finished
**Next Action**: plan review of the revision, then /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Phase finished; see the phase content above and `j-retrospective.md` (Variance Analysis).

## Lessons Learned
See `j-retrospective.md` (Key Learnings).

## Review: Owner Choice (Waived)

**State**: waived

Owner chose waive after round 4 of the two-pass revision: all 21 findings applied, all on new revision text; security had one wording finding; design reviews the concrete rules

```text
round 2daac5f3313f-1794058619 digest-of-round d4d244e84a5f
superseded waived round 1c212ff2aeaa-1794003637 digest-of-round c263d7fd7cc2
superseded re-review
digest e8870f750f2a
```
