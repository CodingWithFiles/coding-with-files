# Audit reviewer docs for re-statement - Testing Plan
**Task**: 249 (discovery)

## Task Reference
- **Task ID**: internal-249
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/249-audit-reviewer-docs-for-re-statement
- **Template Version**: 2.2

## Goal
Define how the audit's findings and the six-file edit are verified. This task ships no
code, so "testing" here means checking claims and gates, not exercising a program.

## Test Strategy
### Test Levels
- **Unit**: not applicable — no code is added or changed. `prove -r t/` still runs as the
  regression gate (TC-9) because the edit touches hash-tracked files the suite covers.
- **Integration**: the reference graph and the integrity record — do citations resolve, do
  hashes and permissions reconcile, is the corpus enumeration closed.
- **System**: `cwf-manage validate` over the whole tree.
- **Acceptance**: the FR/AC set in `b-requirements-plan.md`, plus one behavioural check
  that can only run in a fresh session (TC-8).

### Test Coverage Targets
- **Every AC1–AC9 mapped to at least one test case**; no AC left unverified or asserted.
- **Critical paths, 100%**: the six edited files, their hash entries, their permissions.
- **Edge cases**: the failure branches the plan defines (validate red, owner declines the
  clause, D0 ceiling larger than predicted, method self-test fails).
- **Regression**: full `prove -r t/` plus `cwf-manage validate`.

## Test Cases
### Functional Test Cases

- **TC-1 — Corpus enumeration is closed** (AC1, AC2 precondition)
  - **Given**: the tiered corpus table produced in Step 1
  - **When**: hop-3 is walked from every hop-2 file
  - **Then**: no new in-scope file appears; every entry carries a tier, a load marker, a
    `reached-from`, a `followed` flag and a byte count; the byte counts reproduce
    `c-design-plan.md` § "Measured at HEAD before designing"

- **TC-2 — The confinement rule held** (NFR4)
  - **Given**: the enumeration log
  - **When**: entries marked `followed: no(data-only)` are listed
  - **Then**: every project-provenance and out-of-repo path is in that set, none was read,
    and none was passed as an argument to the Step 3 reader call

- **TC-3 — The matching method finds its own known instance** (AC2)
  - **Given**: the Step 3 resident-tier pass, run without being told what to look for
  - **When**: its output is inspected
  - **Then**: the withheld-Bash paragraph appears as a restatement entry across five sites.
    **If it does not, the method has failed** and no inventory produced by it may be
    reported as complete — this is the one test that validates the method rather than the
    result

- **TC-4 — Every inventory entry is dispositioned** (AC3)
  - **Given**: the completed inventory
  - **When**: entries are counted by disposition
  - **Then**: remove + keep + defer equals the total; every "keep" carries a reason; every
    "remove" carries a survivor-discriminates statement; every security-bearing entry is
    "keep" unless it carries per-agent reachability evidence

- **TC-5 — The five copies are gone and the survivor decides the case** (AC4)
  - **Given**: the post-edit tree
  - **When**: `grep -rn "intentionally withheld" .claude/agents/` is run
  - **Then**: zero hits in agent definitions; `cwf-agent-shared-rules.md`
    § "Tool-tier preference" contains the appended clause; the clause resolves the case the
    copies resolved (an agent about to request Bash), not merely tier ordering

- **TC-6 — No false claim reaches a Bash-granting agent** (AC4)
  - **Given**: the appended clause
  - **When**: read as `cwf-security-reviewer-changeset` (which grants Bash) would read it
  - **Then**: the conditional does not fire, and nothing tells that agent its grant does not
    exist. `cwf-security-reviewer-changeset.md` is unmodified — `git diff` shows no entry
    for it

- **TC-7 — Integrity reconciles, and reconciles honestly** (AC8)
  - **Given**: the pre-edit baseline recorded in Step 2 (validate result, six sha256s,
    per-file `git log` check)
  - **When**: the edit lands and hashes are refreshed
  - **Then**: `cwf-manage validate` is OK; all six files are back at recorded `0444`, none
    raised; `git diff --name-status` shows exactly six `M` lines and no `A` or `R`; and each
    refreshed sha256 is attributable to this task's diff, not to pre-existing drift
  - **Negative branch**: if the Step 2 baseline was *not* clean, the violation is reported
    as a finding. It is never cleared by recomputing

