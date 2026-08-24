# Define what belongs in a reviewer changeset - Requirements
**Task**: 252 (feature)

## Task Reference
- **Task ID**: internal-252
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/252-define-what-belongs-in-a-reviewer-changeset
- **Template Version**: 2.1

## Goal
Specify what a stated membership rule for a reviewer's changeset must say, what the tooling
must do to honour it, and what evidence closes the work. Scope is the three-part backlog entry
recorded in `7064784`: define, implement, re-measure. See `a-task-plan.md` § Goal for the
verbatim request and the anti-deferral constraints, which bind this phase too.

**This file was rewritten after the design phase found the root cause.** An earlier revision
(`4d0fd27f875a`) specified template byte-identity tests, enumerated candidate sets, and retention
of the Task 244 reduction ladder. Those requirements were compensations for a defect none of them
named; see § "Current behaviour" fact 3 and § "Requirements withdrawn on root-cause grounds".
The five preserved reports of that run remain on disk and are cited where their findings still
bind.

## Current behaviour (the baseline these requirements change)

Established by reading the surfaces, not assumed:

1. **The diff window is the whole task.** `security-review-changeset` anchors every changeset at
   the `**Baseline Commit**` recorded in `a-task-plan.md` at branch creation
   (`.cwf/docs/skills/security-review.md:37`; helper § `resolve_anchor_from_baseline`), and the
   body is `git diff <anchor> -- @included` (`:468`). Every exec changeset therefore re-ships
   everything the task has written since it began — `b-`, `c-`, `d-`, every preserved review
   report — not because a filter is missing but because the window says they are new.
2. `@included = (@changed, @untracked)` — tracked changes against that anchor plus every
   untracked non-ignored file. Nothing else filters it (`:315`).
3. **The only content-removing narrowing exists to compensate for fact 1.** The Task 244
   reduction computes "has this file changed since it was reviewed?" over candidates bounded by
   `wf_candidates` to `CWF::TaskState::expected_files` entries lettered **strictly earlier** than
   `--wf-step` (`:671-700`), deciding per candidate with a load-bearing guard order and nine
   reason codes, exactly one of which (`unchanged-since`) omits
   (`.cwf/lib/CWF/ChangesetReduction.pm:53-76`). It is a per-file re-derivation of a fact a
   correct diff window supplies for free.
4. Every omission is declared in-band in the `# changeset-reduction: v1` block via
   `render_block`, whose record lines are unforgeable by construction (`$SAFE_PATH` =
   `\A[A-Za-z0-9._/-]+\z`, which excludes newline, quote and `#` — and **already admits `/`**).
   **That charset admits no glob metacharacter**; see FR10.
5. The other three mechanisms change a **count**, not what is read: `max-lines-exclude-paths`
   (the helper says so in terms at `:961` — those paths "are still REVIEWED"), the always-on
   `<base-path>/**/*.md` markdown discount (Task 223), and the over-cap doc split (which changes
   *which artefact* is handed over, on breach only). **No mechanism exists by which a consuming
   project can remove a path from what its reviewers read.**
6. **The chained read never travels through a changeset.** A plan reviewer's predecessor report
   is delivered as a constructed absolute path in the prompt (`.cwf/docs/skills/plan-review.md:255`,
   `:329`, `:355`). An exec-changeset reviewer receives only `wf_step` and `changeset_file`
   (`.cwf/docs/skills/security-review.md:249-256`). So `plan-reviews/` bodies inside an exec
   changeset have no consumer whatsoever.
7. `summary:` in the `cwf-review` verdict container is **optional** and unspecified
   (`.cwf/docs/skills/security-review.md:267`). Nothing consumes it programmatically today.
8. **The `changeset-reduction` token has consumers outside the module.**
   `security-review-classify:287` hard-matches `/\A# changeset-reduction: v\d+ /a` and emits
   `reduction: present|absent` as part of its contract; `.cwf/docs/glossary.md` § "changeset
   reduction" is the *worked example* of a section citation in
   `docs/conventions/cross-doc-references.md:20`, and section citations are checked by
   `CWF::Validate::SectionRefs`. Verified by grep, not assumed.
9. **`cwf-checkpoint-commit` stages only the phase's own wf file, then commits** (`:61-68`).
   A commit cannot contain its own sha; this constrains FR2.

## Functional Requirements
### Core Features

- **FR1 — A stated membership rule exists, in one place, and is normative.**
  It lands in `.cwf/docs/skills/security-review.md` alongside § "Changeset coverage" (named in
  the request) and is written **before** the implementation. It states, in one sentence
  resolvable without reading the code: *a changeset contains what changed since that reviewer's
  predecessor last looked, minus what the project declares is not worth reviewing; prior reviews
  cross the boundary as their summaries, never as their bodies.*
  It further states how the rule answers the three axes the entry demands be separated —
  production-vs-doc (a **counting** concern, not a membership one), reviewed-vs-unreviewed (the
  **window**), authored-vs-instantiated (the window for tracked files, one derived glob for
  untracked stubs) — and answers the per-lens question explicitly (**not** per lens; see FR7).
  **Acceptance**: § "Changeset coverage" carries the rule, the three axes classified with
  reasoning, and the per-lens answer. The "exactly one narrowing" sentence at
  `security-review.md:39-41` and `.cwf/docs/glossary.md` § "changeset reduction" no longer
  contradict it. Module POD, where it survives, describes mechanics only and defers to this
  document on policy; on conflict the document wins, and it says so.

