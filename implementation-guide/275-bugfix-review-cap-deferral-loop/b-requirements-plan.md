# Review cap deferral loop - Requirements
**Task**: 275 (bugfix)

## Task Reference
- **Task ID**: internal-275
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/275-review-cap-deferral-loop
- **Template Version**: 2.1
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Define functional and non-functional specifications for Review cap deferral loop.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements

### Core Features

- **FR1 — A discharged deferral stops widening the window.** When a phase's deferred code
  review has been discharged, the `deferred` bar is cleared and the review anchor may advance
  past that phase, so the next phase's changeset contains only its own diff.
  - *Acceptance*: a phase whose code review was deferred and then discharged does not appear in
    the next phase's window. A second cap breach caused solely by a first is not reproducible.
  - *Acceptance*: a phase whose deferral is **undischarged** holds the anchor exactly as today.
  - *Acceptance*: **the discharge clears the `deferred` term and nothing else.** A discharged
    phase that still carries any other non-terminal lens state — `error`, `capture-absent`, a
    qualified token, an absent section — does **not** advance the anchor. Every other term of
    the completeness predicate continues to hold.
  - *Constraint on the mechanism*: the anchor is written **forward and write-once** — phase N's
    checkpoint writes N+1's anchor and refuses to overwrite an existing one. A discharge
    arriving after that write has nothing left to advance, and N+2 has already inherited the
    stale value. The design must fix when a discharge is evaluated relative to the anchor
    write, and if it permits any correction of an already-recorded anchor it must bound it:
    that is the one **narrowing** write the current guard exists to forbid.

- **FR2 — A cap breach halts the phase before a deferral is recorded.** The phase stops and
  offers routes rather than writing a deferral and proceeding.
  - *Acceptance*: no code-review disposition is recorded until a route under FR4 is taken.
  - *Acceptance*: the halt fires once per breach, keyed on a defined breach identity, not once
    per invocation. The helper is re-runnable and both exec skills may invoke it more than once
    per phase, so two runs over the same tree must resolve to one breach.
  - *Acceptance*: **no reviewer runs on breach** — not on the code, not on the docs. The halt
    precedes the *whole round*. This reverses Task 223's "docs are always reviewed" split, by
    owner decision taken during implementation: a docs-only round fills the same five lens
    sections with the same tokens as a full round, and nothing in those sections says the
    reviewers never saw the code — which is this task's own indistinguishability defect, one
    layer up. The reasoning is recorded in `f-implementation-exec.md` § "The over-cap contract
    changed mid-phase"; an earlier draft of this requirement asserted the opposite.
  - *Acceptance*: with no lens evidence to judge, **the disposition record is the round's
    evidence** — `(Halted)` is evidence-free and does not close, `(Deferred)` is partial and
    closes with the anchor held, `(Waived)` is complete and advances the anchor. This clause is
    reached only when no lens carried a terminal state, so it can never override a round that
    really did review something.
  - *Acceptance*: on resume after an interruption, a breach with no recorded route **re-halts**.
    Absence of a route record never reads as a route taken.
  - *Existing machinery*: `workflow.closure.refuse-on-states` already admits `deferred` and
    already makes a deferred phase refuse closure at exit 4. The new part is the **pre-record**
    halt and the route offer. The design must say whether the unconfigurable floor is raised to
    include `deferred` — which binds every adopter — or whether it stays a project knob.

- **FR3 — The halt carries a brief, structured account of why the changeset is large.**
  Written for a reader who has not followed the phase's work.
  - *Acceptance*: the account has a **declared structure** and a **stated length bound in lines**,
    so it is mechanically checkable. Not "short enough to read without scrolling", which depends
    on a terminal.
  - *Acceptance*: it carries facts the agent did not author **and** the agent's own explanation
    of the size and its tradeoffs, distinguishably.
  - *Acceptance*: the machine facts are **derived from work the helper already does** — the
    `--numstat` pass the cap already runs over the file set it already holds, reported alongside
    the existing changeset context block, which already emits window and exclusion records.
  - *Acceptance*: the declared-versus-touched file comparison reuses the existing plan-file path
    extraction rather than a third extractor, and a missing or unparsable declaration degrades to
    **"not stated"**, never to a false "matches".
  - *Rationale*: an agent explaining the size of its own changeset is an interested narrator.

- **FR4 — The human is offered routes with a recommendation, not a menu and not a
  confirmation.** At minimum: continue the conversation; have the code reviewed now; waive.
  - *Acceptance*: each route leads to a materially different outcome and record. No route is a
    rephrasing of "proceed anyway".
  - *Acceptance*: the routes are presented with the condition each fits and a **named default**.
    Options without selection criteria are a known failure mode; the default is review.

- **FR5 — A deferral is discharged by confined evidence, not by assertion.** A discharge is
  decisive only when its pointer resolves **and is confined**, and when it covers the window the
  breach named.
  - *Acceptance*: the pointer is repo-relative, contains no upward traversal, resolves under
    **this task's** reviews tree at a well-formed run key, and is tracked. Anything else — an
    absolute path, an escaping path, an untracked file — reads as **not** discharged. "Resolves
    on disk" alone is satisfied by any readable file and is not sufficient.
  - *Acceptance*: a discharge covering a narrower window than the breach recorded reads as not
    discharged.
  - *Acceptance*: absent, malformed, ambiguous or partial all read as not discharged.
  - *Acceptance*: **discharging records the discharge; it does not delete the breach.** The
    review route currently *removes* the section, so the cheapest route out of a halt is the one
    that leaves no trace a breach ever happened. That is backwards in two ways at once. FR6
    makes the waiver permanently countable so the waiver rate stays honest — but the over-cap
    rate it is a fraction of is only half-visible if the other route erases its own numerator.
    And a forged discharge is *cheaper* than a forged waiver and leaves nothing behind, because
    the pointer is confined but not authenticated: the `**State**:` and `Report:` lines it
    resolves to are themselves unbound (see Open Decisions). The discharge must be recorded in
    the same permanent, structurally-detectable form as the waiver, carrying its pointer and the
    window it covered.
  - *Named machinery*: `CWF::TaskState::_lens_corroborated`, **post-cutover branch**. The
    residual pre-cutover branch accepts an absolute path and tests only existence; the discharge
    must not use it.
  - *Cutover*: preserved exec reports exist only from the preservation cutover onward. For a
    phase with no preserved report the discharge route is **unavailable**, not merely harder.
    The design must state this, because it is a real exception to NFR2.

