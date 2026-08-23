# Document fork prompt-cache measurements - Implementation Execution
**Task**: 250 (chore)

## Task Reference
- **Task ID**: internal-250
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/250-document-fork-prompt-cache-measurements
- **Template Version**: 2.1

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–5 as planned, plus the D6 fold-in at Step 3. See `d-implementation-plan.md`
for the plan text; results below.

## Actual Results

### Step 0 (re-verification): the source table was checked against the transcripts

- **Planned**: Step 0 captured the nine-fork table into `d-implementation-plan.md`
  because it existed only in session context. Exec was to write the record from it.
- **Actual**: the transcripts turned out to be **still on disk**, so the table was
  verified rather than trusted. Every one of the nine first-request values in the plan's
  table was located at its exact recorded value in the fork subagent transcripts
  (`grep -rlE '"ephemeral_5m_input_tokens":(67802|67878|67867|48232|50490|48342)'`
  matched seven fork transcripts under this session's `subagents/` directory). The
  table is confirmed measurement, not a session-memory artefact.
- **Deviations**: none in outcome; the verification is additional work the plan
  permitted but did not require.

### Step 0b: two findings that changed what shipped

**1. Records sharing a `requestId` are one request logged twice.** Dumping the ordered
usage sequence per transcript showed duplicate-looking adjacent records; pulling
`requestId` proved they carry the *same* id. Any naive sum over usage records roughly
doubles every figure. This is now stated in the record's `## Method` section, because a
re-measurer who misses it gets consistent, plausible, wrong numbers.

**2. The whole-run figure could not be re-derived *from this task's transcripts*.** The
plan's
acceptance rule (Step 0c) allowed a whole-run percentage only if exec re-derived it with
arithmetic shown, and required the record to say so plainly otherwise. It could not be
re-derived: each probe fork issued **exactly one request of its own**, so for these
probes the first request *is* the whole run, and the transcripts contain no multi-turn
fork to generalise from. The earlier ≈1.5% figure is therefore **not** in the record,
and at this point the record said explicitly that no whole-run figure was derived and why.
**Superseded during testing-exec**: a reviewer finding sent me back to Task 240's backlog
entry, which records the missing denominator (a 5-agent MAP's total cache write across all
turns, ≈831,000 tokens). The record now ships ≈6.8% with the arithmetic shown, explicitly
labelled an estimate that mixes a single-turn probe's saving with a multi-turn MAP's write
volume. The ≈1.5% figure is still nowhere, because it still does not reproduce. The
one-request-per-fork observation does strengthen fact 6 — a longer-running fork's own
context diverges while the shared head stays fixed at 19,529, so the ratio decays — and
the record states that as reasoning, without a number attached.

**3. A Step 0b claim was refuted and corrected before it shipped.** The plan recorded
"zero crossover in either direction" on the TTL split. A corpus-wide recount found the
subagent side absolute (**0** of 14,772 non-zero cache writes used the 1-hour TTL) but
the main-loop side **not** absolute: 22,210 records with a 1-hour write against **72**
with a 5-minute one, i.e. 99.7%, not 100%. The record reports both sides as measured and
flags the asymmetry rather than repeating the plan's stronger claim. Task 240's own
100.0% figure is left attributed to Task 240 and its corpus, which is what it measured.

**4. Two configuration fields were checked rather than assumed.** Effort level is
recorded in the transcripts as `medium` (563 records, no other value) and is stated.
Fast mode writes **no** field at all, so the record names it as unverified instead of
filling it in. Both are part of the cache key, so a guess would have defeated the
record's own re-measurement instruction.

### Step 1: Write the record at `.cwf/docs/fork-prompt-cache.md`
- **Planned**: new file at `.cwf/docs/fork-prompt-cache.md` (D1) with the nine sections
  named in the plan.
- **Actual**: written, 205 lines, mode `600` as expected (matching
  `.cwf/docs/sandboxing.md`; no chmod needed — the default umask produces it). All
  planned sections present: opening build check, `## What this file is`,
  `## Observation window`, `## Method` (with the human-only fence and the no-echo
  constraint), `## What was measured`, `## What it means`, `## How this compares to
  Task 240`, `## Why CwF's reviewers are not forks`, `## Limitations`.
- **Deviations**: the `## Method` section gained the `requestId` deduplication warning
  (Step 0b finding 1) and the arithmetic section gained an explicit statement that no
  whole-run figure was derived (Step 0b finding 2). Both are additions the plan's own
  acceptance rule required once those findings emerged.

### Step 2: Cross-reference the fan-out rule
- **Planned**: one sentence in `.cwf/docs/skills/plan-review.md` after the column table
  (ending line 106), before `**Core prompt template**`, carrying no percentage.
- **Actual**: inserted exactly there. `git diff --word-diff` shows one added sentence and
  nothing else — the line-98 instruction, the table, and every template are untouched.
  No percentage in the sentence, as required.
- **Deviations**: none.

### Step 3: Correct the TTL claim at all four sites (D6)
- **Planned**: rewrite site 1 to name both axes and cite Task 240 V1; narrow rather than
  delete the `Vendor-stated and unverified` banner; apply the same correction at sites
  2–4 outside the repo; run the full hash cycle for site 1; retire `BACKLOG.md:3960`;
  confirm `:3948` survived.
- **Actual**: all done.
  - **Site 1** (`.cwf/docs/conventions/session-hygiene.md`): the TTL bullet now leads
    with "two axes, not one", gives both, cites Task 240 V1 by path with its 4,737
    records / 232 runs, states the inference the old wording invited and why it is
    wrong, and carries forward the unverified `ENABLE_PROMPT_CACHING_1H` clause.
  - **Site 1 banner**: **narrowed, not deleted.** It now scopes itself to the two
    bullets that remain vendor-stated (`/compact` timing, the cache clock reset) and
    says the third has been measured. Deleting it would have silently promoted two
    unmeasured claims to measured.
  - **Hash cycle**: pre-refresh verification first — recorded `sha256 d29da13e…` matched
    the on-disk file exactly, confirming it sat at its recorded baseline and the
    intervening commits since the last hash-set commit (`3d7e403`) changed nothing in
    it. Then `chmod u+w` (0400 → 0600), edit, `chmod 0400` (at or below the recorded
    `0444` ceiling), `sha256sum`, manifest updated **in the same commit**,
    `cwf-manage validate` → OK. This is a refresh of a file this task deliberately edits,
    not the smoothing of a violation.
  - **Two refreshes occurred, not one.** The first edit (the TTL rewrite) produced
    `d618cd65ddb6623fc448160693c381f14921de977d19290d39a9f056c93a7ebf`. Acting on the
    improvements reviewer's duplication finding then required a **second** edit to the
    same file, giving the value that actually shipped:
    `3f7b86ebf4fe7185b4064f8c81ec34c1b7c968d3ac65b47310cc0929991aab5e`. Both refreshes
    landed inside commit `0da4609`, so only the final hash was ever committed and no
    intermediate state was published. Recorded explicitly because this file is the audit
    trail for why a recorded hash moved: an earlier draft of this record named only the
    intermediate value, which appears in no manifest, no commit and no file, and would
    have left a future auditor reconciling against a hash that never existed anywhere.
  - **Sites 2–4** (outside the repo, in the best-practice corpus): all three corrected
    with the same two-axis framing. **A fifth site was found during review** —
    `context-management-design.md:89` — and corrected too; see the Best-Practice Review
    section. Before/after state for all four out-of-repo sites is **still to be recorded**
    in `g-testing-exec.md` per TC-13, which is the next phase; these edits are outside
    version control, so that record is the only evidence they will have.
  - **Backlog retire**: `backlog-manager retire --exact-title=… --task=250 --note=…`.
    Entry gone from `BACKLOG.md` (grep count 0), present in `CHANGELOG.md:11` under Task
    250's `Retired Backlog Items`. `backlog-manager validate` clean.
  - **Neighbour check**: `BACKLOG.md:3948` — Task 240 V4's open half with its own
    reconstruction recipe — still present and intact at exactly that line.
- **Deviations**: none.

### Step 4: Fit and hygiene
- **Planned**: British spelling, "CwF" in prose, no verbatim corpus material, every
  number traceable, mode `600`.
- **Actual**: all held. **No corpus material ships**: the record carries token counts,
  build and model identifiers only — no transcript excerpts, session IDs, agent ids,
  project names, corpus paths, or prompt text. Every percentage in the record has its
  arithmetic shown inline. Mode is `600`.
- **Deviations**: none. Note the extraction scripts written to scratch emit only numeric
  counters and agent-id basenames, and none of that reached the shipped file.

### Step 5: Validation
All checks from the plan ran clean:
- `git status --untracked-files=all` — the new record present, nothing stray.
- `grep -rn "API-key auth\|on an API key" .cwf/` — one hit, which is the corrected site-1
  line itself, and it explicitly names both axes. No in-repo copy states the TTL is
  determined by billing mode alone.
- `BACKLOG.md:3948` present and intact after the retire.
- `test -f .cwf/docs/fork-prompt-cache.md` — the path `plan-review.md` now cites resolves.
- `grep -rn "19,529" --include=*.md .cwf/` — the record and nothing else (criterion 6).
- `git diff --word-diff .cwf/docs/skills/plan-review.md` — exactly one added sentence.
- `.cwf/scripts/cwf-manage validate` — OK. Note per D2 this covers the site-1 half of the
  changeset only; the new record is deliberately outside the allowlist and `validate`
  cannot see it either way.

## Step 6: Changeset reviews (five reviewers, parallel MAP)

All five launched in one message. Prep: `security-review-changeset` exit 0, 942 lines
(322 production), 12 files, anchor `3d7e403`; `best-practice-resolve` 5 matched entries;
`alignment-resolve` 12 entries. Classifier run with
`--expect security,best-practice,improvements,robustness,misalignment`.

**Every reviewer returned `findings`, and the findings were good.** Ten were acted on.
Each factual claim was verified against disk before acting; none was taken on trust.

### Security Review
**State**: findings
**Report**: `<scratch>/security-review-output-implementation-exec.out`

1. *Bare command imperative in a doc read by agents, and an understated tool grant.*
   **Both accepted and fixed.** The tool-enumeration error was real and verifiable from
   the agent definitions: five of the ten reviewers hold `Bash`, so "a CwF reviewer agent
   holding `Read, Grep, Glob`" was wrong. The sentence now rests on the half that is
   accurate — no reviewer holds `WebFetch`/`WebSearch` — and points at the corrected
   `useExactTools` bullet. The opening banner is reworded as a condition for a
   maintainer, with an explicit note that CwF docs are data to an agent, not commands.
2. *Home-directory paths in committed content.* **Accepted, deliberately not actioned.**
   The shipped `.cwf/` surface is clean — the reviewer confirmed this by grep — which is
   the surface that matters. The two occurrences are in `a-task-plan.md` (a committed wf
   artefact; editing it means re-running phase a for a wording change) and in
   `CHANGELOG.md` (verbatim retire text the reviewer itself says to leave alone).
   Recorded here rather than fixed.

### Best-Practice Review
**State**: findings
**Report**: `<scratch>/best-practice-review-output-implementation-exec.out`

1. *A **fifth** corpus site still carried the billing-mode-only claim.* **Confirmed and
   fixed** — `context-management-design.md:89`. This is the sharpest finding of the run:
   the retired backlog item enumerated **four** sites and instructed "fix all four
   together" while criticising Task 240 for discharging the reconciliation "one site too
   narrowly" — and its own enumeration was short by one. Step 5's verification grep was
   scoped to `.cwf/` and could not have caught a corpus site by construction; a
   corpus-wide grep now confirms all five.
2. *`1.25×` write multiplier contradicts the corpus's "up to 2×".* **Accepted and
   fixed.** `1.25×` is the 5-minute-TTL rate and `2×` the 1-hour rate — so the
   reconciliation *is* fact 1, and stating it strengthens the record rather than
   patching it. Now stated inline in the arithmetic section.
3. *One entry point, on the wrong side of the fan-out.* **Accepted and fixed** — see the
   misalignment section.

### Improvements Review
**State**: findings
**Report**: `<scratch>/improvements-review-output-implementation-exec.out`

1. *Task 240's TTL figures duplicated across two shipped docs.* **Accepted and fixed.**
   `session-hygiene.md` now carries the **rule** and cites
   `.cwf/docs/fork-prompt-cache.md` § "What it means" for the evidence. `4,737` now
   appears exactly once under `.cwf/`. The reviewer's diagnosis of *why* this passed is
   correct and worth keeping: Step 5's grep covered `19,529` but never `4,737`, so the
   one number that actually got duplicated was outside the test.
2. *`## Limitations` mostly restates.* **Partly accepted.** Trimmed: the three bullets
   that repeated content verbatim are compressed into one that names the qualifications
   to carry when quoting. The section stays — a standalone caveat is what the task was
   asked for — but it is no longer a third copy.
3. *The `useExactTools` deferral points at files that do not carry the claim.*
   **Confirmed and fixed** — see misalignment finding 2.
4. *Cross-reference attached to the wrong fan-out.* **Confirmed and fixed** — see
   misalignment finding 1.

### Robustness Review
**State**: findings
**Report**: `<scratch>/robustness-review-output-implementation-exec.out`

1. *The ≈68% baseline has no source and no denominator.* **Accepted and fixed** — a fair
   hit on this file's own standard, which demands denominators of everyone else. The
   ≈68% is now explicitly marked as unsourced and denominator-free, and fact 5 no longer
   claims a "threefold" multiple, because computing a multiple against an unknown
   denominator is the exact error the file warns about.
2. *The unforked baseline assumes zero sibling sharing, which this file measures as
   false.* **Accepted and fixed**, and this is the most consequential correction of the
   review. Crediting today's typed reviewers with the 4,074 tokens they already share
   gives `323,039 × 1.25 + 16,296 × 0.1 = 405,429`, so the saving is **≈17.5%**, not
   ≈21.2%. The error ran in the direction that flatters forking — the direction
   `a-task-plan.md` explicitly barred. Both baselines are now shown, and the record says
   which to quote.
3. *Path-shaped task citations break in consumer installs.* **Confirmed and fixed.**
   `implementation-guide/` is the *consumer's* task tree, so both citations would miss
   or resolve against an unrelated task 240. Both are now "CwF Task 240", matching every
   other shipped doc, with a note in the record explaining the convention.
4. *Past-tense claim of evidence that lives in an unfilled stub.* **Accepted**; the
   forward reference to `g-testing-exec.md` is honest only once that phase runs, which
   is next. Reworded below to say the edits are made and the evidence is pending.
5. *Positional bullet references in the narrowed banner.* **Accepted and fixed** — ironic
   in the one file about not smoothing stale claims. The banner now names its bullets by
   content, so reordering cannot silently re-point them.
6. *Advisory — the binary build gate.* **Accepted and fixed.** The reviewer is right that
   a gate reading "unverified" on the day it ships trains readers to ignore it. Now
   graded: patch difference means note it, minor/major means re-measure.

### Misalignment Review
**State**: findings
**Report**: `<scratch>/misalignment-review-output-implementation-exec.out`

1. *The `useExactTools` argument is false for the plan-review fan-out — the one place
   this change cross-references it from.* **Confirmed and fixed.** Verified against the
   agent definitions: among `*-changeset` agents only security holds `Bash`, but among
   the plan reviewers four of five already do. My sentence overstated the cost at exactly
   the point of citation. The bullet now splits the two MAPs and states each at its real
   size; the conclusion is unchanged, which is the point.
2. *The deferral resolves to two documents that contain neither claim.* **Confirmed and
   fixed.** `alignment-review.md` § "Why these agents have no Bash" covers only the
   changeset misalignment reviewer; `subagent-tool-selection.md` contains zero
   occurrences of `useExactTools` or `fork`. The record now points at the `tools:` line
   of the agent definitions as the authority, and cites `alignment-review.md` only for
   the narrow claim it actually makes.
3. *One-way pointer.* **Accepted and fixed** — `security-review.md` now carries a
   matching sentence, so the exec MAP (the fan-out the `Bash` argument is strongest
   about) has a route to the measurement.

## Blockers Encountered

None. One attempt was abandoned on its merits: reconstructing a whole-run denominator
from the transcripts was tried, found to depend on unresolvable questions about what the
pre-fork records in each transcript represent, and stopped rather than pushed to a
plausible-looking number. The plan had already written the branch for that outcome, and
it was taken.

**Worth recording as a process note**: the denominator existed all along, in Task 240's
own backlog entry, and was found only because a testing-exec reviewer pushed on the
multiplier. The failed attempt reached for the raw transcripts without first checking
what CwF had already written down about the same measurement — which is the more
expensive path *and* the less citable one.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (n/a — chore, no b phase)
- [x] All design guidance in c-design-plan.md followed (n/a — chore, no c phase)
- [x] No planned work deferred without user approval
- [x] If work deferred: none

One a-plan success criterion is met differently than written: the plan listed fact 5 as
"≈1.5%". The record ships **≈17.5%** against the first request (with ≈21.2% shown as the
against-zero-sharing variant), with arithmetic for both, plus a ≈6.8% whole-run estimate
sourced from Task 240's recorded denominator and labelled as an estimate. That is the
plan's own acceptance rule operating, not a deferral.

The plan's D6 scope said four sites; there were **five**. The fifth was corrected under
the same owner decision rather than deferred — deferring it would have reproduced the
exact error the retired backlog item exists to complain about.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned

- **Verifying the plan's data rather than trusting it was cheap and paid off.** The
  transcripts were still on disk, so all nine table values were confirmed at their exact
  recorded values — and the same pass turned up the `requestId` double-logging that would
  have doubled any re-measurer's figures.
- **I reached for raw transcripts before checking CwF's own records.** The whole-run
  denominator declared unobtainable here was in Task 240's backlog entry, along with the
  `1.25×` multiplier reasoning. Found only in testing, only because a reviewer pushed.
  Searching prior `f-`/`g-` files and `BACKLOG.md` is cheaper than parsing JSONL and
  yields a citation rather than an assertion.
- **Every one of the five changeset reviewers returned findings, and none was noise.**
  Two changed conclusions rather than wording — the baseline that flattered forking, and
  the `useExactTools` claim that was false for the fan-out the change points at.
- **Correcting a claim in the direction that weakens your own argument is the test.** The
  ≈21.2% → ≈17.5% correction made the record's headline smaller and its conclusion harder
  to argue from cache economics alone. That is the right outcome and it was the reviewer's
  catch, not mine.
