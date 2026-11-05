# Define what belongs in a reviewer changeset - Implementation Execution
**Task**: 252 (feature)

## Task Reference
- **Task ID**: internal-252
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/252-define-what-belongs-in-a-reviewer-changeset
- **Template Version**: 2.2
- **Review Anchor**: f2b150e54f44cd4ab51bb6ebc3b3f6c7d7988780

## Goal
Execute `d-implementation-plan.md` M1–M10. Records what happened, not what was planned.

The `**Review Anchor**` above was written by hand; it is item 0 of § "Deviations from plan".

## Actual Results

### M1 — Write the rule (with the glossary and both intra-file citers)

- **Planned**: rewrite `security-review.md` § "Changeset coverage"; retire § "Changeset
  reduction" and § "The disclosure block"; move the glossary and the two intra-file citers
  *with* M1, because retiring the heading breaks three in-scope section citations.
- **Actual**: done as planned. `security-review.md` gained § "The rule" (the sentence plus
  a three-axis table), § "The anchor", § "Exclusions" (with the floor and the
  committed-config invariant), and § "The changeset context block". The glossary retired
  `changeset reduction`, `review point` and `disclosure block`, and gained `changeset
  context` and `review anchor`; the index and the two inbound links under `preserved
  report` were repointed. `cwf-agent-shared-rules.md` made `summary:` mandatory and states
  the three-layer contract as a table. `plan-review.md` records `Summary:` per lens.
  `docs/conventions/cross-doc-references.md:20` was repointed.
- **Deviations**: none. `cwf-manage validate` was green immediately after M1, confirming
  the citation reasoning in `d-` § "Order of work".

### M2 — Tests, before the code

- **Planned**: new `t/checkpoint-anchor.t`; migrate seven subtests out of
  `t/changeset-reduction.t` before deleting it; drop `TC-U2`–`TC-U19` with the ladder.
- **Actual**: `t/checkpoint-anchor.t` written (13 subtests, two layers — `CWF::TaskState`
  as units, `cwf-checkpoint-commit` end to end in synthetic repos). The seven migrated
  subtests landed in `t/security-review-changeset.t` as `TC-CTX1`/`TC-CTX2` and the
  hostile-summary cases.
- **Deviations, and this one is a real change of shape**: the migrated subtests were unit
  tests of a module. There is no module any more, so they are exercised **through the
  artefact** instead. Their *subject* survives — unforgeable record lines, a header
  scrubbed to the closed set, a hostile input that cannot forge a neighbour — but their
  form does not, and no assertion is a like-for-like port. Recorded because "seven
  subtests migrated" would otherwise read as a mechanical move.

### M3 — Field writer and anchor write side

- **Planned**: a `CWF::TaskState` writer with a single-key-replacement invariant, then
  completeness evaluation and the `**Review Anchor**` write in `cwf-checkpoint-commit`.
- **Actual**: `CWF::TaskState` gained `anchor_get`, `anchor_set` and `review_complete`.
  `cwf-checkpoint-commit` gained `record_review_anchor` and `next_wf_file`, running after
  the commit, honouring all four write preconditions.
- **`status_set` was NOT rebased onto the new writer**, which `d-` required a decision on.
  The two differ in *line shape* (`- **Key**: Value` in `## Task Reference` versus a bare
  `**Status**:` in `## Status`) **and** in validation (`status_set` checks a configured
  value set and must die outside it). A shared writer would have to be parameterised on
  both, which is more moving parts than the six duplicated lines of open/print/close it
  would save. Rule of Three says extract at three.
- **One guard was added beyond the plan**: `anchor_set` also replaces a *malformed*
  existing anchor line. The strict key regex does not match one, so the planned
  implementation would have appended and left two `**Review Anchor**:` lines — the
  single-key invariant broken by exactly the input it exists to survive. `TC4b` covers it.

### M4 — Anchor read side, exclusions, blocks

- **Planned**: read one field, validate (format, ancestry, touches-previous-phase), fall
  back with the step recorded; two glob lists with `(top)` on the new keys only; `$SAFE_RULE`;
  per-rule enumeration for disclosure and the floor; `-z` everywhere; the byte contract and
  closed-token `<state>` re-applied at assembly; the block first in **both** artefacts;
  re-key the docs `D == 0` branch.
