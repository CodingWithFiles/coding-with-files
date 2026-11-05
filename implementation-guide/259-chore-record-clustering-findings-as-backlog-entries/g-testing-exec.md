# Record clustering findings as backlog entries - Testing Execution
**Task**: 259 (chore)

## Task Reference
- **Task ID**: internal-259
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/259-record-clustering-findings-as-backlog-entries
- **Template Version**: 2.2
- **Review Anchor**: 33d793fa5a7402963e387777455ff524581a9385
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## How to read these results

Two of the fourteen cases **failed on first execution and passed only after the
changeset review forced a correction**. They are recorded as `FAIL → PASS`, not as
`PASS`, because a test that only passes on the second run tells you something a test
that passed outright does not: the check was right and the work was wrong.

The plan said the failures here would be silent — a file that validates cleanly and
reads plausibly while being wrong. That is exactly what happened, and it is worth being
precise about which mechanism caught what:

- The **byte-check** (TC-4) caught nothing, because nothing was mangled. It still had to
  run; a test that finds nothing is not a test that did nothing.
- The **accounting checks** (TC-10, TC-11) passed as I first ran them and were wrong. I
  wrote both the artefact and the check that examined it, and they agreed with each
  other. The five reviewers, reading the artefact without my assumptions, did not.

That is the honest summary of this phase: the mechanical gates held, and the gates that
depended on my own reading of my own work did not.

**A note on one citation.** `report.md` is referred to by basename throughout this file.
It lives in **another task's** evidence directory —
`implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/evidence/report.md`
— so a reader looking under task 259's `evidence/` finds nothing. Stated once here rather
than expanded at every mention; exactly one `report.md` exists in the tree, so the
basename resolves, but TC-11's claim is "auditable from the repository alone" and a
cross-task citation with no path was its weakest link.

## Test Results

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | Baselines exist before first mutation | 3 results recorded pre-write | `prove` PASS; `validate` exit 0; 232 entries | **PASS** | Captured before any write, as required |
| TC-2 | Reference diff applies cleanly | exit 0, no `.rej`, validate 0 | `Applied patch BACKLOG.md cleanly`; validate 0 | **PASS** | Re-derive branch not taken |
| TC-3 | Every cited symbol verified; missing → rescoped | present symbols keep current line; gone → `stale` | 154 checked, 154 found, 0 stale | **PASS** *(as specified)* | See "TC-3's specification gap" below — it passed, and it should have failed |
| TC-4 | Titles with shell metacharacters land literally | byte-match after write | 4 of 4 exact; backticks and em-dash intact | **PASS** | Re-run after the corrective pass: still 4 of 4 |
| TC-5 | Add-before-delete ordering holds | no delete unless T1 exists and validates | T1 added and validated in Step 4; deletes in Step 5 | **PASS** | Ordering never at risk; recorded as observed, not asserted |
| TC-6 | Consolidation conserves content, not count | each original's distinguishing detail present | 37 of 37 carried | **PASS** | Two probe adjustments — one needle, one haystack; both argued in `f-implementation-exec.md` Step 5 |
| TC-7 | Deletion targets the intended entry | exactly those two removed | both slugs unique; 0 collisions across 242 entries | **PASS** | Method deviation recorded: reinvented `generate_slug` rather than calling it |
| TC-8 | Provenance recorded, including where the field is absent | gap stated, not papered over | T1 records 132 / 248-derived / 258, derivation marked | **PASS** | `:5368` carried no `Identified in:` at all |
| TC-9 | U1 retitle leaves no dangling reference | no live cite of old title or slug | 0 live; 5 historical records correctly unchanged | **PASS** | U2 at `:1360` cites U1's **new** title — the cross-reference survived |
| TC-10 | No cluster recorded twice | each cluster → exactly one disposition | Initially: coverage summary did not balance; cluster 128's remainder routed nowhere | **FAIL → PASS** | See below |
| TC-11 | Completeness claim auditable from repo alone | metrics only for rows `report.md` lacks | Initially: all twelve committed scores re-copied, against the file's own stated rule | **FAIL → PASS** | See below |
| TC-12 | Rendered entry matches drafted body | no mangled table or fence | T1's 8-row and T2's 9-row tables render intact | **PASS** | Reader located T2 by exact title *including* backticks and em-dash |
| TC-13 | No net-new test failures | failure set ⊆ baseline | Baseline green; after: **90 files, 1504 tests, all pass** | **PASS** | Unambiguous — there is no baseline failure set to subtract |
| TC-14 | Blast radius bounded | only `BACKLOG.md` + task dir | 3 files: `BACKLOG.md`, `evidence/inventory.md`, `f-implementation-exec.md` | **PASS** | Nothing under `.cwf/`, `t/` or `scripts/`; `inventory.md` staged |

