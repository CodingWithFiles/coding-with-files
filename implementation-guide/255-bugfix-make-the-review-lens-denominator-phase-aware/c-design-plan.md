# Make the review-lens denominator phase-aware - Design
**Task**: 255 (bugfix)

## Task Reference
- **Task ID**: internal-255
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/255-make-the-review-lens-denominator-phase-aware
- **Template Version**: 2.1

## Goal
Replace the fixed five-lens denominator in `CWF::TaskState::review_complete` with a
per-phase expected-lens set, so a phase that by design records fewer lenses can reach
completeness — without ever letting an unreviewed phase read as complete.

Per the owner's ruling on the BACKLOG entry's candidate fixes, the set comes from **two**
sources that compose: the phase records the roster it actually launched (D8), and a per-phase
map (D1) supplies the expectation when no roster was recorded.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Verified Ground (measured, not assumed)

- `@REVIEW_LENSES` in `.cwf/lib/CWF/TaskState.pm` is the sole denominator, consumed by the
  `review_complete` loop and — separately — by `_collect_review_states` to build the
  `%lens_of` recognition map.
- `review_complete` has exactly **one** production caller: `record_review_anchor` in
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit`. That sub runs inside a scope which
  already holds the validated phase letter (`$letter`, anchored `\A[a-j]\z` at parse time)
  and the wf file path.
- The reviewer sets, as the skills declare them today:
  - `.claude/skills/cwf-implementation-exec/SKILL.md` — five: security, best-practice,
    improvements, robustness, misalignment.
  - `.claude/skills/cwf-testing-exec/SKILL.md` — **two**: security, best-practice.
    Explicitly "the narrower two-reviewer MAP".
  - `.cwf/docs/skills/plan-review.md` § "MAP: Launch Subagents" — five lenses for
    plan-shape phases (`b`, `c`, `d`), the fifth conditional.
- **A skipped conditional reviewer leaves an absent section in the plan shape, but not in
  the exec shape.** Corrected after review — the earlier claim generalised from the exec
  shape alone:
  - **exec** — both exec skills record a section with a `no findings: <reason>` state when
    a reviewer is not launched (`.claude/skills/cwf-testing-exec/SKILL.md`, the
    best-practice Prep branches). Absence therefore still means "died before writing".
  - **plan** — `.cwf/docs/skills/plan-review.md` § "Pre-MAP resolvers" skips the fifth agent
    on a zero-match or failed `best-practice-resolve`, and its § "The section block in the
    plan file" carries **no** counterpart instruction to record the section anyway. So in an
    install with no matching best-practice docs, a correct, fully-reviewed `b`/`c`/`d` file
    carries **four** subsections. This repo has matching docs, which is why the gap is
    invisible here. D6 closes it.
- `t/checkpoint-anchor.t` builds both fixtures (`plan_block`, `exec_block`) over a hardcoded
  five-lens list, and its ~24 unit-layer `review_complete` call sites pass temp file paths
  whose basenames carry no phase letter.
- `.claude/skills/*/SKILL.md` are **not** registered in `.cwf/security/script-hashes.json`;
  `.cwf/docs/skills/plan-review.md`, `.cwf/docs/skills/security-review.md` and
  `.cwf/lib/CWF/TaskState.pm` all are. Editing the first class is free; editing the second
  costs a sanctioned hash update.

## Key Decisions

### D1 — One override entry, not a five-row table
- **Decision**: Keep `@REVIEW_LENSES` as the default denominator and add a single lexical
  override map:

  ```
  my %PHASE_LENS_OVERRIDE = ( g => ['Security', 'Best-Practice'] );
  ```

  `review_complete` selects `$PHASE_LENS_OVERRIDE{$letter} // \@REVIEW_LENSES`.
- **Rationale**: `g` is the *only* phase whose set differs. A five-row table would state the
  canonical five four times over to express one exception, and would force every existing
  `review_complete` call site in `t/checkpoint-anchor.t` to change. The override map is the
  smaller change with the same behaviour. Revised after review: the earlier five-row table
  was justified partly on fail direction, and that justification was wrong — an unknown
  letter falls back to the five lenses it cannot possibly have recorded, so it is never
  complete under either design. Fail direction is equal; change size is not.
- **Trade-offs**: Less legible in one respect — `f` and `g` are no longer side by side in a
  single table, and a reader must know the default to read the exception. Accepted: the
  in-code comment required by D4 names the default and every file that declares a MAP, so
  the exception is not orphaned.
- **Rejected alternative** — a `%PHASE_LENSES` row per phase. Rejected on change size, not
  on safety.

### D2 — The phase is passed in, and a missing one is a caller bug
- **Decision**: `review_complete($file_path, $repo_root, $phase_letter)`. The caller supplies
  the letter it already validated. The two failure modes are **separated**:
  - **absent or not a single `a`–`j` letter** → `croak`. This is a caller-contract
    violation, not an answer.
  - **valid letter, phase has no review concept or record is incomplete** → return false, as
    today.
- **Rationale**: Explicit over implicit. Deriving the letter from a basename would re-infer
  information the caller already holds and would silently mis-key on v1.0 filenames
  (`plan.md`, `design.md`) that carry no letter. The croak split is the review's correction
  to an earlier "always return false" rule: a silent false for a forgotten argument produces
  a permanently stalled anchor that is indistinguishable from a legitimately incomplete
  phase — the exact shape of the defect Task 254 spent a task diagnosing. `croak` is *more*
  fail-closed than a silent false, so the fail-wide invariant is preserved, and the blame
  lands at the call site. `Carp` is core.
- **Trade-offs**: A future caller that forgets the argument now dies rather than degrading.
  That is the intent: there is exactly one caller, in-repo, and a die is testable.

### D3 — Recognition stays global, and every recorded lens must be terminal
- **Decision**: `_collect_review_states` keeps recognising all five lens names. Completeness
  requires the **union** of two conditions: every lens in the phase's expected set is present
  and terminal, **and** every recognised lens actually present in the record is terminal.
- **Rationale**: Recognition and requirement are different questions — a `g-` file that
  records a `## Robustness Review` should still be parsed. But requiring only the expected
  set would be a **narrowing**, which this design forbids: today a `g-` file carrying
  `## Robustness Review` / `**State**: error` reads incomplete and the anchor holds; under an
  expected-set-only rule it would read complete and the anchor would advance past a recorded
  error. The union rule keeps that case incomplete while still letting `g` complete on its
  two declared lenses, which is the bug being fixed. Revised after review; it costs one extra
  pass over the collected states and removes a residual rather than accepting one.
- **Trade-offs**: A phase can be made incomplete by a lens outside its own MAP. That is the
  correct direction — a recorded non-terminal state is evidence of an incomplete review
  wherever it appears.

### D8 — The phase records the reviewer set it actually launched; the map is the fallback
**Owner's decision.** The BACKLOG entry this task came from carries a
*"Candidate fixes (owner's call — these differ in kind)"* section that was not read when D1–D7
were written. The owner has ruled: candidates **(1) and (2) together**, which the entry itself
says compose — *"the map gives the expectation, the recorded line gives the evidence."*

- **Decision**: each reviewing phase records, into the wf file it is completing, the reviewer
  set it actually launched — the **same value it already passes** to
  `security-review-classify --expect`. The denominator is then
  **`map ∪ recorded roster`**: the recorded line may only *widen* the expectation, never
  shrink it.
  - **Where**: `- **Reviewers launched**: <lowercase names, comma-separated>` in the
    `## Task Reference` block, beside `- **Review Anchor**:`.
  - **Written by code, not hand-typed.** A `record_reviewers_launched($file, \@names)`
    writer sits beside `record_review_anchor` and reuses its
    `_task_reference_insert_point` machinery and its **single-key-replacement** rule. That
    rule exists because two `**Review Anchor**:` lines would let a reader pick the wrong
    one; the same hazard applies here, and reusing the writer removes the duplicate-line
    class **by construction** rather than by a parse rule. The skills call the helper; they
    do not format markdown.
  - **Vocabulary**: the lowercase reviewer names — exactly what `--expect` takes. The
    lowercase→heading bridge **already exists** as `%lens_of` in `_collect_review_states`
    (`map { lc($_) => $_ } @REVIEW_LENSES`), and `lc` over the five headings is precisely
    `CWF::Common`'s `@CHANGESET_REVIEWERS`. Hoist `%lens_of` to file scope and use it for
    both jobs — mapping and validating. **No bridge is added to `CWF::Common`**, which would
    have been the third copy this decision claims to avoid; `CWF::Common` therefore leaves
    the changeset entirely.
  - **The two lists are pinned by a test, not by a runtime dependency**:
    `[sort map { lc } @REVIEW_LENSES]` must equal `[CWF::Common::changeset_reviewers()]`.
    One assertion, no new inter-module coupling, and it converts D4/R3's "convention, not a
    check" into an actual check for the roster half.
- **Rationale**: the map states what *should* have run; the recorded line states what *did*.
  The BACKLOG entry's own words are *"the map gives the expectation, the recorded line gives
  the evidence"* — **composition, not precedence**. An earlier draft of this decision made the
  recorded set *override* the map, and three independent lenses converged on the same
  objection: under override, the only way the recorded set can differ from the map is by
  omitting a lens for which no section exists, which happens only when a skill deviated from
  its instructions or died mid-record — so override's entire behavioural delta is to make a
  broken run read complete. Union costs nothing on any case below and removes that channel.
- **Absent line ⇒ the map alone, not incomplete.** The entry's stronger phrasing —
  *"no denominator recorded" must read as incomplete* — is **rejected**, with the reason
  stated: every wf file written before this task carries no such line, so that rule would
  make every phase of every in-flight task incomplete at once. Safe (wide) but useless — it
  stalls every anchor, which is the symptom this task exists to remove. This is not
  self-certification: the map is an independent expectation, so an unrecorded phase is judged
  exactly as D1 alone judges it.
- **A line that is present but does not parse ⇒ incomplete, and says so.** Empty, naming
  anything outside the roster, or otherwise malformed. **Prohibition: a malformed roster line
  must never degrade to the map fallback**, or the fallback becomes the way to defeat the
  recorded set. It must also **emit a diagnostic naming the offending line**, surfaced in
  `cwf-checkpoint-commit`'s anchor-inherit report — a silent false here would recreate exactly
  the indistinguishable-stall symptom D2 was corrected to avoid. Warning level, not `croak`:
  this is a record defect, not a caller-contract violation.
- **Parsing is normalised, then validated**: trim each element and lowercase it before the
  roster lookup. Normalisation is not widening — the roster remains the authority — and the
  alternative is that a stray capital or trailing space stalls an anchor on an unstated rule.
- **Prohibition — the roster is written at MAP launch, from the same variable passed to
  `--expect`, and is never recomputed or amended from the reports that returned.** Recording
  it *after* reconciliation would make the denominator the set of sections present, which is
  the collapse the POD sentence D7 protects exists to forbid. It must also be written
  **before** that phase's checkpoint commit: `cwf-checkpoint-commit` commits first and
  evaluates `review_complete` against the working tree afterwards, so a line written later
  would let the anchor advance to a commit that does not carry its own denominator.
- **`--expect` is tightened to match.** It currently charset-validates each name (`[a-z-]+`)
  rather than checking roster membership, so `--expect security,bestpractice` reconciles
  cleanly today and would then be rejected by the denominator at checkpoint time — a
  diagnostic arriving nowhere near the mistake. `is_changeset_reviewer` is in the same lib.
- **The contract is declared in a hash-registered file.** Field name, vocabulary, one line
  only, absent vs malformed, and the write-ordering prohibition go in
  `.cwf/docs/skills/security-review.md` § "The anchor" — already open for D7 — and the term
  is defined in `.cwf/docs/glossary.md`, also already open. The `SKILL.md` files only say
  "emit the field as specified there". Anchor-determining behaviour must not have its only
  contract in an unregistered file.
- **Scope: all five reviewing phases, not just the exec pair.** `plan-review.md` already
  computes an `--expect` roster that genuinely varies per install, and it is the file D6 is
  editing anyway, so the record step rides a hash update already budgeted.
- **Trade-offs**: union means the recorded line can never silently correct a stale map — a
  future skill that narrows its MAP without updating the map produces incomplete files until
  the map is edited. That is the fail-wide direction, and it *surfaces* the drift instead of
  absorbing it. For a predicate gating a review window, visible fail-wide beats silent
  self-correction.

### D4 — The code is the authority; the declaring files cross-reference it
- **Decision**: `%PHASE_LENS_OVERRIDE` carries an in-code comment naming **all three** files
  that declare a MAP (`.claude/skills/cwf-implementation-exec/SKILL.md`,
  `.claude/skills/cwf-testing-exec/SKILL.md`, `.cwf/docs/skills/plan-review.md`), and
  `cwf-testing-exec` — the one phase the code special-cases — gains a pointer back, placed
  **under that skill's existing gotcha/caveat heading**, not inline in the MAP prose.
  Pointers use the backticked-path-plus-identifier form
  (`` `.cwf/lib/CWF/TaskState.pm` — `%PHASE_LENS_OVERRIDE` ``), never `path:line`, per
  `docs/conventions/cross-doc-references.md`.
- **Rationale**: Two lists cannot be collapsed into one here — the skill text is instructions
  for an agent, the code is a predicate over a record; neither can be generated from the
  other without reading prose at runtime. What can be removed is the silence. The gotcha
  placement is the review's correction: a line of prose adjacent to a MAP list is the
  buried-gotcha smell, and relying on an editor reading it is the same bet that already
  failed and produced this bug. Line-numbered pointers are excluded because they rot on the
  next edit of the module they point at.
- **Trade-offs**: Convention, not enforcement. An enforceable version — the reconcile
  helper's `--expect` roster and the denominator sharing one data file — is a larger change
  than this bug warrants; recorded as a follow-up, not built here.
  **This is a known gap against `a-task-plan.md` success criterion 5** ("has one authority")
  — the authority is single, the *statement* is not. Surfaced rather than silently redefined.

### D5 — Phases with no review concept keep their current meaning
- **Decision**: `a`, `e`, `h`, `i`, `j` take the default five-lens denominator and remain
  never-complete. No phase is given an empty expected set.
- **Rationale**: Preserved as intent, exactly as the module's POD already states — their
  content stays in the next window, and widening is the safe direction. Under D1 this needs
  no mechanism: those files record no `## <Lens> Review` sections at all, so the collected
  states are empty and the loop returns false on the first lens. **This remains a
  prohibition: an empty expected set must never be read as complete**, so no future entry
  may map a phase to `[]`.

### D6 — Fix the plan shape's absent-section gap at the record side
- **Decision**: `.cwf/docs/skills/plan-review.md` gains the instruction the exec skills
  already carry — when the conditional best-practice agent is **not** launched, record
  `### Best-Practice Review` with `no findings: no applicable best practices` (zero-match)
  or `error: best-practice-resolve failed (<stderr>)` (exit 1). `b`/`c`/`d` then genuinely
  do record five lenses and need no code special case.
- **Rationale**: Without this, a five-lens denominator makes `b`/`c`/`d` structurally
  incomplete in every install lacking best-practice docs — the same defect this task exists
  to fix, merely relocated. Fixing the record side rather than the denominator keeps the two
  shapes agreeing on what a skipped conditional reviewer looks like, and preserves the
  distinction between "not applicable" and "died before writing its section".
- **Rejected alternative**: making Best-Practice recognised-but-not-required for `b`/`c`/`d`.
  Rejected because it is a **narrowing** — a bp reviewer that died before writing its section
  would become invisible for those phases, which the D3 union rule cannot catch (there is no
  section to find non-terminal).
- **Trade-offs**: `plan-review.md` is hash-registered, so this costs a second sanctioned hash
  update alongside `TaskState.pm`. Budgeted.

### D7 — The stale contract documents are part of this changeset
- **Decision**: Every place that asserts the five-lens rule is updated in the same changeset:
  - `.cwf/lib/CWF/TaskState.pm` POD — the `=head2 review_complete` signature line (arity),
    and the sentence "**The denominator is the fixed five-lens set**". **The sentence that
    follows it — a lens that died before its section was written must read as a missing
    state, not as an absent lens — is load-bearing rationale and must survive in substance.**
    Rewriting the paragraph to "the denominator is the sections present" would reintroduce
    the original bug in the one place a maintainer reads for intent.
  - `.cwf/docs/skills/security-review.md` § "The anchor" — "Complete means **all five lenses
    terminal**" becomes "every lens the phase's MAP declares", pointing at the override map.
    This is the declared source of truth for anchor semantics and is hash-registered.
  - `.cwf/docs/glossary.md` § "review anchor" — "phase whose five review lenses are all
    terminal".
- **Rationale**: These are not incidental prose. Two are hash-registered (behaviour-binding
  by CwF's own rule that a doc which binds agent behaviour is in effect a script), and the
  glossary is the unconditional entry in this task's alignment set. Leaving them would ship
  a security contract that states the bug as the design.

## System Design

### Component Overview
- **`.cwf/lib/CWF/TaskState.pm`** — owns the override map and the completeness predicate.
  Sole authority for "is this phase's review record complete". Its POD contract changes with
  it (D7).
- **`.cwf/scripts/command-helpers/cwf-checkpoint-commit`** — supplies the phase letter to the
  predicate; unchanged in every other respect. It already decides anchor-advance vs
  anchor-inherit on the predicate's boolean and already reports which of the two happened.
- **`.cwf/docs/skills/plan-review.md`** — declares the plan-shape MAP; gains the
  always-record instruction for the skipped conditional reviewer (D6).
- **`.cwf/docs/skills/security-review.md`** — declares anchor semantics; its five-lens
  sentence is restated (D7).
- **`.cwf/docs/glossary.md`** — defines *review anchor*; its five-lens clause is restated
  (D7).
- **`.claude/skills/cwf-testing-exec/SKILL.md`** — declares the narrow MAP that motivates the
  override; gains the gotcha-placed pointer (D4) **and the D8 record step** (a helper call,
  not a formatting instruction).
- **`.claude/skills/cwf-implementation-exec/SKILL.md`** — gains the D8 record step.
- **`.cwf/scripts/command-helpers/security-review-classify`** — `--expect` validation
  tightened from charset to roster membership (D8).

`.cwf/lib/CWF/Common.pm` is **not** edited: the bridge D8 needs already exists in
`TaskState.pm`, and the roster agreement is pinned by a test rather than a runtime
dependency.
- **`t/checkpoint-anchor.t`** — gains the new cases in § "Validation"; existing unit-layer
  call sites are untouched by D1.

### Data Flow
1. `cwf-checkpoint-commit <task> <letter> <why>` validates `<letter>` ∈ `a`–`j`.
2. It resolves the wf file for that phase and commits it.
3. `record_review_anchor` calls `review_complete($wf_file, $root, $letter)`.
4. The predicate short-circuits false on a deferred code review, collects the recorded
   states, looks up the expected lens set for `$letter`, and requires every lens in that set
   to be terminal (plus the existing per-shape report corroboration).
5. True ⇒ the anchor advances to this phase's own commit. False ⇒ this phase's inherited
   anchor is carried into the next file unchanged.

## Interface Design

### `review_complete($file_path, $repo_root, $phase_letter)`
- **`$phase_letter`** — a single character `a`–`j`, **required**. Absent or malformed ⇒
  `croak` (D2), never a return value.
- **Return** — true only when every lens in the phase's expected set is present and terminal
  **and** every recognised lens present in the record is terminal (D3).
- **Terminal token set** — unchanged: `no findings`, `findings`. `error`, `capture-absent`,
  a qualified `<token>: <reason>`, an absent section and `deferred` all remain incomplete.
  **The `deferred` code-review short-circuit stays first and stays decisive** — no per-phase
  set may outvote it.

### Data model
```
my %PHASE_LENS_OVERRIDE = (
  g => ['Security', 'Best-Practice'],   # cwf-testing-exec's narrower MAP
);
# every other phase uses @REVIEW_LENSES; no phase may map to []
```
A file lexical, matching `@REVIEW_LENSES`: it is not part of the module's interface and must
not become a package-level knob or a project-configurable overlay. Lens names are drawn from
the existing canonical five; no new lens is introduced.

## Residuals
- **R1 — forging a complete `g` is cheaper after this change.** Today `g` can never be
  complete, so the anchor never advances past it; that closes the narrowing path for `g` by
  accident. After D1 it opens, and the cost of forging an advance past an unreviewed testing
  phase falls from five hand-typed `**State**: no findings` sections to two. It is bounded by
  the exec-shape `Report:` corroboration already in `review_complete` (a *recorded* pointer
  that does not resolve makes the lens non-terminal) and by the wf file itself being inside
  its own review window. Named so that a future task widening `f` or a plan phase on the same
  reasoning sees that the cost is cumulative.
- **R2 — the letter is not used to bind the record shape.** Shape is inferred solely from the
  presence of a `## Plan Review` heading, so a `c-design-plan.md` with no such heading but
  five hand-typed `## <Lens> Review` sections parses as *exec* shape and skips the stronger
  plan-shape rule that a `findings` lens must have its `Report:` on disk. This is
  pre-existing, and this design is the first moment the letter is available to close it
  (require `plan` shape for `b`/`c`/`d`). **Deliberately out of scope** — it is a second
  defect with its own fail analysis, not part of the denominator fix. Recorded to BACKLOG.
- **R3** — the drift in D4 remains a convention for the *skill-prose* half. D8 pins the
  `@REVIEW_LENSES`/`@CHANGESET_REVIEWERS` half with an actual assertion, and makes a
  roster/map disagreement visible (as an incomplete phase) rather than silently absorbed.
  What is still unchecked is a skill whose prose MAP and whose `%PHASE_LENS_OVERRIDE` entry
  disagree — that now shows up as a permanently incomplete phase, which is loud, not silent.
- **R4 — deleted.** It existed only under the override reading of D8, where a skill could
  shrink its own denominator. Under `map ∪ recorded` the recorded line cannot shrink anything,
  so there is no self-certification channel to bound.

## Constraints
- Core Perl only, `Carp` included; `use utf8;` already declared in `TaskState.pm`.
- `.cwf` recorded permissions are a ceiling — restore recorded modes after editing; `.pm`
  files under `.cwf/lib` carry no `permissions` key and keep their sibling mode.
- **Six** edited files are registered in `.cwf/security/script-hashes.json` and each needs a
  hash update through the sanctioned path — verified against the manifest, not counted from
  memory: `.cwf/lib/CWF/TaskState.pm`, `.cwf/scripts/command-helpers/cwf-checkpoint-commit`,
  `.cwf/scripts/command-helpers/security-review-classify`, `.cwf/docs/skills/plan-review.md`,
  `.cwf/docs/skills/security-review.md`, `.cwf/docs/glossary.md`. Only
  `.claude/skills/*/SKILL.md` are unregistered.
- No change may make any review window narrower than the content actually reviewed.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: No.
- [x] **People**: No.
- [x] **Complexity**: No — one predicate, one override entry, one caller, plus the doc edits
      that keep the contract true.
- [x] **Risk**: One fail-direction risk, mitigated in-changeset by the cases below.
- [x] **Independence**: No — predicate, override and contract docs change together.

**Verdict**: 0 signals. No decomposition.

## Validation

The cases below are the design's obligation, not `d-implementation-plan`'s discretion. Each
exists because a per-phase denominator makes a specific *narrowing* newly possible.

**Anti-widening (the forbidden direction)**
- [ ] A `g-` record with **only** Security terminal is **incomplete** — the override set must
      not be read as "any recorded subset passes".
- [ ] An `f-` record with only Security + Best-Practice is **incomplete** — `g`'s set must not
      leak to `f`.
- [ ] A `g-` record whose two declared lenses are terminal but which also carries a
      non-terminal `## Robustness Review` is **incomplete** (D3 union rule).
