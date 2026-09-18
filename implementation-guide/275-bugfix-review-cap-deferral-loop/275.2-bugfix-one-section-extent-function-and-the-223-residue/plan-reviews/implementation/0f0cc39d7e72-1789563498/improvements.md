<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 275.2
     Plan revision: 0f0cc39d7e72055ac33b7b3587deb4d7a01b086e   Run key: 0f0cc39d7e72-1789563498
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->


- 1, the anchor sha duplicates a record already in the block and contradicts the pattern:
  **applied — this is the round's best answer.** Security and robustness both found the same
  contradiction and both proposed *adding* the field; you showed it should be *deleted*, because
  `# anchor` (`:1340-1342`) is already unconditional, already inside the bounded scan, and
  already carries a 12-char prefix, while `review-report-preserve:227-233` already validates
  `$marker->{rev}`. Zero producer change, one fewer field in a grammar mirrored into three doc
  sites. The 12-vs-40 trade-off is taken as you argued it: the full-sha reason at `:1414-1415`
  is about a machine-consumed `--window` token, not a self-consistency check between two
  records the same helper wrote seconds apart.
- 2, S0 spends an exec step measuring an undocumented harness surface: **escalated as OD-D with
  a recommendation to take the "does not surface" branch now.** Verified `glossary.md:490-493`
  records "parsing the session transcript depends on an undocumented file format" as a
  **rejected** alternative, and the hook header `:74` requires exit 0. Not applied unilaterally
  because it amends `b-` AC8 — which is exactly the handling you asked for. S0 is retained and
  marked conditional so the plan is executable either way, and it gains the third
  "inconclusive ⇒ take the fail-closed branch" exit robustness asked for.
- 3, correcting the count re-arms the defect: **applied** — the count is **deleted** in all
  three prose sites rather than updated, with the producer's legend as the single enumeration
  home and the `security-review.md` example block kept and extended. This was the sharpest
  framing of the round: changing "three" to "seven" sets up the identical failure for the next
  record.
- 4, tier 3's production path is unnamed: **applied by collapsing to two destinations.** Your
  question and misalignment's finding that `scratch_parent` is filesystem-free resolved
  together — the middle tier could never fire in its own case, so removing it removes the
  unnamed-path question too.
- Your follow-on for S6 (a clause at `security-review.md:429` so an agent copying `--window`
  cannot pick the cap record) is **applied**.

# Author Response

## What I read

Plan file whole. Prior plan files: `a-task-plan.md` — **not read** (the three earlier letters were all declared written; I read `b-` and `c-` whole and judged `a-` unnecessary, since every finding below turns on source, `b-` or `c-`; disclosed so the omission is not read as coverage). `b-requirements-plan.md` and `c-design-plan.md` read whole. Prior round on this file (`2aab2da0f5a1-1789551895`, the pre-split combined plan) and my design-round report (`e3c4553c6213-1789562855`) read whole — both bodies are lost to the capture defect and carry only dispositions; marker on the latter names **improvements**, so the lens matches. Worktree change record read (head only: it is the whole pre-split→post-split rewrite, which is context, not the subject). Source checked directly: `security-review-changeset:1295-1433`, `:505-544`, `review-report-preserve:330-357` and its marker handling at `:217-239`, `subagentstop-changeset-review-capture:1-140` plus its `append_diagnostic` call sites, `CWF::Common` scratch helpers, `security-review.md:286-317`, `glossary.md:344-354`, `:484-493`.

Premise first: the new record type earns itself, and I checked the two smaller alternatives before saying so. Reading the **existing** `# breach …` record's presence needs no producer change at all, but it is defeated by `:1419` — `$breach` is populated only `if defined $phase_letter`, so absence is not evidence, which is this task's own defect one value over. Extending `# anchor` or `# window` instead of adding a record mutates a grammar other readers may hold and saves none of the doc churn. So S1 stands. Four reductions inside it:

## 1. The cap record's anchor sha duplicates a record already in the block — and contradicts the pattern S2 is told to use

**Where**: S1 bullet 4 ("Carry the anchor sha in the record … for S2's staleness comparison") against S2 bullet 3 ("the literal pattern from `c-` D3"). D3's literal pattern is `qr{\A\# cap production (\d+) cap (\d+) breach (?:(yes)|no)\z}a` — it has **no sha field**. As written, S1's producer emits a line S2's pattern cannot match, on every run, which is precisely the failure mode D3 exists to prevent. The restatement is what produced the divergence: the plan says it "does not re-argue" `c-`, then re-states D1/D3 in full in S1/S2 and drifts from them.

**The reduction, not just the reconciliation**: the sha is unnecessary. `# anchor %s step %d …` (`security-review-changeset:1340`) is emitted **unconditionally** — D1 already leans on that, citing it as the precedent for the new record — and it sits inside the same bounded scan S2 already performs. The round's own identity is likewise already in hand: `review-report-preserve` validates `$marker->{rev}` (a full 40-hex) at `:227-233` before forming the run key. So staleness is `substr($marker->{rev},0,12)` against the `# anchor` record's scrubbed 12-char prefix — zero producer change for the sha, one fewer field in a grammar that must be mirrored into three doc sites, and a shorter regex.