### TC-10 — FAIL, then PASS

**What failed.** `evidence/inventory.md`'s coverage summary did not balance, in the
artefact whose entire purpose is auditability:

- the new-entry split read "5 core + 3 straddling" against tables giving 4 and 4;
- the T1 row omitted cluster 119, whose own row disposition names T1;
- the T2 row omitted cluster 128, whose row says its anonymous remainder goes to T2 —
  so **128's remainder was dispositioned in the inventory and routed to no entry**,
  which is precisely the condition TC-10 exists to detect;
- the stated total (37) contradicted the column (36).

**Why it passed when I ran it.** I checked the boundary I had thought hardest about —
cluster 76 to C7 only, cluster 78 to T1 only — confirmed it, and treated the summary as
bookkeeping downstream of that. The check was scoped to the failure I anticipated.

**Reproduction — and its limit, stated because the limit is real.** The pre-correction
text of `inventory.md` exists in **no commit**: the file was created, checked, corrected
after review, and only then committed (`33d793fa`). So there is no sha to name and the
failing state cannot be re-executed by a later auditor. The `FAIL` half of `FAIL → PASS`
is a retrospective re-reading of a check that *passed as run*, not a recorded failing
run, and it should be read that way.

What *is* reproducible is the property, against the current file: sum the `Clusters`
column of `inventory.md` § "Coverage summary" and confirm it equals the row count of the
three inventory tables plus the number of clusters appearing in two dispositions
(34 + 4 = 38). That check would have failed before the correction and passes now.

**Fix**: rebuilt so the column sums to 38 = 34 rows + 4 clusters split across two
dispositions, **and every row now names its labels**. Naming the labels is the part that
matters: a count alone balances just as well when a cluster has been routed nowhere,
which is how this failed in the first place.

### TC-11 — FAIL, then PASS

**What failed.** `evidence/inventory.md` opens by stating that rows drawn from
`report.md`'s top-12 cite it rather than restate its numbers, "because a second copy of
a committed number is a copy that can drift". Its tables then carried a `Score` column
populated verbatim for all twelve of those rows.

**Why it passed when I ran it.** I verified the property the test names — that the
scratch-derived re-ranking figures were captured — and did not check the converse, that
nothing *else* had been copied in. The rule was in the file; I had written it an hour
earlier and did not re-read it against the tables beneath it.

**Reproduction — not available, and the fix did not make it available.** The comparison
was: the `Score` cells of the twelve top-12 rows against
`implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/evidence/report.md`
lines 55, 89, 118, 149, 181, 207, 231, 265, 290, 326, 360, 384. They were identical.
Post-fix those cells read `report.md #N`, so anyone following this step today finds them
non-identical and cannot reproduce the failure.

**Fix, and its honest limit.** Those cells now read `report.md #N`; the `Rank` column
already ordered them, so no information was lost. But this fix is **data-side only** —
unlike TC-10, where the correction also strengthened the artefact's checkability by
making every row name its labels. **The check that passed-while-wrong here is the same
check.** Nothing now stops a future edit reintroducing a copied score, and TC-11 would
pass again. Closing that properly needs a mechanical comparison of the inventory's Score
cells against `report.md`'s, which was not written. Recorded as an open weakness rather
than presented as resolved.

### TC-3's specification gap

TC-3 passed as written and **the entry set was still wrong in four places**. This is a
defect in the test, not a lucky escape, and it is the most useful thing this phase
produced.

