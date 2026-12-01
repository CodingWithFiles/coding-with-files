# Increase CwF token efficiency - Testing Execution
**Task**: 236 (discovery)

## Task Reference
- **Task ID**: internal-236
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/236-increase-cwf-token-efficiency
- **Template Version**: 2.2

## Goal
Execute the test cases in `e-testing-plan.md` and record results.

What is under test is **the evidence, not a feature**. The question is not "does it work"
but "would this pipeline produce a wrong number without anyone noticing". Two tests below
answered that with a yes and then caught it — TC-6 and TC-11.

## Test Results Summary

| TC | What it checks | Result |
|---|---|---|
| TC-1 | Last-wins collapse, not first-wins | **PASS** |
| TC-2 | Regressing progression counted, not swallowed | **PASS** |
| TC-3 | Mid-file corruption fatal; trailing truncation counted | **PASS** |
| TC-4 | Empty and usage-free inputs do not corrupt totals | **PASS** |
| TC-5 | Both corpora enumerated, asserted non-zero first | **PASS** |
| TC-6 | Cross-check residual bounded, breach halts | **PASS** — *breached, halted, diagnosed* |
| TC-7 | Reconciliation identity asserted in-query | **PASS** |
| TC-8 | Threshold gates abort rather than degrade | **PASS** — *forced breach* |
| TC-9 | Population pinned across stages | **PASS** |
| TC-10 | Measuring session excluded | **PASS** |
| TC-11 | `agent_class` predicate correct at boundaries | **PASS** — *defect found* |
| TC-12 | Degraded mode relabels rather than narrows silently | **NOT EXERCISED** |
| TC-13 | Binding weeks identified; ranking carries both margins | **PASS** |

Twelve of thirteen exercised; one not exercised and recorded as such rather than presumed.

## Functional Test Cases

### TC-1 to TC-4 — `xcheck` fixture

`./xcheck fixture`, run before every full parse and again after the Step 8 review edits.
**15 assertions, all pass.**

```
ok: last-wins total      got=125  want=125   ok     <- TC-1 (A: 10,20,30 => 30)
ok: groups               got=3    want=3     ok
ok: regressions          got=1    want=1     ok     <- TC-2 (C: 100,90 => 90 + 1)
ok: no_usage             got=1    want=1     ok     <- TC-4
ok: out_window           got=1    want=1     ok
ok: truncated            got=0    want=0     ok
empty: total             got=0    want=0     ok     <- TC-4
empty: records           got=0    want=0     ok
trailing: total          got=7    want=7     ok     <- TC-3(b)
trailing: truncated      got=1    want=1     ok
midfile: died            got=yes  want=yes   ok     <- TC-3(a)
midfile: not counted as truncation  got=0 want=0 ok
vanished: did not die    got=yes  want=yes   ok     <- added at Step 8
vanished: counted        got=1    want=1     ok
vanished: not a parsed file got=0  want=0    ok
FIXTURE PASSED
```

TC-1's expected total is 125 by hand-construction, not by running the tool. TC-3's two
cases are asserted to be *distinguishable*: the mid-file failure dies **and** does not
increment the truncation counter, so a fatal condition cannot be absorbed into the skipped
tally.

**Coverage target met, after being extended.** The plan required a fixture case per
declared behaviour and named six. The Step 8 robustness review forced a seventh — a file
vanishing between `glob` and `open` — so the declared set is now seven and the fixture
asserts seven.

### TC-5 — Both corpora enumerated

**PASS.** Every `xcheck run` prints its two population sizes and `die`s if either is empty,
*before* any comparison. Observed across three runs: main 157 / 74 / see below, subagent
3429 / 1832 / see below — all non-zero. The assertion is not decorative: this is the exact
defect (globbing only `*/*.jsonl`) that made the prior analysis miss subagent traffic
entirely.

### TC-6 — Residual bounded, breach halts

**PASS — and this is the test that earned its place.** The residual breached on
*opposite sign* between populations, the run halted, and two hypotheses were tested rather
than the breach being narrated as a finding:

- *Collapse key wrong?* **Refuted** — `xcheck-keydiag` shows `requestId` and `message.id`
  are strictly 1:1 (21,042 / 21,042 main; 12,476 / 12,476 subagent; zero requests with more
  than one message id).