- **TC-8 — A narrow-grant agent neither requests Bash nor errors on its absence**
  (behavioural; the check `d` handed to this plan)
  - **Given**: a session started **after** the edit — agent definitions load at session
    start, so this cannot be run in the editing session
  - **When**: one of the five Bash-less reviewers is launched on any changeset or plan
  - **Then**: it completes, requests no Bash, and does not report its absence as an error or
    a degraded capability
  - **If it cannot be run before the task closes**: record it as unrun, not as passed, and
    carry it to `BACKLOG.md`. An unrun check reported as clean is the failure this case
    exists to prevent

- **TC-9 — No regression** (AC8)
  - **Given**: the post-edit tree
  - **When**: `prove -r t/` and `cwf-manage validate` are run
  - **Then**: both green

- **TC-10 — Citations resolve where no gate covers them** (AC5)
  - **Given**: the citations written into `f-implementation-exec.md`
  - **When**: checked with `cwf-markdown-reader sections <cited-files>`
  - **Then**: every cited heading exists in its cited file. `SectionRefs` does not scan
    `implementation-guide/`, so this pass is the only check these citations get

- **TC-11 — Dispositions are recorded, not asserted** (AC7)
  - **Given**: `BACKLOG.md` after Step 7
  - **When**: the two source items are read
  - **Then**: the hoist item is retired as satisfied by Task 243 bar its residual; the audit
    item carries the audit's conclusion; the elective-tier `applies-when` recommendation,
    the Task 248 markdown-reader regression, the `design-alignment.md` missing row, and the
    `SectionRefs` boundary (with its rationale, filed as intent not damage) each appear

- **TC-12 — The cost figures are figures, not estimates** (AC6, AC9)
  - **Given**: the before/after in `f-implementation-exec.md`
  - **When**: the arithmetic is re-derived from the tier-multiplier table and byte counts
  - **Then**: it reproduces; the static-count limitation is stated; the bias direction is
    recorded as biasing **toward** consolidation; production-line counts accompany any
    run-to-run comparison

- **TC-13 — The elective-lever probe is complete and honestly scored** (D7, Step 4a)
  - **Given**: Step 4a's output table
  - **When**: it is checked against the alignment set
  - **Then**: all **17** sources appear with an outcome and a reason — a missing row is a
    failure, not a pass; M3 coverage is reported over 17, not over the 11 convention files
    (verified at HEAD: none of the 6 non-convention sources carries a `## Convention`
    heading, so coverage is 8 of 17); the sections-*needed* count is recorded per file, not
    the largest section; and the glossary and `hash-updates.md` carry the scores the design
    already gave them

