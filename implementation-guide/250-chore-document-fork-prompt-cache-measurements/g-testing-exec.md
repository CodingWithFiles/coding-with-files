# Document fork prompt-cache measurements - Testing Execution
**Task**: 250 (chore)

## Task Reference
- **Task ID**: internal-250
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/250-document-fork-prompt-cache-measurements
- **Template Version**: 2.2

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | Cross-reference resolves | Cited path == real filename | `.cwf/docs/fork-prompt-cache.md` cited in `plan-review.md`; file exists at that exact path | PASS | The superseded `reference/` placement would have failed here |
| TC-2 | Record's outbound citations resolve | All paths exist, all cited headings real | 2 backticked paths cited, both exist; `alignment-review.md` § "Why these agents have no Bash" present at :285 | PASS | Citation set shrank during review — see deviation D-2 |
| TC-3 | First-request saving re-derives | Matches stated percentage | Independently recomputed from the Run C rows: 261,229/78,116 → 334,348; naive 424,169 → 21.2%; realistic 405,428 → 17.5% | PASS | Found and fixed two off-by-one roundings — see deviation D-1 |
| TC-4 | No percentage without arithmetic | Every % derived, attributed, or marked unsourced | 17 percentage occurrences enumerated; each derived inline, attributed to Task 240 with its denominator, or explicitly flagged as unsourced (the ≈68%) | PASS | The ≈1.5% figure is absent, as required |
| TC-5 | Figures stated once | `19,529` and headline % only in the record | Neither appears anywhere else under `.cwf/`; the `plan-review.md` sentence carries no number | PASS | `4,737` also now appears exactly once — see deviation D-3 |
| TC-6 | Owner's three requirements | Date, build, actionable caveat | 2026-08-22; build 2.1.240; caveat instructs re-measurement and is positioned before the numbers | PASS | Caveat is graded (patch vs minor/major) rather than binary |
| TC-7 | All eight cache-key variables | All present | All eight rows present: date, build, model, effort, tool set, session type, fast mode, `ENABLE_PROMPT_CACHING_1H` | PASS (qualified) | Fast mode is present as a row whose value is "not recorded" — honest absence, not a missing row |
| TC-8 | No verbatim corpus material | None present | Grepped for `~/`, `$HOME`, `/home/`, agent ids, request ids, session UUIDs — zero hits | PASS | |
| TC-9 | Method fenced as human diagnostic | FR4(e) framing present | § "This method is for a human to run, not an agent" carries all three required clauses | PASS | |
| TC-10 | Nothing else moved | One added sentence; suite green; validate OK | Word-diff and `validate` clean, but `prove -r t/` reports **FAIL** — `t/cwf-manage-fix-security.t` TC-8, 1 of 1424 | **PARTIAL FAIL** | Pre-existing, unrelated to this changeset — see "Test Failures" |
| TC-11 | TTL correction names both axes | Both axes at site 1; no in-repo billing-mode-only claim | Both axes named; grep across `.cwf/` returns only the corrected line itself | PASS (deviation) | Cites by task number, not by path — see deviation D-2 |
| TC-12 | Banner narrowed, not deleted | Still covers the unmeasured bullets | Banner retained, rescoped to the `/compact`-ordering and cache-clock bullets, and now names them by content | PASS | Deleting it would have promoted two unmeasured claims |
| TC-13 | All sites corrected, out-of-repo ones evidenced | Recorded before/after | Four out-of-repo sites verified corrected; before/after recorded below | PASS (scope widened) | There were **five** sites, not four — see deviation D-4 |
| TC-14 | Retire hit the right item | TTL item gone, `:3948` intact | TTL item count 0 in `BACKLOG.md`, present in `CHANGELOG.md:11`; 240 V4 recipe intact at `:3948` | PASS | `backlog-manager validate` clean |
| TC-15 | Hash cycle in one commit | Doc + manifest same commit | `git show --stat 0da4609` lists `session-hygiene.md` and `script-hashes.json` together | PASS | Mode `0400`, at or below the recorded `0444` ceiling |

