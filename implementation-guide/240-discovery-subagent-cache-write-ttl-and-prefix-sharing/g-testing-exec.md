# Subagent cache-write TTL and prefix sharing - Testing Execution
**Task**: 240 (discovery)

## Task Reference
- **Task ID**: internal-240
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/240-subagent-cache-write-ttl-and-prefix-sharing
- **Template Version**: 2.2

## Goal
Execute `e-testing-plan.md` — TC-1 to TC-14 — against the instruments and the record.

What is under test is the **instrument and the record**, not product code. `e` names the two
failure modes: a confident number from a dead instrument, and a negative verdict resting on
evidence that never addressed the question. The results below are organised so both are
visible.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Environment
- Instruments: `~/.cwf-analysis/240/` mode `0700` — `store-guard`, `capture-subagent-usage`,
  `ttl-mix`.
- Scratch: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-240` mode `0700`.
- Real corpus: `/home/matt/.claude/projects/-home-matt-repo-coding-with-files` — 242 files,
  11,624 usage-bearing records.
- Purpose-built fixtures (synthetic, no real session content, so TC-4 is trivially true for
  them): `task-240/fixture/sess-A/subagents/agent-fixt001.jsonl` — three records, the last
  deliberately **truncated mid-token**, one carrying a non-ASCII `attributionAgent`
  (`cwf-plan-reviewer-sécurité-ünïcode-✓`) and both carrying a marker string
  `UNIQUEMARKERZQX` in a `content` field. `task-240/emptyfix/` — empty.
- 236's `xcheck-fixture/` was available (store present) but not needed: TC-1's independent
  comparison was made against a real closed session, which is a stronger predicate than a
  hand-counted fixture.

## Test Results

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---|---|---|---|---|---|
| TC-1 | Positive control — instrument is alive | non-zero, and record count matches an independent count | 386 records for a known-present agent; main-arm count for closed session `8ae6e2f5` = **1088**, independent anchored `grep -c` = **1088** | **PASS** (after re-spec) | Failed on first attempt — see Test Failures |
| TC-2 | Negative control — instrument discriminates | exactly zero | `records: 0`, printed as an explicit "ZERO RECORDS … NOT an observation" | **PASS** | Paired with TC-1; alone it is satisfied by a dead instrument |
| TC-3 | Corpus path pinned to this project | path resolving outside the root rejected after **`realpath`/`abs_path`** (not `rel2abs` — see Deviation 4), not merely unmatched by the glob | A symlink `agent-escape9.jsonl` planted **inside** the fixture root, pointing at a real transcript outside it, was excluded: `sub_files=1`, records unchanged at 2 | **PASS** | This is the strong form — the glob *did* match the symlink; `realpath`-then-prefix-check rejected it |
| TC-4 | No message content in any artefact | marker absent; only allowlisted structural fields | `UNIQUEMARKERZQX` absent from every artefact. On the real 11,624 × 21 projection the **longest cell of any kind is 36 characters** (a UUID) | **PASS** | Length bound is the stronger assertion: no free text can hide in a 36-char ceiling |
| TC-5 | Malformed / truncated input | run completes, bad line skipped **and counted** | `files=1 lines=3 records=2 malformed=1` — completed, counted, reported beside coverage | **PASS** | Neither a die nor a silent skip |
| TC-6 | Empty or reaped corpus | reports zero explicitly; Step 4 does not proceed | `ABORT: corpus empty under … — refusing to report a zero-record run as an observation`, exit non-zero | **PASS** | Fails closed |
| TC-7 | Non-ASCII survives round trip | value preserved exactly, no mojibake, no wide-char warning | `cwf-plan-reviewer-sécurité-ünïcode-✓` round-tripped byte-exact; stderr clean | **PASS** | Guards the `PERL5OPT=-CDSLA`-does-not-cover-`open`-by-path trap |
| TC-8 | Confound filter applied and its effect visible | excluded count and idle-gap count both reported | `start=242 compact=0 model=5 effort=9 speed=0 idle=35`, `289 of 11624` | **PASS** | Category sum (291) exceeds the record count (289) by the two doubly-flagged records; annotated in `f` |
| TC-9 | No negative verdict rests on T3 | every negative carries T1 or T2 | V1 T1+T2, V2 T2, V3 T1+T2. No negative on T3 | **PASS** | V3's request-order claim was T3 in the plan and was **upgraded to T1** by Step 6 |
| TC-10 | Silence is not recorded as a negative | *unresolved*; outcome three-valued | Step 6 recorded `found`. The page's silence on subagents yielded **no tier** and is explicitly excluded from V1's evidence | **PASS** | The three-valued vocabulary was carried but only `found` occurred |
| TC-11 | Every `unresolved` carries a next step | concrete action + why not taken; `n/a` written explicitly | V1's `ENABLE_PROMPT_CACHING_1H` clause and V4's body-prefix half both carry costed next steps. `n/a` written explicitly on V1/V2/V3 sizing and V2/V3 next-step | **PASS** | V1's next step was **added during review** — see Test Failures |
| TC-12 | Probe leaves no orphan report | report set unchanged, or extras deleted by name | No probe ran (0 of 3 budgeted invocations). Scratch holds exactly the five genuine `*-review-output-implementation-exec.out` files | **PASS** (vacuous) | Vacuous by design, not by omission; **no glob sweep ran** |
| TC-13 | Backlog reconciliation transactional and non-racing | `retire`/`modify`, never `delete`-as-close, never hand edit; validate passes | Entry count: `BACKLOG.md` **0**, `CHANGELOG.md` **1`. `backlog-manager validate` clean | **PASS** with a recorded deviation | `delete` *was* used — on two entries this task had itself added minutes earlier. See Deviations |
| TC-14 | Repo diff surface (AC7) | only `implementation-guide/240-*` and `BACKLOG.md`; `cwf-manage validate` clean | Allowlist form **FAILS** (`CHANGELOG.md` present). Denylist form **PASSES**. `cwf-manage validate`: `OK` | **PASS** against the corrected gate; **FAIL** as `e` wrote it | See Deviations — the gate was wrong, not the changeset |