- *Tree perishable?* **Confirmed by direct observation** — a second identical run minutes
  later found half the files gone.

Recorded in `f-implementation-exec.md` F6/F7. Reporting the breached residual as a result
would have been a fail; it was not done.

### TC-7 — Reconciliation identity in-query

**PASS.** `02-attribute.sql` returns `RECONCILED`. The identity is asserted by the query,
not hand-checked: `97,890 pinned = 295 self + 97,595 population`;
`main 53,418 + subagent 44,177 + auxiliary 0 = 97,595`; `cwf 12,591 + other 85,004 = 97,595`.

### TC-8 — Threshold gates abort rather than degrade

**PASS, by forcing a breach.** The plan is explicit that an untriggered gate is unproven,
and every natural gate passed, so `09-negative-control.sql` was written: a byte-for-byte
copy of the reconciliation assert with the subagent bucket forced to zero, so the identity
*must* be false.

```
population: 97595  main: 53418  sub(forced 0): 0  aux: 0
psql:09-negative-control.sql:48: ERROR:  division by zero
```

Exit 3. The `!! REACHING THIS LINE IS A TEST FAILURE !!` marker after the assert **did not
print**. Re-run deliberately *without* `ON_ERROR_STOP=1`, the file ends in `ROLLBACK`
rather than `COMMIT`, confirming the transaction — not only the client flag — is what makes
the gate binding. Residual, recorded rather than fixed: psql `\echo` lines are client
meta-commands and still print after the abort, so narration survives a breach even though
no result set does.

### TC-9 — Population pinned across stages

**PASS.** The cutoff is an executor-chosen wall-clock literal (`2026-07-29 00:00:00+00`),
identical in `01`, `02`, `03`, `05`, `07`, `08`, `09`, `10`, `11`. `01-c1.sql` §B2 reports
`usage_pinned = 97,890`; `02-attribute.sql` §1 reports `pinned_usage_rows = 97,890`, taken
hours later while this session was still writing to the corpus. Stronger than the planned
`\gset` hand-off, which would have moved with `max()`.

### TC-10 — Measuring session excluded

**PASS.** 295 usage rows quarantined (0.30% of pinned), population 97,595, reported
separately. The session id came from the harness session path, never from the corpus.

### TC-11 — `agent_class` at the boundaries — **PASS, and it found a defect**

The classification is correct for all four cases the plan names:

| family | classified | rows | usage rows |
|---|---|---|---|
| `(null)` | main | 263,743 | 53,574 |
| `acompact*` | auxiliary | 49,401 | **0** |
| `aprompt_suggestion*` | auxiliary | 337 | **0** |
| hex | subagent | 160,230 | 44,316 |

Both auxiliary families carry zero usage, asserted in-query (`PASS: auxiliary has no usage
rows`, with the same divide-by-zero abort on breach). V10 holds.

**The defect: a third non-hex family exists that the D3 predicate does not name.** The
second query enumerates every distinct non-hex `agent_id` prefix rather than assuming the
two the design lists, and found:

```
acompact            49401 rows   0 usage
aprompt_suggestion    337 rows   0 usage
aside_question          8 rows   0 usage      <- NOT in the D3 predicate
```

`aside_question` currently falls through to `ELSE ⇒ subagent`, which is wrong — it is
auxiliary by every observable property. **Numerical impact on this task: none.** It carries
zero usage rows, so it contributes nothing to any token figure, and the reconciliation
identity is unaffected. But the predicate was written down in D3 precisely so nobody would
re-derive it wrongly, and it is already incomplete. This strengthens the "make the
main-versus-subagent distinction explicit" backlog item from a tidiness argument to a
correctness one — a future family *with* usage would be silently misattributed.

Recorded as **finding F18**.

### TC-12 — Degraded mode — **NOT EXERCISED**

Listed rather than presumed working, per the plan's "zero unexercised abort paths" rule.

Exercising it means making sibling project E unreachable or declining the sandbox call, and the behaviour
under test is largely a *labelling* obligation — that every downstream figure is re-labelled
as covering ~29 days rather than a year. There is no code path to trip. Two things are
worth stating instead:

- The degradation the task actually met was different and *was* handled explicitly: no
  read-only role exists, so the run proceeded on `BEGIN READ ONLY` as a labelled sole
  control (F1) rather than silently.