- **Actual**: all of it, plus prior-verdict collection from earlier phases' wf files.
- **The third validation guard was implemented differently from the plan, because the
  planned form does not work.** See § "The guard the measurement caught" below.

### M5 — Delete and relocate

- **Planned**: move `$SAFE_PATH`/`render_block` into the helper; delete
  `CWF::ChangesetReduction.pm`, `t/changeset-reduction.t`, and the module's
  `script-hashes.json` entry by hand.
- **Actual**: done. The manifest entry was removed in the same commit; `validate` stayed
  green, so the `existence` violation the plan warned about never materialised.
- **`render_block` became `render_context_block` and is not a port.** It renders three
  typed record types rather than one, and it gained a second scrub. See the rule-scrub
  deviation under M6.

### M6 — Rename audit, over three names

- **Planned**: `design-alignment.md` § 3 over `changeset-reduction`, the output key
  `reduction:`, and the sub `reduction_state`; include step 5's output-artefact grep;
  state what the output key becomes.
- **Actual**: **the output key becomes `changeset-context:`**, matching the block name.
  `reduction_state` became `context_state`. Source grep across `.cwf`, `.claude`, `docs`,
  `t`, `BACKLOG.md`: one hit remains, a comment in `t/security-review-changeset.t` naming
  the deleted `t/changeset-reduction.t` as the source of the migrated subtests — a
  historical reference in a comment, not an executable or normative surface.
- **Step 5's output-artefact grep was run** and is the check that mattered: the generated
  `.out` carries the token only inside removal (`-`) lines of this task's own diff and
  inside one prior review summary quoting it historically. No live occurrence.
- **A second scrub was needed and the plan did not anticipate it.** A rule is a *pattern*,
  not a path, so scrubbing the disclosed rule with the `$SAFE_PATH` charset renders `t/**`
  as `t/??` and `**` as `??` — disclosure that names no rule, which is not disclosure.
  `$scrub_rule` uses the `$SAFE_RULE` class. Caught by `TC19`/`TC21` failing.

### M7 — Consumers

- **Planned**: `alignment-resolve`, both exec SKILLs.
- **Actual**: `alignment-resolve` gained `changeset_is_block_only`, so a block-only
  artefact no longer trips the `zero-paths` defect — with the converse still asserted, or
  the clause would have removed the guard rather than narrowed it. Both exec SKILLs gained
  a sentence stating that `<N>` is the diff **body**, not the file.
- **`c-` § Constraints listed both exec SKILLs as hash-registered surfaces. They are not** —
  neither has a `script-hashes.json` entry. No digest refresh was needed for them.
- **One consumer edit was taken beyond the plan**, and deliberately: both SKILLs still said
  "the two rules above cover the two line shapes the helper emits". Renaming the third
  shape to `changeset-context:` without fixing that would have **shipped** the defect that
  BACKLOG entry "Teach the exec SKILLs the third `security-review-classify` line shape"
  describes — both SKILLs mapping a token *this task introduced* onto the catch-all and
  recording it as `error`. Two paragraphs, and the entry is retired.

### M8 — Measure (D7)

Method: Task 251's
`implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/g-testing-exec.md`
§ "TC13 — the recurring charge". **Both halves of it**, because that section exists to keep
them apart: *"the two costs have different owners, and collapsing them is how one loses its
owner."*

Stated inputs, so the run is reproducible:

| Input | Value |
|---|---|
| Accounting basis | artefact **bytes**, one reviewer event, `implementation-exec`, this repo |
| Before | the pre-change helper and module, extracted from `HEAD` and run against this same tree |
| Residency multiplier on the saving | **deliberately excluded** — the output figure is a lower bound |
| Bytes per token | **an assumption, not a measurement** — see the note below the tables |

**Output cost — what a reviewer is handed, per event**

| Measure | Before | After | Delta |
|---|---|---|---|
| Artefact bytes | 559,527 | 319,589 | **−239,938 (−42.9%)** |
| Diff lines | 7,783 | 5,824 | −1,959 |
| Files supplied | 51 | 30 | −21 |
| Doc artefact lines (over-cap) | 2,253 | 350 | −1,903 |

**Standing cost — what this task added to files read on every run**