**Trade-off**: two records read instead of one, and a 12-char prefix rather than the full sha that `# breach` carries for the stated reason "a prefix is not an identity" (`:1414-1415`). That reason is about a machine-consumed `--window=` token; this is a self-consistency check between two records the same helper wrote seconds apart, where a 12-hex collision is not a failure mode anyone can construct. If the author wants the full sha anyway, the argument has to be made explicitly and D3's pattern amended to match — the current file has it both ways.

**Do**: drop the sha from the cap record; add to S2 "compare `# anchor`'s prefix against `substr($marker->{rev},0,12)`"; leave D3's pattern as the single spelling and stop re-transcribing it in `d-`.

## 2. S0 is a whole exec step spent measuring a fact the plan cannot keep true

**Where**: § "One design instruction this phase could not carry out as written", S0, the last bullet of S3, § Validation, and `b-` AC8.

S0's method is: build a temp repo with no `.cwf/`, make the scratch parent and `$SCRATCH_BASE` unusable, fire a **real** `SubagentStop`, then look for a line **in the session transcript**. That is a bespoke manual measurement no test can pin, about an undocumented harness surface — and this repo has already ruled on depending on that surface: `glossary.md:491` records the session-transcript route as "rejected on their merits … depends on an undocumented file format". A result recorded in `c-` D5 therefore looks durable and is not: it is true of one Claude Code build.

Two further pointers in the same direction, both in-repo: the hook's own header invariant is "Must always exit 0 — a non-zero exit surfaces an error to the user" (`:74`), and no CwF hook uses `STDERR` as a channel — `pretooluse-planning-write-guard:103,115` deliberately *contains* it. I did not measure exit-0 stderr visibility myself and I am not asserting it; that is the point — nobody can hold that fact true over time.

**The smaller plan**: take D5's "does not surface" branch now. S0 goes, S3's conditional bullet goes, `NFR2`'s "names the destinations it tried" clause goes, and D5 reduces to the residual-loss acceptance it already contains. That is one exec step, one AC and one branch deleted.

**Trade-off**: if stderr does surface, we forgo a cheap signal. Its value is bounded by the case that triggers it — every destination unavailable, which requires `$SCRATCH_BASE` itself to be unusable, and in that state `scratch_dir` has already failed, so no capture happened and the parent already reads `capture-absent`. The signal would tell the operator *why* a failure they can already see happened. Against that: a measurement whose recorded outcome silently rots is worse than a recorded accepted loss, because the next reader trusts it.

**This crosses a requirement, so it is a decision, not a silent cut**: `b-` AC8 obliges the measurement "whichever way it falls". Surface it to the owner as an amendment to AC8/NFR2/D5 with the reason recorded at D5 — do not just delete S0.

## 3. Correcting the record-type **count** re-arms the defect the plan is fixing

**Where**: S6 (`security-review.md:289-313` "count **and** example block"; `glossary.md:344-351`) and S1's "`:1282`'s record-type count corrected".

Three prose sites carry a number: `security-review-changeset:1282` ("ONE block, three record types"), `security-review.md:292` ("three record types"), `glossary.md:347` ("three typed record types"). All three are **already wrong** — `window`, `dropped-rule` and `breach` shipped without them being updated, which the plan itself notes. Changing "three" to the new figure in three places sets up the identical failure for the next record.

**Do**: delete the count in all three rather than correcting it, and keep one enumeration home — the producer's legend at `:1326-1332`, which is code-adjacent and which `:1333` already sends readers to. The `security-review.md` example block stays and **must** gain the new record: it is where a reader learns the grammar.

**Trade-off**: `glossary.md` is the alignment set's terminology source with no applicability condition, so a reader who follows terminology only would lose the enumeration there. If the author wants it self-contained, keep the enumeration in the glossary — but still without a number, and name it the definitional home so the legend can point at it instead of the reverse. Either choice is one home; the current plan pays for four and keeps a counter in three.

## 4. Tier 3's production path is unnamed

**Where**: S3 destination 3 and its guard, plus "the tier-3 line carries the firing repo root".

Tier 3 is reachable in principle — the diagnostics at `:187`–`:209` fire before any root resolution — but the hook fires only on a CwF reviewer's `SubagentStop`, which requires a project with the hook registered, and `find_git_root` failing there is not a case the plan names. Tier 2 covers the defect actually being fixed (a git repo without `.cwf/`) and the t/ throwaway-repo case. If no production path exists, tier 3's only caller is the test suite, and the three-line base guard, the repo-root-in-the-line requirement and one test case can all fold into D5's already-accepted residual.

**Trade-off** (and it is why I am not asking for the cut outright): with no git root `scratch_dir` returns `not_a_repo`, so the capture is skipped and the one diagnostic worth having is the one explaining that — exactly when the operator has least to go on. Three lines is a cheap insurance premium.

**Do**: name the production path in S3, in one clause. If none can be named, say so and cut the tier; "cheap and might help" is the reasoning that accreted the parts this lens exists to find.

## Not raised

D1's two integers (kept-and-justified, my own last-round finding 7), D2's `# breach` cross-check (one line, guards hand-edited artefacts), the `unknown (<reason>)` tokens, the staleness check as a concept, and the three ordering constraints — all earn their cost as argued. The `S4 before S5` and `S1 before S2` constraints are correctness statements, not padding.

```cwf-review
state: findings
summary: the new cap record carries an anchor sha the block already emits unconditionally and which the pattern it must match has no field for; a whole exec step is spent manually measuring an undocumented harness surface to decide a signal that can be dropped now; and re-counting the record types in three prose sites re-arms the stale-count defect being fixed
```