### Non-Functional Tests

- **Security (TC-8, TC-9)**: both pass. No code runs, no env var is read, no agent tool
  grant changes. The two real security properties — what the shipped file discloses, and
  what it instructs a future agent to read — are covered and clean. The changeset
  security reviewer additionally raised the doc's opening imperative and the tool-grant
  enumeration; both were fixed in phase f.
- **Reliability / durability**: PASS. The record was read with no other file open; every
  number it states is present in its own tables. It does not depend on the transcripts,
  which was the point of capturing the data before this phase.
- **Readability under partial reads**: PASS. `cwf-markdown-reader sections` resolves
  every heading, and each section title is self-describing — a reader landing on
  "The arithmetic, shown" or "This method is for a human to run, not an agent" knows what
  it holds without the surrounding file.
- **Performance**: N/A. No code path changes.

### TC-13 evidence — the out-of-repo sites

These live in the maintainer's **best-practice corpus** — the tree `best-practice-resolve`
reads at review time — which is outside this repository and outside version control. No
commit and no CwF gate can evidence them, so their state is recorded here as required.
**A clean CwF diff is explicitly not accepted as evidence for any row below.**

Paths are given relative to the corpus root, and the "before" column is summarised to the
clause that changed rather than quoted at length: this file is committed, and the point of
the evidence is which claim moved, not a transcript of someone else's document.

| Site (corpus-relative) | Before, in substance | After | Verified |
|---|---|---|---|
| `best-practice-analysis/GLOSSARY.md:49` | Expiry attributed to billing mode alone | Names both axes, cites the 4,737-record measurement, adds that 5-minute subagent writes are not evidence of an API key | `grep -c "main-loop versus subagent"` → 1 |
| `explainers/session-token-economics.md:83` | Same, in the cache-key table's "elapsed time" row | "Two axes, not one…" with both, plus the measurement | `grep` → present |
| `best-practice-analysis/context-management-implementation.md:46` | `ENABLE_PROMPT_CACHING_1H` described as if subscriptions already get an hour throughout | Distinguishes a subscription's *main loop* from its subagents, notes the variable is the one lever that might change it | `grep -c "main loop\* already gets an hour"` → 1 |
| `best-practice-analysis/context-management-design.md:89` | Same billing-mode-only claim, in the `/compact` timing paragraph | Adds the second axis and the measurement | `grep` → present |

The last row is the site the backlog item never listed. See deviation D-4.

## Test Failures

### F-1 — `prove -r t/` is RED: `t/cwf-manage-fix-security.t` TC-8

**Files=89, Tests=1424, 1 failing.** This is recorded as a failure, not a caveat. The
suite is not green and this task does not leave it green.

`t/cwf-manage-fix-security.t:358` asserts recorded `permissions` as a **floor**:

```perl
my $floor = oct($entry->{permissions});
is(file_perms($dst) & $floor, $floor, "... perms satisfy recorded floor ...");
```

Task 170 made recorded permissions an **upper bound** — `validate` flags a file only when
it is *more* permissive than recorded, and `fix-security` clamps (`actual & recorded`),
never raising a bit. So the two gates disagree, and the contradiction sits inside this one
file: lines 315–317 pin the ceiling semantics explicitly ("file left at 0400 (not raised
to recorded)", "validate passes (less permissive than ceiling is OK)") two subtests above
the floor assertion.

Four `.claude/agents/*.md` files recorded `0444` are `0400` on disk, so the `& $floor`
comparison yields `0400 != 0444`. `cwf-manage validate` reports OK on the same files.

**Not caused by this task, and not caused by the clamp that exposed it.** Those files had
drifted to `0600` and were clamped to `0400` by `fix-security` under the fix-on-sight
rule earlier in this task. `0600 & 0444 = 0400` as well, so the assertion failed before
the clamp too — the clamp changed which wrong value the files held, not the verdict. The
failing input is on-disk permission state, which git does not track (both `0400` and
`0444` are mode `100644`), so no commit in this task can affect it.