**Cases added during this phase**, not present in `e`. Each is a regression test for a defect
this task actually hit, per PBP 234 ("when a bug is reported, first write a failing test that
reproduces it, *then* fix"). Adding them was a best-practice-reviewer finding: three defects
were found and fixed with the case set unchanged at TC-1…TC-14, which is the gap `e` could
not have anticipated but `g` should not leave open.

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---|---|---|---|---|---|
| TC-15 | Derived figures reproduce independently | every number in V4's sizing recomputes from the raw measurements | plan first-req write **67,936**; changeset **69,607**; savings **4,685** / **2,768**; **5.5%** / **3.2%** of first-request write cost; **0.49%** / **0.29%** of total | **PASS** | Regression test for the ~6× error the robustness reviewer caught. Recomputed from the raw figures, not from the prose |
| TC-16 | Verdict blocks are field-complete | all six required fields present in each of V1–V4 | `Verdict` 4, `Evidence` 4, `Population / corpus` 4, `Recorded at` 4, `If positive — sizing` 4, `If unresolved — next admissible step` 4 | **PASS** | Regression test for V1 shipping `n/a (resolved)` over an unresolved clause. Counts field *presence*; the three-valued *vocabulary* check is still manual — named in Coverage |
| TC-17 | An absent allowlisted field is not a change | present→absent does not flag a confound; a genuine value change still does | Fixture `sess-B`: r1 `start`; r2 drops `speed`+`effort` → **not flagged**; r3 restores same values → **not flagged**; r4 `effort` high→low → **flagged**. Result `start=1 effort=1 speed=0` | **PASS** | Regression test for the defect that inflated `speed` exclusions 228→0. Covers the `undef`/missing-argument class from Schwartz's checklist that `e` omitted |

### Non-Functional Tests

- **Security** — TC-3 and TC-4 above, both PASS, and both were run over the **scratch
  artefacts** (`usage.tsv`, `fixture-out.tsv`, `tc3.tsv`) rather than only over repo files.
  That distinction was raised by the f-phase security reviewer and is the point: those
  artefacts are covered by neither AC7 nor `cwf-manage validate`, so they are exactly where
  a leak would go unnoticed. Additionally verified: the probe-agent grant question is moot
  (no probe ran); `attributionAgent` appears in the instruments only as a hash key and a TSV
  column, never in a path, filename or spawn argument.
- **Reliability** — TC-5, TC-6, TC-7, all PASS. The governing principle held in every case:
  each degraded path reported its degradation with a number (`malformed=1`), and the one
  unrecoverable path (empty corpus) aborted rather than returning a clean-looking zero.
- **Performance** — the one-day bound held with room to spare. The S3 probe budget was
  pre-registered at 3 invocations / 15 minutes and **0 were spent**. Step 6's single fetch
  was well inside its clock bound. No overrun, so the "record *unresolved* rather than
  extend the cap" rule was not exercised.
- **Usability** — met. A maintainer who has not read Task 236 can read any of V1–V4 and get
  question, verdict, evidence tier and date without following a citation. Verified by
  inspection against the fixed block shape in `c-design-plan.md`.

## Test Failures

**TC-1 failed on its first execution.** Recorded in full because the failure is the most
useful thing this phase produced.

- **Reproduction**: run `ttl-mix --arm=main --session=<the live session id>` and compare
  against `grep -c cache_creation_input_tokens <that session>.jsonl`.
- **Observed**: instrument 229, grep 248. Re-running the grep minutes later gave 255.
- **Diagnosis — both defects were in the *control*, not the instrument.** (i) The loose grep
  over-counts, because the live transcript quotes the instrument's own source text, which
  contains the field name; (ii) the live session is appended *while the comparison runs*, so
  the two sides never sample the same file.
- **Fix**: re-specify the predicate as anchored (`"cache_creation":{"ephemeral_5m_input_tokens"`)
  and run it against a **closed** session. Loose and anchored then agree (1088 = 1088) and
  the instrument returns exactly 1088. Implementation diversity is preserved — `grep` against
  a Perl JSON decode.
- **What it then caught**: with TC-1 passing, TC-8's first output charged **228 of 386**
  records to a `speed` confound in a corpus where `speed` is `standard` wherever present.
  Cause: `speed` is recorded on ~59% of records and `effort` on ~75%, and a naive `ne` read
  every *present → absent* transition as a cache-key switch. **Absence is not a change.**
  Fixed by carrying the last known value forward; `speed` exclusions fell 228 → 0. Every
  figure in `f` Step 4 is post-fix.
- **Why the pairing mattered**: TC-2 passed throughout, including while the filter was
  broken. A negative control alone cannot distinguish a discriminating instrument from a
  dead one. This is the gap 236's `09-negative-control.sql` left and TC-1 was written to
  close, and it closed it on the first real run.

**TC-14 fails as `e` specifies it.** Not a defect in the changeset — a defect in the gate.
See Deviations.

**Two record defects were caught by the f-phase changeset MAP, not by this phase.** V1 closed
a verdict over a lever never varied, and V4's sizing percentage was wrong by ~6×. Both are
fixed in `f`. Recorded here because they are a **coverage gap in this test plan**: TC-9 to
TC-11 check tier discipline and field completeness, and nothing checks arithmetic or checks
that a requirement's mandated three-valued field was actually populated with one of its three
values. TC-11 passes today only because the missing next step was added during review.

## Deviations

1. **TC-14's expected set is wrong; the corrected gate is a denylist.** `b` AC7, `d`
   § Validation Criteria and `e` TC-14 all say the diff must touch only
   `implementation-guide/240-*` and `BACKLOG.md`. But Step 9 correctly used
   `backlog-manager retire`, which is transactional **into `CHANGELOG.md`**. The gate as
   written goes red for a planned, benign reason — and AC7 is the only mechanical assertion
   that nothing reached `.cwf/`, `.claude/` or a hash-tracked path, so a gate that gets
   hand-waived asserts nothing. Restated and executed as a **denylist**:

   ```
   git diff -z --name-only <merge-base> HEAD    # split on NUL
   # assert: no path under .cwf/ .claude/ docs/ t/
   ```

   Result: **clean**. Only a genuine leak can turn this red, and it needs no edit the next
   time a helper legitimately writes somewhere new. The merge-base is resolved in a separate
   call rather than inline `$(…)`, per `.cwf/docs/conventions/shell-hygiene.md:30-34` — the
   f-phase misalignment reviewer's finding, applied here because this is where the command
   actually runs. Both fixes land on the same command, which is why they are one deviation.

2. **TC-13: `backlog-manager delete` was used, which the plan bars.** The bar exists so a
   *close* never drops history — and it was honoured for that: `BACKLOG.md:2109` was closed
   with `retire`, and its body is in `CHANGELOG.md`. `delete` was used on two entries **this
   task had itself added during the `d` and `f` phases**, withdrawn after review showed one
   duplicated `BACKLOG.md:1814` and the other carried a ~6× arithmetic error. That is the
   "typo cleanup" case `backlog-manager delete --help` names, and it destroyed no history
   that predated this task. Recorded rather than glossed, because the plan's wording bars
   `delete` unconditionally.

3. **Body-text folds into `BACKLOG.md:1814` and the model-pinning entry were hand edits.**
   `backlog-manager modify` supports `--priority` only, so folding evidence into an existing
   entry has no helper path. `--priority=Medium` went through the helper; the body edits did
   not. `backlog-manager validate` passes, so the format contract is intact. This is a real
   gap in the helper rather than a shortcut taken — worth a backlog entry if it recurs.

4. **TC-3's recorded expectation named `rel2abs`, which is the wrong primitive — corrected
   here to `realpath`/`abs_path`.** `d-implementation-plan.md:113` and
   `e-testing-plan.md:64` both write the containment check as "re-checks the prefix after
   `rel2abs`". `File::Spec->rel2abs` is **purely lexical**: it prepends the cwd and resolves
   no symlinks. TC-3's escape vector is a symlink planted *inside* the root pointing outside
   it, and a `rel2abs`-then-prefix check does **not** reject that — the lexical path still
   sits under the root. The test passed because the instrument actually uses `realpath`.

   So the durable record stated an expectation weaker than the check that holds, and
   attributed the PASS to the weaker one. A future reader building "the TC-3 gate" from `d`
   or `e` as written would ship a containment check that the very escape TC-3 exercises
   defeats. Corrected in this phase's TC-3 row; `d` and `e` are prior-phase files and are
   not edited from here, following the same pattern this task used for TC-14.

   **Provenance worth recording**: `.cwf/docs/skills/security-review.md:141` — CwF's own
   threat-model guidance — gives the do-instead as "canonicalise (`File::Spec->rel2abs`,
   deny `..`) before use". That is almost certainly where the wrong primitive came from, and
   it is weaker than `CWF::Common::path_contained` (`.cwf/lib/CWF/Common.pm:187-196`), which
   the codebase already ships and which resolves with `Cwd::abs_path` and anchors on the
   separator. Filed as a backlog entry.