- F2 forced a labelling correction of exactly TC-12's kind, for a different reason: the
  usage window is six weeks, not the twelve months V7 claimed, and every figure was
  re-labelled accordingly. The obligation TC-12 exists to enforce was met in practice.

### TC-13 — Binding weeks and both margins

**PASS.** Weeks are ISO, Monday-anchored; the 5-hour window is not modelled. Each week is
characterised by projects active, cross-project concurrency, model mix and CwF share
(`f-` F10). Every candidate in the C5 table carries **both** its binding-week (defensive)
and all-weeks (offensive) margin with the margin named, and the offensive-only candidates
state their uptake condition — that weekly headroom does not roll over, so freed capacity
converts to work only if taken up in the same week. No candidate is downgraded for missing
the binding weeks.

The check that this was not theatre: the ranking **inverts** between margins. Candidate 1
is the only one touching a binding week and is not a CwF change; candidates 2–4 are the
only CwF-controllable ones and are all offensive-only. Ranking by either margin alone would
have produced a materially different and wrong recommendation.

## Non-Functional Test Results

### Security — grep results recorded concretely

Recorded as patterns, files and hit counts rather than as a tick, because the artefacts
live outside any git tree and will not be greppable by a future reader after disposal.

**Scope corrected**: `e-testing-plan.md` scopes this to `xcheck` alone, but three tools read
the live tree — `xcheck`, `xcheck-keydiag` and `06-attribute-agents` (`f-` deviation 7).
All three were checked; checking one would have left two thirds of the surface unexamined.

| check | pattern | files | result |
|---|---|---|---|
| psql escape surface | `\o` `\!` `\i ` `\g \|` `\copy` `\gexec` | 11 `.sql` | **0 hits outside comments** |
| write-mode file ops | `open …'>'`, `open …'>>'`, `unlink`, `rename`, `chmod`, `>>` | `xcheck`, `xcheck-keydiag`, `06-attribute-agents` | **0 hits**; the only 2 matches are the header comments asserting their absence |
| all `open` modes | `open ` | same three | **4 opens, all read**: three `'<:encoding(UTF-8)'`, one `'-\|'` list-form `git log` (not a tree path) |

- **Credentials**: no `-U`, no `-W`, no `PGPASSWORD`, no connection string in any query
  file. Peer auth over the unix socket. The invocation line is excluded from what the store
  records verbatim.
- **Corpus values compared, never dereferenced**: `requestId`, `agent_id`, `timestamp` and
  `output_tokens` are used as hash keys and integers only. Canonicalisation is
  `File::Spec->abs2rel`-equivalent string arithmetic in SQL (`regexp_replace`), touching no
  filesystem.
- **Store**: `lstat`-verified at both levels — directory, not symlink, euid-owned, mode
  exactly `0700`. Verified after creation, not inferred from `mkdir -m`.
- **Read-only mechanism — DEGRADED, and stated as such.** Mechanism (a), the grant set, is
  **absent**: `has_table_privilege` reports INSERT/UPDATE/DELETE/TRUNCATE all *true*. The
  plan's fail-closed language says the pre-flight aborts on this; the interim carve-out
  authorises continuing with (b) labelled as the weaker sole control, which is the branch
  taken. **(b) is not nominal**: it refused a `CREATE TEMP VIEW` mid-run and the query was
  restructured around the refusal.

### Reliability

- `statement_timeout` set and recorded (`600s`) in all query files.
- `idle_in_transaction_session_timeout`: **now set in all 10 query files.** It was in 4 of
  10 (`01`, `02`, `03`, `11`) and both Step 8 reviewers flagged the gap — and both also
  caught that the first draft of this line said "4 of 11", which does not reconcile
  (4 + 6 = 10). There are **ten** `.sql` files, not eleven; the denominator was wrong and
  `f-` carried two further wrong denominators ("three of eight", "five of eight"), all now
  corrected. The measured exposure was nil (~2.5s longest file), but these files are the
  persistent re-runnable baseline and they connect as a **write-capable** role because no
  read-only role exists (F1) — so a future runner stalling between statements would hold an
  open transaction on a live store with no in-file record that the backstop is missing.
  One `SET` line per file, so it was fixed rather than recorded.