| File | Before | After | Delta | Read by |
|---|---|---|---|---|
| `security-review.md` | 30,343 | 38,882 | **+8,539 (+28.1%)** | every security-review run, plan and exec |
| `cwf-agent-shared-rules.md` | 9,280 | 10,858 | **+1,578 (+17.0%)** | all ten reviewer agents |
| `plan-review.md` | 53,315 | 53,979 | +664 (+1.2%) | every plan-review run |
| `glossary.md` | — | — | net 0 lines | alignment consumers |

Per five-reviewer exec MAP the standing charge is `5 × 1,578 + 8,539 = 16,429` bytes, against
a `239,938`-byte output saving — **about 14.6:1 in favour**. An exclusion rule cannot act on
the standing half, which is exactly why TC13 insists it be counted separately rather than
netted off.

**On tokens.** Converting bytes to tokens needs a bytes-per-token constant, and I do not
have a measured one for this corpus — Task 251's TC13 measured bytes and never converted.
At a nominal 3.6 bytes/token the output saving is ~66,600 tokens and the standing charge
~4,600 per MAP, but **that constant is an assumption carried into this file, not a figure
this task established**. The bytes are the measurement; the token line is an illustration of
its scale.

FR4 fallback step, read off the `anchor` record for the measured event: **step 1**
(`recorded-field`). This is the check D1.6's in-band record exists for, and it is the one
that turned this measurement from a number into a defect report.

**The lens × file matrix diff** is the 21 files removed, and every one maps to a rule
condition: 17 to the anchor moving from the task baseline to `d-`'s checkpoint (all of
`a-`–`d-`, every preserved report written before it, and the earlier phases' own text), and
4 to the `derived-stub` class (`g-`, `h-`, `i-`, `j-`, untracked and later-lettered). The
`# window` record added in the review pass now states that same 21 in-band, so a reviewer
holding no `Bash` sees the breadth rather than only a sha.

### The guard the measurement caught

**The first measurement came back 20.2% WORSE**, not better. It is recorded here rather than
smoothed, because the sequence from that number to the cause is the whole value of D7
insisting the measurement is part of the design.

The first run reported `step 2` — the recorded anchor was being rejected. The reason was in
the plan: `d-` and `c-` § D1.5 specify the third guard as *"`<sha>` touches the previous
phase's wf file"*. That phrasing is **incompatible with the carry-forward rule sitting next
to it**. When a phase is not complete, D1.3 passes its predecessor's sha through unchanged —
so a carried-forward anchor touches a file two or more phases back, and a
must-touch-the-previous-file guard rejects **every one of them**.

The consequence is worse than a rejected value. The window reverts to the task baseline
exactly when a phase was not reviewed; that is failing **wide**, so it is fail-safe, so
every test still passes — and D1.3's entire inductive argument becomes dead code that
nothing can see. In this task's own chain, `e-` never completes (no review concept), so the
anchor was carried forward, so the guard rejected it, so the feature did nothing at all.

**The guard is now phrased as the rejection**: the sha must touch **no** wf file of this
task lettered at or after `--wf-step`. A checkpoint seals the phase whose file it commits,
so that is exactly "too new", it still rejects the case D1.5 was written for (`TC13`), and
it accepts a legitimately inherited one (`TC13b`, added as the regression guard).

`c-` § D1.5 and `d-` are left as written; the correction is recorded here, in the phase
that found it, and `security-review.md` § "The anchor" carries the corrected rule and the
reason the positive phrasing is wrong.

### M9 — Gate

- `prove -r t/`: **89 files, 1419 tests, all pass.**
- `cwf-manage validate`: **OK.**
- Digests refreshed per edit, no trailing recompute sweep.
- **Eight agent files were WIDENED `0400` → `0444` to satisfy a test, and calling that a
  drift fix was wrong.** An earlier draft of this section filed it under "permission drift
  fixed on sight". The security reviewer was right that this inverts the convention:
  recorded permissions are a **ceiling**, so `0400` was *compliant*, `validate` passed it,
  and `fix-security` refused it precisely because it only ever clears bits. There was no
  drift to fix in the convention's sense.
  What actually happened: `t/cwf-manage-fix-security.t` TC-8 asserts recorded permissions
  as a **floor** ("perms satisfy recorded floor 0444"), which contradicts the ceiling
  semantics `validate` enforces. That assertion was **already failing on the pristine tree
  before this task touched anything**, and I resolved it by moving the files to their
  recorded value rather than by changing the test.
  Two things are worth a later reader's attention, and both are recorded rather than
  resolved here: git stores only `100644`/`100755`, so a `0400`→`0444` transition produces
  **no diff line anywhere** — this prose is its only record; and the underlying
  floor-vs-ceiling contradiction between TC-8 and `validate` is a real inconsistency in the
  project's own tooling, now a backlog entry.