**Deliberately not "fixed".** `chmod 444` would clear the red by raising permissions to
satisfy a test — an inversion of the posture that recorded modes are a ceiling and no
sanctioned tool raises a bit.

**Already filed.** `BACKLOG.md` § "Permission model contradiction: TC-8 asserts a floor,
validate enforces a ceiling" (bugfix, High, identified in Task 245) carries this with a
fuller analysis than the one I first wrote — including the point that the environment
where the test is *green* is the unsafe one, because a umask-022 checkout gives `0644`,
which passes the floor while `CWF::Validate::Security` flags its excess `0200` as a
violation. The test rewards the configuration the security model rejects. Nothing new to
file; the only fresh datum is that it is still red, on this branch, at these counts.

### D-5 — I filed a duplicate backlog item and removed it
Before checking `BACKLOG.md`, I filed a new High-priority entry for F-1. It duplicated the
Task 245 item above with less content. Deleted via `backlog-manager delete --confirm`;
`backlog-manager validate` clean. Recorded rather than quietly reverted because the
process error is the point: the finding was real, the filing reflex was right, and the
check that would have caught it — grep the backlog first — is one command.

The duplicate did leave something behind worth keeping. Both my entry and the pre-existing
Task 245 entry recommended the same broken expression, `file_perms & ~$recorded == 0`
(see the Best-Practice Review, finding 1). The surviving entry has been corrected in
place, so the trap is gone from the item someone will actually pick up.

### Deviations from the test plan (not failures)

Four deviations from the plan as written are recorded below. Each is a case where the
plan's literal wording was superseded by a review finding acted on in phase f, not a
failing assertion.

### D-1 — TC-3 found two off-by-one figures, which were fixed
The realistic-baseline total was written as `405,429` and the saving as `71,081`.
Re-deriving independently gives `405,428.35` and `71,080.2`, i.e. `405,428` and `71,080`
— the record had rounded its components before summing them. Corrected. The percentage
(≈17.5%) is unaffected, but a document whose purpose is arithmetic that checks out should
not make a re-deriver wonder about a one-token gap.

### D-2 — TC-11 requires a path citation; the record deliberately cites by task number
TC-11 as written expects site 1 to "cite Task 240 V1 **by path**", and TC-2 expected the
record to cite `subagent-tool-selection.md` and the Task 240 exec file. Both were
superseded in phase f by review findings:
- The robustness reviewer showed path-shaped task citations break in consumer installs —
  `implementation-guide/` is the *consumer's* task tree, so the citation would miss or,
  worse, resolve against an unrelated task 250. Both citations are now "CwF Task 240".
- The misalignment reviewer showed `subagent-tool-selection.md` contains no occurrence of
  `useExactTools` or `fork`, so citing it discharged a claim onto a document that does not
  make it. That citation was removed rather than kept to satisfy the test.

Recorded as deviations rather than silently passed: the test plan predates the findings,
and the findings are right.