- **TC-14 — No lever is recommended on a one-sided cost argument** (D7, NFR1)
  - **Given**: each of E1, E2, E3 as recorded
  - **When**: its cost argument is read
  - **Then**: both terms appear with their price factors (~0.1× cache-read, ~5× output), or
    Step 4's bias caveat is carried explicitly; E1 additionally states the cost of a
    wrongly-excluded source, not only its saving. **A recommendation resting on "context is
    cheap, turns are expensive" quoted as a settled rule fails this case** — it is a
    trade-off whose direction depends on the fetch count
  - **And**: every lever that reaches `BACKLOG.md` carries all five required elements from
    Step 7 — figures, trust boundary (including E3/M4's inlined-body case), fail-open rule,
    consumer edit, and the abstraction relationship. A lever recorded without its
    constraints is how a future task implements the knob and drops the guard

### Non-Functional Test Cases
- **Security**: TC-2 (confinement), TC-6 (no false grant claim), TC-7 negative branch
  (no laundering of drift). No new executable surface, so no exec/env/shell testing applies.
- **Reliability**: TC-3 (method self-test), TC-8 (silent-failure check), TC-10 (ungated
  citations). The failure mode throughout is silence — a reviewer that no longer knows a
  rule emits no error — so these cases test for absence of signal, not presence of error.
- **Usability**: the inventory is readable without cross-referencing another file
  (locations, tier, size, disposition per entry) — checked by reading TC-4's output as a
  person deciding what to act on next.
- **Performance**: not applicable in the runtime sense. The cost question this task exists
  to answer is verified by TC-12, not by timing anything.

## Test Environment
### Setup Requirements
- The repo at the task branch tip; no test database, no services, no fixtures.
- `cwf-manage`, `cwf-markdown-reader`, `prove` — all shipped.
- **TC-8 requires a second, fresh session.** It is the only case with an environment
  requirement the editing session cannot satisfy.

### Automation
- TC-7 and TC-9 are already automated (`cwf-manage validate`, `prove -r t/`).
- TC-5, TC-6, TC-10 are single commands and are run as such.
- TC-13's completeness half is countable (17 rows present or not); its scoring half, and
  TC-14 entirely, are judgement checks.
- TC-1 through TC-4, TC-11, TC-12 are judgement checks over the audit's own output and are
  performed by reading it. Automating them would mean building the duplication detector
  `b-requirements-plan.md` § "Requirements deliberately NOT taken" declines.
- No CI integration is added; this task ships no code to integrate.

## Validation Criteria
- [ ] TC-1 … TC-14 each recorded with an outcome in `g-testing-exec.md`
- [ ] AC1–AC9 each mapped to a passing case, or to an explicitly recorded shortfall
- [ ] `prove -r t/` green
- [ ] `cwf-manage validate` OK, permissions unraised
- [ ] TC-8 run in a fresh session, or recorded as unrun and carried to `BACKLOG.md`
- [ ] No case reported as passed that was not actually run

## Decomposition Check
- [ ] **Time**: >1 week? — no.
- [ ] **People**: >2 people? — no.
- [ ] **Complexity**: 3+ distinct concerns? — no.
- [ ] **Risk**: high-risk components needing isolation? — no.
- [ ] **Independence**: separable parts? — no.

Zero signals, unchanged since requirements.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1..TC-14: **12 PASS, 1 PASS-with-deviation (TC-7), 1 UNRUN (TC-8), 0 FAIL.**
`prove -r t/` PASS (89 files, 1,424 tests); `cwf-manage validate` OK.

- **TC-7** passed by a different mechanism than planned — nine `M` and six `A` rather
  than the predicted six `M`, all accounted for, no new or renamed instruction path.
- **TC-8 is UNRUN, not passed.** Agent definitions load at session start, so the
  behavioural check cannot run in the session that edited them. Carried to `BACKLOG.md`
  with a method.
- **TC-10 earned its place**: it caught a broken `CLAUDE.md § "Quality Gates"` citation
  that had survived the five-reviewer implementation-exec MAP. `SectionRefs` does not
  scan `implementation-guide/**`, so nothing else would have found it.
- **TC-11** passed by a different route: both source items were retired to `CHANGELOG.md`
  via `backlog-manager retire` rather than annotated in place.

The elective-lever probe added at this phase's re-run is what produced the E2 bound.

## Lessons Learned
**Verify a new assertion by mutation, not by reading it.** TC-C1a's substitute-naming
check could not fail — scoped to the section, it was satisfied by tier 1's own "Built-in
tools — Read …, Grep, Glob". After the fix, deleting the substitute from the real file
showed the fix was *still* too loose (the capture ran into tier 4's "never as substitutes
for Read/Grep/Glob"). Only bounding at the next numbered tier made all three assertions
fail as they must. Inspection would have passed both versions.

**A `skip_all` on a precondition this repo actively creates is a pass in disguise.**
TC-C1a was guarded by the reader's exec bit, and clamped permissions are routine here —
recorded modes are a ceiling and `fix-security` clamps to them. A gate that is the *only*
check on its property must redden, never skip.

Record UNRUN as UNRUN. A test that could not run is not a test that passed.
