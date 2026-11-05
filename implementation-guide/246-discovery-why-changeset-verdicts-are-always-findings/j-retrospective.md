# Why changeset verdicts are always findings - Retrospective
**Task**: 246 (discovery)

## Task Reference
- **Task ID**: internal-246
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/246-why-changeset-verdicts-are-always-findings
- **Template Version**: 2.2
- **Retrospective Date**: 2026-08-20

## Executive Summary
- **Duration**: 1 session (estimated: 1 session, variance: 0%). Nine checkpoint commits,
  `3fbb48d`..`250ac9a`, all 2026-08-20.
- **Scope**: As planned — read-only discovery, no reviewer change. One owner-directed
  re-baseline mid-flight (`c882113`) after the corpus turned out smaller than the plans
  assumed. No code shipped beyond the task's own method record (`verdict-census.sh`).
- **Outcome**: The question is answered and the answer is a negative: the reviewers are
  **thorough, not under-calibrated**, on both the primary criterion (D1.1 contract
  comparison, 5 of 5) and the corroborating one (D1.2 acceptance, 92.9–100%). The
  pre-registered refutation condition (D1.4) was met in full, so its consequence binds:
  **no reviewer change**. The defect that remains belongs to the *verdict shape*, not the
  reviewers, and is booked to `BACKLOG.md`.

## Variance Analysis
### Time and Effort
- **Estimated**: 1 session, complexity Medium, no per-phase split given.
- **Actual**: 1 session. Nine commits over a–g; the a–e planning half consumed
  proportionally more than a discovery task of this size would suggest, because three
  plan-review MAPs each returned findings that had to be adjudicated, and the design phase
  carried the pre-registration burden (D1.1–D1.6 fixed before any gated figure existed).
- **Variance**: 0% against the estimate. The estimate was a single coarse unit, so this is
  weak evidence of estimating well rather than strong evidence — worth recording as such
  rather than claiming accuracy.

### Scope Changes
- **Additions**:
  - The **pre-239 stratum became a finding in its own right.** The plans framed the
    question as post-239; the census showed pre-239 is *also* 13/13 `findings`. Reported
    rather than dropped, because it dissolves the framing the task inherited.
  - **Provenance of the five `error` rows re-verified by `sha256sum` this phase** rather
    than carried on citation. Not planned as a step; added when the rows had to be excluded
    from a denominator and exclusion on an unverified citation would have been circular.
- **Removals**:
  - **`verdict-census.counts` deleted.** `c-design-plan.md` § Interface had specified the
    achieved counts as `kind=frame` rows inside the TSV; the implementation drifted to a
    second file, and the improvements reviewer caught that the file was fully derivable.
    Reverted to the designed shape.
  - **One `BACKLOG.md` entry withdrawn** after being raised — see below.
- **Impact**: The re-baseline at `c882113` was the material scope event: the corpus that
  survived on disk is smaller than the one the plans were written against, and the owner
  directed that retention loss be recorded and the task continue rather than stop. Without
  that decision the FR8 gate discussion would have consumed the session.

### Quality Metrics
- **Test coverage**: 19 cases (TC-1..TC-18 + TC-9a), **19 pass, 0 fail, 0 not exercised**.
  AC1–AC12 each covered by at least one executed case; critical paths (FR8 gate, FR2
  ancestry, line-shape handling) at 100%.
- **Defect rate**: one defect found by testing in this task's own work — TC-3, the
  cwd-relative `git rev-parse` introduced by a Step 8 review fix. Fixed and verified in
  both directions.
- **Regression**: `prove -r t/` red in one file, `t/cwf-manage-fix-security.t:358`,
  **inherited** and cause established (`BACKLOG.md:1603`). Deliberately not repaired.
- **`cwf-manage validate`**: OK.

## What Went Well
- **Pre-registration did the job it exists to do.** D1.1–D1.4 were committed at `85535a5`,
  before any gated figure existed, and `git merge-base --is-ancestor` verified it after the
  fact. When D1.4's refutation condition turned out to be met, the consequence — *no
  reviewer change* — was already binding rather than a conclusion reached after seeing a
  result one might have preferred.
- **The premise was re-verified before anything was built on it, and it did not hold as
  inherited.** Milestone 1 existed only for this, on the strength of Task 245's learning
  that inherited explanations deserve the same scrutiny as inherited numbers. It paid: the
  pre/post-239 contrast rested entirely on evicted tasks 233/234, and among survivors there
  is no contrast to explain.