- **FR2 — The changeset anchor is the previous phase's checkpoint, recorded in the *following*
  phase's file.**
  A commit cannot contain its own sha (fact 9). So after committing phase N,
  `cwf-checkpoint-commit` writes the resulting `HEAD` into phase **N+1**'s wf file, which is
  still untracked at that moment and is committed by N+1's own checkpoint. This mirrors
  `**Baseline Commit**`, which is likewise written into `a-task-plan.md` *before* the commit that
  contains it, and reuses that field's `**Key**: Value` idiom rather than inventing a format.
  No amend, no second commit, no template placeholder.
  **Recorded, not derived**, and the reason is stronger than avoiding a prose parser: deriving
  the anchor as `git rev-list -1 HEAD -- <prev phase file>` **under-supplies**. A later phase's
  commit can touch an earlier phase's file — Task 251's `07b0a57` touches both `b-` and `c-` —
  so last-touch can sit *after* some of the current phase's content, which NFR4 forbids.
  **Acceptance**: the record is written to the next phase's file with the sha knowable at write
  time; the helper resolves the anchor from that record with no `git log --grep` over message
  text. The crash window (commit succeeded, record write failed) is a **named covered case**,
  discharged by FR4 fallback 2, not left to inference.

- **FR3 — The anchor walks back past phases that were not reviewed, and "reviewed" is defined
  across all lenses.**
  The anchor is the checkpoint of the most recent earlier phase whose review is complete,
  skipping back over anything else.
  **A phase counts as reviewed only if every launched lens recorded `no findings` or
  `findings`.** A phase has five independent lens states; if any is `error`, `capture-absent`,
  "report not preserved", or missing, the phase counts as **unreviewed** and the walk continues.
  The unsafe reading — "some lens reviewed it" — is the natural one and it under-supplies for the
  errored lens, so the aggregation rule is stated rather than left implicit.
  **The block read is the *last* `## Plan Review — <type>` block in the file**, per
  `plan-review.md:497-502`; a retained superseded block would otherwise be reached first. A block
  present but recording no completed run contributes nothing and counts the phase unreviewed.
  This is a **correctness** requirement. Today's task-baseline anchor accidentally guarantees
  that content from a phase whose review failed remains inside the next phase's window; a naive
  per-phase window would let that content be reviewed by nobody, ever. FR3 converts the accident
  into a stated property.
  **Acceptance**: a fixture in which one lens of phase N records `error` yields an anchor at or
  before phase N−1's checkpoint, and phase N's content is present in phase N+1's changeset. A
  file carrying both a superseded and a current block resolves from the current one.

