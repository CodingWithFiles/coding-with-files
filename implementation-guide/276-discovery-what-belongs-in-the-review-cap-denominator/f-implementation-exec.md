# What belongs in the review cap denominator - Implementation Execution
**Task**: 276 (discovery)

## Task Reference
- **Task ID**: internal-276
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/276-what-belongs-in-the-review-cap-denominator
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

This is a **discovery** task and the plan is deliberately narrow: `b-`'s first constraint is
*"Output is a design. No change to the review machinery ships from this task."* No helper
changed. What ships is recorded under [Actual Results](#actual-results).

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Step 1 (backlog dispositions, FR7), Step 2 (glossary and hash refresh, FR8), Step 3 (artefact
verification). See [Implementation Steps](d-implementation-plan.md#implementation-steps).

## Step Results

### Step 1: Backlog dispositions (FR7)

- **Planned**: Add the follow-on and deferred entries via `backlog-manager add --body-file`,
  then hand-`Edit` three dispositions (`modify` is `--priority`-only), then
  `backlog-manager validate --all`.
- **Actual**: All four done, in the planned order — entries first, so the dispositions point at
  entries that exist.
  - **Follow-on entry** added: *"Implement the review-window mechanism: one producer, recorded
    ends"*, feature/High, identified-in Task 276 `c-` (D1–D4, D6, D7, D9). Its body carries every
    fact the plan required, because nothing else routes a follow-on planner to them: the
    **producer rule** stated as the design's central constraint (`security-review-changeset` is
    the sole producer, emits an `end` on **every** run, all other helpers transcribe with
    corroboration, `git write-tree` elsewhere is a non-goal on all routes, and the consequence —
    an implementer who rebuilds the tree at write time records content no reviewer saw); the
    `.cwf/lib/CWF/TaskState.pm` site with the five members that make it the main site; the
    ordering constraint (D1 before D4; D3 independent and alone fixes shape 4); the instruction
    to declare `- **Deletes**: @UNTRACKED_TO_RESET` in the follow-on's own plan; and the
    allowlist posture with its reason (`--halt` records a bar, the other routes discharge one, so
    a new always-run route is a change of security posture). It names D2 and D6 explicitly rather
    than leaving them inside a decision range, since they hold the security-bearing constraints.
  - **Deferred entry** added: *"Adopt a subtask's review end, and record a manual attestation"*,
    feature/Medium. Entry condition recorded as **"a task that creates a subtask at its own
    mark"**. Carries D5's path constraints verbatim in substance (constructed path, symlink
    refusal, `.git` refusal, digest-verify-before-use) and D8's requirement that `--attest` adds a
    **new disposition state** plus `%REFUSE_VOCABULARY` membership with a paired
    `closure_refusal` clause — a state-machine change, not a flag — and that it must never be
    seeded in the allowlist. The withdrawn `by` attribution term is recorded as withdrawn and
    deferred, so a future planner does not re-derive it.
  - **Three dispositions** hand-edited, each stating *what* subsumes it and *why that is
    structural rather than a patch*:
    - "security-review-changeset --wf-step=testing-exec misses tracked-file changes on
      re-execution" — **subsumed by D3**; the single tree-to-tree diff makes the shape impossible
      rather than patched. Retire on implementation.
    - "A re-run within a phase re-reviews the whole phase, because the anchor never moves" —
      **subsumed by D4**; step 0 reads the mark, which answers all four of that entry's Scope
      bullets, and the invariant it asks to test holds by construction. Retire on implementation.
    - "the review capture hook stores a reviewer's post-hand-back acknowledgement instead of its
      report" — **narrowed to the capture path**; D7 settles the credit half, the capture and
      preserve defects are untouched and independently live.
  - `backlog-manager validate --all`: clean, no output.
- **Deviations**: none. `backlog-manager retire` was **not** run on any of the three, per the
  plan's explicit instruction — "retire on implementation" means the follow-on retires them, and
  `retire` moves an entry to `CHANGELOG.md`, which would read as done and lose the fix with the
  entry. All three remain active.

### Step 2: Glossary and hash refresh (FR8)

- **Planned**: pre-refresh verification, restore the write bit, add four terms, revise five,
  index the four, refresh `script-hashes.json` for `glossary.md` only, restore `0400`, validate.