- **Transaction scope breaches the design contract in letter.** D2 says "every query runs in
  its own short transaction"; each file in fact opens one `BEGIN READ ONLY` and commits at
  the end. Longest measured file duration: **~2.5s** across 13 statements. The harm D2 named
  — vacuum blocking, XID pressure — scales with duration and did not occur.
- `xcheck` reports files parsed / skipped / vanished / records dropped every run.

### Performance

- Plain `EXPLAIN` captured before any `ANALYZE`, for both `02-attribute.sql` and
  `03-toolcalls.sql`. Both are parallel sequential scans over `memories`, ~104k cost units.
- **The `EXPLAIN` gate: first recorded unevaluable, then evaluated. It passes.**

  The threshold is ">10 min estimated or >5M shared-buffer reads". Plain `EXPLAIN` emits
  neither, so `f-`'s comparison ("~104k cost units, well inside") was **incommensurable**
  and this section first recorded the gate as *not evaluated*. The best-practice reviewer
  pointed out that the instrument producing the mandated units — `EXPLAIN (ANALYZE,
  BUFFERS)` — was available, and that the circularity argument for refusing it ("the capture
  *is* the expensive run") is refuted by this run's own numbers.

  That is correct, so `12-explain-gate.sql` was written and run. Plain `EXPLAIN` still came
  first, which is what the design actually required:

  | statement | execution time | shared buffers read | gate |
  |---|---|---|---|
  | C3 jsonb extraction (`03`) | **365.6 ms** | **113,102** | PASS — 1,600× / 44× margin |
  | widest pinned-population jsonb scan | **1,059.7 ms** | **200,305** | PASS — 566× / 25× margin |

  The circularity argument is sound where a query might genuinely run for ten minutes. It
  was wrong here, and "unevaluable" was the wrong answer to a gate that took 1.4 seconds to
  evaluate.
- `xcheck` streams line-by-line, bounded memory, run in background (>120s).

## Test Coverage Assessment

| target | status |
|---|---|
| 100% of quantitative claims carry a derivation and a failing reconciliation | Met for the attribution figures (TC-7/TC-9). **Not met** for the C1a totals — see below. |
| 100% of threshold gates exercised at least once | **NOT MET — 2 of 5.** Listed below. |
| 100% of `xcheck` declared behaviours have a fixture case | **Met** — 7 of 7 |
| Zero unexercised abort paths at close | **NOT MET** — enumerated rather than presumed |

**Unexercised gates**, per the plan's requirement to list rather than presume:

1. **Unattributed > 15%** — never fired; actual 0% (F3). Its arithmetic is exercised by the
   TC-8 negative control, but this specific threshold was not.
2. **Unresolvable rows > 2% single reason** — never fired; actual 0.
3. **Unresolvable rows > 5% combined** — never fired; actual 0.
4. **`EXPLAIN` estimate > 10 min / > 5M buffers** — **EVALUATED and passed** (365.6 ms /
   113,102 buffers against 600,000 ms / 5,000,000). Initially recorded as unevaluable; that
   was wrong and was corrected at Step 8.
5. **C1a residual > 1 order of magnitude or opposite sign** — **FIRED** and was diagnosed.

Plus the reconciliation identity, **fired under forced breach** (TC-8).

So two gates fired (one naturally, one forced), one was evaluated and passed, and three
never fired because their conditions did not arise. Their arithmetic is unexercised and
that is stated rather than presumed.

**The C1a totals are not reproducible, and that is a property of the instrument, not a test
failure.** Three `xcheck run` invocations over an identical window returned three different
totals:

| run | main files | main output | subagent files | subagent output |
|---|---|---|---|---|
| 1 | 157 | 31,426,272 | 3,429 | 14,155,441 |
| 2 | 74 | 19,589,011 | 1,832 | 9,436,082 |
| 3 | 74 | 19,518,832 | 1,873 | 9,420,234 |

The third run refines the picture: the collapse happened **once**, between runs 1 and 2 — a
single retention sweep, not continuous decay. Runs 2 and 3 differ by <0.5% on output, and
the subagent file count *rose* (1,832 → 1,873) because this session's own agents were
writing into the tree while it was being read.

NFR3/AC9 require a re-runnable baseline. The <sibling project E>-side figures satisfy that — the pinned
cutoff makes them stable across every re-run in this task. C1a's are **timestamped
observations**, not constants. A future re-run will disagree and should be read as a fresh
lower bound, not as a contradiction.

## Failures and Defects Found

- **F18 (new, this phase)** — the D3 `agent_class` predicate omits the `aside_question`
  auxiliary family (8 rows, 0 usage). No numerical impact; a correctness gap in a predicate
  the design wrote down specifically to prevent wrong re-derivation. Feeds the existing
  "make the distinction explicit" backlog item.
- No test failed. TC-12 was not exercised; four gates were not exercised; both are recorded
  above rather than presumed.

## Review: testing-exec

### Security Review

**State**: findings

Docs-only diff, clean on private data and on FR8 scope; the reviewer separately confirmed
the psql escape surface by grep, the widened live-tree read-onlyness check, and the F1
"surface, never smooth" handling. Five findings:

1. **Artefact index incomplete and the grep counts do not reconcile** — fixed. There are ten
   `.sql` files, not eleven; `11-tc11-boundary.sql` and `12-explain-gate.sql` are now in
   `f-`'s table, and the timeout tally sums.
2. **`idle_in_transaction_session_timeout` missing from most persisted query files, against
   a write-capable role** — fixed in all ten.
3. **Mutable third-party source refs** — accepted with the mutability disclosed inline;
   neither source is load-bearing and both claims were independently measured (F12, F15).
4. **Orphaned `abs2rel` re-audit note** — fixed; recorded as deviation 9 in `f-` with the
   re-audit trigger moved onto the SQL predicate that actually does the canonicalisation.
5. **Open-ended store retention** — the retention condition is in `f-`; the reviewer is
   right that it does not travel with the two backlog entries that depend on the store.
   Recorded as an owner action rather than silently left.

### Best-Practice Review

**State**: findings

Assessed against the Perl and Postgres corpora; the Go corpus was read and recorded as not
applicable. Seven divergences plus one advisory. Fixed: the timeout coverage and its
arithmetic (finding 1), and the CTE rationale (finding 6 — the recorded reason explained
why the *temp-table* route failed, not why the single-statement CTE route was declined; a
multiply-referenced CTE materialises and is pure `SELECT`, so `BEGIN READ ONLY` never
barred it). Acted on: the `EXPLAIN` gate (finding 7) is now evaluated rather than declared
unevaluable.

Accepted, with the reasoning recorded rather than the fix applied: unchecked `print`
outcomes and no `autodie` (finding 4 — the sharpest version of it, that a truncated
`FIXTURE PASSED` block would read as a pass, is real and is a genuine gap in the test
harness); `eval` failure detected by return value rather than by capturing `$@` (finding 5);
file-scope transactions (finding 2 — the source's own OLAP carve-out covers a 2.5s
low-concurrency read, and the mitigation it names is now in place). Finding 3, the absent
read-only role, is FR8-barred and already backlogged. Finding 8 is advisory for the
follow-on: a GIN index is probably *not* warranted at ~66% selectivity, which makes "no
index" likely correct but currently unargued rather than tested.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 236
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
- **Both reviewers independently caught the same arithmetic defect** — a coverage figure of
  "4 of 11" that does not reconcile, over a denominator wrong in three separate places. Two
  reviewers finding one defect is a signal about the defect's visibility, not redundancy in
  the reviewers.
- **The fix for a wrong denominator was to fix the underlying gap, not the number.** The
  `idle_in_transaction_session_timeout` was added to all six files that lacked it rather
  than the count merely restated. A miscounted coverage figure usually means the coverage
  is genuinely incomplete.
- **A "cannot be evaluated" verdict deserves the same scepticism as a pass.** The EXPLAIN
  gate was recorded unevaluable behind a circularity argument that this run's own 160-230ms
  timings refuted. It then evaluated in 1.4 seconds. Declaring something unmeasurable is a
  claim requiring evidence.
- **Reproducibility is a property to test, not to assume.** Three identical `xcheck` runs
  gave three different answers; runs two and three agreeing to within 0.5% is what
  established a single retention sweep rather than continuous decay. One re-run would have
  shown disagreement without explaining it.
- **Enumerating a boundary beats asserting it** — TC-11 found F18 only because it listed
  every prefix instead of confirming the two the design names.
- Recording TC-12 as **not exercised**, and three of five gates as never fired, costs
  nothing and is the difference between a test suite and a reassurance.
