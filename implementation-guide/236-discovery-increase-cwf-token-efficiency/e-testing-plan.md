# Increase CwF token efficiency - Testing Plan
**Task**: 236 (discovery)

## Task Reference
- **Task ID**: internal-236
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/236-increase-cwf-token-efficiency
- **Template Version**: 2.1

## Goal
Define test strategy and validation approach for Increase CwF token efficiency.

**What is under test here is the evidence, not a feature.** This discovery ships no code,
so the question a test must answer is not "does it work" but **"would this pipeline
produce a wrong number without anyone noticing"**. That reframing drives every choice
below: the failure mode that matters is silent plausibility, not a crash. V3, V4 and V8
were all arithmetic properties invisible to reading and obvious to measurement, and the
prior analysis shipped a 17× error that looked entirely reasonable.

## Test Strategy

### Test Levels
- **Unit** — `xcheck`'s collapse and torn-input logic only, via fixture. This is the sole
  code whose failure mode is *silent agreement with a wrong primary*, which is why D6's
  no-tests waiver is narrowed here and nowhere else.
- **Integration** — the C1↔C1a cross-check: two independently implemented counters over
  two different corpora, compared with a stated residual bound. This is the closest thing
  the task has to an end-to-end correctness proof.
- **System** — in-query reconciliation identities and threshold gates that abort the run
  rather than reporting a degraded result.
- **Acceptance** — AC1–AC13 in `b-requirements-plan.md`, each traced to a check below.

### Test Coverage Targets
Percentage line coverage is meaningless for three SQL files and one script, and quoting a
number would be theatre. The targets that bind:
- **100% of quantitative claims** carry a stated derivation and a reconciliation that
  would fail if the claim were wrong (NFR3).
- **100% of threshold gates are exercised at least once** — including deliberately, on a
  known-bad input, since a gate never seen firing is a gate never tested.
- **100% of `xcheck`'s declared behaviours** have a fixture case. The plan declares six;
  the fixture must assert six.
- **Zero unexercised abort paths** at close: any gate that never fired is listed as
  untested rather than presumed working.

## Test Cases

### Functional Test Cases

- **TC-1 — Last-wins collapse is applied, not first-wins**
  - **Given**: fixture records for one request id whose repeated usage blocks increase
    (e.g. output 10, 400, 2000)
  - **When**: `xcheck` collapses the group
  - **Then**: the total is 2000, not 10. *This is the documented prior failure — first-wins
    discarded 94% of subagent output while producing a plausible number.*

- **TC-2 — A regressing usage progression is counted, not swallowed**
  - **Given**: a fixture group whose final block reports *fewer* output tokens than an
    earlier one (V4 observed this on 3 tokens account-wide)
  - **When**: `xcheck` collapses
  - **Then**: last-wins is still taken **and** the regression counter increments. A silent
    `max()` would hide it.

- **TC-3 — Mid-file corruption is fatal; trailing truncation is counted**
  - **Given**: (a) a fixture file with garbage on a middle line; (b) one with a truncated
    final line
  - **When**: `xcheck` parses each
  - **Then**: (a) dies; (b) completes, with the record counted as skipped. The two must not
    collapse into one counter — a fatal condition absorbed into the skipped tally is
    exactly the silent failure this task exists to avoid.

- **TC-4 — Empty and usage-free inputs do not corrupt totals**
  - **Given**: an empty fixture file, and a record with no `usage` block
  - **When**: parsed
  - **Then**: no division-by-zero, no phantom group, totals unchanged, both counted.

- **TC-5 — Both corpora are enumerated**
  - **Given**: the live tree containing both `*/*.jsonl` and `*/*/subagents/agent-*.jsonl`
  - **When**: `xcheck` builds its file list
  - **Then**: both populations are non-zero **before** any comparison runs. *The prior
    analysis globbed only the first and silently omitted 3352 files; a run that finds zero
    subagent files must fail, not report a clean main-only total.*

- **TC-6 — The cross-check residual is bounded, and breach halts**
  - **Given**: C1 and `xcheck` totals per population over the overlap window
  - **When**: compared
  - **Then**: within one order of magnitude and same sign ⇒ pass with the residual stated;
    otherwise **halt and diagnose**. Reporting a breached residual as a finding is a fail.

- **TC-7 — The reconciliation identity holds in-query**
  - **Given**: the pinned population
  - **When**: `02-attribute.sql` runs
  - **Then**: attributed + unattributed == total, asserted by the query itself. A
    hand-checked identity is not a test.

- **TC-8 — Threshold gates abort rather than degrade**
  - **Given**: the threshold table in `d-implementation-plan.md`
  - **When**: unattributed share exceeds 15%, or unresolvable rows exceed 2% for any single
    reason or 5% combined
  - **Then**: the run aborts and reports the gap as the finding. **Verify by forcing a
    breach on a deliberately narrowed predicate** — an untriggered gate is unproven.