- [ ] A `g-` record carrying a deferred code-review section is **incomplete** regardless of
      lens states — the short-circuit still outranks the override.

**The fix itself**
- [ ] A `g-` record with Security and Best-Practice both terminal is **complete**, and the
      checkpoint advances the anchor to that phase's own commit rather than inheriting.
- [ ] A `b`/`c`/`d` record carrying the five plan-shape subsections is complete, including in
      the D6 case where Best-Practice was never launched and records
      `no findings: no applicable best practices`.

**Recorded denominator (D8)**
- [ ] A `g-` record carrying `- **Reviewers launched**: security, best-practice` and both
      sections terminal is **complete**.
- [ ] A `g-` record carrying that roster but with only the Security section present is
      **incomplete**.
- [ ] **A roster that is a strict subset of the phase's map does not shrink the denominator.**
      A `g-` record whose roster names only `security` still requires Best-Practice, so it is
      **incomplete** — this is the case that separates union from override, and it is the
      whole reason union was chosen.
- [ ] A roster naming **more** than the map (a `g-` record listing all five) requires all five
      — the recorded line widens.
- [ ] A wf file with **no** roster line is judged exactly as D1's map judges it. Asserted for
      one plan-shape and one exec-shape file: this is the regression surface for every
      in-flight task.