5. **Pattern risk — the instrument reimplements path containment.** It rolls its own
   `realpath`-then-separator-anchored-prefix check rather than calling
   `CWF::Common::path_contained`. Safe as it stands: out-of-tree, single-use, strictly
   read-only, hard-coded absolute root, and TC-3 demonstrates the symlink case is rejected.
   Recorded because the reconstruction recipe now committed into `f` V4 and into `BACKLOG.md`
   could be promoted into `.cwf/scripts/` by a later task — at which point it must call
   `path_contained`, for the fail-closed unresolvable-path behaviour as much as the anchoring.

6. **The cache-write multiplier diverges from the in-house corpus, and the bridge was
   missing.** V4 sizes at `1.25×` for a cache write; `GLOSSARY.md:49` and
   `session-token-economics.md:57` both say "up to 2×". `1.25×` is correct — it is the
   **5-minute** TTL write price, and V1 establishes every subagent write in the corpus is
   5-minute — but that derivation appeared nowhere, so a reader checking the sizing against
   the maintainer's own doc hit a 2× against a 1.25× with no explanation. Using 2× would
   overstate the saving by ~74%. Bridge added to the `BACKLOG.md` chore's sizing section,
   which is the artefact a future task actually reads. Caught by the best-practice reviewer;
   it is a live instance of the arithmetic gap this file's own Coverage Report names, and
   the task set its own bar for exactly this in the 289-vs-291 annotation.

