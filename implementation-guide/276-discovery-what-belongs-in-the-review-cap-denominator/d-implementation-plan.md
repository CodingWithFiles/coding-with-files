# What belongs in the review cap denominator - Implementation Plan
**Task**: 276 (discovery)

## Task Reference
- **Task ID**: internal-276
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/276-what-belongs-in-the-review-cap-denominator
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement What belongs in the review cap denominator following the approved design and requirements.

**Scope, which is narrow and deliberately so.** This is a **discovery** task. `b-`'s first
constraint is *"Output is a design. No change to the review machinery ships from this task;
implementation is a follow-on."* So this plan covers only what **this** task produces — documents
— plus the handoff specification the follow-on task is planned from.

**No change to `security-review-changeset`, `cwf-record-code-review-disposition` or
`cwf-checkpoint-commit` is made here.** [Handoff](#handoff--specification-for-the-follow-on-task)
below points at that work; it does not perform it. An implementer reading this file should stop
there and open a new task.

**Realigned 2026-09-18** after `c-` was rewritten twice on owner steers. What moved: the follow-on
now ships D1–D4/D6/D7/D9 (D9 shrank to a field on the existing aggregator walk) with **D5 and D8**
deferred together; `.cwf/lib/CWF/TaskState.pm` joined the changed set; FR8's glossary work grew
from three terms plus two revisions to four plus five; and the `by` attribution term was withdrawn.
The producer rule — one producer, corroborated transcribers — is new and is the design's central
constraint.

**One exception, decided by the owner**: the glossary edits and their hash refresh **do** ship
here. FR8 is a **(D)** requirement whose acceptance names a glossary entry plus a
`script-hashes.json` refresh in the same commit; deferring them would have closed the task with a
(D) acceptance unmet and AC1 unable to cite an artefact. The glossary is vocabulary, not review
machinery, so `b-`'s first constraint does not bar it.

## Workflow
Commit message explains "why". The template's TDD chain (Patterns → Test → Minimal impl →
Refactor green) does not apply: this task ships documents, no code.

## Files to Modify
### Primary Changes
- `BACKLOG.md` — FR7 dispositions and the two new entries (Step 1).
- `.cwf/docs/glossary.md` — FR8: add *review window*, *mark*, *review end*, *disposition
  coverage*; revise *review anchor*, *changeset context*, *code-review waiver*, *off-record
  evidence marker* and *halt discharge* (Step 2).

### Supporting Changes
- `.cwf/security/script-hashes.json` — the per-file refresh for `glossary.md`, in the **same
  commit** as the edit, per [hash-updates](../../.cwf/docs/conventions/hash-updates.md).

Nothing else. No helper and no other `.cwf/` document changes here.