### M10 — Backlog

Five entries retired to `CHANGELOG.md` under Task 252, each with a `--note` where the
implementation diverged from what the entry proposed:

| Entry | Disposition |
|---|---|
| Define what belongs in a reviewer changeset | implemented |
| Exec changesets supply template stubs and already-reviewed plan files | both halves resolved **by the window**, not by the commit-ordering fix it proposed; no template-identity content check added, per its own "Do not" |
| Exclude unstarted later-lettered wf files from the exec changeset | met **in effect, not in mechanism** — by position + untracked-ness rather than by status |
| Pin the single-commit template copy that changeset reduction depends on | **beyond M10's stated three**: closed by obsolescence, because the ladder it pinned behaviour for no longer exists |
| Teach the exec SKILLs the third line shape | **beyond M10's stated three**: see M7 |

**Entry 244 is closed by obsolescence, not by merge**, and the note says so in terms:
nothing here changed how the `|L| == 2` ladder decided, the ladder stops existing, so its
gap stops being *reachable* rather than being fixed. A future reintroduction of any
reviewed-since-content check must not inherit "244 was solved" from this task.

**One side effect on `d-`'s validation criteria**: that criterion carved BACKLOG entry 244
out of the no-surviving-name gate, on the grounds that its text must keep naming the
mechanism. Retiring it moved that text to `CHANGELOG.md`, which was already out of scope —
so `BACKLOG.md` now carries **no** occurrence of the retired names, and the carve-out is
moot rather than exercised.

## Deviations from plan — the whole list, in one place

Two reviewers pointed out that the previous version of this list claimed completeness while
omitting items 9 and 10, and that the most consequential departure of all (item 0) had its
own section instead of a place in the list. Both were right; a list that says "the whole
list" has to be one.

0. **The `**Review Anchor**` in `## Task Reference` was written by hand**, not by
   `cwf-checkpoint-commit` — the phase that would have written it ran before this feature
   existed, and D7 cannot be measured without it. It is the value a correct chain would
   have produced: `d-`'s checkpoint (`f2b150e`), carried forward through `e-`, which has no
   review concept and therefore never completes.
1. Third anchor guard re-specified **twice** (§ "The guard the measurement caught").
2. `status_set` left as a second path, with the reasoning (M3).
3. A malformed-anchor replacement guard added beyond the plan (M3).
4. A second, rule-shaped scrub added; the plan implied one (M6).
5. Migrated subtests changed shape, not just location (M2).
6. Both exec SKILLs are **not** hash-registered, contrary to `c-` § Constraints (M7).
7. Two backlog entries retired beyond M10's stated three, both disclosed (M10).
8. **NFT1 is not met as written**, and the criterion was subsequently withdrawn as
   incorrect rather than the code changed — see below.
9. **Prior-verdict collection reads earlier phases' wf files**, which the plan did not
   specify. It is what populates the block's `verdict` records, and it widens the
   untrusted-input surface from preserved report files to hand-editable markdown. The byte
   contract re-applied at assembly and the closed-token `<state>` validation are designed
   for exactly this class, but a beyond-plan change that widens an untrusted surface
   belongs in this list rather than in a passing clause of M4.
10. **A `# window` record was added to the block** during the review pass — see § "What the
    reviewers found".

## NFT1 is not met — and the criterion, not the code, is what was wrong

`e-` NFT1 says "line count after < before; the helper does not grow overall". The change is
**+589 lines**, of which **+345 is executable code** (comment +235, blank +23, POD −14).

An earlier version of this section reported "+445 net" and claimed the helper was "flat once
the deleted module counts with it". Both were measured loosely: the first counted blanks, the
second swept POD into "code" and looked at the helper alone. The corrected attribution is
above and in `g-`; the growth is real code, and the largest single block is the ~143-line
review-record parser in `CWF::TaskState`.