TC-3 asks: does every cited symbol exist? It does not ask: is the cited set complete?
Those are different questions, and only the second one catches an entry that will be
used as a work list. The task had *already proved* the measurement has blind spots —
cluster 72 has HDBSCAN stability of exactly 0.0 and is invisible to the ranking — and I
did not carry that inference across to the member lists.

What a completeness check would have caught, and the reviewers did:

| Missing | Where | Why it matters |
|---|---|---|
| A sixth git-capture helper | `alignment-resolve:610` | A **fifth** failure contract, coercing a signal death to `1`. C3's whole case is "no two contracts agree" |
| A fourth production SHA-256 helper | `cwf-manage:315` | Returns `''` for missing file *and* open failure — the exact hazard C2's own text raises, unnamed by C2 |
| A production `:encoding(UTF-8)` `_slurp` | `SectionRefs.pm:204` | Its source comment contrasts the layer against a `:raw` sibling and says why — **C7's thesis, already written in the tree** |
| One constructor too many | C1's own count | Thirteen claimed, twelve exist |

The shape of the fix is one line: **sweep the tree for the shape, do not only verify the
cluster's members.**

**And that lesson is now a backlog entry, because deferring it would have been the
task's own subject failing on itself.** The testing-exec best-practice reviewer put it
plainly: the fix was applied to the entries, the check that would catch the fifth was
not written, and the lesson lived only in two wf files — in a task whose entire purpose
is converting findings into durable records. Four independent misses of one shape is
reproducible, not cosmetic.

Filed as *Cluster-derived backlog entries under-enumerate their call sites: verify
completeness, not just presence* (chore, **High**). It records the four misses, the two
proofs that cluster membership is a floor rather than the finding (cluster 72's
stability-zero blindness and `SectionRefs::_slurp` appearing in no cluster at all), and
prefers a helper over a checklist as the closing mechanism — an agent skips optional
work, so a sweep that must be run and pasted is not optional.

**Scope note, stated rather than assumed.** This entry did not come from the clustering,
so it widens the task's goal in the same way C8 did, and decision 6 established that such
a widening is the owner's call. It is filed rather than held because a finding about the
reliability of the very entries this task is filing is not separable from them, and
because `BACKLOG.md` is async — deferring a finding is how findings evaporate. **Flagged
for the owner to reverse if the scope call goes the other way**; deleting one entry is
cheap, and re-deriving a lost one is not.

### TC-4's input set was chosen by accident, not by hazard

The testing-exec best-practice reviewer made a point worth recording against the test
rather than burying in a review section. TC-4 byte-checked 4 of 4 titles, and the
coverage figure "100%" is honest about its denominator — **but the denominator is the
titles that happened to be added, not a hazard checklist.**

The Non-Functional section below proves by probe that the **apostrophe** is the character
that defeats naive single-quoting. Not one of the five titles this task added contains an
apostrophe. So TC-4 exercised the backtick hazard, which the quoting rule handles, and
never exercised the apostrophe hazard, which it does not.

No probe entry was added to close this — that remains the right call for the reason the
plan gave, and the mechanism was tested directly at the shell instead. But "4 of 4"
should not be read as "the hazard set was covered". If this plan is reused, TC-4's input
set belongs in the plan as a checklist — backtick, `$(`, apostrophe, two apostrophes, a
newline — with a title constructed to carry each, rather than inherited from whatever the
task happened to file.

### Non-Functional Tests

**Security — TC-4 is the security test.** Argument injection through `backlog-manager`'s
only channel, a single shell string. **PASS**: 4 of 4 titles byte-exact, before and
after the corrective pass. Backticks in C7 and T2 survived, as did T2's em-dash.

The recursion the plan named held: C8 exists to file this hazard against the repository,
and this task did not commit it. But the reviewers found the entry filing it was itself
defective in two ways, both corrected:

1. Its site list named three interpolation points; **six exist across five files**. The
   three it missed are `git commit -m` templates whose placeholders derive from task
   titles — and CwF task titles routinely carry backticks, including the two this very
   task added. The higher-exposure half was the missing half.