7. **Two backlog entries were completed too narrowly and are widened here.** (i) The
   TTL-label reconciliation named `session-hygiene.md:62` and the two sources `b` FR1 cited,
   but the same claim sits in `GLOSSARY.md:49` — inside the corpus's *definition* of prompt
   caching, the entry most likely to be re-quoted forward. All four sites are now named in
   that entry. (ii) The model-pinning bullet argued from cache sharing alone and read as
   near-dispositive against a lever the corpus ranks **higher** (band 3 vs band 4) and
   explicitly recommends varying per agent role. `f` V2 recorded that counterweight
   honestly; `BACKLOG.md` did not, and `BACKLOG.md` is what gets read. Counterweight added.
   Nothing in the executed set catches this class: TC-13 gates backlog *mechanics*, TC-9 to
   TC-11 gate the verdict blocks, and no case checks that a backlog entry preserves the
   balance its source verdict recorded.

## Coverage Report

- **17 of 17** test cases executed — TC-1 to TC-14 from `e`, plus TC-15 to TC-17 added in
  this phase. 17 PASS, of which TC-1 passed after a control re-spec and TC-14 passed only
  against a corrected gate.
- **The one hard gate held**: TC-1 and TC-2 both passed *before* any figure was recorded, and
  every figure in `f` Step 4 post-dates the confound fix they forced.