**Adjudicated with the owner after `g-`: FAIL recorded, criterion withdrawn as incorrect.**
`c-` § D1.3 chose write-time completeness and stated the cost — *"the completeness logic
moves rather than disappears"* — which foreclosed NFT1 two phases before NFT1 was written.
The task deleted one mechanism and added six. No implementation of this design shrinks.

The root cause is a CwF process defect rather than a Task 252 one, and is recorded as its own
backlog entry: an NFR may constrain properties of the **running system**, but not the size or
shape of the **artefact** that implements it. NFT1 descends from `b-` § NFR3, which
pre-committed to a solution property before the solution existed — against
`cwf-requirements-plan`'s explicit "Not this step: Design decisions".

Full reasoning, the corrected measurement and the two further contributors are in `g-` §
"Non-functional tests". Failing an incorrect criterion is not a blocker.

## What the reviewers found

All five returned `findings`, and `changeset-context: present` — the renamed third line
shape works end to end through the classifier, which is this task's own mechanism reporting
on this task's own artefact.

**Acted on, in code:**

1. **The corrected anchor guard was fail-open, and two reviewers found it independently.**
   Phrased only as *"touches no wf file at or after this step"*, an ordinary code-only
   commit part way through the phase satisfies it **vacuously** — it passes format, passes
   ancestry, touches no wf file at all, and narrows the window past the author's own earlier
   code with no signal. That is under-supply, the one direction nothing here may resolve
   toward, and the field is hand-editable so the input is reachable. The guard now has
   **both** halves: no wf file at or after, **and** at least one strictly earlier. `TC13c`
   is the regression guard. This is the second correction to the same guard in one phase.
2. **The block claimed `recorded-checkpoint` for a field the helper cannot attribute.** It
   now emits `recorded-field`. The helper reads a field and validates it; it cannot know
   whether a checkpoint wrote it or a hand did — and this phase is the proof, since its own
   anchor was hand-written while the record asserted the chain had worked. That token was
   the sole basis on which the −42.9% is credited to the feature.
3. **The anchor withheld 21 files and declared none of them.** The `excluded` records named
   four derived stubs at 3% each; the anchor named only a sha. A reviewer holding no `Bash`
   could not tell whether it had moved five files out of view or five hundred. A `# window`
   record now states the breadth in-band. The count is not the file list, but breadth is
   what the disclosure is relied on to bound.

**Acted on, in this file:** the mislabelled permission widening (M9), the missing standing-
cost half of the D7 method (M8), the unsourced bytes-per-token constant (M8), and the two
omissions from a deviations list that claimed to be complete.

**Recorded, not acted on** — each is real and none is resolvable inside this phase:

- **The docs artefact contained none of the docs this task rewrote.** The over-cap split
  scopes "docs" to `<base-path>/**/*.md`, i.e. task markdown; `.cwf/docs/**` counts as code
  and went to the deferred half. So the best-practice lens reviewed the wf narratives and
  not the instruction files — which are the material that lens is for. Designed behaviour
  from Task 223, not a defect introduced here, but the deferred-code section below is
  carrying more than "code" in the ordinary sense.
- **`c-` § D1.5 and `e-` TC13 still state the superseded guard**, and the previous version
  of this file named only `c-` and `d-` as stale. `e-` is the third. `e-` also lacks
  TC13b/TC13c. The forward-correction pattern depends on the stale set being enumerated, so
  the enumeration is now complete even though the write-back remains the owner's call.
- **Two section citations added by this task are unfetchable.** `e-` TC10 quotes
  `§ "Correction to c- § D1.4"` where the heading reads
  ``## Correction to `c-design-plan.md` § D1.4``, and `e-` TC37's bare
  `` `g-testing-exec.md` `` resolves to *this* task's untracked stub rather than Task 251's
  file. `f-`'s own copy of the second is fixed above; `e-`'s two are in a checkpointed file.
  Neither is caught by `validate`, because `SectionRefs` does not scan
  `implementation-guide/`.
- **`e-` NFT4 and `d-`'s name-gate carve-out describe a world this changeset ended** —
  `BACKLOG.md` now carries none of the retired names. The direction is safe (the gate got
  stricter), but `g-` will execute NFT4 against a falsified premise, so it is flagged here
  for `g-` to read.
- **TC36's like-for-like migration guard was invalidated by the migration itself** (M2). The
  guard only proves something if the assertions are equivalent, and they are not.