- **The changeset MAPs found real defects in this task's own work.** Seven of the findings
  across the two exec MAPs were factual errors in my own records — a miscounted row total,
  a miscounted `not stated` tally, a security rationale certified against the wrong hazard,
  and a FAIL recorded against the wrong rule. Every one was corrected in place. This is the
  reviewers demonstrating the thoroughness the task concluded they have, on the task
  measuring it.
- **A finding was rejected only after reading the case for it.** The improvements reviewer
  said a `BACKLOG.md` entry I had raised was a duplicate. Reading `BACKLOG.md:4000-4022`
  showed it was right — an attribution had been established at Task 243 with a measured
  mechanism — so the entry was withdrawn and a cross-reference appended instead. The
  symmetric case also occurred: the security reviewer's finding on TC-15 was accepted only
  after reading `cwf-agent-shared-rules.md:72-77` rather than taking its word.
- **Two reviewers independently found the same fail-open catch-all** in the census parse
  loop. Convergence across a blind MAP is the signal the MAP shape exists to produce, and
  it fired on the one defect that would have silently inflated the denominator the whole
  conclusion rests on.
- **The security hardening was proportionate and pointed.** The `unknown` row was the one
  row kind whose fields are not closed-set; the classifier's discovery regex admits a tab in
  a filename; a planted filename could therefore have rendered as a well-formed
  `no findings` row — fabricating precisely the contrast class this task measured as absent.
  `scrub()` closes it in two lines.

## What Could Be Improved
- **A plan restated a shared rule more strictly and dropped its qualifier.**
  `c-design-plan.md` D7 rendered the shared path rule as an absolute, `e-testing-plan.md`
  TC-15 tested the stricter form, and a correct action was recorded as a breach until the
  security reviewer pointed at the shared rule. Booked to `BACKLOG.md` (Low) — the general
  problem is that a restatement reads exactly like the original to everyone downstream.
- **A `BACKLOG.md` entry was raised on an already-answered question.** The correct order is
  search the backlog before raising, not after. That the reviewer caught it is the system
  working; that it needed catching is the cost of writing the entry from the task file's
  own framing rather than from the backlog.
- **D4's roster mechanism was not implemented as designed.** The design decided the roster
  comes from each committed exec file's recorded reviewer sections rather than a fixed list.
  Step 1 derived them that way, found them uniform, and the script then encoded that
  *result* as two literals — the values D4's method produced, by the mechanism D4 rejected.
  The misalignment reviewer was right. Mitigated by naming `.cwf/lib/CWF/Common.pm:302` as
  the canonical roster to grep before widening, not by re-implementing.
- **A review fix introduced a defect that only testing caught.** Replacing a hardcoded repo
  root with `git rev-parse --show-toplevel` traded a portability defect for an invocation
  defect, invisible while the cwd happened to sit inside the checkout. Applying a reviewer's
  fix is not the same as verifying it.
- **The plans mispredicted `reduction:` frequency** — stated as firing for two tasks; it
  fires on all fifteen pairs. Harmless because the `kind` column absorbed it, but it is a
  claim about a helper's behaviour that was asserted rather than read from
  `security-review-classify:379`.

## Key Learnings
### Technical Insights
- **The 100% rate is structural, not behavioural.** Clean conditions are stated over "the
  changeset", and a CwF exec changeset is mostly the task's own prose. Task 242 measured 271
  production lines of 2,155 (~87% prose); this phase measured **83 of 1,283 — 6.5%
  production**, and that is *after* Task 244's reduction. `no findings` requires both halves
  clean at once, which is reachable in principle and vanishingly rare in practice.
- **Trimming the input was already tried and did not move the rate.** The census dates
  Task 244's reduction precisely: `reduction: present` first appears at `244/testing-exec`
  and holds through both `245` phases — nine verdict rows, all nine `findings`. This is the
  strongest single argument that the remedy is not "give the reviewers less to read".
- **A verdict that is always the same value is not a verdict.** 42 of 42 live rows are
  `findings`; zero `no findings` survives in either stratum. Every downstream consumer of
  the token — the read rule most of all — is branching on a constant.
- **Fail-open defaults hide inside parse loops.** A catch-all `else` that treats an
  unrecognised line as a verdict inflates the denominator silently. The closed-set
  discipline (`kind=unknown`, counted in nothing, visible in the TSV) turned an invisible
  failure into a row — and the row count came out zero, which is itself the check passing.

### Process Learnings
- **Pre-registration is only worth something if the consequence is stated too.** D1.4 named
  not just the refutation condition but what follows from meeting it. That is why the
  "no change" disposition is a weighed outcome rather than a default nobody chose.
- **"No change warranted" needs its alternative on the record.** The disposition names what
  was considered and rejected — raising each reviewer's finding threshold, which would
  suppress exactly the class of finding Step 5 shows is landing.