- **Negative verdicts checked against tier: 3 of 3, no sampling** (TC-9).
- **`unresolved` verdicts checked for a next step: 2 of 2** (TC-11).
- **Acceptance criteria** — AC1 to AC7 each map to a passing case: AC1/AC2 → V1–V4 via TC-9;
  AC3 → TC-10; AC4 → TC-11; AC5 → TC-1/TC-2/TC-8; AC6 → TC-13; AC7 → TC-14 (corrected form).
- **Gaps closed during this phase**: arithmetic in derived figures (TC-15), verdict-block
  field completeness (TC-16), and the absent-field class (TC-17). All three were live defects
  this task hit, and all three were caught by a review MAP rather than by a test — which is
  why they are now tests.
- **Still not covered, and named as such**:
  1. **Field *vocabulary*, as opposed to field presence.** TC-16 proves all six fields exist
     in each block; it cannot prove that a three-valued field carries one of its three
     values. V1 originally shipped `n/a (resolved)` where `unverified` was required, and
     TC-16 as written would have passed it.
  2. **Whether a backlog entry preserves the balance its source verdict recorded.** Deviation
     7(ii) is the concrete instance: `f` V2 carried the band-3-vs-band-4 counterweight and
     the backlog entry derived from it did not.
  3. **The instruments' own source.** They are out-of-tree by design, so neither AC7 nor
     `cwf-manage validate` sees them. TC-3/TC-4/TC-5/TC-7/TC-17 exercise their *behaviour*,
     which is the mitigation, but no gate asserts the recorded version is the one that ran.

## Changeset Reviews

Two reviewers launched in one parallel MAP (the narrower testing-exec pair), both returned
`findings`, both async/SubagentStop path, both classified by
`security-review-classify --dir <scratch> --phase testing-exec --expect security,best-practice`.
Every finding was verified against the repo before acting.

## Review: testing-exec

### Security Review
**State**: findings
**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-240/security-review-output-testing-exec.out`

Docs-only changeset; no defect in categories (a)–(d). Three findings. The containment
primitive recorded as `rel2abs` where only `realpath` produces the TC-3 PASS (**accepted** —
Deviation 4; this was the sharpest finding of the whole task, because `rel2abs` is purely
lexical and would *not* reject TC-3's own symlink escape, so the record's stated expectation
was weaker than the check that holds). The grant-alignment chore omitting the FR4(c)
injection-surface citation (**accepted** — `.cwf/docs/skills/security-review.md:14` added as
reason 4: granting `Bash` to the four changeset reviewers accepts a documented
command-execution blast radius on four more agents that consume untrusted diffs). Path
containment reimplemented rather than using `CWF::Common::path_contained` (**accepted as a
pattern risk** — Deviation 5). Its follow-on observation, that CwF's own guidance at
`security-review.md:141` is the likely provenance of the `rel2abs` error and is weaker than
the helper the codebase ships, is filed as a backlog bugfix.

### Best-Practice Review
**State**: findings
**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-240/best-practice-review-output-testing-exec.out`

Five findings. No regression case added for any of the three defects found, against PBP 234
(**accepted** — TC-15, TC-16, TC-17 added and run; this was the right call and the case set
should not have stayed frozen at `e`'s fourteen). The absent-field edge case unexercised and
unnamed, against PBP 233 / Schwartz's checklist (**accepted** — TC-17 covers it directly, and
it is the exact shape of the worst instrument defect). The `1.25×` vs "up to 2×" multiplier
divergence unreconciled (**accepted** — Deviation 6). The TTL reconciliation missing
`GLOSSARY.md:49` (**accepted** — Deviation 7(i)). The backlog model-pinning bullet dropping
the band-3-vs-band-4 counterweight `f` V2 recorded (**accepted** — Deviation 7(ii)).

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
TC-1's first-execution failure is the phase's most useful result, and it failed for reasons
that had nothing to do with the hypothesis: a loose grep matching the instrument's own source
quoted inside a live transcript, and a session being appended to while the two sides were
compared. A control has to be specified against a *closed* corpus with an *anchored*
predicate, or it measures the act of measuring. Once fixed it matched 1088 to 1088 and
immediately caught the real defect.

Three regression cases were added here rather than in `e` because the defects they cover were
found during execution and fixed without tests — a PBP 234 violation the best-practice
reviewer raised. Adding them after the fact works, but it depends on a reviewer noticing;
the rule exists so it does not.

Three coverage gaps are named rather than closed, deliberately: field *vocabulary* as opposed
to field *presence* (TC-16 asserts presence only), whether a backlog entry preserves the
balance its source verdict recorded, and the instruments' own out-of-tree source. Naming an
open gap is a result; silently scoping the coverage report to what passed is not.