- **Actual**: all done, in that order.
  - **Pre-refresh verification — clean, and recorded because it is only meaningful before.**
    Last hash-set commit touching the manifest and the glossary together is `8feebd5a`
    (Task 275). `git log --oneline 8feebd5a..HEAD -- .cwf/docs/glossary.md` returned **nothing**,
    and the on-disk sha256 matched the recorded `1dc692f7…` exactly. So there was no pre-existing
    unreviewed drift for this refresh to absorb into the new signature. That is the failure this
    check exists to catch, and it is invisible afterwards — a refresh over drift produces a clean
    `validate` too.
  - **Write bit**: `chmod u+w` before editing, `chmod 0400` after. Recorded permissions are a
    ceiling, so leaving it at `0600` would have carried a bit outside the `0400` mask and failed
    the ceiling check.
  - **Four terms added**, placed after the disposition cluster (`waived`,
    `disposition-unverified`) rather than alphabetically, matching the file's existing
    topic-grouped layout: **review window** (`[mark, end)`, and why only the start was ever
    recorded), **mark**, **review end** (tree plus kind, and the producer rule), **disposition
    coverage** (the invariant, and why it is *disposition* and not *review* coverage).
  - **The `mark` entry disambiguates against the `-marker` family**, as the plan required rather
    than leaving to judgement. It names `run marker`, `writer marker`, `off-record evidence
    marker` and `cwf-mark-off-record-evidence`'s use of "mark" as a **verb**, and draws the
    distinction that settles it: those are *records that something happened*, written into a
    file; a mark is a *position in content* with no file of its own. It also names the closer
    trap — a manual attestation advances the mark and is itself a self-certification, which is
    the off-record marker's own neighbourhood. **The concept was not renamed**; the design's
    fallback (*coverage point*, *disposition frontier*) was not needed because the entry carries
    the weight.
  - **Five entries revised**:
    - **review anchor** — now "the commit a changeset diffs from *when no mark has been
      recorded*", with an explicit paragraph that the anchor is the **fallback start**, not the
      window start, and that it stays commit-shaped while a window start in general is a tree.
    - **changeset context** — the legend enumeration gains the `end` record, stated as emitted on
      **every** run rather than only on a breach.
    - **code-review waiver** — "alone among the dispositions" replaced: three routes advance the
      mark, and the entry's own long-held position is the one the design generalised. What stays
      particular to the waiver is that it records review did **not** happen.
    - **off-record evidence marker** — its "does not advance" claim restated against the **mark**.
      The fact was always true; read against the anchor its stated consequence no longer follows
      from its stated fact once step 0 exists, which is exactly what the revision fixes.
    - **halt discharge** — its "`(Reviewed)` is not evidence of review" rule is now pointed at as
      load-bearing: it is *why* `--clear` is not one of the three mark-advancing routes, and why
      crediting it would launder a bar into a disposition.
  - **Index**: all four new terms added to the file's own `## Index` anchor list.
  - **Hash refresh**: `sha256sum .cwf/docs/glossary.md` →
    `7b3f79938cfb2529ba84c48f4bd8cdae069d7488745b75d02eb73d23a82ac673`, edited into the
    `alignment-glossary` entry **only**. No other manifest entry touched — a blanket recompute
    turns a tampering signal into a no-op.
  - `cwf-manage validate`: **OK**. The five `WORKFLOW - … phase-shaped file(s) outside its task
    type's phase set` lines are the long-standing reported-not-a-violation set on tasks 1, 5, 7
    and 24, unrelated to this change.
- **Deviations**: none.

### Step 3: Artefact verification

- **Planned**: the first pass over artefacts that did not exist until this phase created them —
  `c-`'s `[x]` against FR7 and FR8 records intent, not an artefact.
- **Actual**: all checks pass.
  - Four `^## <term>` headings present; four matching `## Index` anchors present; 15 in-file
    cross-references resolve to the new anchors.
  - Five revised entries all carry their revision.
  - Three dispositions present (`Disposition (Task 276 \`c-\`)` ×3), all three entries still
    **active** — none moved to `CHANGELOG.md`.
  - Both new entries present and carrying their bodies; the follow-on's required facts
    (producer rule, `TaskState.pm`, ordering, `Deletes`, allowlist posture) all verified present.