- **TC-9 — The population is pinned across stages**
  - **Given**: the cutoff fixed in `01-c1.sql`
  - **When**: `02`/`03` run later, while the corpus is still being appended to by this
    session
  - **Then**: all stages report the same population total. *Without this, the TC-7
    remainder reports arrivals rather than attribution failure — destroying the one signal
    it exists to produce.*

- **TC-10 — The measuring session is excluded**
  - **Given**: this session's id from the harness session path
  - **When**: the attribution population is built
  - **Then**: it is absent from the population and reported separately (AC8). The cutoff
    does not satisfy this — it bounds arrivals, not self-inclusion.

- **TC-11 — The `agent_class` predicate is correct at the boundaries**
  - **Given**: rows with `agent_id` NULL, `acompact-…`, `aprompt_suggestion-…`, and hex
  - **When**: classified
  - **Then**: main, auxiliary, auxiliary, subagent respectively; and both auxiliary
    families carry **zero** usage rows (V10). A non-zero auxiliary usage total means the
    predicate is wrong or the corpus has changed — either way, stop.

- **TC-12 — Degraded mode relabels rather than narrows silently**
  - **Given**: the database call declined or sibling project E unreachable
  - **When**: the pipeline falls back to the transcript path
  - **Then**: every downstream figure is labelled as covering ~29 days, not a year, and the
    degradation is stated in the output.

- **TC-13 — Binding weeks are identified, and ranking uses them**
  - **Given**: usage bucketed by ISO week (Mon-anchored — the weekly cap is the confirmed
    constraint; the 5-hour window is not modelled)
  - **When**: C2 surfaces the weeks that breached or approached the cap, and C5 ranks
  - **Then**: each binding week is characterised (projects active, concurrency, phases,
    model mix), and every candidate carries **both** its binding-week saving and its
    all-weeks average, with the margin it acts on named. **Reporting only one of the two
    is a fail**, even if every figure is arithmetically correct: peak-only discards the
    opportunity-cost value that motivates the owner, average-only misprices the acute harm
    that motivated the task.
  - **And**: an offensive-margin candidate is **not** downgraded for missing the binding
    weeks; its value is stated as conditional on same-week uptake, because weekly headroom
    does not roll over. A candidate claiming offensive value with no uptake condition
    stated is a fail.

### Non-Functional Test Cases

- **Security — read-only is enforced, not intended**
  - Grant set verified: INSERT/UPDATE/DELETE/TRUNCATE all false via `has_table_privilege`;
    **absence of the check aborts the run** (fail-closed, AC10).
  - `BEGIN READ ONLY` present on every session on the success path, not only as a fallback.
  - Query files contain no `\o`, `\!`, `\i`, `\g |`, `\copy … to program`, `\gexec` —
    grep-checkable, and live regardless of SQL because the call runs sandbox-disabled.
  - `xcheck` contains no write-mode `open`, `unlink`, `rename`, `chmod`, or `>`/`>>`
    against a `~/.claude/projects` path — grep-checkable. Locality is not read-onlyness.
  - No corpus-derived value is `open`ed, `stat`ed, `git log`ged, or interpolated into a
    command or query; `abs2rel` confirmed as the canonicalisation call (pure string
    arithmetic, no filesystem access).
  - No credential on any command line, in any connection string, or in `PGPASSWORD`;
    invocation lines excluded from what the store records verbatim.
  - Derived store and its parent: directory, not symlink, owned by euid, mode exactly 0700
    — verified by `lstat` after creation, not assumed from `mkdir -m`.

- **Reliability — the pipeline fails loudly**
  - Every abort path in the threshold table has a defined action, and each is either
    exercised or reported as unexercised.
  - Transaction discipline: each query in its own short transaction with
    `statement_timeout` and `idle_in_transaction_session_timeout` set and **recorded**; no
    session held open across C4/C5 model-driven work.
  - `xcheck` reports files parsed / skipped / records dropped; a mid-file failure is fatal.

- **Performance — bounded, and measured before committing**
  - Plain `EXPLAIN` captured before `(ANALYZE, BUFFERS)`, since `ANALYZE` executes the
    query and on a 628k-row jsonb sequential scan the capture *is* the expensive run.
  - The jsonb path falls back to the transcript path if the estimate breaches the stated
    bound; the decision and its figure are recorded.
  - `xcheck` streams line-by-line with bounded memory; a full parse exceeds 120s and runs
    in background.

- **Usability — the output is decidable without re-reading raw evidence**
  - Each candidate carries claim, headroom saved, conditional monetary value, recurring
    cost, risk, confidence, evidence, and its confirming measurement (NFR2).
  - "Measured", "inferred", and "third-party reported" are visibly distinguished — the 82%
    cache proportion is marked **inferred** until per-class prices are sourced.