`j-retrospective.md` is **not** in this list: phase `j` owns that file and `/cwf-retrospective`
writes it. Its content is named under [Carry into j-](#carry-into-j-) as material, not as an
implementation step.

<!-- No symbols are deleted by this task. The `git add -N` retirement named in the design
     (@UNTRACKED_TO_RESET and its END/signal apparatus) is the FOLLOW-ON task's deletion, and
     the Deletes line belongs in that task's plan, not this one. -->

## Implementation Steps

### Step 1: Backlog dispositions (FR7)

Ordered so the entries the dispositions point at exist before the dispositions reference them.

**Route, stated precisely because the obvious instruction is wrong.** `backlog-manager add` is a
real helper route and takes `--body-file`; use it for the two new entries. But
`backlog-manager modify` is **v1 `--priority` only** — its own help says *"other fields can be
edited manually until follow-up tasks add them"* — so the three dispositions below, which are
**body** text, are hand `Edit`s against `BACKLOG.md`. That is the helper's own sanctioned route,
not a workaround. `backlog-manager validate --all` afterwards is the format gate that makes the
hand edits safe.

- [ ] `add` the follow-on entry: implement **D1–D4, D6, D7 and D9** per the owner's Option B
      decision. Its body must carry, because nothing else routes a follow-on planner to them:
      - citations to [Key Decisions](c-design-plan.md#key-decisions) **D1–D4, D6, D7, D9** and
        [Adversarial Cases](c-design-plan.md#adversarial-cases-fr4), where the rejections that rest
        on them live. D2 and D6 hold the security-bearing constraints (temp-index derivation and
        freshness, attributes neutralisation; digest-verify-before-use, the tree type check, the
        fail-wide reason set) and must be named, not implied by a decision range;
      - **the producer rule, which is the design's central constraint**: `security-review-changeset`
        is the sole producer of every end value and emits it on **every** run, not only on breach;
        every other helper transcribes with corroboration; `git write-tree` outside that helper is
        a stated non-goal on all routes. An implementer who rebuilds the tree at write time records
        content no reviewer saw;
      - the ordering constraint: **D1 before D4**, because step 0 reads what D1 writes. D3 is
        independent and could ship first alone; it alone fixes shape 4;
      - **`.cwf/lib/CWF/TaskState.pm` is the main site**, not the helpers — it owns
        `review_complete`/`_judge_round`, the digest, the anchor accessors, `%REVIEW_TERMINAL` and
        `%REFUSE_VOCABULARY`. A hash refresh planned from the helper list alone misses it;
      - the instruction that the follow-on's plan declares `- **Deletes**: @UNTRACKED_TO_RESET`
        (and the restore subs by name) so `plan-mechanical-check` sweeps for stray references;
      - the **allowlist posture**: the automatic end is written by `cwf-checkpoint-commit`, so no
        new grant is needed and the seed stays `Bash(…/cwf-record-code-review-disposition
        --halt:*)` only. That grant is narrow because `--halt` records a bar while the other routes
        discharge one. Any design needing a new always-run disposition route is a **change of
        security posture** requiring its own decision.
- [ ] `add` the deferred entry: implement **D5 and D8** together. Entry condition: **a task that
      creates a subtask at its own mark** (not "a chain that chains" — the earlier wording predated
      the adoption condition). Its body cites D5's path-constraint bullet so the constructed-path
      and symlink-refusal constraints travel with a deferral of unbounded duration, and records
      that D8 requires a **new disposition state** plus `%REFUSE_VOCABULARY` membership with a
      paired `closure_refusal` clause — a state-machine change, not a flag.
- [ ] Hand-edit `BACKLOG.md:11572` — "A re-run within a phase re-reviews the whole phase, because
      the anchor never moves" — subsumed by D4, retire **on implementation**.
- [ ] Hand-edit `BACKLOG.md:2092` — "security-review-changeset --wf-step=testing-exec misses
      tracked-file changes on re-execution" (the Task 231 entry; it **does** exist standalone,
      distinct from the shape-4 bullet inside this task's seed entry) — subsumed by D3, retire
      **on implementation**.
- [ ] Hand-edit `BACKLOG.md:11024` — "the review capture hook stores a reviewer's post-hand-back
      acknowledgement instead of its report" — narrowed to the capture path; D7 settles the
      verdict-credit half, the capture defect is untouched and independently live.
- [ ] `backlog-manager validate --all` passes.

**Do not run `backlog-manager retire` in this task.** "Retire on implementation" means the
follow-on retires them; `retire` moves an entry to `CHANGELOG.md`, so running it now would read
as "done" and lose the fix with the entry. All three stay **active** until the follow-on ships.

### Step 2: Glossary and hash refresh (FR8)

- [ ] **Pre-refresh verification, before anything else.** Per
      [Pre-refresh verification](../../.cwf/docs/conventions/hash-updates.md#pre-refresh-verification):
      `git log --oneline <last-hash-set-commit>..HEAD -- .cwf/docs/glossary.md` and confirm the
      intervening commits are the known intended modifications. Record the result. This guards a
      **different** failure from the blanket-recompute ban: a per-file refresh that silently
      absorbs pre-existing unreviewed drift into the new signature. `validate` clean afterwards is
      exactly what such a refresh would also produce, so the check only works before.
- [ ] **Restore the write bit, then put it back.** `.cwf/docs/glossary.md` is recorded
      `permissions: "0400"` and sits on disk `-r--------`. Editing needs the write bit; leaving it
      at `0600` carries a bit outside the `0400` mask and **fails the ceiling check**. After the
      edit, restore `0400` — or run `cwf-manage fix-security`, which clamps `actual & recorded`
      and never raises a bit. Fix-on-sight, not deferred to discovery at validate time.
- [ ] Add **four** terms — *review window*, *mark*, *review end*, *disposition coverage* — and
      revise **five** existing ones: *review anchor* (distinguish the anchor from the window
      start), *changeset context* (legend gains a record type), *code-review waiver* ("alone among
      the dispositions" becomes false), *off-record evidence marker* (its stated consequence no
      longer follows from its stated fact once step 0 exists), *halt discharge* (D7 now depends on
      its "not evidence of review" rule). Wording is drafted in
      [Terminology (FR8)](c-design-plan.md#terminology-fr8).
- [ ] **The `mark` entry must disambiguate against the `-marker` family** — `run marker`,
      `writer marker`, `off-record evidence marker`, and `cwf-mark-off-record-evidence`, which uses
      "mark" as a *verb* for writing one of those. If the entry cannot carry that weight, rename
      the concept per the design's fallback; the collision is real and this is the cheapest moment.
- [ ] Add the four new terms to the glossary's own `## Index` anchor list.
- [ ] Refresh `script-hashes.json` **for `glossary.md` only**, in the same commit. Mechanism, per
      [How (mechanical, in order)](../../.cwf/docs/conventions/hash-updates.md#how-mechanical-in-order):
      `sha256sum .cwf/docs/glossary.md`, then edit
      that one `sha256` value in the `alignment-glossary` entry. **Never a blanket recompute** —
      that turns a tampering signal into a no-op. A prohibition with no named alternative is where
      a blanket recompute gets reached for, so the alternative is named.
- [ ] `cwf-manage validate` clean. Load-bearing, not a formality: a recorded file changed. Note
      `cwf-checkpoint-commit` also runs validate, but **non-fatally** (it warns and continues), so
      this explicit run is the one that actually gates.

### Step 3: Artefact verification

Not a repeat of Step 2's integrity gate — this is the **first** pass over artefacts that did not
exist until this phase created them. `c-`'s `[x]` against FR7 and FR8 records *intent*, not an
artefact, so without this the phase could complete having added two of three terms, or revised
neither existing entry, with every box ticked.

- [ ] All four new terms are present in `.cwf/docs/glossary.md` and in its `## Index`; all five
      revised entries are revised; the `mark` entry disambiguates against the `-marker` family.
- [ ] All three subsumed entries carry their disposition, and the two new entries exist with the
      bodies Step 1 specifies — in particular the producer rule and the `TaskState.pm` site in the
      follow-on entry, and the D8 state-machine note in the deferred one. Those facts exist nowhere
      else that a follow-on planner will read.

**For `e-` to plan**: AC1 has two conjuncts — an artefact meeting each (D) requirement's own
`*Acceptance*` clause, **and** `g-testing-exec.md` citing where. The citation half is what makes
the gate checkable by someone who was not in this session, so `e-` must name where each (D)
citation lands. `c-`'s open residual **FR5(a)** — the post-design window for Task 275 measured
line-for-line — is `e-`'s to plan; it is named here so it does not evaporate between phases.

## Carry into j-

Material for `/cwf-retrospective`, with its sources, because a fresh session running `j-` will
have none of this in context:

- **All three evidence-loss rounds, by two distinct mechanisms** — `b-` 4 of 5 and `c-` 4 of 5
  (capture hook storing `Report delivered.`, a different lens surviving each time), and `d-`
  **5 of 5**, the largest and the only one with a new mechanism: a post-MAP
  `plan-mechanical-check` re-run sweeping the round's reports. Sources: the preserved reports
  under `plan-reviews/requirements/*/` and `plan-reviews/design/*/`, the `## Plan Review` blocks
  of `b-` and `c-`, and [Plan Review](#plan-review--implementation) in this file for the `d-`
  round, whose reports exist nowhere else.
- **The figure correction and the ancestry finding** —
  [Task 275 measured](c-design-plan.md#task-275-measured-fr5a): 5522/261 against the entry's
  5326/255; subtask window starts are *descendants* of the parent's, not ancestors.
- **This task's own window behaviour** as the fifth data point `a-`'s Risk 4 anticipated.
- **The `§ "Heading"` citation regression**: `a-`, `b-` and `c-` were authored using the citation
  form `docs/conventions/cross-doc-references.md` records as superseded by Task 253. `d-` uses
  markdown links. The committed phases were left as-is rather than hand-re-entered; the existing
  backlog entry on purging that notation from the live surface is the place this belongs.

## Handoff — specification for the follow-on task

**The specification is `c-design-plan.md`, not a copy of it here.** The follow-on implements
[Component Overview](c-design-plan.md#component-overview) and
[Interface Design](c-design-plan.md#interface-design) under the constraints in
[Key Decisions](c-design-plan.md#key-decisions) (D1–D4, D6, D7, D9) and
[Adversarial Cases](c-design-plan.md#adversarial-cases-fr4), sequenced per
[Sequencing](c-design-plan.md#sequencing--an-owner-decision) — **D5 and D8 deferred to a second
task**.

Naming Key Decisions and Adversarial Cases is not padding: the security-bearing *preconditions*
live there, not in Component Overview or Interface Design — D2's `scratch_dir()`-derived,
created-fresh, refuse-if-symlink-or-inside-`.git` temp index; D4's `cat-file -t` type check and
`<commit>^{tree}` normalisation; D6's digest-verify-before-use. A handoff that calls itself the
specification and points only at the *what* is how those get lost.

An earlier draft restated the whole design as a nine-row table. That was a second,
un-authoritative home for content whose rationale only exists in `c-`, and the review found it had
**already lost constraints** in the re-expression. One extra file open is cheaper than a
re-derivation that goes wrong.

**The facts that exist only here are carried in the follow-on's `BACKLOG.md` entry body** (Step 1,
bullet 1) — the producer rule, the `TaskState.pm` site, ordering, the `Deletes` declaration, and
the allowlist posture — because the follow-on is planned from that entry, not from this file.
Nothing routes a planner here.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decomposition Check
- [ ] **Time**: >1 week? — No; this task's own implementation is two document edits.
- [ ] **People**: >2 people? — No.
- [ ] **Complexity**: 3+ distinct concerns? — No. Two document edits (backlog dispositions,
      glossary + hash refresh); the handoff is a pointer, not work done here.
- [ ] **Risk**: high-risk components needing isolation? — No; nothing executable ships.
- [ ] **Independence**: can parts be worked separately? — No.

**Verdict**: 0 of 5. Do not decompose. The follow-on task is already scoped as a separate task by
the owner's Option B decision, which is the decomposition that mattered and it has been taken.

## Plan Review — implementation

Plan revision reviewed: `705ba195b2770f76bda3275d6f2acf72b6255479`
Run key: missing — see below

**Round-level note — the author destroyed this round's captured evidence.** All five reviewers ran
to completion and handed back well-formed `state: findings` blocks, and every finding below was
applied to this file. But after the MAP returned, the author re-ran
`plan-mechanical-check --plan-type=implementation` to re-verify a corrected path. That helper
**owns the plan-family run boundary**: it sweeps the previous run's reports for the plan type and
rewrites the run marker. Running it with the round already complete deleted all five `.out` files
and orphaned the marker.

`plan-review.md` states this ordering constraint explicitly — *"All of step 0 completes before the
MAP launches, and that ordering is load-bearing rather than merely tidy"* — so this was a
documented hazard walked into, not an unlucky interaction. `security-review-classify` now reports
`missing:` ×5 with `run-attribution: ledger-unavailable`, and `review-report-preserve` recorded
`preserved 0 of 5`.

**Consequences, stated plainly**: the five lens reports for this round are **unrecoverable from
disk**. No report body is preserved and no run key was allocated for a preserved set. The
`Summary:` lines below are transcribed verbatim from the in-session hand-backs; nothing else of
the reports survives. The states are `capture-absent` because that is what the classifier found —
they are *not* `findings`, even though findings is what the reviewers returned, because this
record must not assert evidence that no longer exists.

This is the third consecutive round to lose reviewer evidence (`b-`: capture hook, 4 of 5; `c-`:
capture hook, 4 of 5; `d-` round 1: author error, 5 of 5).

**Round 1's findings, per lens, recorded here because this is their only surviving home.** A
`Summary:` line alone cannot tell a fresh-context reader what was applied; the preserved reports
that would normally carry an `# Author Response` disposition list do not exist for this round.

- **Improvements** — (1) handoff table was a second, un-authoritative home for `c-`'s component
  list: **applied**, table replaced by pointers. (2) `j-` scheduled as implementation work:
  **applied**, demoted to [Carry into j-](#carry-into-j-). (3) Step 3's AC1/AC2 re-check was a third pass:
  **applied then partly reversed** in round 2 — see round 2, which showed the artefact check is a
  *first* pass, not a third. (4) FR8 deferred without an owner decision: **surfaced**, owner chose
  to ship the glossary here.
- **Misalignment** — (1) `j-retrospective.md` is phase `j`'s file: **applied** (reached
  independently by robustness and improvements). (2) hand edits where `backlog-manager` exists:
  **applied**, then corrected in round 2 once `modify`'s `--priority`-only limit surfaced.
  (3) retired `§ "Heading"` citation form: **applied** in `d-`; `a-`/`b-`/`c-` left as-is and
  carried to `j-`. (4) full repo path for a sibling wf file: **applied** (moot once `j-` left the
  list).
- **Robustness** — (1) FR8 (D) acceptance excluded by the plan's own scope: **applied** via the
  owner decision. (2) Step 3 dropped AC1's citation conjunct: **applied**. (3) `c-`'s FR5(a)
  residual had no home: **applied**, named as `e-`'s. (4) Step 2 wrote `j-`: **applied**.
  (5) Step 1 ordering — dispositions written before the entry they cite: **applied**, reordered.
  (6) unqualified "hash refresh" invites a blanket recompute: **applied**, named
  `hash-updates.md` and the prohibition.
- **Security** — (1) row 5 dropped the digest-verify and tree-type preconditions: **applied**,
  and round 2's pointer list now names Key Decisions and Adversarial Cases. (2) follow-on entry
  named only D1/D3/D4/D7, omitting the security-bearing D2 and D6: **applied**, entry body cites
  D1–D4, D6, D7. (3) row 3 omitted the temp-index path derivation: **applied**. (4) allowlist
  reasoning had no carrier: **applied**, now in the follow-on entry body. (5) deferred D5 entry
  lost D5's path constraints: **applied**.
- **Best-practice** — (1) `(start, reason)` tuple's scalar-context value is silently the reason:
  **applied**, recorded in `c-` D6 as a hashref return with a scalar-context test case. (2) row 7
  buried the retraction of the "strictly wider" guarantee: **applied**, `c-` now requires it under
  the doc's caveat heading.

## Plan Review — implementation (round 2)

Round 2 ran on the revised file after every round-1 finding was applied, so it is a genuine second
review rather than a re-run for the record. It found nine further defects, including two that
would have failed at execution — `backlog-manager modify` cannot edit entry bodies, and the
glossary is recorded `0400` so the step would have failed its own integrity gate. Four of five
lenses independently required the `hash-updates.md` pre-refresh check.

One finding was **rejected**: the improvements lens reported that no standalone Task 231 entry
exists and that the item is only a bullet inside this task's seed entry. Checked — the entry
exists at `BACKLOG.md:2092`, and the shape-4 bullet inside the denominator entry is a separate
thing (the content was folded in; the standalone entry was marked subsumed). The robustness lens
had it right, and Step 1 now cites the line explicitly.

Plan revision reviewed: `8238fd9912b8715c8f01c352fd753a9bf9167b0f`
Run key: `8238fd9912b8-1789734243`

**Capture: 4 of 5 lost again**, same hook defect as `b-` and `c-`; the **security** lens captured
intact (5218 bytes). Summaries below are verbatim from the hand-backs; the four bodies are the
acknowledgement string, annotated in each preserved file's `# Author Response`.

### Improvements Review

**State**: error

error: capture stored the post-hand-back acknowledgement, not the report

Summary: the backlog step instructs a helper sub-command that only edits priority, so three body edits cannot be done as written; a validation step repeats the preceding step's command; and the handoff facts that exist nowhere else sit outside the backlog entry the follow-on is actually planned from

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/implementation/8238fd9912b8-1789734243/improvements.md`

### Misalignment Review

**State**: error

error: capture stored the post-hand-back acknowledgement, not the report

Summary: four new cross-file references use the retired section-sign citation form (one of them malformed) while the same plan uses the preferred link form elsewhere, and the glossary hash refresh step drops the per-file pre-refresh git-log verification its own cited convention requires

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/implementation/8238fd9912b8-1789734243/misalignment.md`

### Robustness Review

**State**: error

error: capture stored the post-hand-back acknowledgement, not the report

Summary: the backlog step directs a helper subcommand that cannot edit entry bodies so three boxes are unexecutable, the glossary hash refresh omits the mandated pre-refresh drift check, and no step verifies the two deliverable requirements' artefacts once this phase creates them

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/implementation/8238fd9912b8-1789734243/robustness.md`

### Security Review

**State**: findings

Summary: the glossary edit targets a file recorded read-only, and the plan never restores the mode or verifies the digest before refreshing it, so the step's own integrity gate fails and an unreviewed drift could be absorbed

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/implementation/8238fd9912b8-1789734243/security.md`

### Best-Practice Review

**State**: error

error: capture stored the post-hand-back acknowledgement, not the report

Summary: applied reviewer findings survive only as one-line summaries with no per-finding disposition recorded, so a fresh session cannot reconstruct them; the hash refresh also skips the required pre-refresh history check

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/implementation/8238fd9912b8-1789734243/best-practice.md`

### Improvements Review

**State**: capture-absent

capture-absent: reports swept by a post-MAP `plan-mechanical-check` re-run (author error)

Summary: the handoff table re-states the design's component list in a second, un-authoritative home; a retrospective-writing step is scheduled into the implementation phase where the workflow already owns it; and a deliverable-labelled glossary requirement is deferred to a follow-on without an owner decision, leaving its acceptance unmet here

### Misalignment Review

**State**: capture-absent

capture-absent: reports swept by a post-MAP `plan-mechanical-check` re-run (author error)

Summary: the plan has the implementation phase writing the retrospective file that phase j owns, and edits BACKLOG.md by hand although the backlog-manager helper already supplies add/modify/retire; two new cross-doc references use the retired section-sign form

### Robustness Review

**State**: capture-absent

capture-absent: reports swept by a post-MAP `plan-mechanical-check` re-run (author error)

Summary: a requirement marked deliverable-in-this-task has its acceptance (a glossary entry plus hash refresh) explicitly excluded by the plan's own scope, so the validation step cannot pass; a validation box also drops half its criterion, one design residual has no home, and the evidence step targets a file this phase may not write

### Security Review

**State**: capture-absent

capture-absent: reports swept by a post-MAP `plan-mechanical-check` re-run (author error)

Summary: the handoff spec that is the follow-on task's only planning input drops the digest-verify and tree-type preconditions that make a narrowed window safe, omits where the temp index path comes from, and loses the reason the review-disposition allowlist grant may stay narrow

### Best-Practice Review

**State**: capture-absent

capture-absent: reports swept by a post-MAP `plan-mechanical-check` re-run (author error)

Summary: handoff specifies a bare tuple return whose scalar-context value is silently the reason rather than the start, and schedules the withdrawal of a relied-on "strictly wider" guarantee as prose rather than a surfaced caveat

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None — round 1's evidence was destroyed and round 2 was re-run to replace it; see
[Plan Review — implementation (round 2)](#plan-review--implementation-round-2)

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Executed in `f-`. All planned steps ran; one step proved insufficient as written — Step 3's
artefact verification was an existence check only, and a consistency pass had to be added
and run after four of five `f-` lenses found that the new glossary entries asserted unbuilt
machinery in the present indicative.

This phase ran twice (`cff9c639`, `25fe0268`) and **lost review evidence both times, by two
different mechanisms**: round 1 recorded 4 of 5 lenses `error` (the capture hook stored the
post-hand-back acknowledgement), round 2 recorded 5 of 5 `capture-absent` after a post-MAP
`plan-mechanical-check` re-run swept the reports — author error, not a tool defect.

## Lessons Learned
- **Never re-run `plan-mechanical-check` after the review MAP.** It owns a run boundary and
  the re-run is destructive. `security-review-classify` is read-only and safe to re-run; the
  two are easy to conflate and the consequences are opposite.
- A plan step that names *what to check* but not *what the check establishes* will be
  implemented as the cheapest reading of it. "Verify the artefact" became "confirm the
  artefact exists". Stating the property being established, not the action, is the fix.
- Three lenses independently found that `backlog-manager` cannot edit entry *bodies*, which
  made three of this plan's boxes unexecutable as written. That gap is still open and is
  the proximate cause of the `BACKLOG.md` paragraph splice later found in `g-` Pass 2.
- This file uses the retired `§ "Heading"` citation form in places. Left as written; the
  regression is recorded in `j-`.