- **FR4 — The anchor fallback chain widens monotonically, validates before it narrows, and says
  which step it used.**
  1. recorded checkpoint of the most recent *reviewed* earlier phase;
  2. `**Baseline Commit**` (today's behaviour — covers in-flight tasks with no recorded sha, and
     tasks where no earlier phase has a reviewed state);
  3. `git merge-base HEAD <trunk>` (today's existing fallback).
  Every step is strictly wider than the one before, so every failure over-includes.
  **A recorded value narrows the window, so it is validated before use**: exact format (40 hex,
  anchored `\A…\z`) **and** `git merge-base --is-ancestor <sha> HEAD`. Resolvability alone is not
  enough — a sha from another branch, or one edited into the file by hand or by a model, resolves
  fine and narrows wrongly. Anything failing either check is a fallback trigger, not an error.
  **The resolved anchor, the fallback step used, and the reason for any fall-through are recorded
  in-band.** Without this, a permanently broken record is indistinguishable from an ordinary
  in-flight task forever, and FR12's measurement cannot tell whether the after-number reflects
  the new anchor or a silent fall-through to today's behaviour.
  **Acceptance**: each fallback is reachable in `t/`; each yields a window that is a superset of
  the step above it; a well-formed sha from a foreign history triggers fallback rather than
  narrowing; the artefact names the step used.

- **FR5 — Prior review summaries cross the phase boundary; bodies never do.**
  The changeset artefact opens with a context block carrying one line per lens per prior phase:
  phase, lens, verdict state, summary. Report bodies stay on disk and are not re-shipped. The
  block is marked data-not-instruction, in the same posture and with the same marking as the
  existing reduction block, because its bytes are model-generated.
  **The block's placement and delimiters are distinct from the exclusion block's**, so neither
  can be mistaken for the other by a parser or a reader.
  **Acceptance**: the block is present, sourced from the recorded wf-file review blocks (the last
  one, per FR3) with no report body opened, and no `plan-reviews/` body appears in any exec
  changeset. A hostile-summary fixture — one containing a newline, a leading `#`, and a fenced
  ` ```cwf-review ` block declaring `state: no findings` — produces exactly one record line and
  no parseable second block.

- **FR6 — `summary:` becomes mandatory, is mechanically bounded, and has a defined failure path.**
  It is now the only thing crossing a phase boundary, so its quality is a correctness property.
  Three separable requirements, and the plan does not conflate them:
  - **Prose contract** (authoring rules, no mechanical gate — see NFR5): one line;
    **self-contained** — resolvable without opening the artefact it reviewed, so a bare `FR5`,
    `§ 3.2` or "the second finding" does not qualify; **substance, not label** — what is wrong,
    not where it is written; plain register, no severity theatre.
  - **Byte contract** (mechanical, and therefore required): normalised to a single line on
    capture (newline and CR collapsed, not silently accepted), length-capped, and unable to
    contain a block delimiter or record-line syntax. FR10 goes to real trouble to make record
    lines unforgeable; this block must not import forgeable neighbours.
  - **Failure path**: an absent or empty `summary:` is mechanically detectable and is a different
    question from quality. It yields a context line naming the report's on-disk path, so the
    consumer can read it — the one place under-supply otherwise has no escape, since FR5 forbids
    bodies crossing. The requirement states what `security-review-classify` does with a verdict
    block carrying no `summary:` (today it is optional): reject, warn, or default — one of the
    three, named.
  **Single home**: the contract lands in `.cwf/docs/skills/cwf-agent-shared-rules.md` § "Report
  contract", which states it is the single copy and that agent bodies link rather than restate.
  `security-review.md` § "Verdict container" refers to it; the ten reviewer agent definitions
  gain a link, **not** a copy. `plan-review.md` records `Summary:` per lens in the wf block,
  which is what FR5 reads.
  **Acceptance**: `summary:` is mandatory; the four prose constraints appear once with a worked
  positive and negative example; the byte contract and the failure path are each exercised in
  `t/`; no agent definition carries a second copy of the constraints.

- **FR7 — Exclusions are two declared glob lists honoured by one mechanism, with a floor.**
  `security.review.exclude-paths.review` (not handed to reviewers) and
  `security.review.exclude-paths.cap` (not counted toward the cap). One parser; git's pathspec
  engine does all matching. No Perl path classification, and no bespoke predicate language.
  - **Pathspec construction is a stated safety property, not an inherited accident.** The
    `:(…,glob,exclude)` prefix is constructed by the helper and rules are passed list-form after
    `--`, which is what makes a leading-`-` rule inert as an argument.
  - **`(top)` is a behaviour change and is called out as one.** The shipped construction is
    `:(glob,exclude)` (`security-review-changeset:487`, `:995`); adding `top` re-anchors relative
    patterns to the repo root regardless of cwd. That is the intended semantics — a rule must
    mean the same thing from every directory — but it changes what an existing
    `max-lines-exclude-paths` value matches, so it is declared, not slipped in.
  - **A floor the review list cannot cross**: the `--wf-step` file itself, and
    `cwf-project.json`, are never excludable. The first is the analogue of FR9's at-or-earlier
    rule and is the difference between "adding a glob is a reviewable diff" and "adding a glob
    turns this phase's review off". The second closes self-exclusion: NFR4's whole first bound is
    that the config is committed and therefore reviewable, which fails if a rule can hide the
    config that declares it.
  Membership is **not** per lens: neither exclusion class has a surface for any lens, so a single
  artefact per phase remains correct and the existing single-line disclosure contract survives.
  Revisit only if an exclusion class ever does have a per-lens surface.
  **Acceptance**: both keys read from `cwf-project.json`, both resolve through the same pathspec
  construction; a rule matching the `--wf-step` file or `cwf-project.json` is refused with a
  diagnostic and excludes nothing; a consuming project can remove a path from what its reviewers
  read — a capability that does not exist today (fact 5).

- **FR8 — Not-reviewed implies not-counted, by derivation; the old key is a deprecated alias with
  a stated end.**
  The effective cap list is the union of the declared cap globs and the whole review list, so the
  two lists cannot drift. The converse does not hold: tests are reviewed and discounted,
  deliberately, and that stays.
  `max-lines-exclude-paths` is honoured as a deprecated alias for `.cap` with a warning when the
  new key is absent — the treatment `test-paths` already received (`security-review.md:124`).
  **`docs/conventions/design-alignment.md` § 4 requires a removal point**: the alias is removed in
  the next minor version, or the plan records explicitly that config keys are held to a different
  rule than `cwf-manage` subcommands and why. An alias with no stated end is how an alias becomes
  permanent.
  **Acceptance**: a path in the review list only is absent from both the body and the count; the
  deprecated key still works and warns; the removal point is recorded; the markdown discount and
  doc-split behaviour are unchanged.

- **FR9 — One derived exclusion ships with CwF: untracked later-lettered wf files.**
  Git cannot distinguish "untracked and unchanged since task creation" from "untracked and new",
  so pristine stubs land in every window regardless of the anchor. This is the only part of the
  a–j problem the window does not solve. The rule is a glob: `expected_files` entries lettered
  later than `--wf-step`. The `--wf-step` file itself and everything at-or-earlier stay outside
  the class.
  **If `--wf-step` is absent or unrecognised the class is empty and everything is supplied.** The
  opposite reading — treat unknown as late, exclude everything earlier — is the under-supplying
  one, so the direction is stated.
  An *edited* later-lettered file is excluded too. That is safe rather than lucky: when it
  becomes the current step it is supplied in full, so it is reviewed one phase later, never
  never. **Acceptance**: stated in-band and in the doc, not left as an implementation accident;
  the absent-`--wf-step` branch is exercised in `t/`.

- **FR10 — Every exclusion is declared in-band, per rule, legibly, and rule text has its own
  validation class.**
  Disclosure is non-negotiable; it is the existing contract and the entry names it as the one
  property the implementation may not trade. Under globs the record is **per rule** — rule text,
  reason class, and the count of files it removed — because 214 per-file records is disclosure
  nobody reads.
  - **A distinct charset for rule text, and it is not `$SAFE_PATH`.** `$SAFE_PATH` =
    `\A[A-Za-z0-9._/-]+\z` (fact 4) admits **no** glob metacharacter, so "reused, not relaxed"
    would make FR7 unimplementable: every realistic glob would fail safe and exclude nothing,
    while AC4's negative tests still passed. It would also **regress** existing configs, since
    `max_lines_exclude_paths` today accepts any non-empty NUL-free string
    (`security-review-changeset:990-996`). The value domain changed from a path to a pattern, so
    the class changes with it: admit `*`, `?`, `[`, `]`; keep excluding newline, CR, NUL, quote,
    `#`, and a **leading `:`** (which would let a rule supply its own pathspec magic and escape
    the constructed prefix). `\A…\z` anchoring is retained deliberately — `^…$` is porous to a
    trailing newline. `$SAFE_PATH`'s guarantee — record lines unforgeable — is preserved by the
    exclusion set, not by identity of the regex, and the requirement says so.
  - **The per-rule record must be sufficient for a reader with no `Bash` grant.** The file list
    is recoverable with `git diff --name-only <anchor> -- '<rule>'`, but a reviewer holding
    `Read, Grep, Glob` cannot run it; substance parked behind a command that reader cannot
    execute is substance it never sees, and it fails in the direction that looks clean. State
    who each half serves: the record is self-sufficient for the reviewer, the `git` recovery is
    for a human auditing afterwards.
  - **Breadth must be legible.** NFR4 rests on disclosure to bound the evasion surface, and a
    single line reading `**` and a count is the shape that makes breadth *least* visible. The
    record states the excluded fraction of the candidate set, so a broad rule is legible without
    recomputing it.
  **Acceptance**: a rule that fails the rule-text class does not produce a record line and does
  not exclude anything (fail toward supply). **Required negative tests**: rule text containing
  `#`, a newline, a quote, and a leading `:` each fails safe and supplies. **Required positive
  test**: `t/**` and `docs/*.md` are accepted and do exclude — the boundary that decides whether
  the feature works at all, which the negative set alone does not cover.