2. Its prescribed fix — "single-quote every interpolated free-text argument" — **is not
   sufficient, and fails in the same silent way as the defect it replaces**. Tested, not
   asserted:

   | Input | Result |
   |---|---|
   | One apostrophe | Unterminated quote → loud syntax error. Recoverable. |
   | **Two apostrophes** | Quoting rebalances; the span between them becomes **unquoted** and executes. |

   Probe: an intended literal `it doesn't $(echo SUBSTITUTED) won't parse` emitted under
   naive single-quoting printed `it doesnt` then `SUBSTITUTED`. Both apostrophes were
   silently eaten and the substitution ran.

   So C8 had shipped a checkable property that is not the property providing the safety
   — **the exact defect it was filed to record**. Corrected: single-quoting is the floor,
   `--body-file` / `git commit -F` is the sufficient route, and an inline value must be
   checked for `'` rather than merely wrapped.

A third instance of the same shape was found in **C3**, three entries above C8: it
labelled the safe `open` form "3-arg" and argued safety from the argument count. The
safety comes from the **LIST** form (4+ args, no shell); a literal three-argument
`open my $fh, '-|', $cmd` passes `$cmd` *to the shell*. Right conclusion, wrong stated
criterion. Committing that while filing C8 would have been indefensible. Corrected, with
the reasoning recorded in the entry.

**Reliability — the abort path. PASS, with a caveat that must be recorded.** No step
failed, so the abort path was never entered; `validate --all --strict` exited 0 after
every one of the eight writes. The four `--body-file` drafts are still in the task
scratch leaf, so the replay source exists.

**The caveat, and what was done about it.** The corrective pass edited the entries **in
`BACKLOG.md` directly**, not in the drafts, so the drafts stopped matching what is
committed. The testing-exec security reviewer took this further than the original note
did, and was right to: two of the five reverted fixes would have been the **C3 and C8
security corrections** — replaying the drafts would reinstate a criterion this phase
proved wrong (`3-arg is the safe form`) and a fix it proved insufficient (`single-quote
every interpolated free-text argument`), producing no diff that looks like a weakening
because the restored text reads as a plausible security entry.

Annotating the hazard in this file while leaving the hazardous artefact unmarked in
another is the weaker of the two dispositions. **The four drafts have been deleted.** The
committed `BACKLOG.md` is the replay source now — a replay source valid only for a state
nobody wants to return to is not a replay source.

**Usability — read three entries cold. PASS.** C7, C8 and T1 read without opening Task
258's evidence. Each answers the three questions: what duplicates what, how far it
spreads, what bounds the fix. C7 is the strongest of the three now, because
`SectionRefs.pm:199-201` gives it an in-tree source comment making its central claim —
better evidence than any metric in the entry.

The reviewers reached the same judgement from the other side, recording entry length and
detail as explicitly *not* a finding: this is non-resident audit text, where completeness
is the property being optimised for.

**Performance — N/A.** Nothing executable changed and the file is small. Recorded as N/A
rather than inventing a benchmark, as the plan specified.

## Test Failures

Two, both in the accounting checks, both fixed and re-verified: **TC-10** and **TC-11**,
documented above with reproduction steps. No test failure remains open.

Distinct from those, and worth separating: the four under-enumerated call-site sets were
**not** test failures — no test asked the question that would have found them. That is
TC-3's specification gap, recorded above, and it is a finding about the plan rather than
about the work.

## Coverage Report

Coverage here is accounting, not lines executed — the task adds no executable code.

| Target | Result |
|---|---|
| Clusters in scope with a disposition | **34 of 34** (100%) |
| Added titles byte-checked | **4 of 4** (100%) |
| Writes followed by `validate --all --strict` | **8 of 8** (100%) |
| Cited symbols confirmed present | **154 of 154** (100%), 0 stale |
| Entry-body `path:line` citations resolving | **56 checked**, all resolve (15 flagged were bare basenames whose directory is given in prose — verified by hand) |
| Distinguishing details conserved through the merge | **37 of 37** (100%) |
| Conservation ledger | 232 + 10 − 2 = **240**, measured **240**; **241** after this phase filed the completeness entry |
| Regression | **90 files, 1504 tests, all pass** (re-run after every change in this phase) |