- **FR6 — A waived phase is permanently distinguishable from a reviewed one.** In the committed
  record, at retrospective, and to any later count of reviewed versus unreviewed phases.
  - *Acceptance*: the waiver is identifiable by a deterministic check that keys on **structure**,
    never on the reason text, so a crafted reason cannot influence classification.
  - *Acceptance*: it carries a reason, and the retrospective surfaces it again rather than
    treating the phase as closed.
  - *Acceptance*: a waiver is **not retracted** by a later real review. It stays in the permanent
    record, so the waiver rate stays honest; a subsequent discharge is recorded alongside it.
  - *Non-requirement*: the waiver is **not** required to be unforgeable. See NFR4.
  - *Reuse — open, see Open Decisions*: an off-record evidence marker already exists, is written
    only by its own helper, is digest-bound and single-use, and already carries this posture. It
    also does **not** advance the anchor and clears only the evidence-free floor. Whether the
    waiver *is* that marker extended, or a sibling `(Waived)` heading matching the existing
    heading-based deferral detection, is a mechanism choice for design.

- **FR7 — The breach message explains the relationship between the number it reports and the
  artefact reviewers receive.** These are two deliberately different quantities and must remain
  so.
  - *Acceptance*: the breach message makes the relationship explainable in one sentence: which
    set each covers, and why they differ.
  - *Acceptance*: **no intentional exclusion is collapsed.** The cap gates review invocation, not
    content: a path in the cap-exclusion list is still reviewed, merely discounted, and the
    always-on task-doc discount depends on the two quantities differing. Removing the split
    would raise the gate for a reason nobody chose. (The doc-scoped over-cap review was the
    other dependant; FR2 withdrew it, and the discount alone still requires the split.)
  - *Acceptance*: binary files are treated consistently and the treatment is stated — churn
    reports `-` and charges zero, while the diff carries a "binary files differ" line.
  - *Correction*: an earlier draft called this a defect. It is documented, deliberate behaviour.

- **FR8 — Every new or changed gate is covered by the integrity manifest.** The discharge
  predicate, the halt path, and every installed document that binds agent behaviour are
  registered with owner-only recorded modes.
  - *Acceptance*: tampering with the gate is itself detected. A detection guarantee whose own
    detector is unprotected is not a guarantee.

- **FR9 — The changed skill text forbids reasoning past the halt.** It states that the halt may
  not be skipped, rationalised away, or satisfied by self-assessment.
  - *Acceptance*: the instruction has **one home** — the shipped section in
    `.cwf/docs/skills/security-review.md` — and every skill that needs it **references** that
    section rather than restating it. An instruction satisfied by appearing in any one of four
    places is the duplication progressive disclosure exists to prevent.
  - *Acceptance*: the instruction sits under the shipped document's recognised warning/gotcha
    heading, **and so does every reference to it.** Placing the full text under a gotcha heading
    in the document that is *referenced*, while the pointer sits in narrative prose in the four
    skills an agent actually loads, closes the smell in the artefact nobody reads at the
    decisive moment and leaves it open in the ones they do. Each referring skill carries a
    one-line imperative plus the pointer under its own recognised warning/gotcha heading; the
    full text stays in the single home. Both halves, not one — over-correcting the duplication
    smell produces its opposite, and the balance the sources support is a marked pointer, not a
    buried one.
  - *Acceptance*: **the completion criterion is stated per route, because it differs per route,
    and the requirement says which is which.** An earlier draft claimed a single
    non-self-certifiable criterion backed by the closure refusal. That is an overclaim, and
    three reviewers reached it independently:
    - *Defer* and *halt* hold the anchor, and are backed by the closure refusal — **but only
      when the round is evidence-free.** With even one terminal lens section present the round
      is partial, partial closes, and the bar then rests on `workflow.closure.refuse-on-states`,
      which D10 deliberately leaves a project knob. For an adopter who has not set it, the
      backing is the instruction text. This requirement must say so rather than let a reader
      infer a guarantee.
    - *Waive* closes the round and advances the anchor. It is agent-reachable and
      **self-certifiable**, by design (FR11 requires the docs to say so). Nothing refuses it.
      What bounds it is FR4's named default of review, FR6's permanent and countable
      visibility, and FR12's verification at the point of reliance — none of which is a
      refusal, and the requirement must not describe them as one.
  - *Rationale*: this design's leverage is agent behaviour, and the most prevalent skill defect
    in the corpus is the absence of exactly this guidance. NFR2's economic lever is a good
    control but it must not be the only one.

- **FR10 — The breach durably records the window it measured.** Anchor, phase, counted file set
  and production count, in a machine-readable form.
  - *Acceptance*: FR5's window comparison is unverifiable without this. A breach record that does
    not name a window reads as not discharged.

- **FR11 — The installed documentation states what the waiver is authenticated by, and what it
  is not.** Without overclaiming.
  - *Acceptance*: an adopter can state correctly whether an agent can take the waiver. The answer
    is yes, and the docs say so.
  - *Acceptance*: the statement is recorded in the **existing** advisory-posture document, which
    already says CWF advises, the OS enforces, the operator overrides, and already documents an
    agent-reachable escape hatch. Not a new installed document.
  - *Acceptance*: the owner's acceptance of the tradeoff is recorded as a dated decision.

