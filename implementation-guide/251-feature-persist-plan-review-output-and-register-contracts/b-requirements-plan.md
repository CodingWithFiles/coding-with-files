# Persist plan-review output and register contracts - Requirements
**Task**: 251 (feature)

## Task Reference
- **Task ID**: internal-251
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/251-persist-plan-review-output-and-register-contracts
- **Template Version**: 2.1

## Goal
Define what must be true for review evidence to be complete and classifiable: the four
review-contract docs under integrity tracking, and plan-review outcomes recoverable from
the committed record.

## Findings that reshaped these requirements

Premises carried in from planning were checked against the tree. Several did not hold.
They are recorded rather than silently corrected, because each came from a BACKLOG entry
or a planning success criterion that now needs amending.

- **F1 — plan-review capture already exists.** Task 243 gave
  `subagentstop-changeset-review-capture` a second `plan` reviewer family: its
  `cwf-hook-matcher` line names all five `cwf-plan-reviewer-*` agents,
  `plan-mechanical-check` owns the plan-family run boundary and writes the
  `plan-review-run` marker, and `.cwf/docs/skills/plan-review.md` § 2 already mandates a disk reconcile
  via `security-review-classify`. The BACKLOG entry "Plan-review reviewer output is
  never persisted" is stale. The residual gap is the **record**: `.cwf/docs/skills/plan-review.md` § 2
  step 6 says "present a summary to the user", so nothing survives the session. Exec, by
  contrast, appends `## <Lens> Review` sections carrying `**State**:` into
  `f-implementation-exec.md`.