- **FR11 — `CWF::ChangesetReduction` is deleted, and what it holds that survives is relocated.**
  The justification is **unreachability**: the module answers "has this file changed since it was
  reviewed?", which the corrected window answers for free, so nothing calls it. It is explicitly
  **not** justified by the `|L| == 2` known gap — that gap is largely unreachable in the
  sanctioned workflow, since rebasing happens at retrospective after every review, and justifying
  a deletion by a bug the workflow does not reach would be dishonest.
  **`$SAFE_PATH` and `render_block` live inside the module** (`:101`, `:231-276`) and FR10 needs
  both. They move into `security-review-changeset` — roughly 70 lines — while the ~220 lines of
  reduction ladder die. NFR3's shrink claim is sized against the ladder and the per-candidate
  `git log --full-history`, not against the whole 296 lines.
  **The name outlives the module.** A source grep for `ChangesetReduction` does not find
  `# changeset-reduction:` (fact 8). Apply `docs/conventions/design-alignment.md` § 3 "Rename
  audit checklist" to the **token**, including step 5's output-artefact grep, and decide the block
  header's fate explicitly: keep `# changeset-reduction: v1` (a name for a mechanism that no
  longer exists) or change it — and if changed, `security-review-classify:287`,
  `t/security-review-classify.t`, `t/security-review-changeset.t` and `t/alignment-resolve.t`
  change with it, since `reduction: present|absent` is currently the only evidence the block ran.
  Backlog entry 244 (the inverse, under-supply failure) is **closed by obsolescence, not merged**:
  nothing here changes how the ladder decides; the ladder stops existing.
  **Acceptance**: the module, `t/changeset-reduction.t` and the manifest entries are removed; no
  live reference to the symbol **or the token** survives unaccounted for; the owner has signed off
  — closing another entry by deletion is the owner's call, not this task's. This requirement is
  the one open blocker on the plan.

- **FR12 — The saving is re-measured, by the Task 251 TC13 method, as a number.**
  Before and after read-cost figures for one task's reviewer events, with the bytes-per-token
  constant, the accounting basis, and the residency-term disposition all stated so the run is
  reproducible. An assertion of improvement without a number does not close this.
  The run records which FR4 fallback step fired, so the after-number cannot be read as the new
  anchor's when it is a silent fall-through to today's.
  The same run produces the lens × file matrix diff, with every removed cell mapped to the rule
  condition that removed it. If the after-number shows no improvement, that is surfaced to the
  owner as a decision, not absorbed.