- **FR12 — A disposition is verified where it is relied on, not only where it is written, and
  an ambiguous record never resolves to the permissive answer.** Added after the changeset
  review round found four independent paths by which a permissive read beats the bar. All four
  are the same defect class as FR1–FR11 — a record that says *unreviewed* being read as
  *reviewed* — which is why they are folded in here rather than filed.
  - *Acceptance*: **one reader, one answer.** The heading grammar is transcribed once. A
    heading carrying more than one qualifier, or a file carrying more than one disposition
    section, resolves to the **safe** answer (halted), never to whichever qualifier a greedy
    match happened to capture last. Empirically, three transcriptions gave three different
    answers to `## Changeset Review — Code (Halted) — Waived by owner`, and the closure gate
    took the waiver, closed the round and advanced the anchor. The grammar is transcribed **four
    times** in `TaskState.pm` — lines 1074, 1386, 2598 and 2610 — of which only one is a shared
    constant. An earlier draft of this requirement said three; the fourth was found by review.
  - *Acceptance*: **the binding must satisfy all four properties below at once.** This is stated
    as properties, not as a scope, because two successive drafts picked a scope first and each
    lost a property the other kept. The mechanism is design's to choose; these are the tests it
    must pass. (Provenance of the two withdrawn drafts is in § Plan Review, not repeated here.)
    1. **Edits to the record are detected** — the reason text, the window line and the heading
       qualifier included. This is what makes an edited *record* detectable rather than merely
       an edited *document*.
    2. **Edits elsewhere in the document do not invalidate it.** A whole-document digest fails
       this, and the failure is not rare: the halt is sealed, then the status line, the review
       round and `## Actual Results` are all written before any route is taken. Today all three
       routes therefore refuse with "it has been edited since it was recorded".
    3. **A record does not verify in a document it was not written for.** A digest over the
       record's bytes alone fails this: the sealed section verifies wherever it is pasted. The
       route out is to hash the record's *identity* — task, phase and anchor — into the bytes
       being digested, which closes transplantation without widening the scope to the document.
    4. **Verification at the point of reliance can pass for an honest record.** Property 2 is
       the precondition for this one. Under a whole-document digest, verification at the closure
       gate or at the retrospective can *never* pass, because those read the file long after the
       edits in property 2 — so pairing it with the refusal below would strand every honest
       waiver. That is a fail-closed loop of the same shape as the deferral loop this task
       exists to remove, and it is the reason this acceptance is stated as properties.
  - *Acceptance*: **verification happens at the point of reliance** — where the closure gate
    counts a waiver as evidence and where the retrospective reports one — not only at the point
    of writing. Writing is the one moment the adversary controls; reliance is the moment that
    matters. Cost, measured rather than assumed: `closure_refusal` already reads the whole file
    into `@lines` in one walk, so verification there is one sha256 over a buffer already
    resident.
  - *Acceptance*: **the staleness allowance never reaches a laxer transition.** Today only the
    halt→halt supersede is exempt from verification, on the stated ground that arriving at the
    *strictest* state can never be a fail-open. Any allowance this requirement adds inherits
    that bound: `(Deferred)` and `(Waived)` are laxer than `(Halted)` by FR2's own ordering,
    they are the transitions that close the round and release the anchor, and on them the
    record's own bytes must still be bound. An earlier draft proposed excusing a stale digest
    wherever the window still matched, which would have extended the exemption to exactly those
    two — contradicting this rule two bullets later in the same requirement.
  - *Acceptance*: the off-record evidence marker's digest is **unchanged**.
  - *Acceptance*: **an absent digest line is not a pass.** Verification currently returns
    success when there is no digest to check, so a hand-written waiver with no digest verifies.
    This acceptance is load-bearing for FR14 as well as here — see FR14's fail-closed
    acceptance — and must land no later than it.
  - *Acceptance*: **free text may not impersonate the record's own grammar.** The reason is
    rendered inside the section at column 0, and both machine-read fields (`window`, `digest`)
    are located by scanning the section for their shape. A reason beginning with either token
    is refused.
  - *Constraint*: none of these may introduce a new terminal token or a second notion of
    "reviewed" — NFR3 continues to bind.

- **FR13 — The Task 223 withdrawal leaves no residue that reports the old contract.** FR2's
  reversal made several live code paths and passages wrong; they are corrected here rather
  than filed, because this task made them wrong.
  - *Acceptance*: no preserved-report header derives its over-cap field from the existence of a
    doc-scoped artefact this task stopped writing. That derivation now stamps "not over cap"
    onto every preserved report, including over-cap ones — wrong output today, not a latent
    risk.
  - *Acceptance*: **the sweep covers every artefact class, not three of five.** An earlier draft
    named preserved-report headers, installed documents and helpers, and the withdrawn contract
    turned out to be live in none of those — it is in the **skills**:
    `.claude/skills/cwf-implementation-exec/SKILL.md` still instructs a reviewer to launch on
    "an exit-2 breach, a deferred doc `.out`" and still routes the alignment filter at the docs
    artefact, and `.claude/skills/cwf-testing-exec/SKILL.md` carries the same. Skills, helper
    scripts, templates, rules and docs are five distinct classes in
    `docs/conventions/design-alignment.md` § 1–2; the assertion must name all of them.
  - *Acceptance*: no artefact of any class still describes the doc-scoped artefact, the doc
    split, or the argument that a docs round supplies terminal lens states. That last one is now
    **inverted**: with no doc review, the round genuinely is evidence-free and the gate
    genuinely does bar closure.
  - *Acceptance*: **the removal follows `docs/conventions/design-alignment.md` § 3** rather than
    a partial checklist restated here — including its step 5, re-run a representative skill and
    grep the *generated output*. That step is not optional garnish: this requirement's own
    headline defect is a field computed at runtime into a preserved report's header, which a
    source-level grep cannot catch. The convention records this exact class as the Task 59/90
    regression.
  - *Acceptance*: the absence assertions are **mechanically checkable** — FR13 names the
    artefact filename and the pathspec token that must no longer appear anywhere, in the way
    FR3 was made checkable by a declared line bound. "No document refers to the doc split" is a
    judgement until the string being searched for is written down.