- [ ] A roster line that is empty, or names anything outside the roster, is **incomplete** and
      **emits a diagnostic naming the line** — assert the diagnostic, not only the false.
- [ ] A roster line differing only by case or surrounding whitespace is accepted
      (normalise-then-validate), not treated as malformed.
- [ ] A file carrying **two** roster lines: the writer's single-key replacement makes this
      unreachable through the helper, so assert the writer produces one line when called
      twice, rather than asserting a parse rule.
- [ ] A roster line written into a phase with no review concept (`a`, `e`, `h`, `i`, `j`) does
      **not** make it complete — union with the five-lens default keeps it incomplete, which
      is D5 holding for free.
- [ ] `[sort map { lc } @REVIEW_LENSES]` equals `[CWF::Common::changeset_reviewers()]` — the
      two-list agreement assertion.
- [ ] The committed blob of a completed phase carries its own roster line (write happens
      before the checkpoint commit, not after).

**Contract**
- [ ] `review_complete` with an absent or malformed phase letter croaks (D2) — asserted as a
      die, not as a false return.
- [ ] A valid letter with no review concept (`a`, `e`, `h`, `i`, `j`) returns false without
      croaking.

**Docs**
- [ ] No file under `.cwf/` still asserts the five-lens denominator (D7), verified by grep at
      the end of implementation.