### D-3 — TC-5's grep set was too narrow to catch the duplication that occurred
TC-5 greps for `19,529` and the headline percentage. The number that actually got
duplicated across two shipped docs was `4,737` (Task 240's sample size), which was outside
the grep set — the improvements reviewer caught it by reading, not by the test. Fixed in
phase f, and `4,737` now appears exactly once under `.cwf/`. The lesson is that a
duplication test enumerating specific literals only tests the literals someone thought of.

### D-4 — TC-13 tests four sites; there were five
The retired backlog item enumerated four sites and instructed "fix all four together",
while criticising Task 240 for discharging the reconciliation "one site too narrowly". Its
own enumeration was short by one: `context-management-design.md:89` carried the same
billing-mode-only claim and was listed nowhere. Found by the best-practice reviewer,
corrected under the same owner decision. TC-13's evidence table above covers all four
out-of-repo sites, not the three the plan named.

The plan's own verification grep could not have caught this — it was scoped to `.cwf/`,
and this site is in the corpus. A corpus-wide grep now confirms no site retains the
billing-mode-only claim.

## Review: testing-exec

### Security Review

**State**: findings
**Report**: `<scratch>/security-review-output-testing-exec.out`

1. *The record ships unregistered in `script-hashes.json`, and the human-only fence is
   itself unprotected prose in an unregistered file.* **Upheld and actioned — D2 is
   superseded by owner decision, 2026-08-23.**

   Surfaced to the owner rather than decided unilaterally, because D2 had resolved the
   other way with stated reasoning. The owner ruled on the underlying criterion:

   > "docs that are parts of instructions (and hence they are in effect scripts) should
   > be included."

   That resolves it. The record carries an instruction — the human-only fence on reading
   the transcript tree — so it is instruction, so it is tracked. Registered as
   `fork-prompt-cache`, `permissions 0444`, `sha256 7167a6d3…`, mode `0400` on disk to
   match its siblings. `cwf-manage validate` OK.

   **This also names a criterion the repo had been applying without stating.** The
   manifest tracks 111 files, of which ~24 are not scripts: 10 `.claude/agents/*.md` and
   14 under `.cwf/docs/` (all six tracked conventions, four abstractions, a
   system-metaphor, `glossary.md`, `cwf-agent-shared-rules.md`, and one helper reference).
   Every one binds agent behaviour; `sandboxing.md`, which describes a feature and binds
   nothing, is not tracked. So the set was never "scripts" despite the filename — it is
   *files carrying authority over behaviour*, and a doc that instructs an agent is a
   script in the only sense that matters here.

   Two follow-ups this surfaced, neither actioned in this task:
   - `hash-updates.md` documents refreshing an existing entry but **not registering a new
     file**, and `cwf-manage` has no `register` command — hand-editing the manifest is
     the only path, which is how a file ends up unregistered by default rather than by
     decision.
   - The criterion above is not written down anywhere. The security reviewer's phrasing
     was right: "the registration criterion is undocumented and this file landed on the
     unprotected side."

   D2's friction objection (registration puts a hash cycle in front of the re-measurement
   the file exists to receive) is real but small: that cycle ran twice on
   `session-hygiene.md` during this task and cost one command each time.
2. *The banner's re-measure imperative is unqualified; the human-only fence is two
   sections away.* **Accepted and fixed.** The banner now says a maintainer re-measures
   and names the fence inline, so an agent meets the constraint with the instruction
   rather than after it.
3. *The exec record names a hash that exists nowhere.* **Confirmed and fixed.** The
   record cited `d618cd65…` (the intermediate state after the first edit) while the
   manifest carries `3f7b86eb…` (after the second edit, made in response to the
   improvements finding). Integrity was never at risk — `sha256sum` matches the manifest
   and both refreshes landed inside `0da4609` — but the audit trail pointed at a value in
   no manifest, no commit and no file. `f-implementation-exec.md` now records both
   refreshes and why there were two.
4. *This file commits home-directory paths and verbatim corpus excerpts while its own
   TC-8 asserts the opposite.* **Accepted and fixed while still uncommitted.** The TC-13
   table now uses corpus-relative paths and summarises the "before" clause instead of
   quoting it. The reviewer also noted `a-task-plan.md` discloses the OS username; that
   remains as recorded in phase f — my disposition, not the owner's, and stated as such.

### Best-Practice Review

**State**: findings
**Report**: `<scratch>/best-practice-review-output-testing-exec.out`