- **FR14 — "Read this section" is one shared library function, used by every reader.** Section
  extent is currently implemented twice, and the two implementations disagree. Owner decision,
  taken during this round: consolidate into a **common function in the library** — not a separate
  utility program, and not a patch to either copy.
  - *The divergence, measured, not asserted*: `CWF::MarkdownParser::section_bounds`
    (`.cwf/lib/CWF/MarkdownParser.pm:249-267`) terminates at the next line matching `/^## /` — a
    hardcoded level 2. `cwf-markdown-reader`'s `parse_headings` + `extract_section`
    (`.cwf/scripts/command-helpers/cwf-markdown-reader:191, 545-559`) parses each ATX heading
    with its level and terminates at the next heading of **same or higher level**; it does not
    `use CWF::MarkdownParser` at all. For a `##` section the two agree on a sibling `##` (both
    close) and on a child `###` (both extend), and **disagree on a higher-level `#`**:
    `extract_section` closes, `section_bounds` extends.
  - *Acceptance*: **the level-aware rule wins.** A `#` cannot be inside a `##` section, so
    `section_bounds`' behaviour is wrong on its own terms rather than merely different.
  - *Acceptance*: the shared function is **correct at every heading level**, not just the one it
    was written against. Given a `###` pattern today, `section_bounds` runs to the next `##` and
    swallows every sibling `###` on the way. Every current caller passes a `##` pattern, so only
    the `#` row is live-reachable — that is luck, and the next caller does not inherit it.
  - *Acceptance*: **the function's interface states where the level comes from.** The current
    signature takes an opaque caller-owned regex and no level, and the module's contract is
    "caller owns the regexes, parser owns the scan" — so a level-aware rule has no defined
    input today. The requirement is that the interface say whether the level is derived from
    the matched start line or passed explicitly, **and** what happens when the pattern matches a
    line that is not an ATX heading at all. That last case is legal now with defined behaviour
    (terminate at the next `## `) and would otherwise be undefined — which is the same
    permissive-read class this task exists to close.
  - *Acceptance*: **every reader uses it. Owner decision, taken this round: converge all of
    them**, not only the two that surfaced the divergence:
    - `CWF::TaskState::_disposition_locate` — already a caller, keeps its single source.
    - `cwf-markdown-reader` — stops hand-rolling `parse_headings`/`extract_section`.
    - `CWF::WorkflowFiles.pm:507` and `CWF::TaskPath.pm:629` — a duplicated pair, each
      terminating on a hardcoded `/^## /` **fence-unawarely**, which is a defect rather than
      merely a divergence.
    - `.cwf/scripts/migrations/migrate-v2.1-file-order:93` — a third copy of that same pair.
    - `CWF::ContextInheritance::Core.pm:49` and its script copy `context-inheritance-v2.1:103` —
      a second level-aware heading parser. This **overrides** the existing "out of scope, split
      to a follow-up" disposition recorded for it; the override is the owner's and is recorded
      here so design does not re-derive the old answer.
  - *Acceptance*: **the two properties this retires are retired explicitly, not silently.** Both
    are recorded deliberate decisions and the owner has chosen to reverse them; the requirement
    names them so design does not rediscover them as obstacles:
    1. `cwf-markdown-reader` is documented at its own head (`:9-12`) as *"deliberately
       self-contained: no FindBin, no `use lib`, no .cwf/lib dependency, so it works outside a
       CwF-configured session"* — the only helper of ~18 without `use lib`. It gains that
       dependency, and **stops working outside a CwF-configured session**. If any caller relies
       on that portability, this is where it breaks.
    2. It is the **independent oracle** in `t/markdownparser.t` TC-3, which compares `fence_map`
       against this helper's heading set by subprocess, on the recorded ground that "an oracle
       that shared an implementation with its subject would check nothing". Convergence voids
       that check. **The requirement is that the oracle property be replaced, not merely
       deleted** — TC-3 must either gain a new independent implementation to check against, or
       be retired with its loss of coverage stated in the test file. Silently keeping a test
       that no longer checks anything is worse than either.
  - *Acceptance*: this is **not a call-site swap.** `section_bounds` takes a per-line fence array
    and `cwf-markdown-reader` has none — `parse_headings` tracks fence state inline — so the
    reader's parse loop is being rewritten. Named because a requirement that reads as a
    one-line change gets planned as one.
  - *Acceptance*: **fence-awareness holds everywhere afterwards**, including at the three
    `/^## /` sites that do not have it today. A consolidation that loses it where it exists is a
    regression; one that fails to add it where it is missing has left the defect in place.
  - *Acceptance*: **the narrowing fails closed at the integrity boundary.** The level-aware rule
    is strictly narrowing for a `##` section, and the disposition record's `window`/`digest`
    lines sit in a fenced block below the reason. A single `# x` line inserted between the
    heading and that block closes the section early, puts the digest line **outside** the located
    extent, and — because an absent digest line currently verifies as clean — turns a tampering
    refusal into a pass. So: a disposition section whose `digest` or `window` line falls outside
    the located extent reads as **unverified** and **not discharged**, never as verified. This
    depends on FR12's absent-digest acceptance, which must therefore land no later than FR14.
  - *Acceptance*: **the existing consumers of the changed rule are asserted unchanged**, not
    assumed. "No non-`##` caller exists" is a grep result, not a regression test. Each of
    `has_section` → `alignment-resolve` (`qr/^##\s+Index Entry\s*$/i`), `find_field_line_lines` →
    `TaskState.pm:645` (the **review-anchor read** — which this plan's own Constraints call the
    widest blast radius in the codebase and silently failing), `TaskState.pm:2733/2743` (the
    Status read), and `CWF::Common::md_section` (which shells out to `cwf-markdown-reader` and
    so inherits any change to `extract_section`) returns an unchanged answer over real wf-file
    and index-entry shapes.
  - *Acceptance*: **the single-home records of the facts this changes are corrected in the same
    commit.** The fence-rule roster in `.cwf/docs/reference/cwf-markdown-reader.md` claims to be
    exhaustive and currently records the reader as "unchanged, with reason — the oracle" on one
    axis and "n/a — reports headings, not section bounds" on the other; FR14's own measurement
    disproves the second and the owner's decision reverses the first. The `=head2 section_bounds`
    POD (`MarkdownParser.pm:513`) documents neither the new termination rule nor the level input,
    and separately says "Not exported" while the sub is in `@EXPORT_OK` — already stale. The
    block comment at `:230-237` states the old rule. All are hash-registered, so
    `.cwf/docs/conventions/hash-updates.md` binds and the manifest is refreshed in the same
    commit. FR13's sweep is scoped to Task 223 residue and will not catch any of this.
  - *Acceptance*: **the line-model divergence is stated, not inherited silently.** The module
    contracts for `readline`/`split /^/` while the reader splits on `/\r\n|\n|\r/a`, and the POD
    records that divergence as *pinned, not converged* — a lone-CR document is one line to the
    module and several to the reader. A shared function taking `\@lines` inherits whichever
    producer its caller used, so the paths can still disagree on the same bytes while passing
    every LF fixture. FR14 states the shared function's line-model contract and says whether the
    pinned divergence is converged or preserved.
  - *Constraint*: `section_bounds` is a published API — `@EXPORT_OK`, its own POD entry, two
    in-module callers plus `CWF::TaskState`, and now several more. Its termination rule is a
    published contract and this changes it. That is affordable now only because no caller passes
    a non-`##` pattern today, and it gets dearer with every caller added — which is the argument
    for doing it in this task rather than the next.
  - *Rationale, and why it is folded in rather than filed*: reuse over duplication is a standing
    project rule, and with seven sites this is well past the Rule of Three — in the place where
    being wrong is most expensive, since section extent is load-bearing for integrity and not
    only for reading. It was found by the owner while checking FR12's EOF claim, and the same
    code is open.
  - *Cost, recorded because the owner took this decision against two reviewers' advice.* The
    improvements and misalignment lenses both argued for the smaller change — make
    `section_bounds` level-aware and leave `cwf-markdown-reader` alone — on the grounds that it
    removes the same measured divergence in about three lines while keeping the helper's
    portability and its oracle role. The owner chose full convergence with those costs stated.
    What is bought: one implementation, seven sites agreeing by construction, and fence-awareness
    reaching three places that lack it. What is spent: the helper's dependency-free property, the
    TC-3 oracle (which must be replaced, not dropped), a rewrite of the reader's parse loop, and
    a materially larger changeset in a task already over its review cap. Recorded so the
    retrospective can judge the call on what was known at the time.