## Plan Review — design (superseded run, evidence only)

The first run reviewed revision `20c5045173e1`, before the owner's ruling added D8. Its
reports are retained at
`implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/plan-reviews/design/20c5045173e1/`
and all five recorded findings, all applied. States are stripped to prose here so this
superseded block carries no live disposition: security raised the missing contract docs and
the unstated forge cost; improvements raised the redundant five-row table; robustness raised
the backwards R1 fail direction; misalignment raised the plan-shape absent-section gap; and
best-practice raised the croak split, the POD, the buried gotcha and the duplicate section.

## Plan Review — design

Plan revision reviewed: `7fb75ca661465f66df28d5beda6bcd95cdeb4222`
Run key: `7fb75ca66146`

### Security Review

**State**: findings

Summary: D8's roster line is sound in shape (fail-closed on malformed, union rule intact) but under-specified in three ways that each permit a narrowing: the write is not pinned to MAP-launch time, so recording it post-reconciliation collapses the denominator to "sections present"; R4's "inside its own review window" bound is circular once the anchor advances past the commit carrying the line; and the roster has no lower bound, so a line naming only best-practice removes the security lens from the denominator entirely. Also: no duplicate-line rule where the sibling Review Anchor field has one, and the Common-roster-to-lens bridge must fail closed on an unmapped name.

