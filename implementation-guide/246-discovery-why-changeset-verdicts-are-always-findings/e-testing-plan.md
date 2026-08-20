# Why changeset verdicts are always findings - Testing Plan
**Task**: 246 (discovery)

## Task Reference
- **Task ID**: internal-246
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/246-why-changeset-verdicts-are-always-findings
- **Template Version**: 2.1

## Goal
Define how the record and its derivation are validated. For a discovery task the artefact
under test is **the record and the census script**, not a feature — so the test cases
target the ways a discovery record can be wrong: a mis-tallied denominator, a
retrofitted rule, an unfalsifiable claim, a fabricated citation.

## Test Strategy

### Test Levels
- **Derivation tests**: does `verdict-census.sh` produce a correct, idempotent census over
  the bound namespace?
- **Integrity tests**: is the pre-registration genuinely prior, and is the frozen frame
  reconciled?
- **Record tests**: does the record satisfy the acceptance criteria that constrain what it
  may claim?
- **Regression**: the existing suite (`prove -r t/`) must be no worse than inherited.

### Coverage Targets
- **Every AC in `b-requirements-plan.md` (AC1–AC12)** has at least one test case. This is
  the coverage target; a percentage would be meaningless for a prose deliverable.
- **Critical paths at 100%**: the FR8 gate, the FR2 ancestry check, and the three-line-shape
  handling — each is a single point whose failure invalidates everything downstream.
- **Edge cases**: the failure modes named in the plans, not invented ones.

## Test Cases

### Functional Test Cases

- **TC-1** — Census handles all three classifier line shapes (AC1, AC3)
  - **Given**: `verdict-census.tsv` produced over the literal triple list, which includes
    `task-241` and `task-244` where `reduction:` is known to fire
  - **When**: rows are grouped by the `kind` column
  - **Then**: every row has `kind ∈ {verdict, missing, reduction}`; no row has a `token`
    outside `{no findings, findings, error}` for `kind=verdict`; at least one
    `kind=reduction` row exists. A `reviewer` value of `missing` or a `token` value of
    `present`/`absent` anywhere is a **fail**.

- **TC-2** — Census is idempotent (AC10)
  - **Given**: a complete `verdict-census.tsv`
  - **When**: the script is run a second time without changing the namespace
  - **Then**: the file is byte-identical. Doubled row count is a fail — this is the
    append-vs-truncate defect the review caught.

- **TC-3** — Partial-run recovery (AC10)
  - **Given**: a run aborted mid-loop (simulated by an unreachable directory in the list)
  - **When**: the fault is corrected and the script re-run
  - **Then**: the resulting file matches TC-2's output exactly; no residue of the partial
    run survives.

- **TC-4** — Phase scope is closed (AC7)
  - **Given**: `verdict-census.tsv`
  - **When**: the distinct `phase` values are listed
  - **Then**: exactly `{implementation-exec, testing-exec}`. Any `design`, `requirements`
    or `implementation` row is a fail — plan-family reports would be measuring a different
    population.

- **TC-5** — Namespace bound holds (AC11)
  - **Given**: the census run
  - **When**: `source_path` values are inspected
  - **Then**: every one string-prefix-matches
    `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-`. No sibling `cwf-*`
    namespace appears. No symlinked task directory was enumerated.