### User Stories

- **As the owner** I want a large changeset to stop and tell me why it is large, **so that** I
  can judge whether it is over-engineering, a refactor, or a genuinely complex solution to a
  genuinely complex problem — a judgement no line count makes for me.
- **As the owner** I want the review I ask for to actually close the deferral, **so that** work
  I have already paid for is not repeated by every later phase.
- **As the owner** I want a waiver to be visible forever rather than hard to type, **so that**
  the rate at which I waive is a number I can see rather than a habit I cannot.
- **As an agent** I want discharging a deferral to be the cheapest correct route, **so that**
  doing the right thing needs no discipline.

## Non-Functional Requirements

### Performance (NFR1)
- The breach path introduces no changeset-wide scan beyond those the helper already performs.
  FR3's machine facts come from the `--numstat` pass already run.
- The halt does not re-raise the same breach once a route has been taken. (It is *not* a
  one-round-trip bound: FR4's first route is a conversation, which is unbounded by design.)

### Usability (NFR2)
- **The right thing must be the cheap thing.** Discharging must be lower-friction than waiving —
  fewer steps, no more prose to author. Whatever enforcement proves available, an agent that
  finds the correct route cheapest takes it without needing discipline, and that property is
  worth having on its own terms.
- The FR3 account is legible to a reader who has not followed the phase.
- Route names say what happens to the code, not what happens to the gate.

### Maintainability (NFR3)
- The discharge test reuses `_lens_corroborated`'s post-cutover branch rather than introducing a
  parallel notion of "reviewed".
- No new terminal token is introduced where an existing structure plus evidence will do.
- FR3, FR6 and FR10 reuse existing helpers — the numstat pass, the changeset context block, the
  plan-file path extraction, the heading-based deferral detection — rather than adding new
  fact-gatherers or extractors.
- *Acceptance*: no new path-extractor, no new numstat pass, no new terminal token.

### Security (NFR4)
- **The threat model is that the adversary is the agent.** Under it, the waiver is
  unauthenticated and the design must not claim otherwise. The four defeats measured on
  2026-09-09 are recorded in `a-task-plan.md` § Constraints and are not restated here.
- **`PreToolUse` hooks: measured, clause discharged.** Hook registrations are not
  session-cached and `Edit` is not sandbox-constrained, so the asymmetry this paragraph once
  reserved judgement on does not exist — see D8. NFR2 keeps its justification, which was never
  this negative.
- **Detection, not prevention** remains the posture, and FR8 makes the detection surface itself
  tamper-evident.
- The discharge predicate may only ever **add** a positively-evidenced condition, and must not
  loosen the closed terminal token set. **No change may make an unreviewed phase read complete —
  except by the waiver, which is the one deliberate, recorded and permanently visible exception
  (FR6), and no second exception may be added.** The unqualified form of this clause was false
  as written: a waived phase *is* unreviewed and *does* read complete, by design. An absolute
  the design already breaks either invites a later reader to "fix" the waiver, or teaches them
  that clauses in this section are negotiable — and the second is worse.
- **Injection surface**: reviewed content is untrusted input. Neither the halt account, nor the
  **waiver reason**, nor the **discharge record** may be interpolated into an instruction
  channel. The latter two are the wider surface: they are committed and re-enter later contexts
  repeatedly, where the halt account is one-shot.
- Git invocation is list-form; record and path parsing is NUL-separated. Safe today only because
  the code does not exist yet; the requirement is what keeps it safe when it does.

### Reliability (NFR5)
- A partially-completed discharge is not a discharge.
- The halt stops progression; it does not discard state.

## Open Decisions

**All seven are now resolved.** They are kept with their resolutions named rather than deleted,
so the record shows what was asked as well as what was answered. Every resolution is argued in
`c-design-plan.md`; the pointer is the whole entry here.

- **Does a `PreToolUse` hook constitute real enforcement here?** *Resolved — D8:* available in
  one configuration, rejected as an install-layout change; detection ships instead.
- **Is the waiver the off-record evidence marker extended, or a sibling heading?**
  *Resolved — D5:* a sibling heading.
- **When is a discharge evaluated, relative to the forward write-once anchor write?**
  *Resolved — D4, D11:* in-phase or unavailable; the predicate is superseded, so no
  already-recorded anchor is ever corrected.
- **What is breach identity?** *Resolved — D2a.*
- **Is relocated code discounted at all?** *Resolved — D9, closing AC20 by its second branch:*
  measured, no deterministic method, discount dropped and the measurement recorded.
- **Does a `permissions.deny` rule ship?** *Resolved — D8:* no, defeated on measurement.
- **Does the unconfigurable closure floor gain `deferred`?** *Resolved — D10:* no, it stays a
  project knob — which FR9 now depends on, and says so.

**Raised and deliberately not folded in**: binding the lens evidence itself. Nothing hashes the
agent-written `**State**:` and `Report:` lines, so the integrity mechanism protects the record
saying no review happened and is absent from the records claiming one did. Given that the threat
model names the agent as the adversary, that is backwards — but it is a design question for the
review-subsystem convergence work, not something to bolt on mid-halt. Recorded in `BACKLOG.md`
rather than deferred in conversation.

## Constraints
- `docs/conventions/perl.md` and `docs/conventions/git-path-output.md` bind in full, cited
  rather than excerpted. An earlier draft carried a subset — core modules, POSIX, `use utf8;` —
  and the omission was load-bearing, not cosmetic: it dropped the ban on interpolating backticks
  in favour of the shared `capture_git`, which is exactly the invocation form NFR4 makes a
  requirement.
- Installed-surface changes bind every adopter, not just this repo.
- The review-anchor invariant has the widest blast radius in the codebase and fails silently.
- The anchor is written forward at the previous phase's checkpoint, write-once, refusing
  overwrite. FR1 must work with that, not against it.
- Concurrent reviewer MAPs collide on the capture path: a discharge review must serialise or
  carry its own run marker.
- Preserved exec reports exist only from the preservation cutover onward.
- Single-developer scope; no backward workflow transitions; linear history is intended.
- Owner decision (2026-09-09): not decomposed despite four decomposition signals. It may breach
  its own cap; if it does, the measurement is recorded.

## Decomposition Check
Assessed in full at `a-task-plan.md`; the owner decided against decomposition. Unchanged here.
- [x] **Time**: No — 4-6 days.
- [ ] **People**: No — single developer.
- [x] **Complexity**: Yes.
- [x] **Risk**: Yes — the anchor predicate fails silently.
- [x] **Independence**: Yes.

**Disposition**: not decomposed, by owner decision.

**Re-checked after FR12/FR13 were added.** The signals do not change, and the scope widens
without the *subject* widening: FR12 is the same defect class as FR1–FR11 (a permissive read
beating a bar) found in this task's own new code, and FR13 is residue this task created. Splitting
either out would mean closing this phase over four known fail-opens — waiving them onto the
permanent record, or deferring and holding the anchor so the next task's window swallows the whole
changeset and breaches again. That moves the problem rather than solving it. The cost is
acknowledged and real, and it is larger than "a bigger changeset": folding in means re-opening
and re-reviewing `b-`, `c-`, `d-` and `e-`, which is **four more plan-review MAPs** on top of the
eventual changeset round. Named here so the next reader meets the cost in the decision rather
than discovering it.

## Acceptance Criteria
- [ ] **AC1** (FR1): A two-phase task that defers then discharges shows a second-phase window
      containing only the second phase's diff.
- [ ] **AC2** (FR1): The same task without a discharge holds the anchor, exactly as today.
- [ ] **AC3** (FR1): A discharged phase still carrying a non-terminal lens does **not** advance
      the anchor.
- [ ] **AC4** (FR1): A discharge arriving after the successor's anchor was written is handled by
      a stated rule, not by silent no-op.
- [ ] **AC5** (FR2, FR4): A breach halts, offers routes with a named default, and records no
      code-review disposition before a route is taken. Asserted against the defined breach
      identity, not against "a breach".
- [ ] **AC6** (FR2): No reviewer runs on breach — neither code nor docs — and a resumed session
      with no recorded route re-halts. With no lens evidence, each of `(Halted)`, `(Deferred)`
      and `(Waived)` maps onto its stated round state, closure and anchor outcome; and a round
      that did produce lens evidence is judged by that evidence, not by the record.
- [ ] **AC7** (FR3): The account meets its declared structure and line bound, separates machine
      facts from narrative, and degrades to "not stated" when the plan declaration is unparsable.
- [ ] **AC8** (FR5): Each of an absolute pointer, an escaping pointer, an untracked pointer, an
      unresolvable pointer, a narrower-than-breach window, and a malformed record reads as not
      discharged.
- [ ] **AC9** (FR5): A phase with no preserved report reports the discharge route as unavailable,
      distinctly from refusing a bad discharge.
- [ ] **AC10** (FR6): A waived phase is identifiable by a structural check that ignores the reason
      text, carries a reason, survives a later real review, and re-surfaces at retrospective.
- [ ] **AC11** (FR7): The breach message states the relationship between the two quantities; the
      task-doc discount is unchanged; binary treatment is asserted.
- [ ] **AC12** (FR8): Every new gate script and behaviour-binding doc is present in the integrity
      manifest with owner-only modes, verified by the existing validation path.
- [ ] **AC13** (FR9): The anti-rationalisation instruction exists **once**, under a recognised
      warning/gotcha heading in the shipped doc, and every other skill reaches it by a reference
      that itself sits under that skill's own recognised warning/gotcha heading — asserted as one
      copy plus N *placed* references, not as "present somewhere". The completion
      criterion is recorded per route, naming the waiver as self-certifiable and naming the
      knob the defer/halt backing depends on.
- [ ] **AC13a** (FR9, FR2): A halted phase carrying **at least one** terminal lens section — a
      round run early, more work committed, then a re-run that breached — does not close. With
      the knob unset, whatever the outcome is, it is the *recorded* one and not an accident.
- [ ] **AC14** (FR10): A breach record names its window; one that does not reads as not discharged.
- [ ] **AC15** (FR11): The docs state that an agent can take the waiver, in the existing advisory
      posture document, with the owner's dated acceptance.
- [ ] **AC16** (NFR2): Discharging requires no more steps and no more authored prose than waiving.
- [ ] **AC17** (NFR3): No new path-extractor, numstat pass, or terminal token is introduced.
- [ ] **AC18** (NFR4): No change permits an unreviewed phase to read complete **other than the
      waiver**, and the waiver is the only such path — asserted by enumerating the paths to
      complete, not by asserting the absolute. Git invocation is list-form; the waiver reason and
      discharge record are treated as data everywhere they are re-read.
- [ ] **AC19** (NFR1): The halt does not re-raise a breach once a route has been taken.
- [ ] **AC19a** (FR5, FR6): After the review route, the committed record still shows that a
      breach occurred, which window it covered, and what discharged it. Counting over-cap phases
      and counting waivers are both possible from the record alone.
- [ ] **AC19b** (NFR5): After a halt, the phase's recorded work, its breach window and its round
      state are all still present and readable. The halt stops progression; it discards nothing.
- [ ] **AC20** (Open decision): The relocation question is resolved either by a deterministic
      discount **or** by a recorded measurement and an explicit drop. Silence is not a resolution.
- [ ] **AC21** (FR12): A heading carrying two qualifiers, and a file carrying two disposition
      sections, each resolve to halted at **every** consumer — the closure gate, the closure
      refusal, the reader and the writer. Asserted at the gate, where the answer is load-bearing,
      not only at the writer, where it already refuses.
- [ ] **AC22** (FR12): A halt sealed, then followed by an ordinary edit elsewhere in the file —
      the case the review round itself always creates — still admits each of the three routes,
      without the operator having to re-halt by hand first. A changeset that has **moved** since
      the seal halts again instead, and says so. Arriving at a stricter state is never refused
      for staleness; arriving at a laxer one always verifies. The digest scope is unchanged, and
      a transplanted section — a sealed record copied into a different wf file — still fails.
- [ ] **AC23** (FR12): A disposition section with its digest line removed reads as unverified,
      not as verified; and the closure gate refuses to count it as evidence.
- [ ] **AC24** (FR12): A reason beginning `window ` or `digest ` is refused; the window the
      reader reports and the digest the sealer writes are the record's own, never the reason's.
- [ ] **AC25** (FR13): A preserved report **generated** from an over-cap phase — the artefact,
      not the source — reports over-cap truthfully. A repo-wide grep for the named artefact
      filename and pathspec token, excluding `implementation-guide/`, returns nothing across all
      five artefact classes: skills, helpers, templates, rules and docs.
- [ ] **AC26** (FR14): One shared level-aware section function, called by every site named in
      FR14 — `_disposition_locate`, `cwf-markdown-reader`, `WorkflowFiles.pm`, `TaskPath.pm`,
      `migrate-v2.1-file-order`, `ContextInheritance::Core.pm` and its script copy. No site
      hand-rolls a termination rule. Asserted by **direct behavioural tests on the shared
      function** at each heading level, not by a test that the two former paths agree: once both
      call one function they agree by construction, and such a test would assert only that the
      wiring happened.
- [ ] **AC27** (FR14): The shared function is correct for a `###` section, not only a `##` one —
      a sibling `###` closes it, and it does not run on to the next `##`. A `#` closes a `##`
      section. Fence-awareness holds at **every** call site, including the three that lack it
      today. The behaviour for a pattern matching a non-heading line is defined and asserted.
- [ ] **AC28** (FR14): Regression assertions over real wf-file and index-entry shapes show an
      unchanged answer from `has_section` → `alignment-resolve`, `find_field_line_lines` →
      the review-anchor read at `TaskState.pm:645`, the Status read at `TaskState.pm:2733/2743`,
      and `CWF::Common::md_section`. The anchor read is the one with the widest blast radius and
      it fails silently, so "no non-`##` caller exists" is not sufficient evidence.
- [ ] **AC29** (FR14, FR12): A disposition section with a `#` line inserted between its heading
      and its fenced `window`/`digest` block reads as **unverified** and **not discharged**. The
      narrowing must not convert a tampering refusal into a pass.
- [ ] **AC30** (FR14): The fence-rule roster's two rows for `cwf-markdown-reader`, the
      `section_bounds` POD (termination rule, level input, and the stale "Not exported"), and the
      block comment at `MarkdownParser.pm:230-237` are all corrected in the same commit, with the
      integrity manifest refreshed. `t/markdownparser.t` TC-3 either gains a replacement
      independent oracle or is retired with its coverage loss stated in the test file — a test
      that no longer checks anything is not left standing.

## Plan Review — requirements (round 1, superseded by round 2 below)

Round 1 reviewed revision `543881ba538e2b80892f6eaa21ab869e3f5ebe67` under run key
`543881ba538e-1788939673`. All five lenses reported findings; all were applied. States are
stripped to prose deliberately — a superseded block must never carry live `**State**:` lines,
because the round resolver reads the last block and a retained live one puts the superseded-run
hazard back on the only channel it trusts. The reports remain at
`implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/requirements/543881ba538e-1788939673/`.

Round 1 in one line per lens: security wanted the discharge pointer confined and the detection
surface hash-tracked; best-practice found prevention declared impossible without testing the one
control the sources call deterministic; improvements found seven duplications; robustness found
the discharge could not move a forward write-once anchor; misalignment found the waiver
duplicating the off-record marker and the cap/window "defect" to be deliberate.

## Plan Review — requirements (round 2, superseded by round 3 below)

Round 2 reviewed revision `dd1182bec267f4a55ef42c1782cbe8acaeffc9a1` under run key
`dd1182bec267-1789117001`. All five lenses reported findings; all were applied. States stripped
to prose deliberately, as for round 1 — a superseded block must never carry live `**State**:`
lines. Reports remain at
`implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/requirements/dd1182bec267-1789117001/`.

Round 2 in one line per lens: security and robustness both read FR12's digest narrowing as a
weakening (see the provenance note below, which is where that went); best-practice and robustness
both found FR9's completion criterion unbacked on the waive route; misalignment found FR13
enumerating three artefact classes when the withdrawn contract was live in a fourth; improvements
found five duplications. Security additionally found that the review route deletes the breach
record, and robustness that the halt bar only holds when no lens carried a terminal state.

## Plan Review — requirements

Plan revision reviewed: `5a2af023bd51a216e4de50623e45c05dd000f6e0`
Run key: `5a2af023bd51-1789122572`

### Security Review

**State**: findings

Summary: the point-of-reliance verification acceptance is conditioned on a section-scoped digest the plan has just rejected, so the only non-visibility bound on the self-certifiable waiver can be read as unaffordable; and consolidating section extent onto the level-aware rule narrows the record's located bounds, where an absent digest line still verifies as clean

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/requirements/5a2af023bd51-1789122572/security.md`

### Best-Practice Review

**State**: findings

Summary: the anti-rationalisation warning is placed under a gotcha heading only in the doc that is referenced, leaving the pointer unplaced in the four skills an agent actually loads; and the new section-extent consolidation changes an exported, documented function's behaviour without saying how it learns the heading level or that its published contract must be corrected

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/requirements/5a2af023bd51-1789122572/best-practice.md`

### Improvements Review

**State**: findings

Summary: the new section-extent consolidation requires a helper that is documented as deliberately dependency-free to start loading the project library, and a three-line level-awareness fix to the library function removes the measured disagreement without that cost; separately, an 18-line account of a withdrawn digest decision now appears twice in the same plan

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/requirements/5a2af023bd51-1789122572/improvements.md`

### Robustness Review

**State**: findings

Summary: the requirement withdrew a narrower integrity scope but kept the acceptances that depended on it, so verifying a waiver where it is relied on can never pass and honest waivers strand; and the new shared-section requirement quietly converges a component another document keeps separate on purpose as a conformance oracle

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/requirements/5a2af023bd51-1789122572/robustness.md`

### Misalignment Review

**State**: findings

Summary: the new consolidation requirement makes the shared markdown helper call the library, which contradicts that helper's documented self-containment and its role as the independent oracle in a live conformance test, and it leaves the roster, POD and fork divergence list unupdated

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/requirements/5a2af023bd51-1789122572/misalignment.md`

**Run attribution**: ok. All five reports dated to this run.

**Mechanical check**: one `path-advisory`, adjudicated as a false positive —
`.cwf/lib/CWF/MarkdownParser.pm:249-267` does not resolve because of the line-range suffix; the
file exists.

**Alignment-set degradation, carried forward unresolved for a third round.** Same one defect —
the central-template-pool entry's `applies-when` truncated mid-sentence at the phase-set
contract — so template and phase-set alignment remains **unassessed**, not clean. The reviewer
narrowed it again: no file under `.cwf/templates/` carries a `Changeset Review` heading, and
FR14 does not touch the pool either. The truncated `phase_set` half is still unjudged and goes
to design.

**Provenance: two withdrawn drafts of FR12's binding, and how the second was found.**

The first draft asked for the disposition digest to be narrowed to the section's own bytes.
Round 2's security and robustness lenses both called it a weakening and both cited
`TaskState.pm`'s comment as recording section scope already tried and rejected. **That citation
was the author's, written into the draft those reviewers were given, and it was a mis-reading**:
the comment rejects *excluding* the section from a whole-file hash, which is the complement of
scoping the hash *to* it. The proposal had never been tried. Three agreeing sources were one
propagated error — the specific failure a same-artefact round is worst at catching, and worth
recording as a property of the process rather than as an incident.

The supporting claim that a section's bounds run to EOF was also false, and was disproved by
measurement rather than argument: `section_bounds` terminates on `/^## /`, so a sibling closes
the section and only write order makes it reach EOF here. That measurement is now FR14's, stated
once.

The second draft then kept whole-document scope and excused a stale digest wherever the window
still matched. Round 3's robustness lens found that **self-contradictory**: under whole-document
scope, verification at the point of reliance can never pass, so pairing it with AC23's refusal
strands every *honest* waiver — a fail-closed loop of the same shape as the deferral loop this
task exists to remove. The window-match excuse also reached `(Deferred)` and `(Waived)`, the two
*laxer* transitions that release the anchor, contradicting the directional rule two bullets
later.

So FR12 no longer picks a scope at all. It states four properties the binding must satisfy
together and leaves the mechanism to design — because two successive drafts each picked a scope
first and each lost a property the other kept. The route out of the transplantability objection,
which is security's and survives both withdrawals, came from round 3: hash the record's
*identity* into the bytes being digested rather than widening the scope to the document.

**Owner decisions taken during this round**, recorded because both went against reviewer advice
and the retrospective should judge them on what was known:

1. **FR14 converges `cwf-markdown-reader` onto the library.** Improvements and misalignment both
   argued for the smaller change — level-awareness inside `section_bounds`, reader untouched —
   on the grounds that it removes the same divergence in about three lines while keeping the
   helper's dependency-free property and its TC-3 oracle role. The owner chose full convergence
   with those costs stated. FR14 records what it retires and requires the oracle to be
   *replaced*, not merely dropped.
2. **FR14 covers every site, not the two that surfaced the divergence** — including
   `ContextInheritance::Core.pm`, whose existing "out of scope, split to a follow-up"
   disposition this overrides.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Requirements were re-run once (`a3e3825b`) after the over-cap contract reversal, and FR14 was
added with FR12 restated as properties (`5df21804`). The shipped behaviour satisfies the
requirement set, but this file's prose still describes the pre-reversal contract.

## Lessons Learned
This file is **stale** against the contract that shipped. It carries Task 223's
"docs are always reviewed" split, which was reversed during `f-` — on a breach no reviewer
runs at all. See `f-implementation-exec.md` § "The over-cap contract changed mid-phase". It
needs re-running through `/cwf-requirements-plan`.

Two requirements were restated as properties after two withdrawn drafts (FR12), and FR14 was
added mid-phase. A requirement named after a mechanism could not survive the mechanism
changing; one named after an observable property could.