1. *Perl precedence bug in the backlog entry's recommended fix.* **Confirmed by
   execution and fixed.** `file_perms & ~$recorded == 0` parses as
   `file_perms & (~$recorded == 0)`; since `~0444` is non-zero the right operand is false
   → `0`, collapsing the whole expression to `perms & 0`. Verified by running it: it
   yields `0` for a compliant `0400` **and** for a violating `0666`, and Perl emits
   "Possible precedence problem on bitwise & operator". `perl -MO=Deparse` confirms the
   parse. A recommended fix that silently disables the assertion it repairs is worse than
   no recommendation.
   **This also exposed a duplicate on my part** — see D-5.
2. *The `1.25×` multiplier is unsourced while the ≈68% was held to a stricter standard.*
   **Accepted; resolved better than proposed.** Chasing it led to Task 240's backlog
   entry, which already documents the same 5-minute-vs-1-hour bridge *and* carries the
   whole-run denominator this task had recorded as unobtainable. The record now cites
   that reasoning and ships a ≈6.8% whole-run estimate with arithmetic.
3. *The corpus's write-multiplier divergence was left un-reconciled while its sibling TTL
   claim was chased across five sites.* **Framing accepted; scope not extended.** The
   reviewer itself judged this a backlog item rather than a testing-exec repair, and
   extending D6 to a second claim is scope the owner did not authorise. What was wrong
   was the Coverage Report presenting corpus reconciliation as closed; that is corrected
   to name the open divergence.
4. *Four of six facts are predicted by a prefix mechanism the corpus documents.*
   **Accepted and added.** The record now derives facts 2, 3, 4 and 6 from the
   fixed-order prefix and the first-differing-token rule, and says what the measurement
   adds on top: the size of the head. This is strictly stronger than presenting them as
   four independent surprises, and it explains why the ≈68% was never plausible.

## Coverage Report

- **Referential**: 100% — every path cited by a shipped file resolves; every cited
  section heading exists.
- **Arithmetical**: all percentages and sums re-derived independently from the record's
  own table by a script, not by inspection. Two discrepancies found and fixed.
  **Not 100% of the arithmetic**, and the earlier claim that it was is withdrawn: TC-3
  re-derives the sums and TC-4 audits the percentages, but neither audits the `1.25×`
  write multiplier that feeds both. A denominator-free input is not made sound by adding
  its products correctly. The multiplier is now labelled in the record as unsourced.
- **Editorial**: 100% of the owner's three stated requirements present (date stamp, build
  stamp, actionable caveat).
- **Criterion 6 (stated once)**: mechanically confirmed for `19,529`, `4,737`, and both
  headline percentages.
- **TTL correction**: 5 of 5 sites (1 in repo, 4 in corpus), each individually verified.
  This closes the **TTL** claim only. A second corpus divergence — the cache-*write*
  multiplier, where the corpus says "up to 2×" and the record uses `1.25×` — is named in
  the shipped record and is **not** reconciled. Corpus reconciliation as a whole is
  therefore open, not closed.
- **Regression**: 1423 of 1424 tests pass. The one failure (F-1) is a pre-existing gate
  contradiction unrelated to this changeset, filed rather than silenced.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned

- **Grep `BACKLOG.md` before `backlog-manager add`.** I filed a duplicate of a Task 245
  item that had a better analysis than mine. One command would have caught it.
- **A red suite must be reported red.** `prove -r t/` fails on TC-8. The available "fix"
  was `chmod 444`, which clears it by raising permissions to satisfy a test — inverting
  the posture the test protects. The friction is the feature.
- **Verify a reviewer's code claim by running it.** The Perl precedence finding was
  confirmed by executing the expression against a compliant `0400` and a violating `0666`
  — both yield `0` — not by reasoning about operator tables. It was right, and the
  evidence is reproducible.
- **A reviewer complaint about one thing can be a pointer to something better.** "The
  `1.25×` is unsourced" led to Task 240's entry, which held both the missing source *and*
  the whole-run denominator this task had given up on.
- **Reviewers get details wrong too.** One report attributed a disposition to the owner
  that was mine. The finding was still right; the attribution was not repeated.