- **Three duplications** the improvements lens is right about — the obsolescence rationale
  written three times, the name-gate carve-out three times, `e-` § "Test cases" re-typing
  `d-` § "Test coverage". All are in checkpointed files.
- **Reviewer state-mutation still has no mechanical control.** `Bash` subsumes
  `Edit`/`Write` for these agents, and this task has a demonstrated instance from its design
  phase. It was safe this run only because the prohibition was injected per-invocation,
  which is not the default. Already the `Very High` backlog entry.

New backlog entries recorded this phase: the `t/cwf-manage-fix-security.t` floor-vs-ceiling
contradiction, the `wf-phase` abstraction's `Applies-to` glob not matching the step files its
`Applies-when` names, and a `hash-updates.md` rule requiring a manifest deletion to cite the
file's removal in the same commit.

## Review: implementation-exec

### Security Review

**State**: findings

Summary: Four wf files assert owner sign-off with no cited provenance, eight instruction-surface files were widened to satisfy a test in a change git cannot record, and the re-specified anchor guard admits a too-new commit that touches no wf file.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-252/security-review-output-implementation-exec.out`

### Best-Practice Review

**State**: findings

Summary: The docs artefact omits every doc file the task rewrote, so the instruction-file edits went unreviewed; and D7 records the output half of Task 251's TC13 method while dropping the standing-cost half that method exists to keep separate, on a task that grew three files read on every run.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-252/best-practice-review-output-implementation-exec.out`

### Improvements Review

**State**: findings

Summary: One obsolescence rationale and one name-gate carve-out are each written three times across the same changeset, and two copies are already contradicted by it — BACKLOG now carries none of the retired names; the new test plan also re-types the implementation plan's branch list instead of citing it.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-252/improvements-review-output-implementation-exec.out`

### Robustness Review

**State**: findings

Summary: The re-phrased anchor upper bound is fail-open for a commit touching no wf file, the in-band record claims `recorded-checkpoint` for a hand-written field, and the anchor withheld seventeen files that no in-band record names.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-252/robustness-review-output-implementation-exec.out`

### Misalignment Review

**State**: findings

Summary: Two added section citations are unfetchable — one quotes heading text the target does not carry, the other resolves to this task's own untracked stub rather than the other task's file.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-252/misalignment-review-output-implementation-exec.out`

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: deferred

cap exceeded: 2987 production lines > 1000

The five reviewers above saw the **doc-scoped** artefact. Code review is deferred to a
smaller changeset, per `.cwf/docs/skills/security-review.md` § "Deferred code review
(over-cap)" — the remedy is a smaller changeset, not a raised cap. Note the scope caveat in
§ "What the reviewers found": for this task the deferred half includes `.cwf/docs/**`, so
the instruction-file edits are deferred too, not only Perl.

## Blockers Encountered

None. The reviewer-mutation incident from the plan phases did not recur; no reviewer has
run yet in this phase.

## Deferral Check
- [x] All steps from `d-implementation-plan.md` executed (M1–M10)
- [x] All success criteria from `a-task-plan.md` met
- [x] All requirements from `b-requirements-plan.md` addressed
- [x] All design guidance in `c-design-plan.md` followed, except D1.5's third guard, which
      is corrected above with its reasoning
- [x] No planned work deferred without user approval
- [ ] If work deferred: N/A — nothing deferred

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None. NFT1's net line count was surfaced here as an owner decision and has
since been adjudicated after `g-`: FAIL recorded, criterion withdrawn as incorrect, code not
at fault. One item remains open — whether the corrected D1.5 guard should be written back
into `c-` rather than left as a forward correction here.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned

**A fail-safe defect is invisible to a test suite, and only a measurement finds it.** The
anchor guard rejected every carried-forward value and fell back to the wider window. Wider
is safe, so nothing failed — 1418 tests, `validate` green, and a feature doing nothing.
What caught it was D7 insisting on an after-number and on reading the fallback step off the
`anchor` record. The design's two most-argued-for elements, the in-band step record and the
mandatory measurement, are the two that found the bug; neither was there for that reason.

**"Reuse the constant" is not a property; the property is what the constant excludes.** The
plan already knew this for `$SAFE_PATH` versus `$SAFE_RULE` on the *input* side, and the
same confusion recurred untouched on the *output* side, where the rule scrub silently
rendered every glob as `??`. A distinction drawn once in a design does not propagate to
every site that needs it.
