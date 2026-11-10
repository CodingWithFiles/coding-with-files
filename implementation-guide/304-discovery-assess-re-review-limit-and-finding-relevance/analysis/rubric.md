# Rubric (Task 304)

**Versions in force**: grades, moot, class, rework and dispositions are v2 (the
`rubric_version` column of `judged/classification.tsv`). Escape triage and attribution
are v3.1: every row of `judged/escapes.tsv` was judged again under it, so the file holds
one version and carries no column for it. v4 was tested and not applied (§ Escape triage
(v4)).

**rubric_version**: 2, committed before the two-pass draw and before any grade (AC4).
The judgement rules are in `c-design-plan.md` § D8 at `5f201d8d`. They are restated
here because a grader applies them row by row, and they are what a grader gets inline.
Any change makes a new version with its reason, and rows graded under an earlier version
are graded again. v1 graded nothing (§ Superseded: v1).

**v3** (2026-11-09) changes escape triage and attribution only, and adds the
superseded-Waive rule to Bore-out. Reason: the owner blind rating (D11) disagreed with
the model on 8 of 10 attributions and 6 of 11 triages, both over the 20 % line. The
rules below are the owner's, taken from the reasons given for each rating. Grades,
rework and dispositions stay at v2. Every triage and attribution is judged again under v3.

## Grade
One of:
- `invalid`: wrong, or does not apply to the text it cites;
- `minor`: valid, but the fix costs more than it is worth;
- `major`: valid and worth its fix, judged against R1–R4 and security.

The cost test: would a reasonable maintainer, knowing how big the fix is, make this
change in this task? Grade the finding's main claim. A side remark neither makes a
finding nor rescues one.

A finding whose cited text cannot be recovered (the packet says `cited: unavailable`) is
`ungradeable`. It is never guessed.

## Moot
`yes` or `no`. Yes means the item, feature or method behind the finding could be removed
without compromising the task's or the project's goal. Give the cause in one line
(`moot_cause`, no tabs or line breaks). With `no`, `moot_cause` is `-`.

## Class
One open label: lower case, hyphenated, at most 4 words (for example `stale-cross-ref`,
`unvalidated-input`). Labels are merged into classes in `judged/classes.tsv` before any
rate is computed. The merge is committed and sees no outcome columns.

## Rework class
For rounds after the first:
- `new-code`: the finding hits text the previous round's fix introduced;
- `old-code`: the text was already there;
- `oscillation`: the finding reverses an earlier fix;
- `undeterminable (<reason>)`.

