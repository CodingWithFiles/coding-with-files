# Task 304 report: the round limit and finding relevance

Every table comes from `analysis/data/report-tables.md` (`derive-and-replay --final
--markdown`). A figure marked † is a sum over the rows of the table it names, not a cell
of it. "Phase" means one reviewed phase of one task. Scope, eras and sources are in
`analysis/scope.md` and `analysis/inventory.md`: 299 phases, 647 rounds, 7742 findings,
tasks 251–303.x, eras E1 (251–273), E2 (274–301), E3 (302–302.5), E4 (302.6 on).

**Read this first.** Three of the measurements are weaker than the rest:
- **Escape figures failed validation twice.** The model's escape triage and blame
  disagreed with the owner on 60 % and 80 % of a fresh sample (`spotcheck.tsv`, fresh
  rows), after one codebook revision. A rule set fitted to the owner's answers (rubric
  v4) also failed: blind judges agreed 62 % on triage, 38 % on blame
  (`judged/v4-test.txt`). Every owner rating overrides the model in the tables, but the
  other ~270 escape judgements are the model's. Every figure that rests on them carries
  **[escape]**.
- **Grades almost never say `invalid`.** 2 of 528 graded findings (`outcomes.tsv` †). The owner moved 4 of 19 grades, in both directions (one `invalid`→`major`), so
  the sample shows no lean, but it is small. "Major" means "valid and worth its fix",
  which is a low bar; it is not "important" in the owner's sense below.
- **Bore-out was not blind.** The owner saw the model's call on those items.

## The four answers

### Q1. Should the round limit stay a number or become a trigger?

**Answer: keep a number, and change what decides the answer at the limit.** No trigger
in the data stops reviews on its own, because later rounds keep finding valid things.

Evidence:
- Late rounds are not mostly minor. Band 3+ (round 3 and later), major or security:
  0.83 [0.73, 0.90] (`rates.tsv`, `band 3+`). Per lens in band 3+, major runs from 0.72
  (misalignment) to 0.89 (security). The committed threshold for "round n is worth
  running" was a major rate of 0.20 (`pass2-rule.md`, C1); every band clears it.
- Trigger rules almost never fire (`replay.tsv`, over 299 phases):

  | rule | phases where it would have stopped earlier | rounds saved | findings missed | security missed |
  |---|---|---|---|---|
  | remaining findings = 0 | 19 | 5 | 8 | 1 |
  | remaining findings ≤ 2 | 47 | 47 | 147 | 23 |
  | remaining findings ≤ 4 | 68 | 85 | 304 | 40 |
  | remaining risk, any θ (modelled) | 19 | 5 | 8 (est. majors 6.8, 4.8–7.6) | 1 |
  | rework share, any level (modelled) | 13 | 1 | 0 | 0 |

- Fixed counts save rounds, at a price:

  | stop after round | phases cut | rounds saved | findings missed | security missed |
  |---|---|---|---|---|
  | 1 | 299 | 348 | 3123 | 453 |
  | 2 | 137 | 211 | 1582 | 214 |
  | 3 | 84 | 127 | 886 | 115 |
  | 4 | 41 | 86 | 518 | 64 |
  | 5 | 24 | 62 | 347 | 39 |

- **The modelled risk rule is the zero-count rule in disguise.** Each remaining finding
  adds a weight −ln(1 − p_major) of 1.11 to 4.29 (`rule-equivalence.tsv`), and the
  rule stops only when the total is below −ln θ: 0.51 at θ = 0.6, 0.22 at θ = 0.8. One
  open finding of any lens already exceeds that, so "no major left" means "nothing
  left" at every θ tested.
- Later rounds mostly review the last fix: of later-round findings with a known rework
  class, 0.73–0.90 per era hit text the previous round's fix wrote (`eras.tsv`,
  `rework_rate`); 35 hit old text the earlier rounds missed (`outcomes.tsv` †).

**Confidence**: medium on "no trigger fires"; it follows from the census and holds for
any grade threshold tested. Low on how much each cut costs in harm, because "major" is
broad (see above) and escapes are **[escape]**.

**Gaps**: 28 phases are undeterminable for the trigger rules; most phases are censored
(they stopped before the rule would). Findings missed are counts, not harm.

### Q2. The model's decisions against the owner's

**Answer: the model advised waiving too early.** Where they differed, the owner's
Re-review was usually borne out, but most of that comes from one phase.

Evidence (`bore-out.tsv`, 137 Waived or Re-review decisions †):
- A recommendation was found for 81 †; 55 are `not found` (no transcript before
  2026-08-12, or no question asked) and 1 had none. Agreement: 52 of 81 † (64 %).