## Test Environment

### Setup Requirements
- sibling project E Postgres over the peer-authenticated unix socket; requires a sandbox-disabled call.
- The live transcript tree, read-only, for `xcheck` only.
- `~/.cwf-analysis/236/` at 0700, verified by `lstat`.
- Fixture inputs under `~/.cwf-analysis/236/xcheck-fixture/` — hand-counted, small, and
  committed to the store alongside the tool so the assertions remain reproducible.

**Test-data rule**: fixtures are **synthetic and hand-authored**, never copied corpus
records. This keeps private data out of the fixture, makes expected totals known by
construction rather than by running the tool being tested, and avoids the circularity of
validating a counter against its own output.

**No production-database mutation is possible or permitted**: the grant set and
`BEGIN READ ONLY` make every connection incapable of writing, so the standing "test
against a test database" rule is satisfied by the connection being read-only rather than
by a separate instance — which would in any case hold none of the data under study.

### Automation
No CI integration: nothing ships, so there is no pipeline to attach to and adding one
would breach FR8. Automation is limited to:
- fixture assertions running **inside `xcheck` before the full run**, aborting on failure;
- reconciliation identities asserted **inside** `02-attribute.sql`;
- grep-checkable invariants over the finished query files and `xcheck`.

Each is self-executing at run time rather than requiring a separate invocation — a check
that must be remembered is a check that will be skipped.

## Validation Criteria
- [ ] TC-1 – TC-12 all pass, or the run is halted with the failure recorded
- [ ] Fixture asserts all six declared `xcheck` behaviours, and runs before the full parse
- [ ] Every threshold gate either fired and was verified, or is listed as unexercised
- [ ] C1a residual stated per population, within bound, with direction and magnitude
- [ ] `xcheck` and C1 share no collapse logic — verified by reading both
- [ ] All security invariants above grep-verified over the finished artefacts
- [ ] AC1–AC13 each traced to a passing check or an explicit non-applicability
- [ ] No unexplained arithmetic: every reported figure reconciles or is declared a floor
- [ ] Private-data check run at each artefact write, not at close

## Decomposition Check
- [x] **Time**: >1 week? — *Borderline, unchanged.*
- [ ] **People**: >2 people? — *No.*
- [x] **Complexity**: 3+ distinct concerns? — *Yes; C2, C3, C4.*
- [ ] **Risk**: isolation needed? — *No; read-only throughout, findings only.*
- [x] **Independence**: separable? — *Yes; C2, C3, C4 independent once C1 has run.*

**Three signals; recommendation unchanged** — one discovery whose output is decomposition.
Owner decision, still open.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 236
**Blockers**: None. *(FR9 gate answered 2026-07-29 — weekly cap binds; full pipeline
authorised. FR10 adds the binding-week ranking obligation, covered by TC-13.)*

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Twelve of thirteen planned test cases exercised and passing; TC-12 (degraded mode) recorded
**NOT EXERCISED** rather than presumed, because tripping it means making sibling project E unreachable and
the behaviour under test is a labelling obligation with no code path.

Two cases returned more than a pass:

- **TC-8** forced a breach rather than waiting for one. Every natural gate passed, so a copy
  of the reconciliation assert with the subagent bucket forced to zero was run; it aborted
  with the transaction rolled back and the failure marker unprinted.
- **TC-11** enumerated every distinct non-hex `agent_id` prefix instead of asserting the two
  the design names, and found a third — `aside_question` — falling through to "subagent".
  Zero usage rows so no figure moves, but the D3 predicate exists precisely so nobody
  re-derives it wrongly, and it is already incomplete. Recorded as **F18**.

The plan's security check scoped the read-only-access grep to `xcheck` alone; three tools in
fact read the live tree, so the g-phase grep was widened to cover all three (deviation 7).

C1a's totals were found **not reproducible** — three identical runs gave three different
answers because the transcript tree is pruned underneath them. Recorded as timestamped
observations, not constants.

## Lessons Learned
- **Enumerate rather than assert at a boundary.** TC-11 was planned as "check the two known
  prefixes" and executed as "enumerate all of them". The stronger form cost nothing and is
  the only reason F18 exists. Boundary tests should enumerate the space, not confirm the
  expectation.
- **Plan a forced-breach case for every gate.** TC-8 is the only evidence any gate binds;
  three others never fired.
- **"Not exercised" is a legitimate result and must be available in the plan.** Presuming
  TC-12 passed would have been cheaper and false.
- A test plan that scopes a security check to one named component inherits the same fragility
  as a validation criterion written against an implementation — scope it to the invariant.
- Reproducibility of a measurement should be a planned test, not a discovery. Three runs were
  needed to establish that C1a's disagreement was a single sweep rather than continuous decay.