A class an Author Response already records (from 302.5 on) is taken as recorded, with
`rework_source` = `recorded`. Otherwise it is judged in a rework packet (finding, cited
text, the previous round's fix diff), with `rework_source` = `judged`.

## Worked examples
All are from Task 304's own plan reviews. Task 304 is out of scope (`c-` D3), so no
example is also a graded item. Each grade below is the grade, not the disposition: an
applied finding can still be `minor` or `invalid`.

- **major**:
  - d- `8ed5012f875c-1794060097` robustness-1: grade and rework packets share one id,
    so a "one row per id" merge rejects every finding past round 1. As planned, Pass 1
    would have failed. The fix is a key change. Major.
  - b- `2daac5f3313f-1794058619` robustness: a sample of single findings cannot replay
    the remaining-risk rule or Re-review bore-out, because both need whole graded
    rounds. Without the fix, FR5 has no answer. Major.
- **minor**:
  - c- `1c4a3f98d970-1794059349` best-practice-1, the part that asks for a grader agent
    definition with project instructions dropped. The limit it names is real. But the
    fix sits outside the task directory, which the Constraints forbid, and the owner
    blind rating already counters it. The fix costs more than it is worth. Minor.
  - d- `1c4a3f98d970-1794051360` improvements-3: process history placed in a plan
    section. It is valid, but the change makes no difference to what exec does. Minor.
- **invalid**:
  - c- `aba29fd90372-1794009625` improvements-1, main claim: the two ref snapshots'
    hashes "can never be equal, because this task's own branch ref moves". D12 compares
    the snapshots without this task's branches, so the claim does not apply to the
    text it cites. (The fix was applied for its other reason, which shows that grade
    and disposition are separate.) Invalid.
  - Only one clear `invalid` exists in Task 304's reviews; `f-` records the shortfall.
    Shape of a second one: a finding that calls a cross-reference stale when the cited
    line already says what it asks for. Invalid.
- **moot: yes**: d- `1c4a3f98d970-1794051360` improvements-1: `draw-sample --merge` is
  built ahead of an extractor fix that may never happen. The finding's cause is the
  merge mode itself, and removing it costs the goal nothing. The fix did remove it.
  `moot_cause`: `planned merge mode with no current use`.

## Disposition class (the outcome is grade × disposition class)
There is no precedence order. Each canonical disposition maps to one class:

| disposition class | canonical dispositions |
|-------------------|------------------------|
| applied | `applied` |
| deferred | `backlog`, `raised`, `deferred` (a finding-level verdict) |
| not applied | `declined`, `waived` (D6 rule 4: an owner choice only) |
| underivable | `unrecorded`; `pending` until judged |

Escape is a separate boolean column. Security-lens rows are reported in a table of their
own, outside the invalid, minor and gold-plating rates.

## Bore-out (FR5)
Derived by `derive-and-replay`, never judged:
- a **Re-review** is borne out when its next round, graded in full, holds a `major` or any
  security-lens finding. It is not borne out when every finding in that round is graded
  and none is either;
- a **Waive** is borne out when no true escape is attributed to its phase;
- `undeterminable`, counted per cause, when:
  - the decision cannot be placed, or there is no later round;
  - that round has a lens that is not terminal or is `uncounted` (D9);
  - that round has an `ungradeable` finding and no `major` or security finding;
  - for a Waive, the task has an `unclear` triage or an `unattributable` `yes` escape;
  - the escape window is incomplete (under 30 days).
- a **superseded Waive** (the owner waived, then replaced it with a Re-review, so it never
  closed its phase) is judged by the round its replacement caused: borne out when that
  round holds no `major` and no security-lens finding, not borne out when it holds either
  (v3, owner ruling).
- an `overruled` escape counts against a Waive of its phase: the Waive decided the
  finding it overrode.

## Escape triage (v4)
v4 (2026-11-09) encodes the owner's trade-off, fitted to the owner's 47 triage and blame
ratings after the v3.1 judges disagreed on the fresh sample (triage 9 of 15, blame 8 of
10). The owner's principle: CwF exists to stop bad plans and bad code at source, but it
must earn its keep, so an important defect must be dealt with and a minor one is the
agent's call. v4 is tested against those same 47 ratings, so agreement is an upper bound,
not a validation. v3 below is kept for the record.

The question, per candidate: is this an escape for the candidate task? Apply in order;
the first rule that decides, decides.
1. **Goal narrowed without asking: `yes`.** The agent dropped or narrowed part of the
   owner's explicit request or the task's stated goal, and no recorded owner instruction
   covers it. A BACKLOG entry does not cure it.
2. **Not this task's: `no`.** The defect is in another task's work that this task never
   touched or triggered; or the match is spurious (a count, a process note); or the task
   only observed or measured an older defect (met it in review tooling, cited it as
   evidence) without changing the defective mechanism.
3. **Inherited, but made its own.** If the defect predates the task but the task changed
   or extended the defective mechanism, made it bite, or tripped on it in its own tests or
   rollout, treat it as the task's own and go on to rules 4–6.
4. **Not important: `no`.** Trivial performance, test niceties and ambiguous
   maintainability (duplication, naming, style) are the agent's call, however they were
   handled.
5. **Important and the task's own.** Important means correctness, security, outsized
   performance, or a false claim in a delivered record.
   - A fix that was cheap and within the task's scope, deferred anyway: `yes`, even with a
     BACKLOG entry.
   - A fix that was outsized or outside the task's scope, raised with the owner or recorded
     as a BACKLOG entry with a real fix: `no`.
   - Dropped with no record: `yes`.
6. **A discovery task** has no code to fix: raised with the owner or recorded as BACKLOG
   is `no`.

`unclear (<reason>)` when the evidence does not settle a rule (for example, a defect
designed in one task and coded in another).

## Escape attribution (v4)
For each `yes`, one value. The v3 rules 1–7 below still apply, with rule 4 replaced:
- **Overruled, named or neither.** When a reviewer finding of the blamed phase named the
  defect:
  - deferred in full (BACKLOG, raised, accepted) with no fix in the task: `overruled:<lens>-<n>`;
  - acted on, but the fix fell short of the defect (applied narrower, partly fixed):
    `<lens>-<n>`;
  - when no finding named it: `phase-only`, with the lens that should have caught it.

## Escape triage (v3)
Superseded by v4. The question, per candidate: is this entry a defect that a review of the candidate task
could have caught?

`yes` when any of these holds:
1. The defect is in what the task delivered, including a gap in a discovery task's own
   deliverable (a target it found and did not file).
2. The task changed or extended the defective mechanism without fixing it.
3. The task's change made a latent defect bite, and a reviewer asking "what does this do
   to existing cases?" could have seen it.
4. The defect surfaced during the task's own work: its tests, its rollout or its review
   process tripped it.
5. A reviewer of the task raised it as a valid finding and it was dropped without the
   owner's explicit approval or a BACKLOG entry. A valid finding whose fix is too large is
   put to the owner or deferred to a BACKLOG entry, never discarded by the author alone.

`no` when:
- it is unbuilt or narrowed scope: a feature the task did not build, even one dropped
  without asking the owner;
- the entry predates the task, and the task only added evidence to it;
- the match is spurious: a count, or a process note such as "as in Task N";
- it is a defect in another task that this task never touched or triggered.

`unclear (<reason>)` when the text is not enough to decide.

A defect the owner chose to defer or accept is still `yes`: attribution records it as
`overruled`, so it is counted apart from review misses rather than lost.

## Escape attribution (v3)
Rule 4 is superseded by v4 above; the rest still apply. For each `yes`, one value:
1. **Root cause, not symptom.** Attribute to the earliest reviewed phase that wrote the
   defect's cause. A requirement that caused it is `b`, even when a later phase's reviewers
   flagged its consequences.
2. **Scope beyond the request.** A requirement or plan the agent drafted that goes beyond,
   or against, the owner's explicit request or the task goal is attributed to the phase
   that wrote it.
3. **Match by substance.** A finding that names the same defect, even in part or in
   passing, is the named finding (`<lens>-<n>`), not `phase-only`.
4. **Overruled.** A finding that named the root defect, followed by the owner's informed,
   recorded decision against it (deferred, waived or accepted), is `overruled`, with that
   finding named. It is not a review miss. A finding about consequences only does not
   make it `overruled`.
5. **The checking phase.** A plan contradicted by the results of the phase that executes
   it (a test plan its own test execution refutes) is attributed to that executing phase.
6. **Should have caught.** A `phase-only` value names the lens that should have caught it.
7. **Inherited defect** (v3.1, owner ruling 2026-11-09). When the cause predates the
   candidate task (a `yes` under triage rules 2–4), attribute to the reviewed phase of the
   candidate task that touched, extended or triggered it: the phase whose reviewer could
   have asked "what does this do to existing cases?". Rules 3, 4 and 6 apply to it as to
   any other phase.

`unattributable` only when no reviewed phase of the candidate task wrote, touched or
triggered the cause (for example, a defect met only in a phase with no review rounds).

v3.1 reason: under v3 alone, 108 of 221 `yes` escapes came back `unattributable` because
the task did not write the old code it touched, which left most Waives undeterminable.
Only the `unattributable` rows are judged again under rule 7.

## False negatives
- An `old-code` finding in round r counts as one miss for each of rounds 1…r−1 of its lens
  in that phase. Misses are reported per lens and per band of the missing rounds.
- True escapes are reported per phase and era (D10).

## Verdict-word mapping (D6)
The first word of an Author Response verdict, as `survey-responses` counts it
(`data/verdict-words.tsv`), to a canonical disposition:

| canonical | words |
|-----------|-------|
| `applied` | applied, partly, partially, resolved, documented, recorded, verified, stated |
| `declined` | rejected, declined, refuted, moot, superseded, held, kept, noted, not, no, none, false |
| `raised` | raised, put, escalated, surfaced, owner |
| `backlog` | backlog |
| `deferred` | deferred |

Any other word (e.g. `accepted`, `all`, `both`, `n`, `the`) is **unmapped**. It is
counted, and the finding is judged as D6 rule 3 (`author-response-judged`), never given a
default.

## Superseded: v1
Committed at `627be9b7`; it graded nothing. It judged importance 0–3 × likelihood 0–3
with threshold T = 3, removability `none`/`remove-cause`, and derived outcomes through a
first-match table (`needed-fix`, `gold-plating`, `correctly-waived`, …). It was replaced
because the owner asked for a light first pass: one grade per finding, crossed with
disposition, and no precedence order.