- **The read-before-rejecting rule earned its cost twice this task**, once in each
  direction: a finding accepted on evidence after reading a shared rule, and a finding of my
  own withdrawn after reading a backlog entry.
- **The task's own review MAPs are data on its own question.** Three plan-review MAPs
  returned 5 of 5 `findings` each — fifteen more, zero clean. Outside the changeset corpus
  by the closed phase set, so named and counted nowhere, but consistent with the structural
  account: a plan-review MAP reads nothing *but* prose.
- **Inherited red must be confirmed at its root, not assumed.** `prove` failure traced to
  ten `.claude/agents/*.md` at `0400` against a recorded `0444`, with `cwf-manage validate`
  passing the same tree because Task 170 made recorded modes a ceiling while the test
  asserts a floor. Not repaired: relaxing the test deletes the only assertion covering that
  drift class, and `chmod 0444` raises permissions to make a check pass.

### Risk Mitigation Strategies
- **Effective**: the a-phase risk "the premise may be as wrong as the last two were" was
  mitigated by a dedicated Milestone 1, and the premise did shift under it. The
  "no ground truth for calibration" risk was mitigated by preferring the author's own
  recorded applied/rejected decisions over fresh adjudication, with the proxy's bias named.
- **Effective**: "asserting a negative without reading the gate" was mitigated by reading
  each reviewer's own stated `no findings` condition before characterising any of them. All
  five verdicts in the D1.1 table quote a source line.
- **Unexpected**: the corpus shrank between Task 245's measurement and this one — retention
  loss, not error. Handled by owner decision (`c882113`) rather than modelled around.
- **Early warning that proved valuable**: `improvements` and `robustness` sit *exactly at*
  D1.3's five-row coverage floor. They pass, and the record says to read their rates with
  the least margin rather than presenting all five rates as equally supported.

## Recommendations
### Process Improvements
- Search `BACKLOG.md` for an existing entry **before** writing a new one, not after a
  reviewer points at it.
- When applying a reviewer's fix, test the fixed path from the environment the artefact
  actually runs in. TC-3 exists because that step was skipped once.
- Read a helper's source before asserting how often its output fires. `reduction:` was
  predicted from reasoning and contradicted by one line of `security-review-classify`.

### Tool and Technique Recommendations
- The **`kind=` discriminator column** is worth reusing wherever a classifier's vocabulary
  can grow: it lets a new line shape land as data instead of being absorbed into a
  denominator. `reduction:` joined the vocabulary at Task 244 after the SKILLs documented
  two shapes, so the set demonstrably grows.
- Keeping the achieved count **inside** the artefact as `frame` rows, rather than in a
  sibling summary file, removes a whole class of drift between a thing and its summary.
- **Blind parallel MAPs produce convergence as a signal.** Two reviewers independently
  finding the same fail-open is worth more than either finding it alone — which is an
  argument against ever collapsing a MAP into a sequence.

### Future Work
Both raised to `BACKLOG.md` during the exec phases, not deferred to this section:
- **Changeset review verdicts carry no information: 42 of 42 are findings** (Medium). The
  defect is in the verdict shape, not the reviewers. Option list includes the reviewer
  model/effort lever, added but explicitly not recommended.
- **Plan files can restate a shared agent rule more strictly and drop its qualifier** (Low).
  No convention in `docs/conventions/` currently covers plan-file restatement of
  `.cwf/docs/skills/` rules, so `alignment-resolve` has nothing to match on.
- **Not raised, deliberately**: `(244, implementation-exec)`'s five verdicts are
  unrecoverable from the scratch namespace. The committed record preserves them — that is
  the retention path that worked, and it needs no follow-up.

## Status
**Status**: Finished
**Next Action**: Task complete — suggest merge to the owner
**Blockers**: None
**Completion Date**: 2026-08-20
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md`, `b-requirements-plan.md`, `c-design-plan.md`,
  `d-implementation-plan.md`, `e-testing-plan.md`
- Execution: `f-implementation-exec.md`, `g-testing-exec.md`
- Artefacts: `verdict-census.sh` (method record), `verdict-census.tsv` (82 lines),
  `acceptance-census.tsv` (49 rows)
- Commits: `3fbb48d` (a), `4c6ca81` (b), `85535a5` (c — FR2 pre-registration anchor),
  `61d11ed` (d), `799346a` (e), `c882113` (owner-directed re-baseline), `df86b8f` (f),
  `24fdb1a` (FR2 post-commit result), `250ac9a` (g)
- Related: `BACKLOG.md:1603` (inherited `prove` failure), `BACKLOG.md:4000-4022`
  (fixture attribution, cross-referenced this task)