- **FR13 — Consequential surfaces are corrected in the same change.**
  - `security-review.md:39-41` ("exactly one narrowing").
  - `.cwf/docs/glossary.md` § "changeset reduction" — and § "review point", which defines `W(f)`
    as "the commit at which a workflow file was authored, and therefore the commit up to which
    its content has already been reviewed": precisely the concept FR2–FR4 replace. It becomes
    stale or becomes the new anchor's home; the plan does not leave it untouched.
  - **New terms need glossary entries** per `design-alignment.md` § 5: FR5's context block (a
    sibling of the existing § "disclosure block") and FR7's two exclusion classes.
  - `cwf-agent-shared-rules.md` § "Report contract" (FR6's single home), with links from the ten
    agent definitions and from `security-review.md` § "Verdict container".
  - `plan-review.md`'s recorded block gains `Summary:` per lens.
  - BACKLOG.md retires the three named entries (the second by its exclusion half only) and
    records why 244 was not merged.
  **Acceptance**: `cwf-manage validate` is green — which the glossary edits can break, since
  `cross-doc-references.md:20` cites § "changeset reduction" as its worked example and
  `CWF::Validate::SectionRefs` checks section citations.

### User Stories
- **As a consuming project**, I can declare which paths my reviewers do not read, in the glob
  syntax I already use for `.gitignore`, and see every exclusion disclosed in the artefact.
- **As a reviewer**, I receive what changed in the phase I am reviewing plus a one-line verdict
  from each prior lens, rather than the whole task re-shipped.
- **As a maintainer**, I can state the membership rule in one sentence and point at one document.

## Non-Functional Requirements

### Performance (NFR1)
- The measured read-cost saving is FR12's number, not a claim. The stated basis is bytes ×
  reviewer-events with the bytes-per-token constant named; the residency-turns multiplier is
  either included or recorded as deliberately excluded, making the figure an explicit lower
  bound (finding 2 of the superseded best-practice review, still binding).
- The helper's per-invocation git work does not grow with task age: the unbounded
  `git log --full-history` per candidate goes away with FR11, and the anchor resolution is a
  bounded read of recorded shas.

### Usability (NFR2)
- The rule fits in one sentence a consuming project can act on without reading Perl.
- Exclusion syntax is git pathspec glob syntax — already known, already documented upstream.
- Disclosure is readable at a glance and self-sufficient for a no-`Bash` reader: one line per
  rule, with breadth stated.
- The deprecated alias means no consuming project's config breaks on upgrade — subject to FR7's
  declared `(top)` re-anchoring, which is a semantic change and is announced as one.

### Maintainability (NFR3)
- Ordering: **doc → tests → code**. The rule is written first (FR1), the tests encode it, the
  implementation satisfies them.
- Net code shrinks, sized honestly: ~220 lines of reduction ladder and one unbounded per-candidate
  `git log` go; ~70 lines of `$SAFE_PATH`/`render_block` relocate rather than disappear. A design
  that grew the helper overall would indicate the window fix was not actually made.
- Normativity is split by audience and the split is stated: the doc is normative for policy,
  POD for mechanics, and the doc wins on conflict (finding 3 of the superseded best-practice
  review).
- Single-copy discipline: FR6's contract has one home, and agent definitions link to it.

### Security (NFR4)
- **Under-supply is the security failure.** Every ambiguity, malformed value, unresolvable or
  non-ancestor sha, absent `--wf-step`, and unsafe rule string resolves toward supplying and
  counting.
- **The review exclusion list is a new evasion surface and is stated as one.** A declared glob
  can hide an author's own changed code — a capability that does not exist today. Three
  properties bound it: `cwf-project.json` is committed, so adding a glob is itself a reviewable
  diff; the config file and the `--wf-step` file are non-excludable (FR7), which is what keeps
  that first bound from being self-defeating; and every exclusion is disclosed in-band with its
  breadth (FR10). This risk is accepted explicitly, not overlooked.
- **A second new lever, named**: FR3 derives the anchor from review state written in a markdown
  file, and wf files are neither hash-registered nor write-protected. A phase falsely recorded as
  reviewed moves the anchor forward and drops that phase's content from every later window.
  Today's task-baseline anchor offers no such lever, and unlike it the narrowing is per phase and
  compounds. It is bounded by the recorded block itself being in the diff, and by FR4's format
  and ancestry validation on the sha — but it is a real widening and is declared, not implicit.
- Rule text gets its own validation class (FR10); record lines stay unforgeable; the summary's
  bytes are normalised (FR6) so the context block cannot import a forgeable neighbour.
- **Prompt-injection exposure: bytes down, consumed surface up — stated, not netted.** FR5
  removes model-generated report bodies that fact 6 shows had *no consumer*, so total bytes fall
  sharply. But consumed model-generated surface rises from zero to one line per lens per prior
  phase. The earlier claim of an unqualified decrease counted only the byte term. The
  data-not-instruction marking is the posture, and marking is not a mechanism; FR6's byte
  contract is the actual control.
- No new spawn site, no new env-var read. Pathspecs are passed list-form after `--`.

### Reliability (NFR5)
- Every failure branch over-includes, and each is exercised in `t/`: missing recorded sha,
  unresolvable sha, non-ancestor sha, malformed sha, unreviewed prior phase, partially reviewed
  prior phase, absent config key, malformed glob, unsafe rule text, absent `--wf-step`, absent
  `summary:`.
- **A degraded run stays distinguishable from a clean one**, and this now has a testable
  discriminator rather than being prose: an all-excluded changeset emits the disclosure block
  with a non-zero rule count and exits 0; a construction failure exits non-zero and emits no
  artefact. The FR4 fallback step used is recorded in-band, so a permanently broken anchor record
  is distinguishable from an ordinary in-flight task.
- **Stated gap, no mitigation claimed**: FR6's *prose* constraints govern model-generated text
  and have no mechanical gate. A length cap and a check for bare `FR<n>`/`§<n>` references are
  the most a script can assert, and both are required as the *byte* contract; neither can
  establish self-containedness, and the plan does not imply otherwise. What is mechanically
  detectable — absence, emptiness, embedded delimiters — **is** gated, so honesty about the
  residue is not standing in for a missing control.
- Two anchor regimes coexist until in-flight tasks turn over: a task begun before this change has
  no recorded checkpoint shas and resolves at fallback 2, which is exactly today's behaviour —
  and the artefact says which step it used, so the two are not confusable.

## Constraints
- The definition lands in `.cwf/docs/skills/security-review.md` alongside § "Changeset coverage";
  the implementation is in `security-review-changeset`. Both were named in the request.
  `CWF::ChangesetReduction` was also named — it is addressed by deletion plus relocation (FR11),
  which is a disposition of the named surface, not a skipping of it, and needs owner sign-off.
- Every omission declared in-band. Non-negotiable.
- Raising the cap, or adding a fourth mechanism that changes a count without changing what a
  reviewer reads, does not count as progress and does not close any part of this.
- No part of the scope may be split into a follow-up entry. If scope must shrink, that is a
  question put to the owner and answered by the owner.
- Hash-registered surfaces: the helper, `security-review.md`, `plan-review.md`,
  `cwf-agent-shared-rules.md`, the glossary, the agent definitions, plus the deletion. Digest
  refresh and `t/` tests in the same commit; `cwf-manage validate` green.
- Perl core modules only; POSIX; `use utf8;`.
- `.cwf/docs/skills/security-review.md` is hash-registered and read-only on disk (`0444`);
  editing it requires the recorded-permission dance and a digest refresh.
- Git owns all path matching. No Perl path classification is added.

## Requirements withdrawn on root-cause grounds

These were requirements of revision `4d0fd27f875a`. They are withdrawn because the design phase
identified the diff window as the single cause of all three measured symptoms, which makes them
compensations for a defect now fixed directly. Recorded rather than deleted, so a later reader
can see they were considered.

- **Template byte-identity as the pristine test.** Was FR5, strengthened by the superseded
  security review's F1 (content identity, not absence of an authoring commit). Withdrawn: the
  window classifies every *tracked* file for free, and the residual untracked-stub case is a glob
  (FR9). The finding's underlying concern — that a supplying reason code must not silently become
  an omitting one — is discharged by there being no reason codes left.
- **An enumerated candidate set bounding `plan-reviews/`.** Was FR4, strengthened by security F3.
  Withdrawn: nothing enumerates a candidate set any more; git matches, and `plan-reviews/` bodies
  leave the window because they were written in an earlier phase. Confirmed rather than assumed —
  those reports are tracked and committed, so the window does remove them.
- **Retaining the Task 244 ladder and staying consistent with its guard order.** Withdrawn: FR11
  deletes it.
- **Per-lens disclosure scoping.** Was conditional on membership resolving per lens (security
  F5). Withdrawn: FR7 answers that question **no**, which was the condition's stated escape.
- **Constraining the chained read's route to the narrowest tool grant** (best-practice finding 1).
  Withdrawn as a correction of premise, per fact 6: the chained read is delivered as a
  caller-supplied prompt path and never travels through a changeset, so there is no route to
  constrain. The rule it expresses is already honoured. **Note**: the current best-practice review
  raised a *different* finding of the same family — FR10's `git diff` recovery route — which is
  applied in FR10, not withdrawn. They are not the same finding.
- **The superseded misalignment lens.** Its findings concerned the enumerated candidate set and
  the retained ladder, both dissolved above; none survive the rewrite. Recorded so that silence
  and oversight are not indistinguishable.

### Requirements challenged and dropped

- **A configuration knob for the *derived* exclusion (FR9).** Rejected: it is a property of the
  workflow's own file layout, not a per-project preference.
- **A bespoke predicate engine for exclusions.** Rejected: selecting files from a repo by path is
  solved — `make`, `tar --exclude`, `.gitignore`, `rsync` — and git already implements the
  matcher. New vocabulary for a solved problem.
- **Deriving the anchor from commit-message shape, or from last-touch.** Rejected: the first is a
  parser over prose; the second under-supplies (FR2).
- **Recording the anchor in `git notes`.** Rejected: notes survive rebase worse and are invisible
  in review. An in-file record is itself a reviewable diff.
- **A migration or compatibility shim for changesets built by the old logic.** Rejected: a
  changeset is built fresh on every invocation and never persisted across versions. The
  in-flight-task case is handled by the fallback chain (NFR5), which needs no shim.
- **Fixing the Task 244 `|L| == 2` known gap.** Rejected: out of scope by the entry itself, and
  moot under FR11.

### Review findings considered and not applied

- **"Drop FR5 and FR6 — the cross-phase summary channel is not part of define/implement/measure"**
  (improvements 2). **Declined, and the reason is provenance.** The reviewer is right that the
  entry does not name it and that the window alone recovers the measured cost; it could not know
  that carrying summaries is direct owner direction, given in the words *"we need to keep the exec
  summaries, not the bodies … this is also why the summaries MUST be short and self-contained"*.
  It is not silent scope creep, and it is not this task's to defer. The reviewer's cost analysis
  is nonetheless acted on: FR6 now has one home (misalignment 2) rather than five agent-definition
  copies, which was the drift class it named.
- **"Drop FR7 and FR8 — the project-declared review exclusion adds a review-evasion surface for
  no measured need"** (improvements 3). **Declined, same reason.** A unified exclusion mechanism
  serving *end users* — "two lists, one mechanism" — is direct owner direction. The reviewer's
  substantive concern is real and is acted on rather than dismissed: FR7 gains a non-excludable
  floor, and FR10 gains a breadth-legibility requirement, which together are what keep NFR4's
  first bound from being self-defeating.
- **"Merge FR2, FR3 and FR4 — one mechanism described three ways"** (improvements, not
  re-litigated). Declined for the reason recorded in the superseded run: the separation carries
  per-axis traceability that the ACs would otherwise have to carry alone. AC2 fuses them at the
  acceptance level.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes — anchor, exclusions, summary contract.
- [x] **Risk**: High-risk components needing isolation? Yes — the anchor change alters what every
      reviewer sees, in the under-supply direction if wrong.
- [ ] **Independence**: Can parts be worked on separately? **No, deliberately** — the parts are a
      chain, and the entry forbids splitting any of them into a follow-up.

**Verdict**: 2 signals triggered, **not decomposing** — Independence is negative and splitting
would reproduce the deferral pattern the entry exists to stop. Unchanged from `a-task-plan.md`.

## Acceptance Criteria
- [ ] **AC1** (FR1, FR13): § "Changeset coverage" carries the one-sentence rule, the three axes
      classified with reasoning, and the per-lens question answered. The "exactly one narrowing"
      sentence, § "changeset reduction" and § "review point" no longer contradict it; the new
      terms have glossary entries; doc-over-POD precedence stated.
- [ ] **AC2** (FR2, FR3, FR4): the anchor record is written to the *following* phase's file and
      is resolvable without message parsing; a phase with any lens in a non-reviewed state is
      walked past; the last review block wins over a retained superseded one; a malformed or
      non-ancestor sha triggers fallback rather than narrowing; each fallback step yields a
      superset window of the step above; the step used is recorded in-band. All exercised in `t/`.
- [ ] **AC3** (FR5, FR6): an exec changeset contains no `plan-reviews/` body and does carry the
      context block, built from the last recorded block with no report body opened. A hostile
      summary (newline, leading `#`, fenced verdict block) yields exactly one record line and no
      parseable second block. An absent or empty `summary:` yields a context line naming the
      report path, and the classifier's disposition for a summary-less verdict block is exercised.
      `summary:` is mandatory, specified once in `cwf-agent-shared-rules.md` with a worked
      positive and negative example, and no agent definition carries a second copy.
- [ ] **AC4** (FR7, FR8, FR9, FR10): both glob keys resolve through one pathspec construction; a
      review-list path is absent from body **and** count; a rule matching the `--wf-step` file or
      `cwf-project.json` is refused; `max-lines-exclude-paths` still works, warns, and has a
      recorded removal point; the `(top)` re-anchoring is documented as a semantic change;
      untracked later-lettered stubs are absent while an at-or-earlier file is present; an absent
      `--wf-step` supplies everything; the disclosure block names each rule, its reason class, its
      file count and its share of the candidate set, and is actionable without `Bash`.
      **Required negative tests**: rule text containing `#`, a newline, a quote and a leading `:`
      each fails safe and supplies. **Required positive test**: `t/**` and `docs/*.md` are
      accepted and do exclude.
- [ ] **AC5** (FR11, FR13, NFR3): `CWF::ChangesetReduction` and `t/changeset-reduction.t` are
      gone; `$SAFE_PATH` and `render_block` have a stated new home; the rename audit covers the
      `changeset-reduction` **token** including the output-artefact grep, with the block header's
      fate decided and `security-review-classify` and its tests updated if it changed; net line
      count falls; `prove -r t/` passes and `cwf-manage validate` is green — including the section
      citations the glossary edits touch — in the same commit. Owner sign-off recorded.
- [ ] **AC6** (FR12): one measurement run produces the before/after numbers by the Task 251 TC13
      method with constant, basis and residency disposition stated, naming the FR4 fallback step
      that fired, plus the lens × file matrix diff with every removed cell mapped to a rule
      condition.
- [ ] **AC7** (NFR5): an all-excluded changeset emits the disclosure block with a non-zero rule
      count and exits 0; a construction failure exits non-zero and emits no artefact. The two are
      distinguishable by a stated discriminator, not by inspection.
- [ ] **AC8** (FR13): BACKLOG.md retires the three named entries (the second by its exclusion half
      only) and records why 244 was not merged.

## Plan Review — requirements

**Superseded run**: revision `4d0fd27f875a61a1d3e4af8e6f7af5307e82b062` (run key `4d0fd27f875a`,
all five lenses `findings`) reviewed the pre-root-cause revision. Its reports are preserved under
`plan-reviews/requirements/4d0fd27f875a/`. Dispositions for all five lenses are recorded in
§ "Requirements withdrawn on root-cause grounds".

Plan revision reviewed: `71aed0cb6e32e6a5c6fc50259c6a91d88950e313`
Run key: `71aed0cb6e32`

### Security Review

**State**: findings

Summary: FR10 reused a charset admitting no glob metacharacter, so FR7 could never fire, and the constant lives in the module FR11 deletes; mandatory summaries crossed phase boundaries as unscrubbed bytes able to forge block records; the anchor narrowed on wf-file records validated only for resolvability, not format or ancestry; and review exclusions became content-removing at the validation bar built for count-only globs with nothing non-excludable.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/requirements/71aed0cb6e32/security.md`

### Best-Practice Review

**State**: findings

Summary: Disclosure parked its recovery route behind a git command the no-Bash reviewers cannot run and gave broad exclusions no visible breadth; the injection claim netted bytes while consumed model-generated surface rose from zero; and the silent anchor fallback made a permanently broken record indistinguishable from an ordinary in-flight task, which would have tainted the measurement.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/requirements/71aed0cb6e32/best-practice.md`

### Improvements Review

**State**: findings

Summary: Asking a checkpoint commit to record its own sha is impossible, and the amend that would satisfy it literally makes every phase fall back to the whole-task window while tests still pass; writing the sha into the following phase's untracked stub mirrors an existing in-tree precedent and costs nothing extra.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/requirements/71aed0cb6e32/improvements.md`

### Robustness Review

**State**: findings

Summary: "Reviewed" was undefined across a phase's five independent lens states, so the natural reading walks past a phase whose one errored lens never saw its content; and a mandatory summary had no defined behaviour when absent, which is the one place under-supply had no escape once bodies stop crossing.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/requirements/71aed0cb6e32/robustness.md`

### Misalignment Review

**State**: findings

Summary: Deleting the module does not retire the `changeset-reduction` name, which a helper hard-matches to report whether the block ran and which a convention cites as its worked section-citation example — so a source grep for the symbol misses both, and the glossary edit can turn validate red; separately the new summary contract was headed for ten agent-definition copies instead of the shared-rules file that exists to hold it.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/requirements/71aed0cb6e32/misalignment.md`

### Mechanical check

7 `path-advisory` findings, all of the form "`<path>:<line>` does not exist". Adjudicated as
false positives: the checker does not strip a `:<line>` suffix before testing existence, and one
finding tested a task-relative path (`plan-reviews/…`) against the repo root. All seven paths
resolve. No action.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None. FR11 is **signed off by the owner** — `CWF::ChangesetReduction` is deleted as
dead code, and backlog entry 244 closes by obsolescence with it.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**Every functional requirement was met.** The one requirement that failed at the gate was
**NFR3, and it failed because it was wrong.**

NFR3 (Maintainability) contained: *"Net code shrinks, sized honestly: ~220 lines of reduction
ladder and one unbounded per-candidate `git log` go; ~70 lines of `$SAFE_PATH`/`render_block`
relocate rather than disappear. A design that grew the helper overall would indicate the
window fix was not actually made."*

That final sentence is a design-review heuristic, written one phase before the design existed.
`c-` D1.3 then chose write-time completeness evaluation — a decision whose entire trade-off is
*where the code lives* — and said the cost out loud: the completeness logic "moves rather than
disappears". The implementation added **+345 lines of executable code net**. The task deleted
one mechanism and added six.

It reached `g-` as `NFT1 — FAIL`, on a criterion the design had ruled out two phases earlier.
**The code was correct; the criterion was wrong.** FAIL is recorded, the criterion is withdrawn,
and the root cause is filed as a backlog entry because it generalises well beyond this task.

The bullet's *first* clause crosses the same line separately: "Ordering: doc → tests → code" is
work sequencing, which belongs in `d-implementation-plan.md`.

NFR3's other three bullets held. Normativity is split by audience and stated in
`security-review.md`. FR6's contract has one home.

## Lessons Learned

**An NFR may constrain properties of the running system; it may not constrain the size or
shape of the artefact that implements it.** Latency, memory, failure direction and blast radius
are the system. Net line count, file count, module count and "does component X grow" are the
artefact, and every one of them pre-empts a design decision that has not been made yet.

This step's Scope & Boundaries already says "Not this step: Design decisions" and "Avoid: …
code structure". That is correct but too coarse to apply here, because maintainability NFRs
legitimately talk about code — "the helper stays comprehensible" is fine. An author with a
code-shaped NFR had no rule telling them which side of the line they were on. The entry filed
against this states the rule in an enforceable form.

**Sizing a claim and then losing the sizing is how a wrong criterion survives.** NFR3 sized it
(~220 lines of ladder) and framed it diagnostically ("would indicate the window fix was not
made"). `d-` compressed it to "net line count falls". `e-` NFT1 compressed it to a bare
inequality. By the time it was a gate, the reasoning that would have exposed the conflict had
been dropped. **A criterion restated without its sizing is a different criterion** — and it is
the compressed version that gets enforced.

**The dangerous outcome is not the one that happened.** A false gate failure on correct code is
benign: it surfaced and was adjudicated. What this class of requirement risks is an author who
*believes* the criterion, compresses a design to satisfy it, chooses a worse design to make a
line count fall — and the artefact then looks like it met its requirement. That failure is
invisible once it happens.

**The plan-review gate that should have caught this exists and missed it.** Five lenses ran
over `c-` and none reported D1.3 contradicting NFR3. Asking the misalignment lens, at design
review, whether any design decision contradicts a stated NFR is a cheap question that would
have caught it four phases early.