Report: `implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/plan-reviews/design/7fb75ca66146/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/plan-reviews/design/7fb75ca66146/best-practice.md`

### Improvements Review

**State**: findings

Summary: D8's casing bridge already exists as %lens_of at TaskState.pm:556 (lc of the lens headings is exactly CWF::Common's roster), so the Common.pm edit can be dropped and replaced by a two-list agreement assertion in t/; D8's "prefers the recorded set" is override rather than the entry's composition, and its only behavioural delta over D1 is to narrow a record whose skill deviated — union-with-the-map costs nothing on any Validation case and deletes R4; and D8 is scoped to the exec skills only, leaving b/c/d on the fallback despite plan-review.md already computing --expect and being edited by D6 anyway.

Report: `implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/plan-reviews/design/7fb75ca66146/improvements.md`

### Robustness Review

**State**: findings

Summary: letting a phase's self-recorded reviewer roster replace the expected set adds a narrowing channel with no legitimate use — a roster that omits a reviewer who died before writing its section completes the phase; make the denominator the union of the map and the recorded line

Report: `implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/plan-reviews/design/7fb75ca66146/robustness.md`

### Misalignment Review

**State**: findings

Summary: D8's Common.pm casing bridge duplicates TaskState's existing %lens_of; the roster line is hand-written where record_review_anchor's single-key-replacement writer already exists; --expect and the new line validate the same value at different strengths; record-step scope contradicts Component Overview; and the contract lands in unregistered SKILL.md rather than the hash-registered security-review.md.

Report: `implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/plan-reviews/design/7fb75ca66146/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The design shipped as written, including the D8 amendment (recorded reviewer roster) added
after the first pass. The three-way union, the `%PHASE_LENS_OVERRIDE` table, the closed
terminal-token set and the roster's rejection classes are all in `CWF::TaskState` as
designed. No design decision was reversed during implementation.

## Lessons Learned
The rejected alternative earned its record. Experiment B in `g-testing-exec.md` installs the
override shape (`@$recorded ? @$recorded : @$expected`) and shows TC-A7 going red: under it,
one recorded lens on an unreviewed `a-` phase reads complete. Writing down *why* an
alternative was rejected is weaker than being able to run it and watch it fail.

D8 belonged in this phase and arrived late in it. The tell was already on the page — a map
is a declaration, and this defect exists because a declaration disagreed with reality.

`[]` is truthy in Perl, so "no phase may map to an empty set" needs an explicit
`return 0 unless @$expected`; the natural-looking guard does not fire.