- **Deviations**: one observation worth recording, **not a defect**. The deferred entry does not
  appear in `backlog-manager list` output: the default listing prints the High group in full and
  then only a count for each lower priority (`## Medium (142)`), and the entry is Medium.
  `--all-items` shows it. Checked against the file directly — the entry is at `BACKLOG.md:11853`,
  well-formed, and `validate --all` is clean. Recorded because "the helper does not list it" is
  the kind of thing a later reader mistakes for a failed write.

**Step 3 as planned was insufficient, and the changeset review proved it.** Every check above is
an *existence* check over the file's own contents — headings present, anchors present, entries
revised. None compares a revised entry against the helper or skill doc whose behaviour it
describes, so an entry could be revised into a statement contradicting `security-review.md` and
still tick every box. That is exactly what happened (see the review findings below). **A
consistency pass was added and run**: each claim a glossary entry makes about a helper's
behaviour must be either true today or explicitly marked as designed-and-unbuilt. It was run
against the live changeset artefact's own context block — whose legend carries `anchor`,
`verdict`, `excluded` and `cap` and **no `end`** — and against
`.cwf/docs/skills/security-review.md`. This check belongs in the plan, not only in the record;
it is carried to `j-`.

## Blockers Encountered

None.

## Changeset Review — implementation-exec

Changeset: 31 files, 3294 lines, **326 production** against a cap of 2000 — no breach. Anchor
resolved at step 2 (`8feebd5ab81c`, `no-recorded-anchor`), so the window is the whole task
including its own plan phases. `changeset-context: present`, `run-attribution: ok`.

**5 of 5 lenses captured and preserved.** This is the first round in this task where the capture
path worked end to end: `b-` lost 4 of 5, `c-` lost 4 of 5, `d-` round 1 lost 5 of 5 to author
error and round 2 lost 4 of 5. Two reviewers returned the acknowledgement line as designed and
three returned full reports; all five classified from disk.

One process note, recorded because it looks like the known capture defect and is not: the first
`security-review-classify` run reported `best-practice: error`, because it ran before that
reviewer had stopped and read a 17-byte placeholder. The reconcile was re-run once every
reviewer had settled and returned `findings`. `security-review-classify` is read-only, so the
re-run is safe — unlike `plan-mechanical-check`, which owns a run boundary and destroyed `d-`'s
round-1 evidence when re-run after its MAP.

### The finding four lenses reached independently

**Security, robustness, best-practice and misalignment each, separately, found the same defect**:
the glossary shipped the designed-but-unbuilt review-window mechanism in the **present
indicative**, with no marker. `.cwf/docs/glossary.md` is hash-registered as `alignment-glossary`,
is consulted unconditionally by every alignment review, and is read by subagents from a fresh
context — so an entry asserting machinery that does not exist is not a wording problem. The
sharpest instances, all now fixed:

- **`changeset context` contradicted its own authoritative source on the day it was written.** It
  listed an `end` record "emitted on **every** run" and kept the sentence "The block's legend is
  the full enumeration". The real legend — `security-review.md`, and the live context block at
  the head of the very artefact the reviewers were handed — carries no `end`. Two shipped docs
  disagreeing about the same block, with the same entry saying an absent block "is itself
  reportable", is a route to classifying a correct artefact as defective.
- **`code-review waiver` and `off-record evidence marker` each lost a true statement about a live
  control.** "Alone among the dispositions it advances the review anchor" was *replaced* by "it
  advances the mark". A reader asking what a waiver does today no longer got an answer from the
  canonical source.
- **`disposition coverage`** stated "contiguity is a tamper-detector and not a functional gate" as
  present fact — which, read during a partial build, is licence to skip a check.

**Applied**: a `## The review-window vocabulary — designed, not yet built` notice heading over
the four new entries naming the ship vehicle; a per-entry `*Designed, not yet built*` line; the
`end` record removed from the legend enumeration and stated as not emitted today; the anchor
statements restored as the present fact in `code-review waiver`, `off-record evidence marker` and
`review anchor`, with the mark framing kept alongside and marked as designed; and
`disposition coverage`'s by-construction property stated as a property of the *completed*
mechanism, explicitly not a licence to omit a check while it is partly built.