- The 29 disagreements †:

  | owner | model | borne out | not borne out | undeterminable |
  |---|---|---|---|---|
  | Re-review | waive | 21 | 2 | 0 |
  | Re-review | defer / other | 0 | 0 | 2 |
  | Waived | re-review | 0 | 2 | 1 |
  | Waived | defer | 0 | 1 | 0 |

  A Re-review is borne out when its next round has a major or security finding; a
  Waive, when no escape is later charged to the phase **[escape]**.
- 16 of the 21 come from Task 302.5 `d-`, which ran 21 rounds and found majors in each.
- Over all 137: 55 borne out, 11 not, 71 undeterminable †. 22 of the undeterminable
  are agreed Waives still inside their escape window.
- 4 decisions pair with a question whose answer differs from the recorded choice
  (`judgement-status.tsv`, `chosen-vs-owner-choice-mismatch`): pairing doubts.

**Confidence**: medium for Re-review (counted from graded findings); low for Waive
**[escape]**. Since "major" is a low bar, "borne out" says another round found
something worth fixing, not that the phase was in danger.

**Gaps**: 55 `not found`; bore-out not blind; one phase dominates the disagreements.
Decisions with no owner choice (v2.1 `f-`, no limit) are not in this table; Deferred
17, Reviewed 7, Halted 1 are listed in `inventory.md` and carry no bore-out.

### Q3. Relevance of reviewer findings by risk

**Answer: few findings are wrong; the cost is in valid but low-value ones.** Minor
findings (valid but not worth their fix) are 0.01–0.33 per lens and band; the classes
the owner would leave to the agent are clear.

Evidence:
- Outcomes (`outcome-table.tsv`; 410 findings †, the decision set left out),
  non-security lenses: major applied 181, deferred 3, not applied 1; minor applied 40
  (gold-plating), deferred 2, not applied 6; 66 underivable † (no recorded response).
  Security: major 65 †, minor 6, invalid 1.
- Minor or invalid share, per lens, round 1 (`rates.tsv`, lens-band): misalignment 0.33,
  improvements 0.29, best-practice 0.18, robustness 0.04, security 0.01. Improvements
  stays at 0.27–0.29 in every band.
- Classes by value (`cost.tsv`, applied findings): lowest major rate is exit-status
  0.40, style 0.43, doc-drift 0.54, parsing 0.62, test-quality 0.64; highest is
  fail-open error handling 0.95, state logic 0.94, diagnostics 0.88.
- **Moot** (the cause could be removed; `outcomes.tsv`): 63 of 528 graded †, a third of
  them over-engineering (21 of 42 †). Test-quality is about half minor (10 of 22 †).
- Fix cost: mean fix diff per applied finding runs from 61 lines (security-integrity)
  to 600 (requirement-quality); requirement-quality and fail-open fixes draw the most
  next-round rework (14.9 and 19.0 findings). These are shared per round, so they are
  rough.

**Confidence**: medium on the ranking of classes; low on absolute rates (the
zero-invalid pattern, 21 % owner grade disagreement, owner-corrected).

**Gaps**: 57 non-security findings ungradeable, mostly because the cited text was
missing or already fixed; measurement-gap share in bands 2 and 3+ is 0.43–0.75 per lens
(`rates.tsv`, `gap`).

### Q4. How well have we done since review rounds began?

**Answer: fewer findings per round and fewer escapes per phase, for about three times the
rounds.** The escape trend is incomplete and **[escape]**.

Evidence (`eras.tsv`):

| era | phases | rounds per phase | findings per round | escapes | escapes per phase † | exposure (days) |
|---|---|---|---|---|---|---|
| E1 | 61 | 1.48 | 23.7 | 68 | 1.11 | 60 |
| E2 | 171 | 1.63 | 12.1 | 80 | 0.47 | 31 |
| E3 | 20 | 4.45 | 8.8 | 4 | 0.20 | 24, incomplete |
| E4 | 47 | 4.04 | 7.7 | 8 | 0.17 | 1, incomplete |

- **Worked**: findings per round fell by two thirds from E1 to E4, and escapes per
  phase fell with it **[escape]**, though E3 and E4 have had too little time.
- **Did not**: rounds per phase rose from about 1.5 to about 4 from E3, when every
  phase got rounds and the limit; most later-round findings are about the last fix
  (Q1).
- **Misses**: 35 old-code findings were charged to earlier rounds, 5 to 8 per lens
  across bands (`false-negatives.tsv`). Of 325 escape candidates, 213 have an
  attribution; 20 name a finding the owner overruled, 12 are unattributable and 16 name
  findings in reports the census never indexed (`judgement-status.tsv`) **[escape]**.