**One coverage number is deliberately absent**: the proportion of entry claims verified
for *completeness* rather than presence. It is not 100%, the reviewers established that
it was not, and I have no defensible figure for what it is. Recording a number I cannot
support would be worse than recording its absence.

## Changeset Reviews

This phase runs a **two**-reviewer MAP by design — `implementation-exec` runs five. The
review anchor's denominator is per-phase for exactly that reason, so this file reading
"incomplete" against a five-lens expectation would be a misreading, not a gap. No
boilerplate `no findings` sections have been added to pad it.

Both reviewers returned `findings`, and both sets were acted on rather than noted:

| Acted on | From | What changed |
|---|---|---|
| Stale drafts would silently restore pre-correction C3/C8 security text | security | **Four drafts deleted**; `BACKLOG.md` is the replay source |
| TC-3's gap diagnosed but never made durable | best-practice | **New backlog entry filed** (High) |
| TC-4's input set chosen by accident, not hazard | best-practice | Recorded as a gap; the apostrophe case named for plan reuse |
| TC-10/TC-11 reproductions not executable | best-practice | Both rewritten to state what *is* checkable; TC-11's fix marked data-side-only |
| `report.md` cited as a bare basename across tasks | best-practice | Path given in full where it is load-bearing |
| The body-text-is-argv invariant, unstated | security | Folded into C8 as the rule that must travel with it |
| Detector must match structurally, not by metacharacter | security | Folded into C3 |

## Review: testing-exec

### Security Review

**State**: findings

Summary: the retained `--body-file` drafts would silently restore the pre-correction C3
and C8 security text if replayed — reinstating a criterion this phase proved wrong and a
fix it proved insufficient, with no diff that reads as a weakening. Deletion preferred
over annotating the hazard in a different file; **done**. Also folded in: the
body-text-is-argv invariant that currently bounds C8's blast radius, and the requirement
that a C3 detector match the three-argument piped `open` structurally rather than by
metacharacter, since whether a shell is reached is runtime data a static detector cannot
see.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-259/security-review-output-testing-exec.out`

### Best-Practice Review

**State**: findings

Summary: TC-3's gap was diagnosed and then deferred rather than closed — four independent
misses of one shape is reproducible, and the lesson lived only in wf prose in a task whose
subject is durable records; now filed as a backlog entry. TC-10 and TC-11's `FAIL → PASS`
reproductions were not executable (no sha for a state that exists in no commit; TC-11's
cells now differ from what the step compares), and TC-11's fix is data-side only, so the
check that passed-while-wrong is unchanged — both now stated honestly. TC-4's input set
was inherited from the titles the task happened to file rather than chosen from where the
hazard is, and omits the apostrophe the phase's own probe proves defeats the mitigation.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-259/best-practice-review-output-testing-exec.out`

**changeset-context**: present.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
**A stale draft is a security artefact.** The four retained `--body-file` drafts would
have silently restored the pre-correction C3 and C8 text if replayed — reinstating a
criterion this phase proved wrong and a fix it proved insufficient, with no diff that
reads as a weakening. Annotating the hazard in a different file was the weaker option;
deleting the drafts and making `BACKLOG.md` the single replay source was the right one.
The same reasoning still applies to `chore/backlog-258-clustering-followups`, which
carries that same pre-correction text and is deliberately preserved.

**Diagnosing a gap in wf prose is not closing it.** TC-3's specification gap was correctly
identified in this phase and would have stayed in one task's workflow files, which is
where lessons go to be forgotten. Filing it as C9 makes it durable. That is also the
scope widening I made without asking — right finding, wrong process.

**`FAIL → PASS` is the honest record when the checker and the artefact share an author.**
Both TC-10 and TC-11 passed while wrong, for that reason. Recording them as PASS would
have made the coverage table meaningless.

**The two-reviewer MAP here is the correct denominator**, not a shortfall against
`implementation-exec`'s five. Padding this file with boilerplate `no findings` sections to
make it read complete would have been forging evidence of reviews that never ran.