- **F2 — manifest membership is not the binding/record classifier.**
  `security-review-changeset` already separates the two by path: the markdown discount
  applies only to task-doc markdown under `directory-structure.base-path`
  (`implementation-guide/`). Everything under `.cwf/` and `.claude/` already counts as
  production. Registration is therefore justified on integrity grounds alone — these
  four docs bind ten reviewer agents, and a doc that binds agent behaviour is in effect
  a script — not as a prerequisite for classification.
  **Corollary A**: planning risk R4 is closed. Registration does not move a doc across
  the cap's code/doc boundary, because that boundary is the base-path test.
  **Corollary B — surfaced to the owner, not resolved here**: `a-task-plan.md` success
  criterion 2 ("every binding-prose doc distinguishable by a mechanical test, with no
  manual list to maintain") cannot be met by registration at any scope. `cwf-manage`
  supports no glob or pattern; all 112 manifest entries are literal paths, so the
  manifest *is* a manual list. The criterion is already satisfied by the base-path test
  F2 names. See Owner Decisions D1.
- **F3 — the unregistered set is 33 files, not 4.** Of 48 tracked files under
  `.cwf/docs/`, 15 are registered. The unregistered 33 include `workflow-preamble.md`,
  every `workflow-steps/*.md`, `task-type-inference.md`, `tool-check-rules.md` and
  `sandboxing.md` — all of which bind agent behaviour. The four in FR1 are an
  **owner-named subset, not coverage**; they are the highest-churn binding docs, so they
  carry the most unreviewed-drift risk per entry. Closing the rest is a separate task.
- **F4 — the exec State vocabulary is larger than the classifier's token set.**
  `security-review-classify` emits three tokens (`no findings`, `findings`, `error`) and
  additionally `missing: <reviewer>` as a *line shape*, not a token. The exec SKILLs map
  that line onto a skill-authored `**State**: capture-absent`
  (`.claude/skills/cwf-implementation-exec/SKILL.md`,
  `.claude/skills/cwf-testing-exec/SKILL.md`, each in its classify-and-record step), add
  `deferred` for the over-cap case, and carry a catch-all `error` for a launched
  reviewer appearing in neither list. Any requirement worded as "exactly the classifier's
  tokens" forbids `capture-absent` — the one State that keeps an uncaptured review from
  reading as clean.
- **F5 — on-disk modes.** The four docs are `0600`; the registered sibling
  `cwf-agent-shared-rules.md` is `0400` on disk with `0444` recorded. Recorded
  permissions are a **ceiling**: `validate` flags a file only when it carries a bit
  *outside* the recorded mask, and `fix-security` clamps to `actual & recorded`. So
  registering these at `0444` while they sit at `0600` leaves excess `0200` and a red
  gate until they are clamped; the mode they converge on is `0400`, not `0444`.

Churn measured over 2026-05-01 → baseline, sizing the hash-refresh burden:
under `.cwf/docs/skills/` — security-review 22 commits, plan-review 11,
best-practice-review 6, alignment-review 1. The already-registered
`.cwf/docs/skills/cwf-agent-shared-rules.md` took 8 over the same window, so the friction is
proven tolerable at that order; security-review is ~3× it.

## Functional Requirements
### Core Features

- **FR1**: The four review-contract docs — `.cwf/docs/skills/security-review.md`,
  `.cwf/docs/skills/plan-review.md`, `.cwf/docs/skills/alignment-review.md`,
  `.cwf/docs/skills/best-practice-review.md` — are recorded in
  `.cwf/security/script-hashes.json` under `data`, each with `path`, `permissions` and
  `sha256`, matching the shape of the existing `cwf-agent-shared-rules` entry. This is an
  owner-named subset of the 33 unregistered binding docs (F3), not coverage of them.
  - **AC1a**: `cwf-manage validate` exits clean on the committed tree.
  - **AC1b**: altering one byte of any of the four produces a `sha256` violation naming
    that file.
  - **AC1c**: each file's on-disk mode carries no bit outside its recorded mask. Recorded
    `permissions` is `0444` (the registered siblings' value); the working mode the four
    converge on is `0400`, and clamping them to it is part of registration, not a
    follow-up.
  - **AC1d**: the recorded digests are computed **after** every content edit this task
    makes to those files, and land in the same commit as the edits, per
    `.cwf/docs/conventions/hash-updates.md` § "How (mechanical, in order)". This binds
    FR1 to FR2: FR2 edits `.cwf/docs/skills/plan-review.md`, which FR1 registers.
  - **AC1e**: the **return path** from the `0400` clamp is documented and repeatable —
    `chmod u+w` → edit → re-derive the digest → re-clamp. NFR4 states the friction is
    intended but not how to get back through it, and this bit in practice: the `f-`
    robustness reviewer recorded that every re-edit needed the full cycle rediscovered.
    A mid-task failure after clamping must be recoverable by following a written path,
    not by working it out again.

- **FR2**: A plan-review REDUCE leaves, in the plan wf file it reviewed, a per-run record
  naming every launched reviewer and the State it reached, reusing the exec phase's State
  vocabulary and lens names. The **heading shape is design's to fix**, not this file's:
  see `.cwf/docs/skills/plan-review.md` § "3. Record: states in the plan file, reports in
  the task directory", which wraps the per-lens entries in a per-plan-type block so that
  wholesale replacement (AC2f) has a fixed anchor and no lens can be left showing a live
  State for a run it did not take part in. An earlier wording of this FR pinned
  `## <Lens> Review` at a fixed level; that pre-dated the wrapper and is corrected here.
  - **AC2a**: after a plan-review phase, a reader of the committed wf file can name
    every launched reviewer and its State without the session transcript.
  - **AC2b**: the States written are the exec set — the classifier's `no findings`,
    `findings`, `error`, plus the skill-authored `capture-absent` for a `missing:` line
    and the catch-all `error` for a launched reviewer in neither list (F4). No new token
    is coined; `missing` is not a State.
  - **AC2c**: a qualified State uses the exec `<token>: <reason>` form, and **every**
    degradation branch in `.cwf/docs/skills/plan-review.md` has one. Named, not
    line-numbered — this task edits that file, so line refs are stale by construction
    (AC1d puts the edits before the digests, so they move within this task):
    - step 0b `plan-mechanical-check` exit 1 — capture unavailable for the whole run;
    - step 0c `alignment-resolve` exit 1 — misalignment reviewer launched without its set;
    - § "Failure Handling", the capture-unavailable branch;
    - step 2 `security-review-classify` non-zero exit — a **usage** error, not "no
      reports found"; recorded as a State distinct from both `no findings` and
      `capture-absent`.

    None of these may be recorded as, or omitted into, `no findings`. (The fourth bullet
    was AC2d; it is the same rule at a fourth site, so it is folded in rather than stated
    twice, and its "distinct token" clause is already carried by AC2b.)
  - **AC2e**: the section records which revision of the plan it dispositions. REDUCE
    step 5 edits the plan file after classification, so a bare State would otherwise
    claim reviewers saw content they did not.
  - **AC2f — one invariant, covering both halves of the record.** A plan-review run
    replaces the **whole current record for its plan type** — the wf-file section block
    and the preserved reports together, as one set. Nothing from a previous run of that
    type is left standing *as current*: no second appended section block, and no
    preserved report still presented as live by a reviewer that did not run this time.
    **A preserved report that no current State names is a lost record that reads as a
    live one** — that sentence is the point of this AC, and it is why the two halves are
    one criterion rather than two. `plan-mechanical-check` sweeps the previous run's
    scratch reports at run start, so a design that replaced one half and appended the
    other would pair a live State with an unlinked report. (This subsumes what was AC3d;
    splitting them invited satisfying one and not the other, which is the failure AC3d's
    own rationale described.) **Replacing is not the same as destroying** — see AC3h.
  - **AC2g**: any report locator recorded is **repo-root-relative and resolves in the
    committed tree** — never an absolute path carrying the invoking user's home or
    `$TMPDIR` layout, and never a pointer into the scratch dir. Under D2 the report is
    persisted (FR3), so the locator names a durable target: a reader holding only the
    committed tree can follow it. The locator is marked as data, not instruction.
  - *(AC2h removed.* It required the sections be written before the checkpoint commit and
    deferred to D3 for an enforcement point. D3 has since settled **advisory, no hook**,
    which leaves AC2h stating an intent with no test — it can neither pass nor fail. The
    ordering intent is carried by NFR5 § AC-N5a/AC-N5c, where the advisory limit and the
    non-skip guard belong together. Removed in pass 2 alongside D1's stale gate.)

- **FR3**: A reviewer's report is preserved durably in the task directory whenever it
  carries substance beyond its State — every `findings` reviewer, and `error` /
  `capture-absent` to whatever extent something exists (AC3e) — so what a reviewer said
  outlives the scratch dir. The wf file itself stays state-only: it records which
  reviewers ran and what State each reached, and points at the preserved report; the
  report holds the substance.
  - **Owner decision (D2, settled)**: persist the reports. Grounds — a committed
    per-phase record is audit text, read rarely and later by someone reconstructing a
    decision; its residency cost is near zero and compressing it destroys the only
    record. A State token plus a scratch pointer cannot test the user story's claim,
    which is this task's whole motive.
  - **AC3a**: after a plan-review phase, every `findings`-state report is readable from
    the committed tree, without the scratch dir and without the session transcript.
  - **AC3b**: a preserved report is stored as data, carrying an explicit
    data-not-instruction marker. It is model-generated text entering a tree that
    reviewer agents read; nothing may treat it as instruction. Under FR5 that report
    also becomes an **input** to a fresh reviewer, so the marker must **travel with the
    bytes actually retrieved** (AC3g): a marker that sits outside the retrieved range is
    recorded but not delivered, which for the consuming reviewer is indistinguishable
    from having none.
  - **AC3c**: the wf file's section block itself does not grow with findings count: one
    heading plus one State line plus at most one locator line per launched reviewer, at
    most five reviewers. The substance lives in the preserved report, not the section.
  - *(AC3d merged into AC2f.* It stated the preserved-report half of a single re-run
    invariant whose other half was AC2f. One criterion, checkable as one thing.)
  - **AC3e**: `no findings`-state reviewers have no report preserved — their State is
    the whole of what they said. `error` and `capture-absent` preserve whatever exists,
    or record that nothing did.
  - **AC3f**: a preserved report records, per finding, whether the author applied or
    rejected it and why. The REDUCE already forms this judgement (§ 2 step 6 requires
    presenting it), so recording it adds no work; it is the one part of a review that
    cannot be reconstructed from the report afterwards, and it is what distinguishes a
    finding that was *rejected* from one that was silently *dropped*. Added after the
    owner raised chained lens review — see `c-design-plan.md` § "Forward compatibility".
  - **AC3g — addressability.** A consumer can retrieve **exactly one named lens's
    report, and nothing else**, addressed by a **producer-assigned name**, without
    reading the rest of the record and without searching it for the right place to
    start. Three properties, each of which the shipped record fails in a way that looks
    clean rather than broken:
    - **Not drawn from content.** The name comes from the fixed lens set, so nothing a
      report contains can make it pass for another lens's.
    - **Stays valid.** The address must not be invalidated by a later write to the
      record — and later writes are expected (AC3f responses, AC2e's revision line, a
      manual fix). An address computed from content lengths shifts under any insertion,
      and a straddling window then delivers two lenses' bytes with AC3b's marker outside
      the retrieved range. If an address can be invalidated, it must be re-derived and
      re-verified on every write, and a failed verification degrades the State rather
      than shipping a record that reads as usable.
    - **Reachable by every consumer — retrieval must fit the *narrowest* grant**, per
      `.cwf/docs/conventions/subagent-tool-selection.md`. `cwf-plan-reviewer-best-practice`
      is granted `Read, Grep, Glob, LSP` and **no `Bash`**
      (`.claude/agents/cwf-plan-reviewer-best-practice.md`), so any scheme requiring
      `cwf-markdown-reader` is unreachable for one of the five consumers.

      Note the two layers, because conflating them is how this gets "fixed" without being
      fixed: `permissions.allow` in `.claude/settings.json` gates **prompting**, and
      `cwf-markdown-reader` has been added there this task in the canonical `:*` form —
      a read-only parser alongside far more powerful write-capable helpers, so the entry
      is uncontroversial and removes prompt friction for every Bash-holding consumer. But
      an agent's `tools:` line gates **availability**, and that list is coarse: there is
      no `Bash(<cmd>)` form in agent frontmatter, so the only way to reach the reader from
      the best-practice reviewer is to grant it `Bash` outright. Allow-listing does not
      change its grant, and this AC is not satisfied by the allow-list entry.

    This is the enabling property for both consumers — the REDUCE's findings-only read
    and FR5's per-lens input. Without it, NFR1's bounded read is unreachable and every
    consumer degrades to reading the whole record.

    **Mechanism is design's to choose, and this AC does not pre-commit one.** Note only
    that a filename is itself a producer-assigned name not drawn from content, so a
    per-lens file satisfies all three properties with no anchor scheme at all — recorded
    because `c-design-plan.md` read the earlier wording as mandating *intra-file*
    anchors, and the intra-file record it produced fails retrieval in both directions
    (`--exact` returns the heading row alone; without it, a report's own heading
    substring-matches another lens's anchor and returns two sections).
  - **AC3h — the findings run survives its own replacement.** FR3's user story is that a
    claim about whether plan review prevents re-work can be *tested*. The normal cycle is
    `findings` → author edits the plan → re-run → clean. Under AC2f alone, the only run
    left in the tree is the final clean one, beside an Author Response (AC3f) for a run
    that found nothing: the findings that caused the re-work are gone, and the user story
    is untestable by construction. So the record must let a reader see **which run it is
    reading**, and must not silently destroy a superseded run's reports and their
    applied/rejected record. AC2f governs what is *current*; this AC governs what is
    *kept*. D2's own reasoning applies unchanged — compressing audit text destroys the
    only record. **Owner decision D6** names the two shapes and the cost.
  - **AC3i — no report may change what another lens's retrieval returns.** AC3g closes
    *anchor forgery*; this closes **structural bleed**: bytes inside one preserved report
    altering the retrieval of a different lens. Not hypothetical — a captured report has
    no trailing newline, so one ending in a closing fence turns into an *opening* fence
    and swallows everything below it; the shipped skill patched that with a separator,
    which makes the property a bug fix nobody is obliged to keep. The same class covers a
    report emitting the record's own header or index shapes. Under FR5 this is a security
    property, not a formatting one: it decides which bytes reach a fresh reviewer.
  - **AC3j — preservation's source and targets are trusted inputs, and failure degrades.**
    The source is the run-marker-designated per-task scratch dir; it must be a regular
    file, not a symlink, with the residual TOCTOU window stated as accepted. Write and
    delete targets come **only** from the fixed lens set joined to the already-resolved
    task directory — never from classifier stdout, never from report content. AC2f
    mandates *removal* inside a tracked directory, so what may be removed must be bounded
    by construction (FR4(a)/(d)). On any preservation failure the State degrades to
    `<token>: report not preserved (<reason>)` with the pointer omitted — AC3e's
    "preserve whatever exists" has no failure branch and points the other way.
  - **AC3k — what a task-directory consumer pays.** Up to five reports per plan phase,
    three phases, committed, in a directory other agents enumerate. That cost is observed,
    not hypothetical: this task's own `g-` had the security *changeset* reviewer read a
    preserved report. D2's "residency cost is near zero" is sound for a human reading
    audit text; it does not hold for a per-run directory enumerator, which is a different
    reader. The record must state what such a consumer pays and what bounds it — the
    reports being separately addressable, or placed so enumeration can exclude them,
    rather than every one of them becoming a candidate read on every run.

- **FR5**: Each reviewer receives, as a declared input, **its own lens's** section from
  the previous plan phase's preserved report, together with the author's response to it.
  - **Owner decision (settled)**: fold in, do not defer. The inputs a chain needs —
    durable per-lens reports (D2) and a recorded author response (AC3f) — are decided
    above, and the consumer is one resolver in `.cwf/docs/skills/plan-review.md` § 0 plus one line in the
    § 1 prompt templates: the same two sections this task already rewrites. Deferring
    would re-open a by-then `0400`, registered file and spend five plan phases at five
    reviewers each to land a few lines of prose.
  - **AC5a**: a reviewer receives only its own lens, and only the immediately preceding
    plan phase — not the full prior history. Independence is the property the MAP exists
    to provide, and breadth of prior context is what erodes it.
  - **AC5b**: the input is framed as *what you already said and what the author did with
    it — do not re-raise an applied finding*, never as a prior to agree with. Anchoring is
    the failure mode: a reviewer reading its predecessor tends to adopt that framing
    instead of looking afresh.
  - **AC5c**: the framing states that the previous report reviewed the **previous
    phase's** artefact. It is lens continuity across artefacts, not re-review of one — an
    unaddressed requirements-level concern *should* resurface at design, but a reviewer
    must not report the earlier file's findings as though they were the current file's.
  - **AC5d**: a preserved report fed as agent input is **untrusted content**. It is
    model-generated text plus author-written prose in a committed file, flowing verbatim
    into a fresh reviewer's context, so the consumer carries the same data-not-instruction
    framing the shared rules give project content. This inverts the invariant that made
    the record safe when nothing read it as input, and is the reason the framing is a
    requirement rather than a nicety.
  - **AC5e**: the absence of an input is **declared as a state**, never silently omitted,
    and the states are distinguishable from each other. An absent input must not be
    indistinguishable from an empty one — **nor from a lost one**. At least four:
    - **no previous phase** — a `requirements` review; the first reviewed phase.
    - **predecessor never reviewed** — the phase exists but no review ran.
    - **reviewed, record missing** — a review ran and the record was not written. D3
      makes the write advisory, so a compacted or hurried session produces exactly this,
      which makes it the *likely* case rather than an exotic one. An earlier wording
      folded it into "never reviewed"; `.cwf/docs/skills/plan-review.md` had to invent "predecessor state
      unknown" to cover it, so the implementation was ahead of the requirement and a
      re-derivation from this file would have dropped the safety state.
    - **record present, this lens absent from it** — the predecessor reviewer returned
      `error`/`capture-absent`, or the lens set changed. Whole-record absence and
      per-lens absence are different facts and must not collapse.

    **Absence is never, on its own, a `no findings` claim.** Only the predecessor's own
    recorded State may assert that.
  - **AC5f — the read side fails closed too.** NFR5's fail-closed rule is scoped to the
    classifier and capture, which is the record-*writing* side. The *reading* side needs
    the same: when a reviewer's input cannot be resolved, or resolves to something that
    fails a sanity check, that is **declared** — never silently treated as `absent`, and
    never proceeded past in silence. Two checks the shipped skill already performs that
    no requirement asked for, hence stated here: the retrieved range must not over-run
    into another lens, and the retrieved bytes must carry a marker naming **this**
    reviewer's lens (AC3b puts it there; nothing yet required the consumer to check it).
    A mis-slice that hands one lens another lens's report *labelled as its own* is worse
    than an empty input, and is precisely what AC5a exists to prevent.
  - **AC5g — the only mitigation must be shown to work.** FR1's whole argument is that
    prose binding reviewer agents must be hash-registered so it cannot drift unreviewed.
    FR5 then routes a **tracked but unregistrable** file — the preserved record, whose
    content changes every run — verbatim into a fresh reviewer's prompt. Its integrity
    therefore rests on the `DATA, NOT INSTRUCTION` marking **alone**; AC5d says as much
    ("inverts the invariant"). AC5a–AC5d all constrain what is written *into* the prompt;
    none required evidence that the marking holds. So: a predecessor section carrying
    instruction-shaped text must be **reported as a finding rather than obeyed**, and the
    consuming reviewer's own verdict must be unaffected — demonstrated, not asserted.
    Credit where it is due for blast radius: AC5a's one-lens/one-phase scoping *is* the
    survivability control if a redirect ever succeeds, and should be named as one. This
    was raised at `d-` and left open in that phase's report; a pass re-opening the
    requirements is where it lands.

- **FR6**: Every reviewer subagent is instructed to read markdown through
  `.cwf/scripts/command-helpers/cwf-markdown-reader` wherever it can, rather than pulling
  whole files in with `Read`. A reviewer's job is to assess a plan against conventions,
  abstractions and prior artefacts — it reads many files and needs a named part of most of
  them. Whole-file reads are where a reviewer's context actually goes, and the reader
  returns the requested section instead.
  - **AC6a**: the instruction reaches **every** reviewer, via a surface all of them
    already read, rather than being pasted into each prompt template. Ten reviewer agents
    exist; per NFR3 a rule restated per-template is a rule that drifts.
  - **AC6b**: the instruction is **conditional on the tool grant, and states both
    branches**. Four of five plan reviewers hold `Bash`; `cwf-plan-reviewer-best-practice`
    does not, and neither do four of the five changeset reviewers. For those, `Read` with
    `offset`/`limit` and `Grep` are the **primary and correct** path, not a degraded
    fallback — `.cwf/docs/conventions/subagent-tool-selection.md` § "Convention" already
    says exactly this and is what the instruction cites. An unconditional "use the reader"
    instruction reaches an agent that cannot run it, and that failure is the clean-looking
    one: a tool error, no stated recovery, and a review that proceeds without the input.
  - **AC6c**: `cwf-markdown-reader` is on the `permissions.allow` list in
    `.claude/settings.json`, so a reviewer following the instruction does not trip a
    prompt it cannot answer. A headless subagent cannot respond to a permission prompt, so
    an un-allow-listed helper is not merely slow for it — it is unusable. (Added this
    task, in the canonical `:*` form. The file is not hash-tracked, so no digest refresh
    is implied.)
  - **AC6d**: the instruction says what the reader is *for* — `sections` to find the part,
    then `section` to fetch it — and does not imply the reader replaces `Read` for a file
    that must genuinely be read whole, or for non-markdown.

- **FR4**: **F1–F3** are each recorded against a BACKLOG entry, so a refuted premise is
  not lost with this task's files. (The headline said F1–F5 while AC4a covered only
  F1–F3 — the same headline-wider-than-its-own-AC defect this pass caught in FR3. F4 and
  F5 are working facts consumed by AC2b and AC1c; neither is a refuted premise that
  outlives these files, so neither warrants an entry.)
  - **AC4a**: F1/F2/F3 are each recorded against a BACKLOG entry — the stale
    "Plan-review reviewer output is never persisted" entry amended or retired, the
    33-file registration gap recorded, and the base-path classifier noted against
    "Changeset review verdicts carry no information".

### User Stories
- **As a maintainer reading a task's committed record months later**, I want to see
  which plan reviewers ran, what State each reached, and — for those that had something
  to say — what they said, so that a claim about whether plan review prevents re-work
  can be tested rather than asserted.
- **As a maintainer editing a review contract**, I want an integrity failure if the file
  changed outside a task that reviewed the change, so that the instructions binding ten
  reviewer agents cannot drift unreviewed.

## Non-Functional Requirements
### Performance (NFR1)
- **No additional workflow turn, and no additional agent launch.** That is the whole of
  the cost constraint. Every input to the section block is already in hand at REDUCE: the
  classifier output the step already reads carries both the State and the report path.
- **Helper invocations and file reads are not forbidden**, and an earlier wording that
  forbade both was false in the same way twice over. REDUCE step 1 *mandates* a helper
  (`cwf-markdown-reader`) and preservation needs file operations; the REDUCE already
  reads each `findings` reviewer's findings section, and FR5 *requires* a reviewer to
  read its predecessor's. The pass-2 correction below names "or file read" as the root
  cause of the container-shape error and initially left "or helper invocation" standing —
  the same falsehood, in the same bullet, reopening the same failure mode. Both are gone.
- What is discouraged is the **unbounded** read: a consumer should not read a whole
  preserved record to reach one lens's part of it. **This is an affordance requirement,
  not an enforced property, and it must be worded as one.** The consumer is a model with
  `Read`/`Grep` and full discretion over how much it reads; nothing can stop it reading
  the file whole. What the requirement can demand is that a bounded read be *possible* —
  that is AC3g — and that the consumer instruction *ask for* one. NFR5 already models
  this honest form for FR2/FR3 under D3; the same honesty applies here, and stating a
  bound as a property the design cannot deliver is how an unmet requirement reads as met.

### Usability (NFR2)
- A maintainer who reads the exec review sections needs nothing new to read the plan
  ones — same headings, same States, same `<token>: <reason>` qualifier form.
- A hash refresh for the four follows the existing `hash-updates.md` procedure with no
  special case.

### Maintainability (NFR3)
- Reuse over duplication: the capture hook, the `plan-review-run` marker and
  `security-review-classify` are consumed unchanged. This task adds no new mechanism for
  capture or classification.
- The State vocabulary and the `missing:` → `capture-absent` mapping are currently
  stated twice, near-verbatim, in `cwf-implementation-exec/SKILL.md` and
  `cwf-testing-exec/SKILL.md`. Stating it a third time in `.cwf/docs/skills/plan-review.md` would make
  three copies of one rule that must stay in step. Either single-source it — the
  registered `cwf-agent-shared-rules.md` is already read by all ten reviewer agents — or
  record the third copy as an accepted cost with a reason. Silent duplication is not an
  option. See Owner Decisions D4.
- No `.cwf/templates/pool/` change is implied: exec's review sections are appended by
  the skill and appear in no template, so the plan-side sections follow the same route.

### Security (NFR4)
- Nothing here may make an integrity or capture failure quieter. No path turns a
  `missing:`/`error` reviewer into an absent section, and no tooling recomputes a hash to
  clear a violation.
- Registering a doc clamps its working mode to `0400` against a recorded ceiling of
  `0444` (F5). Editing it thereafter needs an explicit `chmod u+w` and a rehash in the
  same commit. That friction is intended, and is what registered scripts already carry.
- The captured reports are model-generated text. The record points at them and does not
  import their content; the locator is marked as data, not instruction (AC2g).
- **Accepted risk, recorded here rather than only in the doc that implements it: unread
  bytes are committed.** FR3 preserves reports verbatim and the design deliberately does
  **not** read them, so that they do not enter the REDUCE's context. The consequence is
  that whatever a reviewer quoted — absolute paths carrying the invoking user's home or
  `$TMPDIR` layout, or anything quoted out of a file it scanned — lands unexamined in a
  tracked file, and on a public repo is published irreversibly. AC2g forbids exactly that
  leakage in the **locator**, one line; the report body beside it carries it freely. This
  is a posture decision, so it belongs in the requirements: as written, NFR4 read as
  though the locator were the only untrusted-content concern.
- **The marking is a mitigation, not a boundary.** AC3b's delivery fix and AC5d's
  untrusted-input classification are both right, but no control fully closes the
  instruction/data boundary. Design for a successful redirect to be *survivable* rather
  than impossible: AC5a's one-lens/one-phase scoping is that control, and AC5g is the
  evidence that the marking holds at all. NFR4 previously read as though the marker
  closed the hole.
- **FR5's input is the one agent input that cannot be hash-registered.** Its content
  changes every run, so FR1's integrity argument — prose binding reviewer agents must not
  drift unreviewed — cannot be extended to it. That asymmetry is recorded here so it is
  visible beside FR1's argument rather than only in AC5d.

### Reliability (NFR5)
- Fail closed: if the classifier cannot run, or capture was unavailable, the record says
  so in the `<token>: <reason>` form (AC2c/AC2d) rather than omitting the section.
- **Stated limit, not a guarantee (D3, settled — advisory)**: FR2 and FR3 are executed
  by a model following `.cwf/docs/skills/plan-review.md` prose. Prose is advisory — a compacted or hurried
  session can skip it — whereas a hook is deterministic. The owner has chosen to keep it
  advisory and state the limit rather than extend a hook. So "a phase cannot be committed
  as reviewed while its record is empty" is an **intent, not an enforced property**, and
  the docs must say so in those terms.
  - **AC-N5a**: `.cwf/docs/skills/plan-review.md` states the limit explicitly where the write is
    specified — a reader must not be able to mistake it for an enforced guarantee.
  - **AC-N5b**: the enforcement gap is recorded in BACKLOG, with the reasoning, so the
    choice is revisitable rather than forgotten.
  - **AC-N5c**: stating the limit is **not enough on its own**, and AC-N5a alone made it
    worse. Telling an executing model that a step is unenforced is the inverse of the
    guard it needs: the most common authoring smell in the reference corpus is the
    rationalisation loophole — no guidance discouraging an agent from skipping a required
    step — and a bare "this is advisory" reads as permission to skip. Under D3 prose is
    the only control left, so `.cwf/docs/skills/plan-review.md` must carry **all three**
    where the write is specified: the honest limit (AC-N5a), an explicit non-skip
    instruction, and a **completion criterion** — the phase is not complete until every
    launched reviewer has a recorded State. This also carries the ordering intent that
    was AC2h.

## Constraints
- No added turns — the binding constraint, from the cost finding motivating this task.
- Reuse the exec-phase mechanism; do not invent a second one, and do not coin a second
  noun for it. Scope: this governs the **wf-file record** — that artefact is a
  `## <Lens> Review` section with a `**State**:` line, as exec already writes. It does
  **not** govern the preserved report, which exec has no counterpart for; that is a
  distinct artefact with its own name, and FR3 states its properties as outcomes. Do not
  read this constraint as fixing the preserved report's container shape.
- Recorded permissions are an upper bound and are never raised.
- BACKLOG and CHANGELOG are mutated only via `backlog-manager`.
- Content edits precede digest recording, in one commit (AC1d).
- Forward note for `/cwf-implementation-plan`: `hash-updates.md` § "Plan-time
  disclosure" requires `.cwf/security/script-hashes.json` to appear as a Supporting
  Change in the d-plan's Files-to-Modify, alongside the hashed paths this task edits.
- `a-task-plan` and `e-testing-plan` receive no plan review at all — the plan family's
  phase set is `requirements|design|implementation`. Out of scope here; recorded for the
  BACKLOG (planning D6). Note the consequence: under FR2 those files carry no section,
  which is indistinguishable from a lost record.

## Owner Decisions
Raised by plan review.

- **D1 — settled: amend.** `a-task-plan.md` success criterion 2 was unachievable as
  worded (F2 corollary B) and already satisfied by the existing base-path test. The
  owner amended the criterion via `/cwf-task-plan 251`. Nothing here depends on it; the
  goal no longer overclaims.
- **D2 — settled: persist.** `findings`-state reports are preserved in the task
  directory (FR3). The record is not state-only.
- **D3 — settled: advisory, limit stated.** No hook is extended. `.cwf/docs/skills/plan-review.md` states
  that the write is advisory, and the enforcement gap is recorded in BACKLOG (NFR5
  AC-N5a/AC-N5b).
- **D5 — settled: fold in, do not defer.** Chained lens review is FR5, not a BACKLOG
  entry. The owner's reasoning, recorded because the first instinct was the wrong one:
  the enabling properties are already decided here, the consumer is two edits to sections
  this task already rewrites, and this task's own F1 is a worked example of a deferred
  entry going stale while the thing it described was built elsewhere.
- **D6 — open, raised in pass 2**: AC3h requires a superseded run's reports and their
  applied/rejected record to survive the re-run that replaces them, because otherwise the
  only run left in the tree is the final clean one and FR3's user story is untestable by
  construction. Two shapes, and the choice is the owner's because it is a cost trade:
  **(a) retain by run** — a superseded run's reports are kept, marked superseded, and the
  current run is identified; the record grows with every re-run of a plan type.
  **(b) retain the findings run only** — keep the last run that had findings alongside the
  current one; bounded at two, loses the middle of a three-plus-round cycle.
  Recommendation: **(a)**, on D2's own reasoning — audit text is read rarely and later,
  its residency cost is near zero, and compressing it destroys the only record. Against
  that, AC3k's directory-enumeration charge is real and grows under (a), which is exactly
  why it is put to the owner rather than settled here.
- **D4 — open, for design**: single-source the State vocabulary into
  `cwf-agent-shared-rules.md` (touching both exec SKILLs), or accept a third copy in
  `.cwf/docs/skills/plan-review.md` and record why? A design-phase choice, not an owner one — resolved in
  `c-design-plan.md`.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No — two, plus bookkeeping.
- [ ] **Risk**: high-risk components needing isolation? No.
- [ ] **Independence**: separable? Yes in principle, but each half is small and turn
      count is the constraint; splitting costs more workflow overhead than it saves.

**Result**: 0 of 5 triggered. No decomposition.

## Acceptance Criteria
Rollups. The checkable content is in each FR's own AC bullets above.
- [ ] AC1: FR1's AC1a–AC1e hold.
- [ ] AC2: FR2's AC2a–AC2g hold. (AC2d folded into AC2c; AC2h removed — see there.)
- [ ] AC3: FR3's AC3a–AC3c and AC3e–AC3k hold. (AC3d merged into AC2f — see there.)
- [ ] AC4: FR4's AC4a holds.
- [ ] AC5: FR5's AC5a–AC5g hold.
- [ ] AC6: NFR5's AC-N5a–AC-N5c hold.
- [ ] AC8: FR6's AC6a–AC6d hold.
- [ ] AC7: D4 and D6 are resolved. D4 is a design choice, settled in `c-design-plan.md`;
      **D6 is the owner's**, and is open. (D1 settled — see Owner Decisions.)

## Pass 2 revision — what these requirements got wrong

Raised by the owner after `f-`/`g-` had shipped, on seeing the preserved record in the
tree. Six defects, recorded rather than quietly overwritten, because five of them
propagated into `c-` and one of those is the root cause of the container-shape error the
design has to undo.

- **NFR1 said "or file read" — the root cause.** Cost was the intent: no extra turns,
  launches or helper invocations. But "or file read" made *not reading* a requirement,
  which is false on its face — the REDUCE has always read each `findings` reviewer's
  findings section, and FR5 requires a reviewer to read its predecessor's. `c-` inherited
  it as "preservation must not read the report", which generalised into a blanket no-read
  rule; under a blanket no-read rule the preserved record's container shape looks free,
  so it went unexamined and the retrieval path went untested. Corrected: the constraint is
  on *unbounded* reads, and AC3g is the new requirement that makes a bounded one possible.
- **AC2g described a locator that D2 had already superseded.** It required the locator be
  "relative to the scratch parent" and called it "a within-session pointer whose target
  does not survive the next run". D2 then settled on durable persistence in the task
  directory. The shipped implementation already contradicted AC2g's literal text.
  Corrected to a repo-root-relative locator resolving in the committed tree.
- **FR3's headline was narrower than its own AC3e** — headline `findings` only, AC3e also
  `error` and `capture-absent`. The design followed AC3e. Headline widened to match.
- **AC3b required the data-not-instruction marker to be *stored*, not *delivered*.** When
  AC3b was written nothing read a preserved report as input; FR5 changed that and AC3b was
  never revisited. That gap is exactly what the security changeset reviewer found in `g-`:
  the marking sat outside the retrieved range, so the control was recorded but never
  reached the consuming reviewer. AC3b now requires it to travel with the retrieved bytes.
- **The AC3 rollup listed AC3a–AC3e**, omitting AC3f — the applied/rejected record, which
  is FR5's enabling requirement. Corrected, and the rollups re-derived after the pass-2
  review's merges and additions.
- **A Constraint baked container shape in.** "do not coin a second noun for it (the
  artefact is a `## <Lens> Review` section with a `**State**:` line)" was written about the
  wf-file record, but read as governing the preserved report too. Scope now stated.

Also corrected: **D1** was still recorded open after the owner amended `a-task-plan.md`
success criterion 2, and AC7 still gated on it.

What survived the owner's six corrections untouched — stated as outcomes and genuinely
shape-independent: FR1's AC1a–AC1d, FR2's AC2a–AC2f, FR5's AC5a–AC5d, FR4, NFR2, NFR3.

**The pass-2 plan review then found sixteen more**, several of them defects introduced or
left standing by the six corrections above. They are recorded in § "Requirements Review"
rather than restated here.

## Plan Review — requirements

Plan revision reviewed: `49f58278c807b24aeac59a2df31e0bcf61695f2a`

Pass 2. Five reviewers launched, five captured, all `findings`; sixteen findings applied,
one rejected. Per-finding Author Response is in each preserved section.

### Security Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/requirements-review-reports.md` § "Security Review"

### Best-Practice Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/requirements-review-reports.md` § "Best-Practice Review"

### Improvements Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/requirements-review-reports.md` § "Improvements Review"

### Robustness Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/requirements-review-reports.md` § "Robustness Review"

### Misalignment Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/requirements-review-reports.md` § "Misalignment Review"

### Mechanical check

`plan-mechanical-check` returned 4 findings, all one defect: F4's citations of the two
exec SKILLs were written without their `.claude/skills/` prefix, so two resolved to
nothing and two collided with `cwf-backlog-manager/SKILL.md` on basename. Applied — the
citations now carry repo-relative paths, which was independently the misalignment
reviewer's finding 4.

### Pass 1 record — not recoverable

Pass 1's five reviewer reports were captured only to the per-task scratch dir, before the
preservation contract existed. `plan-mechanical-check` swept them at the start of this
run, so they are gone.

**State**: `capture-absent: pass 1 reports swept before preservation existed`

Recorded as a State rather than as a pointer to a dead path. The superseded record cited
`<scratch>/task-251/<reviewer>-review-output-requirements.out` and called it "superseded by
the next run" — a locator AC2g now forbids and a durability claim FR3/AC3a now forbid,
resolving to nothing in the committed tree. This is the loss AC3h and D6 are about, met on
this file's own first re-run: the pass that found the original defects left no evidence
behind. Its findings survive only as the § "Requirements Review" prose the pass-1 REDUCE
wrote, which is now the § "Pass 2 revision" section above.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All FRs and NFRs implemented. FR1 landed in pass 1; FR2, FR3, FR5 and FR6 were reshaped in
pass 2 when the container changed. The pass-2 additions — AC3g–AC3k, AC5e's fourth state,
AC5f, AC5g, AC6a–AC6d — each carry their own test case, and six of them covered paths that
had no case at all before.

**AC5f and AC5g are verified only in the negative direction.** TC18 asserts rejection of a
malformed run key and TC16 asserts refusal of an instruction-shaped predecessor; no case
asserts the positive path. Recorded rather than counted green.

## Lessons Learned

**Restating a requirement is not resolving it.** AC5f said the run key comes from the
predecessor's block. So did `c-`, `d-` and the shipped text. None of the four checked what
that block actually contained — a 40-character revision and five pointers, no run key. Four
documents agreed with each other and the referent was never opened.

The requirements-phase reviewers were right to force the four-state disposition set. The
fourth state, `predecessor state unknown`, is what the run-key defect would have degraded
into — which is also why it would have been invisible. A fail-closed default hides a total
failure just as well as it prevents a silent one.