- A communication finding (Task 253): the owner asked to bound reviewers only; the
  agent's requirement bound every agent, and the owner's "defer to slug dir" answer to
  item 2 of 7 was taken as agreement without the breakage being shown. Blame: `b-`,
  misalignment should have caught it.

**Confidence**: high for rounds and findings (census, extractors 10/10 on four hand
checks); low for escapes.

**Gaps**: effort per phase has no data (`effort` n/a); decision placement matched 8 of
10 by hand (`handcheck.tsv`, extractor defect); Task 272's exec and testing reports are
lost.

## The owner's rule, and why the judges could not apply it

The owner's principle, for this task and for CwF: it exists to prevent bad plans and bad
code at source, and it has to earn its keep.
- Important impediments (correctness, security, outsized performance) must always be
  recorded and then fixed there and then, or backlogged.
- Lesser items (trivial performance, ambiguous maintainability) are the agent's call,
  because slowing development and creeping featurism are costs too.

Rubric v4 encodes the owner's escape answers: narrowing the goal without asking is an
escape; another task's defect is not; an important defect with a cheap in-scope fix that
was deferred is; an outsized or out-of-scope one that was backlogged or raised is not;
in a discovery task, raising it is enough. By hand it reproduced 14 of the 15 fresh
triages. Blind judges did not: 16 of 26 on triage, 8 of 21 on blame (`v4-test.txt`),
missing mostly the "old defect the task extended or made bite" calls. So the rule is
clear enough for the owner to state, but not yet clear enough for a model to apply
reliably.

## Recommendations (owner decisions)

1. **Stopping rule (FR8).** Keep the limit a number (3, as now). At the limit, stop
   unless an open finding is important by the owner's rule: correctness, security or
   outsized performance. Minor and maintainability items left open are the agent's to
   apply, backlog or drop, with no further round. **An open security finding never ends
   the review silently**: it goes to the owner, as Re-review or a backlog entry the owner
   approves.

   It inverts when:
   - owner-checked grades show the round 3+ major rate below 0.20: then a plain count of
     2 loses little;
   - a fresh owner sample shows the model cannot sort important from minor at 80 %: the
     trigger then rests on a judgement that failed the same way the escape triage did,
     and the limit should stay a plain owner question as today;
   - once escapes are validated and E3/E4 windows are full, waived phases escape no more
     than re-reviewed ones: then the extra rounds buy nothing, and the number should
     drop;
   - later rounds turn mostly to old-code misses rather than the last fix: they are then
     finding latent defects, and a higher limit pays.

2. **Calibrate the model's waive advice.** 21 of 23 waive-against-Re-review
   disagreements went the owner's way. Decide whether the model should advise Re-review
   while an important finding is open, and how to weigh one long phase (302.5 `d-`).

3. **Stop gold-plating by class.** Decide whether reviewers or the author should treat
   exit-status, style, doc-drift and test-quality findings as the agent's call by
   default, and whether an over-engineering finding should first ask "can this be
   removed?"

4. **Measurement.** Decide whether to fix the gaps that blocked this task: escape
   candidates that match a task number anywhere, Author Response verdicts kept only in
   the exec record, unindexed reports, no effort data, and the missing should-have-caught
   field.

## Grader limits

- Graders ran with the project instructions and memory loaded (`c-` D14); they were not
  context-free.
- `Explore` agents still hold Bash, so "no tools" was detected after the fact, not
  prevented. Three graders called Bash on their own packet; every judge's tool calls
  were checked and none wrote.
- The escape attribution and v4 judges were allowed to read the repository while
  judging untrusted BACKLOG and report text, so the no-tools property did not hold for
  them. The scratch checks made at the time were deny-lists with gaps (kept as run in
  `analysis/as-run/`). An allow-list audit afterwards (`analysis/scripts/audit-judge-tools`,
  `analysis/data/judge-tool-audit.tsv`) covered all 130 judge batches, and fails
  closed (an unreadable line, an empty or duplicated transcript, or a malformed batch
  line counts against it):
  - every transcript line was read; no tool other than Read, Grep, Glob, LSP, Bash and
    the hand-back, and no other content type;
  - 1026 Bash commands, of which the audit's broad write patterns flagged 133. All 133
    were read by eye, and all are reads: stderr to `/dev/null`, search patterns that
    contain words like `unlink` or `sh -c`, awk comparisons, `git -C … log`/`show`, and
    `xargs git show`.
  - `.git/config` and the hooks were last changed before the task began; the refs are
    checked at `g-`.
  - The audit cannot see writes made by a command that does not look like one, so it
    supports "no write was found", not "none was possible".
- The model graded its own past advice; the owner's blind rating is the counterweight,
  and it moved the escape figures enough that they are reported as unvalidated.