**Rejected, with reason**: improvements #4 asked that `over-cap halt` be revised too, since it
still frames the halt against the anchor. Under the fix above that entry is **correct as it
stands** — the anchor is the present truth, and it is the four new entries that needed the hedge.
The finding was right about the file being internally split and wrong about which side to move.
A worked example of two findings interacting: applying both would have reintroduced the defect.

### Other findings applied

- **Security**: the follow-on entry's scope named only Key Decisions and Adversarial Cases, so
  two controls living **only** in Interface Design fell outside it — the `# credited` record's
  closed-set scrub with its reject-don't-sanitise rule, and the deliberate weakening of
  `--window`'s byte-for-byte cross-check to prefix equality. Scope line extended to name
  Component Overview and Interface Design.
- **Security**: `.gitattributes` neutralisation travelled as a settled requirement when the
  design records it as an **open question**. The mandatory fallback (`clean-filter-configured`,
  refuse to build a tree) now travels with it, with the failure direction stated.
- **Best-practice and improvements**, converging: the follow-on entry claimed to carry "only the
  facts that exist nowhere else", which is false — all of them are in `c-`. The duplication is
  defensible (a backlog entry outlives attention paid to a task directory) but the claim was not.
  Replaced with an explicit statement that the restatement is deliberate, that `c-` is
  authoritative, and that `c-` wins on any disagreement. The plan mandated these facts be in the
  body, so they stay.
- **Improvements**: the Task-231 entry had acquired two overlapping subsumption notes, the second
  discharging the first's standing instruction. Merged into one.
- **Improvements**: this file said the same thing three times (Goal, Step Results, Actual
  Results). The Goal restatement is gone; the template mandates the other two.
- **Robustness**: Step 3 checked presence, not consistency — recorded above, with the consistency
  pass added and run.

### Carried, not applied

- **Misalignment**: `e-testing-plan.md` TC-6 uses the retired `§ "Heading"` citation form, so the
  `d-` disposition recording that regression as confined to `a-`, `b-` and `c-` **understates it
  by one file**. Corrected scope: `a-`, `b-`, `c-`, `e-`. Left to `j-` with the others rather
  than hand-re-entered, consistent with how the first three were dispositioned.
- **Misalignment**: `e-`'s Test Levels name `grep` before `cwf-markdown-reader` for markdown
  artefact tests, against `subagent-tool-selection.md`'s ordering. Both tools are named so it is
  not a prohibited instruction, but `g-` will reach for the first listed. Noted for `g-`.
- **Improvements**: "review window" already appears in operator-facing helper text
  (`cwf-record-code-review-disposition`, `cwf-checkpoint-commit`) with the anchor-based meaning.
  Reusing the word is the right call; the build task should not discover those call sites as a
  surprise.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/changeset-reviews/implementation-exec/8feebd5ab81c-1789743453/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/changeset-reviews/implementation-exec/8feebd5ab81c-1789743453/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/changeset-reviews/implementation-exec/8feebd5ab81c-1789743453/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/changeset-reviews/implementation-exec/8feebd5ab81c-1789743453/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/changeset-reviews/implementation-exec/8feebd5ab81c-1789743453/misalignment.md`

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

The deferrals in this task are **planned and owner-approved**, not discovered here: D5 and D8 are
deferred to the entry added in Step 1, and the mechanism itself (D1–D4, D6, D7, D9) is the
follow-on entry, per the owner's Option B decision recorded in `c-`'s Sequencing.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Two documents changed, plus the manifest refresh that the glossary edit obliges:

- `BACKLOG.md` — two entries added, three dispositioned (plus the review-driven corrections
  recorded above).
- `.cwf/docs/glossary.md` — four terms added under an explicit designed-not-yet-built notice,
  five revised, four index entries.
- `.cwf/security/script-hashes.json` — one `sha256` value, in the same commit.

`cwf-manage validate` OK; `backlog-manager validate --all` clean. Five changeset lenses, all
`findings`, all applied or rejected with reason.

## Lessons Learned
*To be captured during retrospective*