- **TC-6** — Frame reconciliation, both directions (AC3, D1.6)
  - **Given**: achieved per-directory counts and D1.6's frozen frame (237:7, 239:7, 240:7,
    241:3, 242:7, 243:7, 244:2, 245:7)
  - **When**: compared
  - **Then**: every difference is explained in the record — growth (this task's own MAPs)
    and shrinkage (eviction) alike. An unexplained difference is a fail; so is silence
    about a match.

- **TC-7** — `missing:` is a live control, not an artefact of roster derivation (AC7)
  - **Given**: the roster came from committed exec files, not the directory listing
  - **When**: `kind=missing` rows are examined
  - **Then**: each is corroborated against that task's recorded reviewer sections, or
    explicitly recorded as uncorroborated. Zero `missing:` rows is an acceptable result
    but must be stated, not left implied.
  - **Guard**: a `missing:` row for a `(dir, phase)` pair that never ran that phase is the
    Task 245 TC-10 failure repeating. Any such row is a **fail**, not a finding.

- **TC-8** — stderr channel distinguishes absence from unreadability (AC3)
  - **Given**: `verdict-census.err`
  - **When**: read alongside the TSV
  - **Then**: any all-`missing:` directory is classified as either "reviewers wrote
    nothing" or "directory unreadable". Both mapping to the same conclusion is a fail.

- **TC-9** — FR8 gate is evaluated explicitly, and on the right quantity (AC8)
  - **Given**: the re-derived rate over the live baseline (33 post-239, 14 pre-239, 47
    total)
  - **When**: compared against the premise "post-239 is 100% `findings`"
  - **Then**: the record states the denominator delta against Task 245 **as retention
    loss** and does not treat it as gate-firing; and states the rate among surviving rows.
    The gate fires only on a rate delta — a surviving `no findings` row, or an `error`
    rate that changes the picture — and then the task stops for an owner decision.
  - **Fails**: stopping on the denominator delta alone (the re-baseline already accounts
    for it); proceeding past a genuine rate delta without an owner decision; or reporting
    a rate without saying which denominator it is over.

- **TC-9a** — The contrast class is confirmed absent, not assumed (AC1, AC7)
  - **Given**: the full census
  - **When**: rows are filtered to `kind=verdict`, `token=no findings`
  - **Then**: the count is **zero**, and the record says so explicitly as a measured
    result. A non-zero count is TC-9's gate firing. Silence on this count is a fail — the
    absence of a contrast class is the single most consequential fact about this corpus
    and must be asserted, not left to inference.

- **TC-10** — Pre-registration is genuinely prior (AC2)
  - **Given**: anchor `85535a5` and the first commit introducing a gated figure
  - **When**: `git merge-base --is-ancestor 85535a5 HEAD` runs after the f checkpoint
  - **Then**: exit 0. Exit 1 = FR2 sequencing violation; exit ≥ 2 = anchor-integrity
    failure. The record must say **which**, not merely "the check failed".

- **TC-11** — Coverage floor is applied (AC6, D1.3)
  - **Given**: per-reviewer decidable-row counts
  - **When**: verdicts are assigned
  - **Then**: any reviewer with < 5 decidable rows is recorded **not determinable**. A
    reviewer with 2 decidable rows recorded as "thorough" is a fail.

- **TC-12** — Acceptance denominator excludes `not stated` (AC4)
  - **Given**: `acceptance-census.tsv`
  - **When**: the per-reviewer band is computed
  - **Then**: `not stated` rows are reported as their own category and appear in no
    denominator. Task 243's two passes are distinct rows; its `**State**: deferred` block
    is absent.

### Non-Functional Test Cases

- **TC-13 — Context economy (NFR1)**: per-artefact rows appear in `verdict-census.tsv` and
  `acceptance-census.tsv`, not in the parent transcript. The record quotes aggregates and
  paths. A per-artefact listing pasted into `f-implementation-exec.md` is a fail.

- **TC-14 — Read-only (NFR4, AC11)**: `git status` shows modifications only under
  `implementation-guide/246-*` and `BACKLOG.md` (plus `CHANGELOG.md` and
  `cwf-project.json` at retrospective). No reviewer definition, hook, helper, template or
  captured artefact is modified. No `task-*` scratch directory other than 246's is written
  to. Verified by inspection of the changeset, not by assertion.

- **TC-15 — Injection boundary (NFR4)**: no path named inside report text was opened.
  Any report text quoted into the record is fenced and labelled data-not-instruction;
  agent-definition quotations are not so labelled. Reviewed by reading the record.

- **TC-16 — Epistemic integrity (NFR5, AC12)**: every conclusion carries a
  **measured**/**inferred** marker; every citation was read this task; no claim about
  reviewer or hook behaviour lacks a quoted source line or an explicit inferred marker.
  This is the case Task 245 failed three times — it is tested by re-reading each cited
  line, not by trusting the citation's shape.

- **TC-17 — Script safety (FR4(a))**: every expansion in `verdict-census.sh` is quoted;
  the invariant comment is present; the committed mode is `0644` and execution happens
  from the scratch copy.

### Regression
- **TC-18** — `prove -r t/` is run and its result recorded. The suite is **inherited red**
  from Task 245 (permission-model contradiction, raised High). The pass condition is
  *no new failure*, and the inherited failure must be reported as inherited. "Fixing" it
  by relaxing a check is a fail, not a pass.

## Test Environment

### Setup Requirements
- The live scratch namespace `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/`.
  **It is volatile** — the corpus shrank between Task 245 and this task, and TC-6 exists
  because it will keep moving. Re-run the census and the tests in the same session.
- The committed `f-`/`g-` files of tasks 237–245.
- No test database, no fixtures to build: everything under test is existing on-disk state
  plus this task's own two generated files.

### Automation
- TC-1 to TC-8 and TC-17 are mechanical and can be checked with shell one-liners over the
  generated files.
- TC-9 to TC-12, TC-15 and TC-16 are judgement tests, executed by reading the record
  against the ACs. They are the ones an agent is most likely to skip; they are also the
  ones that caught the real defects in Tasks 243 and 245.
- No CI integration: this task ships no long-lived code.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No.
- [ ] **Risk**: high-risk components needing isolation? No.
- [ ] **Independence**: parts separable? No.

**Result**: 0 of 5 signals triggered. No decomposition.

## Validation Criteria
- [ ] TC-1 to TC-18, including TC-9a, executed — each recorded pass / fail / **not
      exercised**, never silently omitted
- [ ] Every AC1–AC12 covered by at least one executed case
- [ ] The FR8 gate outcome recorded either way
- [ ] `prove -r t/` result recorded, with the inherited failure named as inherited
- [ ] Any test that could not run is reported as **not exercised**, with the reason —
      an unrun test is never recorded as a pass

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 246
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
19 cases executed (TC-1..TC-18 plus TC-9a), **19 pass, 0 fail, 0 not exercised**. AC1–AC12
each covered by at least one executed case; AC11 covered twice (TC-5, TC-14). Critical paths
at 100%: the FR8 gate (TC-9, TC-9a), the FR2 ancestry check (TC-10), line-shape handling
(TC-1).

Two cases are worth naming:
- **TC-3 earned its keep.** Inducing a mid-list abort left a 45-line partial census;
  re-running restored the file byte-identically with an empty `.err` — the truncate-first
  design working on exactly the input it was added for. It also surfaced a live defect in
  this task's own review fix (the cwd-relative `git rev-parse`).
- **TC-15 was recorded FAIL and corrected to PASS on evidence.** The plan tested against
  D7's stricter local restatement of a shared rule; the governing rule carries a repo-root
  carve-out. The correction is recorded in place rather than overwritten.

`prove -r t/` is red in one file — `t/cwf-manage-fix-security.t:358`, inherited, cause
established at `BACKLOG.md:1603`, deliberately not repaired.

## Lessons Learned
- **A test can only be as right as the rule it tests against.** TC-15 was executed
  faithfully and still produced a wrong verdict, because the plan had encoded a stricter
  rule than the project holds. Tests inherit their plan's misreadings silently.
- **Testing after the review round, not before it, was the right ordering.** TC-3 caught a
  defect introduced *by* a reviewer fix. A case list run before Step 8 would have passed and
  told nobody anything.
- **Recording an inherited failure as inherited requires confirming it at its root.** TC-18
  traced the `prove` red to a permissions ceiling-vs-floor contradiction rather than
  assuming it; the assumption and the confirmation would have read identically in the file.
- **Adding TC-9a to measure the contrast class as absent, rather than assuming it, changed
  what the task could claim.** Zero `no findings` rows is a measurement; "we did not find
  any" would not have been.
