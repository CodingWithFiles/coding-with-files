# What belongs in the review cap denominator - Design
**Task**: 276 (discovery)

## Task Reference
- **Task ID**: internal-276
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/276-what-belongs-in-the-review-cap-denominator
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for What belongs in the review cap denominator.

**The finding in one sentence.** A review window is an *interval*, and CwF has only ever
recorded one of its two endpoints.

Every record in the system carries the **start** — `- **Review Anchor**: <40hex>`, the
disposition's `window <40hex> …` line, the preserved round directory's `<rev12>-<epoch>`, the run
marker's `rev=`. **Nothing records the end.** The end is implicitly "the worktree at the moment
of measurement", which is neither recorded nor reconstructible afterwards.

That single omission generates all four shapes. With no end recorded, "what has been reviewed"
can only be re-derived as "everything from the start to now" — so re-entering a phase re-measures
from the same start (shape 1), a checkpointed phase cannot narrow because the successor inherited
that same start (shape 2), a parent cannot credit its subtasks because their reviews left no
endpoint in its frame (shape 3), and the changeset is assembled from two halves with *different*
reference points because there is no single end-state to diff against (shape 4).

The design is therefore not a subtraction scheme bolted onto an anchor rule. **It is: record the
end.** Everything else follows.

**Revision note (2026-09-18, after owner review).** This file was substantially rewritten after
the design review. The first draft got three things wrong, and they are recorded rather than
quietly replaced because two of them were *applied reviewer findings* that turn out to have been
mistakes:

1. It treated contiguity as a property to **verify** (a walk back to the baseline). It is
   maintained **by construction** — see [The Invariant](#the-invariant-fr1). The walk is gone, and
   with it most of D5.
2. It had a **waiver record no end**, so waived content stayed in every later window. That
   reproduces the Task 275 deferral loop this task exists to break. A waiver advances the mark.
3. Its Task 275 walkthrough concluded the design "would not have narrowed" and that the seed
   entry's "≈85% already dispositioned" was wrong. Both conclusions were over-corrections. See
   [Task 275 measured](#task-275-measured-fr5a).

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## The Invariant (FR1)

Stated as a property over content-states, with no reference to where an anchor points:

> **Disposition coverage.** For a task, every line between the baseline state and **the mark**
> carries a recorded disposition, taken on an **explicitly-invoked route**: read by an automatic
> reviewer round, read by a human who attested to it, or accepted unread under a waiver.

("Explicitly-invoked route", not "named human": the disposition record carries no attribution
today, and the helper's own POD says nothing authenticates a waiver. Attribution is **deferred**,
not designed — see D8. Claiming a named human would overstate the only control there is, and a doc
that overstates a gate is worse than one that understates it.)
>
> **The cap applies to `[mark, now)` only**, because by construction that is exactly the content
> nobody has yet decided about.

**Not "everything was reviewed".** That is the distinction the first draft missed, and it is what
the cap actually protects: the cap stops content reaching the mark without *someone having decided
about it*. Whether the decision was "I read this" or "I accept this unread" is an **audit-trail**
distinction, not a windowing one. Both are dispositions; neither is a silent skip. Keeping the two
kinds separately named is what lets a later reader ask how much of a task shipped on waivers and
get an answer.

### Why it holds by construction, not by verification

The first draft required checking that the recorded intervals chain back to the baseline, and
built a walk to do it. That check is unnecessary — the property is inductive:

- **Base case.** At task creation the mark is the baseline. Coverage from baseline to mark is
  vacuously complete.
- **Inductive step.** A review window **starts at the current mark** — [D4](#d4--the-window-starts-at-the-mark);
  it cannot start anywhere else. So a completed disposition covers `[mark, end)`, and the mark
  becomes `end`. If coverage held to the mark, it holds to the new mark.

**A gap therefore cannot form.** Nothing can write an end without having started from the mark, so
every recorded end *is* a coverage certificate for the whole prefix behind it. There is no chain
to walk and no "chains back to the baseline" qualifier to check — the construction guarantees it.

**Contiguity is still checked, but for a different job.** A hand-edited, replayed or transplanted
record could assert an end that does not follow from the mark. Comparing the record's start to the
mark detects *that* — forgery, not normal operation. The first draft conflated a tamper-detector
with a functional gate, which is how it acquired a walk it did not need.

**Consequences:**

- **Narrowing is not a subtraction**, and it is not a chain reconstruction either. It is reading
  one record: the mark.
- **FR4's testable form** is the inductive step itself — a disposition's recorded start equals the
  mark it was taken from. One comparison, assertable against constructed state.

Today the system records no end at all, so the mark can never advance and `[baseline, now)` is the
only window it can ever produce. That is not a violated invariant; it is an invariant with only
its base case.

## Key Decisions

### D1 — One producer, many transcribers

**The carrier question was answered three times before this one, wrongly each time, because it was
asked before the prior question: *who produces the value?*** The tree only means "what the reviewer
saw" at **measurement time**. Every later moment is a transcription, and any helper that rebuilds
the tree at a later moment records something else — `cwf-checkpoint-commit`, for instance, runs
*after* findings from the round have been applied, so a tree it computed would name the author's
post-review edits as reviewed. So:

- **`security-review-changeset` is the sole producer.** It emits `end <tree>` into its changeset
  record on **every run**, not only on breach. (An earlier draft put the end on the `# breach`
  record alone, which has no producer for the ordinary under-cap round — the very case the carrier
  was moved to serve.)
- **Every other helper transcribes, corroborated, and never recomputes.** `git write-tree` outside
  `security-review-changeset` is a **stated non-goal** on every route, not just D8's.
- **An absent or mismatched value ⇒ no end, and the mark holds.** Fail-wide, as D6 requires.

**Where the transcription lands** — automatic → round record, human-signed → disposition block:

- a **terminal reviewer round** → the round record, written by `cwf-checkpoint-commit` from the
  changeset artefact;
- a **waiver** (`--waive`) → the disposition block's `window` line, corroborated by
  `--from-changeset`.

**The round record needs a `start` term and the existing digest.** Three controls assume it has
the same shape as the disposition record — the tamper check (start equals the mark), D6's tip
rule, and D6's digest precondition — and with no `start` they bind only the human-signed minority,
i.e. not the normal path. The digest is **`CWF::TaskState::_disposition_digest` reused with the
same `task <n> phase <x>` identity**, not a second scheme; the existing function requires that
identity argument precisely because omitting it would re-admit a transplanted record. Without this,
NFR4's "no new integrity mechanism" is false.

**The gate is a genuine, unbarred round.** `_judge_round` returns `ROUND_COMPLETE` on
`$full == $seen && !$bars`, and also when `$members == 0` with a verified waiver — a breached
round where **no lens ran at all**. So the gate for writing a reviewed end is
`$members > 0 && $full == $seen && !$bars`:

- `$members > 0` stops a zero-lens waived round also acquiring a `reviewed` end, which would
  mislabel unread content as read and destroy the only reason the kinds exist;
- `!$bars` stops a round with five terminal lenses *and* a `deferred` disposition advancing the
  mark while `cwf-checkpoint-commit` holds the anchor — which would contradict D7's own table.

**The gate is a named accessor on `CWF::TaskState`**, not a re-implementation in the checkpoint
helper. `$members`/`$full`/`$seen`/`$bars` are private to `_judge_round`; two definitions of one
predicate drift.

**Tiebreak, single rule**: if a phase somehow holds two ends, take the **earliest**, recording the
kind separately. An earlier draft gave a second, contradictory rule (the disposition block wins) —
that reasoned about the *kind label*, but only the *span* determines what gets skipped, and the
earliest span is the one that fails wide.

### D2 — The end's identity is a git **tree**, naming *what was shown*

- **Decision**: name the reviewed end-state by a tree sha. The tree is **the start tree overlaid
  with the non-excluded changes only** — it is not a snapshot of the whole worktree.
- **Why not the whole worktree** — this is the correction that matters most. Exclusions are
  applied to the diff a reviewer sees; a whole-worktree end tree would name content the reviewer
  was never shown, the next window would start at that tree, and excluded content could **never
  re-enter**. That silently destroys a guarantee the current helper states explicitly for the
  derived later-lettered-stub class: *"when it becomes the current step it is supplied in full,
  so it is reviewed one phase later, never never."* That holds today only because untracked
  enumeration is anchor-**independent**, which D3 deliberately removes. An edited `g-` stub
  excluded during phase `f` would sit inside `f`'s end tree, phase `g`'s diff would show no
  change for it, and "reviewed one phase later" would become "never reviewed". So: excluded paths
  retain their **start-state** content in the end tree, and re-enter the window when the
  exclusion lapses.
- **Rationale for a tree at all**: at review time the content is a **dirty worktree**, so there
  is no commit to point at — which is why no end was ever recorded. A tree names uncommitted
  content exactly, is content-addressed, is covered by git's own integrity model (NFR4's
  "existing integrity mechanism", no new registration), and is deterministic.
- **Construction**, stated precisely because three of its failure modes narrow rather than widen:
  - The index path comes from `CWF::Common::scratch_dir($task_num)` — EUID-derived, never
    `$TMPDIR`, per `.cwf/docs/conventions/tmp-paths.md`, whose rationale includes removing a
    `$TMPDIR`-injection surface. Never composed by hand.
  - The file is created **fresh**: unlinked first, refused if it exists as a symlink or resolves
    inside `.git/`. A pre-seeded index is not a benign stale-data case — `git add` merges into it,
    so the tree would carry entries never in the worktree and the recorded end would name content
    no reviewer saw. **That failure direction is narrow**, which contradicts D6's whole argument,
    so it is a refusal, not a warning.
  - It is seeded from a **copy of the real `.git/index`** before staging. A fresh empty index has
    no stat cache, so `git add` would re-hash every file in the worktree on every review — not
    "touches every file's stat". Seeding keeps NFR1 honest and still never touches the real index.
  - Staging is `git add -u` (tracked modifications **and deletions**) plus
    `git add -- <paths>` over `list_untracked_files`'s already-filtered output. A bare
    `git add -A` is wrong — it cannot exclude the `/dev/null` bind-mount character devices this
    repo's sandbox puts in the repo root — and a path-filtered `git add` alone is *also* wrong,
    because it would miss deletions of tracked files outside the listed paths. Both halves are
    needed; stating only the filter would have broken the deletions property D3 claims.
- **`.gitattributes` clean filters are a new execution surface**, and the decision is taken
  rather than left silent: `git add` applies a configured `filter.<driver>.clean`, which
  `git diff --name-only` plus `git ls-files --others` does not. Two consequences — filter
  execution during a security-control computation, and **filter-dependent tree identity**, so a
  normalising filter could make two materially different worktrees produce one tree, narrowing
  over unreviewed content. This repo configures no clean filter, but the helper ships to consumer
  projects.
  - **Decision**: tree identity is over worktree bytes, with attributes neutralised.
  - **The mechanism is an open question, not a settled one**, and saying so is the point: in-tree
    `.gitattributes` files are not governed by the same switches as system and global attribute
    files, so "neutralised" names an outcome nobody has yet shown is reachable. An unnamed
    mechanism is where a stated control quietly becomes an assumption, and the stated reason for
    recording this at all — "so an implementer does not rediscover it" — is unmet if they still
    have to discover *how*.
  - **Fallback if it is not reachable**: refuse to build a tree when a clean filter is configured,
    which fails wide. `d-` must not inherit the outcome without the mechanism or the fallback.
- **Rejected — a per-file blob-hash list**: the cap counts *diff lines* (`--numstat`
  added+deleted), not file contents, so a blob list cannot express what was shown, and the record
  grows with the file count.
- **Trade-offs**: a tree sha is not human-meaningful, and `git write-tree` leaves objects nothing
  references until a `gc` — prunable past `gc.pruneExpire`. D6 makes that fail wide, and the
  `tree-absent` reason names it, so the degradation is disclosed rather than silent.

### D3 — The window is a single tree-to-tree diff, and it **retires** the intent-to-add sweep

- **Decision**: the changeset is `git diff <start-tree> <end-tree>` (D2). The tracked/untracked
  split disappears.
- **Rationale**: this kills **shape 4 structurally rather than by patch**. Today the changeset is
  assembled from two halves with different reference points — `git diff --name-only <anchor>`
  (anchor-relative) for tracked files, `git ls-files --others` (anchor-**independent**) for
  untracked ones. Once an amended file's content is contained in the anchor commit, the tracked
  half yields nothing for it while a co-present untracked file always survives. One reference
  point on each side removes the asymmetry, which is FR6(a).
- **What dies** — stated because a design that records only the addition gets built alongside the
  incumbent: the Task-194 **`git add -N` intent-to-add sweep into the real index** and everything
  that exists to undo it — the `END` restore block, the `$$ == $MAIN_PID` forked-child guard, the
  INT/TERM handlers and the `@UNTRACKED_TO_RESET` list. Nothing touches the real index any more,
  so nothing needs restoring. `list_untracked_files`'s `-f || -l` device filter is **code that
  moves** into the temp-index build, not a pattern to copy.
- **Trade-offs**: a seeded-index `git add` pass costs more than `add -N` over the untracked set
  alone, and buys the removal of the one path in this helper that can leave the user's index
  dirty if an exit route the `END` does not cover is ever reached.
- **`-z` throughout, per `docs/conventions/git-path-output.md`.** The incumbent honours it without
  exception (`diff --name-only -z`, `ls-files --others --exclude-standard -z`, `diff-tree … -z`),
  and the replacement calls must too: the tree-to-tree diff and the numstat pass both carry `-z`
  and split on NUL. Note `--numstat -z` changes the row format the existing parser splits on tab.
  Stated because this section prescribes down to the level of `--no-renames` and `git add -u`, so
  an omission here reads as a decision.
- **Rename detection**: the diff runs `--no-renames`. With detection on, a rename scores ~0
  `--numstat` lines, so a large file renamed into scope would enter the window costing nothing —
  and a path-keyed credit could pair new content with an old review. Conservative delete+add is
  the correct default for a *cap*; stated rather than left to git's default.
- **FR6(b)**: the built-in review excludes, the derived later-lettered-stub class and the
  unexcludable floor are unchanged as **diff pathspecs**, and D2 makes the recorded end respect
  them too. Uniform membership changes what is *enumerated*, never what is *excluded*.

### D4 — The window starts at the mark

- **Decision**: window-start resolution gains a **step 0** ahead of the existing ladder: **the
  mark** — the single latest recorded end for this task, at or before the current `--wf-step`
  letter. Steps 1–3 (recorded `**Review Anchor**`, `**Baseline Commit**`, `git merge-base`)
  remain exactly as they are, as the fallback chain.
- **One record read, never a walk** (NFR1). The induction in
  [The Invariant](#the-invariant-fr1) is what licenses this: the latest end already certifies
  everything behind it, so there is nothing to reconstruct. NFR1 stops being a constraint to
  satisfy and becomes a consequence.
- **Bounded by phase letter** — the freshness analogue. Step 1 already guards the case its own
  comment calls "the single under-supplying failure in the design": a value recorded for a
  **later** phase narrows past content nobody reviewed. Re-entering `f` after a `g-` round
  recorded its end must not take `g`'s end as the start. Step 0 inherits that bound explicitly.
- **Step 0 does NOT inherit steps 1–3's guards, and this is stated rather than assumed.** Those
  four guards are commit-shaped — `\A[0-9a-f]{40}\z`, `merge-base --is-ancestor <sha> HEAD`,
  "touches no wf file at or after `<step>`", "touches at least one strictly-earlier wf file". A
  tree is not an ancestor of HEAD and touches no wf file, so three of the four **structurally
  cannot run** on a step-0 value. An earlier draft of this design claimed their protection; it
  does not have it. In their place step 0 applies: object existence, a `git cat-file -t` **type
  check that the object is a `tree`**, digest verification of the carrying record (D6), the phase
  bound above, and the tamper check (the record's start equals the mark). That pairing is the
  argument, and it is the one to attack.
- **Endpoint normalisation** — without it the invariant is unevaluable. Every recorded start in
  the system today is a **commit**; every end under D2 is a **tree**, and a commit sha never
  equals a tree sha, so the start-equals-mark check would fail unconditionally and step 0 would
  always decline —
  D5 most of all, since a subtask's start comes from its own commit-shaped anchor. **Both
  endpoints are normalised to trees** (`<commit>^{tree}` when the start came from steps 1–3)
  before any comparison or diff, and the `window` grammar records which kind each term names.
  `- **Review Anchor**:` itself **stays a commit**, so steps 1–3 keep their four guards intact
  and the glossary's existing definition stays true of it.
- **Reversibility**: high. Remove step 0 and the system behaves exactly as it does today.

### D5 — A parent adopts a subtask's mark when the two inductions join

- **Decision**: a parent may adopt a subtask's recorded end as its own mark **exactly when the
  subtask's `**Baseline Commit**` equals the parent's current mark**. One comparison, evaluated
  locally.
- **Why that is the whole condition.** A subtask starts its own induction at its own baseline
  ([The Invariant](#the-invariant-fr1)), so parent and subtask are two chains, each sound within
  itself. Adoption is *joining* them, and a join is sound precisely when the subtask's base case
  is the parent's current state. Then the subtask's end certifies the parent's prefix too, and the
  induction carries through unchanged. It **composes**: after adopting, the parent's mark is the
  subtask's end, and the next subtask is testable against that.
- **Why not a prefix scan.** The reviewed set on a decomposed task is **not** a prefix: the
  parent's anchor is an ancestor of *both* subtask anchors (measured — see
  [Task 275 measured](#task-275-measured-fr5a)), so subtask windows open **strictly inside** the
  parent's, with parent-frame work before the first. Any design reasoning over "the furthest end
  that chains back to the baseline" is reasoning about a union of interior intervals. The adoption
  condition sidesteps the set entirely: one sha equality, no walk.
- **What this does not do**: it does not credit a subtask whose baseline is behind the parent's
  mark. That is correct rather than a limitation — the span between them has no disposition, and
  crediting across it would be the skip the cap exists to prevent.
- **FR5(b) — parentage is derived**: admissibility is decided from the derived decimal
  hierarchical numbering (`276.2`'s parent is `276`, by string arithmetic), never a stored parent
  reference and never branch topology. This preserves
  `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`. It is also the **return path** that
  `.cwf/docs/system-metaphors/task-nesting.md` names as the part CwF does not have: a subtask
  currently returns status to its parent and nothing else. This design has it return *one value*
  — the end of its reviewed interval.
- **FR5(c) — the anti-transplant control is strengthened, not relaxed.** A disposition's digest
  binds `task <n> phase <x>`, so admitting cross-directory credit would convert a **detected**
  failure class into an intended one. The adoption condition is what replaces the path binding: a
  record transplanted from an unrelated task names a **baseline that does not equal the parent's
  mark**, so it cannot advance anything. Lineage (derived numbering) gates *which* records are
  consulted; the adoption condition gates whether one is *usable*. The controls are named
  accurately in [Adversarial Cases](#adversarial-cases-fr4) — not credited to the equality check,
  which bounds where a disposition begins and not what it may claim to cover.
  - **Path constraints, built on the modules that already own this.** No helper reads a
    *disposition record* from another task's directory today, but the parent-reads-child shape is
    not new: **`CWF::TaskPath`** resolves task directories from derived decimal numbers
    (`find_children`, `resolve_path`, `validate`, `find_base_dir` anchoring on
    `implementation-guide`) and already documents this exact symlink hazard; **`CWF::SubtaskGate`**
    (`nonterminal_children`) already reads direct children's wf files from the parent's frame,
    already refuses a path "present in some other form — a symlink, a directory", and already makes
    the same only-direct-children induction argument D5's composition restates. D5's loop is built
    **on** these, not beside them. The constraints stand as stated — constructed from the derived
    number, never read from a wf file's text, under the implementation-guide tree, no `..`, no
    absolute escape, symlinked record or parent refused with a widening D6 reason — but they are
    `TaskPath`'s and `SubtaskGate`'s to enforce.
  - **Residual, stated**: a record naming a tree that genuinely is the parent's predecessor state
    is admissible whatever else is true of it. Replay of an honest, chaining record is not
    detected — the same residual the existing digest has, neither widened nor closed.

- **Cost (NFR1)**: one extra record read and one sha comparison per candidate subtask. The walk
  the first draft needed — and the NFR1 argument against it — is withdrawn along with the prefix
  premise.

### D6 — Every degraded path widens (NFR5)

- **Decision**: step 0 is a *narrowing* step, so every failure in it falls through to step 1 and
  the window gets wider.
- **Digest verification is a precondition, not a check among others.** The end lives inside a
  digest-bound record, and the digest over the record's own lines is the **only** control that
  detects an edit *inside* a record. A hand-edited `end` is exactly such an edit. Step 0 verifies
  the digest before reading the end; without this, editing four characters of an honest record
  narrows the next window over unreviewed code and nothing detects it.
- **Named decline reasons**, each distinct and each disclosed in-band (NFR2):
  `record-absent`, `record-unreadable`, `record-field-invalid`, `digest-unverified`,
  `end-uncorroborated`, `end-malformed`, `end-not-a-tree`, `tree-absent`, `start-not-the-mark`,
  `phase-too-new`, `probe-failed`.
- **`end-uncorroborated`** covers a record written without the `--from-changeset` cross-check
  (D8). Step 0 refuses to credit an end whose value was never machine-corroborated, which is the
  half the digest cannot cover.
- **Multiple ends in one phase resolve deterministically.** Shape 1 produces the case — phase `f`
  with a reviewed end on the round record and a waived end on the disposition block. A tree carries
  no ordering, and D4 rules out the commit-shaped ancestry guards, so "latest" cannot mean file
  order. The rule: **the tip is the end that is no other record's recorded start.** If that is
  ambiguous or absent, **decline with `end-ambiguous`** — not "take the earliest", which relied on
  an ordering this design has just said does not exist. Declining fails wide and is nameable.
  **Endpoint normalisation (D4) is applied before the comparison**; without it no end ever equals a
  commit-shaped start, every end is a tip, every phase is ambiguous, and step 0 declines forever —
  degrading wide, so nothing breaks loudly while the feature is silently off. The seam in NFR3
  therefore asserts that step 0 **does** advance on constructed multi-end input, not only that it
  declines correctly.
- **Reuse the existing failure vocabulary, do not invent a parallel one.**
  `code_review_disposition_get` already returns a closed set — `<no identity>`, `<no digest>`,
  `<malformed>`, `<digest mismatch>`, `<duplicated>` — documented as the `disposition-unverified`
  glossary entry. The step-0 tokens above map onto it rather than replacing it, and
  **`<duplicated>` needs a disposition of its own**: it is a duplicated *section*, distinct from
  the two-legitimate-records case the tip rule handles, and it currently has no step-0 counterpart,
  so an already-detected condition would lose its name on this path.
- **`clean-filter-configured`** is the decline token for D2's `.gitattributes` fallback. Since D3
  retires the two-half assembly, there is no wider mechanism left to fall back *to* when no end
  tree is constructible: the helper **halts with that named reason**. "Fails wide" was asserted
  there without saying what wider thing runs; this is what runs.
- **Each probe needs a status contract, because "no" and "failed" share an exit code.**
  `git merge-base --is-ancestor` returns **1** for "not an ancestor" and **128** for a bad object;
  a `!= 0` test collapses a broken repository into a confident negative. The window direction
  stays safe either way — both widen — but the **disclosed reason becomes false**, and NFR5's
  "each degraded state is named and distinguishable" is the requirement that fails. So map each
  probe's exit status explicitly: `0` ⇒ yes, `1` ⇒ the specific negative, anything else ⇒
  `probe-failed`. **The contract is over `capture_git_soft`'s returned code**, not `$?` — this
  helper routes every git call through the `capture_git`/`capture_git_soft` adapters over
  `CWF::Common::capture_git`, which return `($out, $code)`; the soft variant exists exactly so a
  non-zero status is a datum rather than fatal. An earlier draft specified `$?`-versus-`$!`
  decoding after `system`, which is correct in the abstract and points at a mechanism this helper
  does not use.
- **NFR5's collision is resolved as `b-` requires**: fail-wide wins over "recoverable without a
  waiver", and the halt message names the failing record so the resulting waiver is visibly a
  degraded-path artefact rather than a fresh instance of the Task 275 loop.
- **The test seam** (NFR3): window-start resolution is specified as a **pure function** of
  (record set, task number, phase letter, baseline), with no live review round and no worktree
  mutation. Every reason above, and the hand-authored-claim case, is drivable from `t/`. Without
  a named seam, nothing observable distinguishes "step 0 correctly declined" from "step 0 is
  broken and always declines" — a silent failure in exactly the direction this task exists to
  close.
- **Two more seams, because window-start resolution is only one of three paths that narrow
  silently.** Both need the same pure-function shape over constructed inputs, so `e-` derives
  cases from the design rather than inventing the seam:
  - **The end-tree build**, over (start tree, worktree fixture, exclusion set), asserting that
    excluded blobs equal their **start-tree** blobs. Get D2's most load-bearing correction wrong
    and the tree is still a valid sha, the diff still well-formed, and content nobody was shown
    sits behind the mark permanently.
  - **The mark-advance predicate**, over a round record, asserting **false** on any non-terminal
    launched lens and on `$members == 0`. This task's own `b-`/`c-`/`d-` rounds are ready
    fixtures.
- **The return shape** — hashref rather than a bare list, so a scalar-context caller cannot
  silently receive the reason in place of the start — is a Perl-level choice and belongs in `d-`,
  not here. Noted and moved.

### D7 — What advances the mark

**Three routes, two kinds of end, and two states that record nothing.**

| Route | Records | Mark |
|---|---|---|
| Terminal reviewer round (`$members > 0`, all lenses terminal) | **`reviewed` end** | advances |
| Manual attestation, `--attest` (D8) | **`manual` end** | advances |
| Waiver, `--waive` | **`waived` end** | advances |
| `--clear` (halt discharge) | **nothing** | holds |
| `halted` | nothing — the cap fired, nothing decided yet | holds |
| `deferred` | nothing — a promise, not a disposition | holds |

- **A waiver advances the mark — and this is CwF's existing position, not a new argument.**
  `.cwf/lib/CWF/TaskState.pm` already classifies a verified `(Waived)` as `ROUND_COMPLETE`
  precisely so the anchor advances, with the same reasoning: a waiver that did not advance would
  leave the code inside the next phase's window, which breaches, halts and is waived again — *"the
  deferral loop Task 275 removes, re-entered through the other door"*. The glossary's
  `code-review waiver` entry says the same ("Alone among the dispositions it advances the review
  anchor: an accepted risk is taken once, on a named window, rather than re-charged to every later
  phase"). **The first draft's "a waiver records no end" was the departure from the incumbent**,
  not this. Cited as precedent rather than re-derived, because a design that re-argues a settled
  convention invites an implementer to treat it as changeable.
- **`--clear` records no end.** It discharges the halt bar; it is not a disposition over content.
  The incumbent is explicit that `(Reviewed)` "is **not** evidence of review — the lens sections
  are", and the round judges the phase exactly as it would with no record. It is also refused a
  `--window` today, so it names no span. Giving it a mark-advancing end would create a fourth,
  unargued narrowing route out of a record that currently confers nothing. An earlier draft of
  [Component Overview](#component-overview) did exactly that; it is struck.
- **Three kinds, not two, and the third is not optional.** `reviewed` (an automatic round read
  it), `manual` (a human read it and says so), `waived` (a human accepted it unread). They behave
  identically for measurement and differently for audit. **Without a distinct `manual` token, D8
  launders the waiver metric**: a human self-certification over unread code would record as
  `reviewed`, indistinguishable from an automatic round, and an operator facing a breach would
  have two routes with identical effect on the mark where the cheaper one erases the signal. The
  audit question — what fraction of this task shipped without a reviewer reading it — needs
  `manual` and `waived` separable from `reviewed` *and* from each other.
- **A degraded-path waiver carries its cause.** D6 makes every step-0 failure widen, and the route
  out of the resulting breach is a waiver — which now advances the mark permanently over content
  swept in by a window nobody chose. Left plain, that is indistinguishable at read time from a
  judgement waiver, and the audit question over-reports. So a waiver taken after a step-0 decline
  carries D6's decline reason in its record.
- **Which reviewer verdicts count.** An end is recorded only when the round reached a terminal
  state by the **deterministic classifier's closed token set**, never from reviewer-authored
  prose. `error`, `capture-absent` and any qualified `<token>: <reason>` confer nothing.
  `findings` confers — acting on findings is a separate obligation and does not retract the fact
  that a reviewer read the content.
- **The per-round predicate.** A round has up to five lenses, so a per-lens rule is not enough.
  **Every launched lens must be terminal, or no end is recorded.** Any-terminal would record an
  end for content a lens never read, and "4 terminal, 1 error" is the *common* case rather than an
  edge one. `review_complete` already settles this; D7 cites it rather than re-answering it.
- **Worked negative, from this task's own rounds**: `b-`, `c-` and `d-` each had four or five of
  five lenses classify `error` or `capture-absent`. Under this design each such round records
  **no end**, the mark holds, and the next window stays wide. That is the correct outcome, and it
  is what actually happened.

### D8 — Manual review is a first-class route (answer now, build deferred)

**Scope, decided by the owner 2026-09-18**: the *answer* below is the design's position and
discharges the question `b-` and the seed entry raise. Its **implementation ships with D5 in the
follow-on task, not the first one** — no FR or NFR requires it, and two lenses observed that D8
plus its reader had become more first-task scope than D5, which was deferred for less.

- **Decision**: a human who has reviewed a span records a **`manual` end** over it, via a new
  **`--attest` flag** on `cwf-record-code-review-disposition`, beside `--waive`. Bounded to a
  named interval.
- **It needs a disposition state, which is a state-machine change, not just a flag.**
  `CWF::TaskState`'s route→state map is `{halt=>halted, waive=>waived, defer=>deferred}` plus
  clear, and a `(Waived)` section is never discharged. `--attest` must **add a state**; reusing
  `(Waived)` with `kind manual` would corrupt the waiver rate D7 exists to keep honest. One line,
  and it is the difference between a flag and a state-machine change.
- **`manual` must join `workflow.closure.refuse-on-states`** (`%REFUSE_VOCABULARY`) with a paired
  clause in `closure_refusal`. That vocabulary's own comment states the rule: a token in the
  vocabulary with no paired clause is "a knob that accepts the setting and then silently never
  fires, which is a fail-open on a security gate's configuration". A project that refuses closure
  on `waived` today would otherwise get no equivalent control over attestations — which is exactly
  the "every phase now exits by attestation" scenario, with the one mechanical knob unable to see
  it.
- **Flag, not subcommand, and not a redefinition of `--clear`.** The helper is flag-dispatched and
  has none of the subcommand-dispatch directory structure `docs/conventions/design-alignment.md`
  reserves for that pattern; a subcommand would break its route grammar and introduce a named
  artefact, triggering the naming audit `Constraints` says is not triggered. Reusing `--clear` was
  proposed by one lens on the grounds that it already means "the review happened" — it was not
  taken, because the incumbent documents `(Reviewed)` as *not* evidence of review, so reusing it
  would silently redefine a recorded term three other lenses rely on. Adding a flag is cheaper
  than redefining a convention.
- **Its end comes from `security-review-changeset`, never from a `git write-tree` here.** The end
  value on any route originates in D2's exclusion-preserving construction and reaches this helper
  only as a cross-checked transcription. A tree built inside the disposition helper would have its
  own temp index, its own `.gitattributes` exposure and no reason to reproduce the overlay — which
  would reopen the hole D2 exists to close. **A `git write-tree` in this helper is a stated
  non-goal.**
- **`--from-changeset` becomes mandatory whenever the window carries an `end`.** It is optional
  today, and safely so: a mistyped `window` is a wrong record but determines nothing. Under this
  design the `end` term **is** the next window's start, so an uncorroborated one is a hand-typed
  value with narrowing power. The digest does not help — it proves the record was not edited
  *after* it was written, never that the value was machine-derived *when* it was written. A waiver
  recorded after the scratch sweep therefore records **no end** and the mark holds, which fails
  wide correctly.
- **Rationale**: without it, the only routes out of a halt are an automatic round and a waiver, so
  a human who *does* read the code has no way to say so — the record they can write says review
  did **not** happen. That is the seed entry's complaint ("two of the three record that review did
  not happen") and it is unaddressed by D1–D7 alone.
- **Relationship to the off-record evidence marker, correcting the first draft.** That draft ruled
  the marker permanently inadmissible as narrowing evidence, because it is a self-certification
  with no content identity. The right distinction is narrower: what makes today's marker
  inadmissible is that it says only *"a round happened"* — it names no span, so it cannot be
  wrong about anything. A self-certification **bounded to a named interval** makes a falsifiable
  claim about specific content and is admissible on the same terms as a waiver, which is also a
  human self-certification. The existing marker keeps its current non-effect on the mark; D8 is a
  new record, not a reinterpretation of it.
- **Never seeded in the allowlist.** This is a constraint, not a preference. The seed grants
  `--halt:*` *only*, because `--halt` **records** a bar while `--waive`/`--defer`/`--clear`
  **discharge** one, and the permission prompt is the only *mechanical* gate on a model taking one
  unprompted. `--attest` both discharges a bar and advances the mark, so it belongs on the
  unseeded side for exactly the same reason.
- **What stops it becoming a rubber stamp**: nothing mechanical, and that is stated rather than
  papered over. The control is auditability, not prevention; a design claiming otherwise would be
  claiming a technical control over a human judgement it does not have. **But a design whose only
  control is auditability has to actually be auditable**, and that obliges two things the first
  draft asserted without supplying:
  - **A reader** (D9). "The record answers" is not a control if answering means hand-parsing
    digest-bound `window` lines across a task's wf files.
  - **An honest account of attribution, which means *not* adding a field.** The disposition record
    has no attribution field, and the helper's own POD says "The waiver is a self-certification.
    **Nothing here authenticates it.**" Git commit authorship does not distinguish a human-signed
    waiver from a model-taken one, because in this workflow both commit under the owner's identity.
    An earlier draft added a `by` term to fix this — **withdrawn**: it named a closed identity set
    that does not exist in the repo, bought no control the design rests on (the invariant was
    deliberately reworded to *explicitly-invoked route* precisely so it does not depend on a named
    human), and cost a grammar term, a scrub rule and a regex group. **Attribution is deferred and
    said to be deferred**, which is the honest position. See
    [The Invariant](#the-invariant-fr1).

### D9 — The audit reader already exists; extend it

- **Decision**: add kind counts and lines-behind-the-mark to the **existing per-phase
  `code review:` walk**, not a new emitter. `status-aggregator-v2.1` already walks every phase file
  of a task, already calls `code_review_disposition_get`, and already renders `code review:
  WAIVED|DEFERRED|HALTED …` in text and a `code_review` object in JSON;
  `workflow-manager status --workflow` surfaces it; `.cwf/docs/skills/retrospective-extras.md`
  defines how it is read, and the retrospective skill's Step 6a already makes reporting it
  mandatory ("each one is reported, never summarised away").
- **An earlier draft specified two new emitters and a cumulative walk of its own.** That was the
  reuse-before-addition constraint violated by this design's own author: the aggregator's own
  comment gives the rationale as the reason it exists — a deterministic surfacing beats skill
  prose because "nothing fails when it does not happen". Three lenses found the duplication.
- **Why a reader is needed at all**: D7 and D8 rest their case on the audit trail, and a control
  that requires someone to go looking is a convention. It is also the only way D8's decay mode
  becomes visible — a route exercised often enough stops being read, so the **rate must be
  observable**.
- **Failure direction is the opposite of D6's, and must be stated.** D6 widens on an unusable
  record, which is safe for *windowing*. For *auditing* it is fail-open: a record the roll-up
  cannot parse or verify would **under**-report the waived fraction, which is the one number D7 and
  D8 depend on. So unusable records are counted into an explicit **`unverified` bucket with their
  reason, never dropped** — the audit path fails loud where the cap path fails wide.
- **It inherits the read constraints of what it reads**: closed-set rejection on record-derived
  tokens (it renders them into output a model reads), and under D5 its inputs can include another
  task's directory, so D5's constructed-path and symlink-refusal constraints apply.
- **Cost**: the walk is per-task at checkpoint and retrospective, not per measurement, so it does
  not engage NFR1's prohibition on a walk inside window resolution. Stated rather than left
  inferable.

## System Design

### Component Overview

**No new artefact is introduced**, satisfying the Reuse constraint. But "no new artefact" is not
"nothing else changes". The full changed set, all of it hash-recorded, so
`.cwf/docs/conventions/hash-updates.md` applies to **every** item below and not only to the
glossary:

**Library — and this is the one an earlier draft omitted entirely**

- **`.cwf/lib/CWF/TaskState.pm`** — owns `review_complete`/`_judge_round`, `anchor_get`/`anchor_set`,
  `code_review_disposition_get`/`_set`, `_disposition_digest`, `%REVIEW_TERMINAL` and
  `%REFUSE_VOCABULARY`. D1's round gate and named accessor, D1's reuse of the digest with its
  `task <n> phase <x>` identity, D6's failure-class mapping, D7's kind set and D8's new state and
  closure-vocabulary membership are all changes here — not in the helpers that call it.
  `cwf-checkpoint-commit` imports `anchor_get anchor_set review_complete` rather than implementing
  any of them. A hash refresh planned from the earlier list would have missed the file carrying
  most of the change.

**Helpers**

- **`security-review-changeset`** — owns window computation (NFR3's single owner). Gains step 0
  (D4/D5), builds both trees (D2), diffs tree-to-tree (D3), **loses** the `git add -N` sweep and
  its `END`/signal restore apparatus (D3). Its context block gains one typed record (NFR2).
- **`cwf-record-code-review-disposition`** — gains the `end`, `kind` and `reason` terms on the
  **`--waive`** route; `--from-changeset` becomes mandatory whenever an `end` is present;
  `--clear` is **unchanged and writes no end**. Its **anchored** window-grammar regex plus the
  `--window` cross-check move in lockstep with the emit site, over the changeset-derived prefix
  only. (`--attest` is D8's, deferred to the follow-on with D5.)
- **`cwf-checkpoint-commit`** — **now writes the automatic `reviewed` end** on the round record
  (D1), gated on a genuine lens round rather than bare `review_complete`, with its own digest
  binding. It still advances `- **Review Anchor**:`, which stays a **commit**.
- **`security-review-changeset`** — **the sole producer of every end value** (D1): emits
  `end <tree>` into its changeset record on **every run**, not only on breach, plus the legend
  line for it. Also gains the `# credited` record (NFR2). Retains sole ownership of tree
  construction; no other helper builds one.
- **`status-aggregator-v2.1`**, **`.cwf/docs/skills/retrospective-extras.md`** and the
  retrospective skill's Step 6a — the existing per-phase `code review:` walk gains kind counts and
  lines-behind-the-mark (D9). Extension of a walk that exists, not a new reader.

**Allowlist**: the seed remains `--halt:*` **only**. `--attest` is never seeded (D8), and the
automatic end needs no grant because `cwf-checkpoint-commit` writes it. The claim that this design
leaves the allowlist unchanged holds *provided no new route is added to the seed* — which is now a
stated constraint rather than an observation.

**Documents**

- **`.cwf/docs/skills/security-review.md`** — the documented home of three things this design
  changes: the anchor ladder (it states "three steps, each strictly wider than the last"; step 0
  makes it four and is *narrower*, inverting the stated property), the context-block record
  legend (gains `credited`), and the `window` grammar plus its copy-verbatim contract.
  - **The retracted property gets a surfaced caveat, not a quiet amendment.** "Each strictly
    wider than the last" is a guarantee readers of that doc currently rely on, and step 0
    withdraws it. Amending three-to-four inside the ladder description would bury it. The
    retraction goes under the doc's recognised caveat/gotcha heading, naming what a reader may
    no longer assume.
- **`.cwf/docs/glossary.md`** — three new terms, **and two revisions**: `review anchor` currently
  reads "**The commit** a reviewer's changeset diffs from", which stays true of the anchor itself
  but not of the window start once step 0 fires; and `changeset context`, whose entry points at
  the legend section gaining a record type.

**Allowlist consequence**, named because it is security-relevant: the seeded allowlist grants
`Bash(…/cwf-record-code-review-disposition --halt:*)` specifically because `--halt` records a bar
while the other routes discharge one. D1 moves the ordinary-path end onto the round record rather
than adding an always-run disposition route, which is the *reason* that carrier was chosen — it
leaves the allowlist unchanged. Had the end ridden on the disposition, this would have needed
either a new grant or a new writer of digest-bound records.

### Data Flow

1. Review is requested for phase *p* of task *n*.
2. Window start resolves: **step 0** — the mark, i.e. the single latest recorded end for *n* at or
   before phase *p* (D4). If *n* has a subtask whose `**Baseline Commit**` equals that mark, its
   end is adopted and the mark advances; repeat while it composes (D5). On any failure, fall
   through to steps 1–3 unchanged (D6).
3. End-state tree is built from the worktree via a temp index, holding excluded paths at their
   start-state content (D2).
4. Changeset = `git diff <mark> <end-tree>` with the existing exclusion pathspecs (D3).
5. Cap is measured on that diff; halt or launch reviewers as today.
6. The mark advances by whichever of D7's three routes disposes of the window, each transcribing
   the end **produced in step 3** — a terminal, unbarred round writes a `reviewed` end on the round
   record; `--waive` writes a `waived` end and `--attest` a `manual` end, both on the disposition
   block. `--clear`, `halted` and `deferred` write no end.
7. `cwf-checkpoint-commit` advances the successor's `**Review Anchor**` as today — still a commit,
   still the fallback rather than the primary.

### Interface Design

**The `window` line.** Current form:

```text
window 0dc151fca7a16f22e7753d782209b82c1ec131df phase f production 5522 cap 2000 files 261
```

The `end` term is **appended**, not inserted. The **kind is a separate term, supplied by the
route, not by the changeset**:

```text
# breach window <40hex start> phase <a-j> production <n> cap <n> files <n> end <40hex tree>
        ↑ emitted by security-review-changeset at measurement time; cross-checked byte-for-byte

window <40hex start> phase <a-j> production <n> cap <n> files <n> end <40hex tree> kind <reviewed|manual|waived> [reason <D6-token>]
        ↑ the recorded line: the changeset-derived prefix verbatim, plus route-supplied terms
```

- **Why the split is forced.** `cwf-record-code-review-disposition` cross-checks `--window`
  **byte-for-byte** against the `# breach` record. That record is written at *measurement* time,
  when the route — waive, attest — has not been chosen, so the kind is unknowable there. A grammar
  putting the kind inside the cross-checked prefix would make **every waiver fail its own
  cross-check**. The prefix (through `end <tree>`) is what must match; `kind` and `reason` are
  appended by the route afterwards.
- **`reason`** carries D6's decline token when the waiver followed a step-0 decline (D7), so a
  machinery-forced waiver is distinguishable from a judgement one.
- **`kind` is mandatory whenever `end` is present.** An optional one would let a record with an end
  and no kind parse, be usable by step 0, and have no defined rendering in `# credited`.
- **The closed sets are in the grammar, not in a downstream scrub.** `reason` alternates D6's token
  list literally. These terms sit *outside* the byte-for-byte cross-check by design, so the grammar
  is the only thing bounding them — and a `\S+` would accept record-syntax characters that flow
  into a block a reviewer reads. The "reject, do not sanitise" rule below binds here too.
- **The cross-check weakens from string equality to prefix equality**, over the changeset-derived
  portion through `end <tree>`. That is a deliberate narrowing of an existing byte-for-byte control
  and is stated rather than left implied.
- **Migration (FR9)**: the optional trailing group is
  `(?:\send\s[0-9a-f]{40}\skind\s(?:reviewed|manual|waived)(?:\sreason\s(?:<D6 tokens alternated>))?)?`.
  A record with no `end` term is still a pre-design record and still contributes a start but never
  an end, so FR9 falls out of the grammar.

- **Appended deliberately**, rather than inserted mid-line, which would change both grammars'
  shape and need a second alternation for pre-design records.
- **The start term's object kind is self-describing.** Both endpoints normalise to trees at use
  (D4), so the grammar records which kind the stored start names; a reader must never have to
  infer it from the shape of 40 hex characters.
- The digest covers the record's own lines, so the end term is digest-protected on the same terms
  as everything else — no new integrity mechanism (NFR4) — and D6 makes that digest a **verified
  precondition** of using it.
- A record with no `end` term is a **pre-design record**: it contributes a start but never an end,
  so it can never narrow.

**The changeset context block** gains one typed record (NFR2):

```text
# credited <tree-sha12> <reviewed|manual|waived> from task <n> phase <x> <n> files <n> lines
# credited none <reason>
```

The kind travels into the reviewer's own context deliberately: a reviewer told that the window was
narrowed on the strength of a **waiver** is being told something materially different from one
told it was narrowed on a completed review, and it costs one token to say which.

**Invalid fields cause rejection, not sanitisation.** These values originate in a parsed record in
another task's directory — the least-trusted input in the design. Scrubbing a malformed task
number or phase letter would yield a plausible-looking `credited` line derived from a record that
failed its grammar, which is the failure mode "fix the input" always has. So: a field outside its
closed set makes the **record unusable** — adoption declines, the window widens, under a D6 reason
of its own (`record-field-invalid`; the existing tokens do not cover it, since `record-unreadable`
names an I/O failure and `end-malformed` names the end term only). Rendering-time scrubbing stays
as belt-and-braces, not as the decision.

- `credited` **joins the legend's enumerated record-type list** — it is not merely "in the
  legend's style". The legend enumeration is what lets a reader tell records from content.
- **Every field passes the same closed-set scrub the incumbent records use**: the sha to hex, the
  task number to digits and dots, the phase to `a-j`, the reason to D6's closed token set. This
  matters more here than for the incumbent records because these field values originate in a
  parsed on-disk record in **another task's directory** — the least-trusted input reaching the
  block. The incumbent renderer scrubs precisely so "a record line is unforgeable by
  construction"; the new record inherits that or it weakens it.
- In-band in the artefact a reviewer already receives, so it is readable with no Bash.

## Sequencing — an owner decision

**DECIDED 2026-09-18: Option B — two tasks. D5 is deferred.** The first implementation task ships
D1/D3/D4/D7 (and D8, which is the same carrier work); D5 becomes a second task.

**The decision's premises changed under revision, and it survives them — but for different
reasons.** It was taken when D5 was a cross-task walk with contiguity across a set, extra degraded
states and an NFR1 cost, and when the worked case appeared to show it crediting nothing. D5 is now
a single sha comparison, so the "largest piece of machinery" argument no longer holds. What does
still hold:

- D5 is the only part needing a **cross-task read**, with the path and symlink constraints that
  brings. That is the remaining reason to isolate it.
- Its entry condition is better stated now: not "a task whose subtask chain chains" but **a task
  that creates a subtask at its own mark**. That is a property of how a task is decomposed, and it
  is worth having real examples of before building against it.

If the owner prefers to fold D5 into the first task on the strength of its reduced size, that is a
reasonable reversal and the design supports it. Recorded rather than re-asked, since nothing forces
the choice now.

FR5 requires a **stated answer** on parent/subtask admissibility, and it has one (D5, the adoption
condition). The open question is only *when it ships*, not *what it says*.

*The options as originally put to the owner argued from premises this revision withdrew — that D5
was the largest component, needed contiguity across a set, carried an NFR1 walk, and would credit
nothing. They are not reproduced here: the follow-on task is planned from this section, and a
planner reading top to bottom should not meet a live statement and a retracted one with nothing
between them. The revision note records that they existed.*

## Constraints
- **No new artefact.** One library module, three helpers, one aggregator, one skill and three
  hash-recorded documents change (see
  § "Component Overview"); the off-record evidence marker, preserved reports, run keys and
  checkpoint anchors are all left doing what they already do. The `script-hashes.json` refresh
  obligation under `.cwf/docs/conventions/hash-updates.md` covers **every** changed recorded
  file, not just the glossary.
- **The temp index never touches the real index**, is derived through
  `CWF::Common::scratch_dir($task_num)` per `.cwf/docs/conventions/tmp-paths.md`, and is created
  fresh — a pre-existing one is refused, because merging into it fails *narrow*.
- **The off-record evidence marker stays inadmissible** as narrowing evidence, and the design says
  so explicitly rather than by silence. It is a self-certification that a round happened, carries
  no content identity, and deliberately does not advance the anchor today. Admitting it would
  create exactly the unfalsifiable narrowing FR4's adversarial case exists to reject. Its current
  non-effect on the anchor is preserved unchanged.
- **Linear, forward-only history is load-bearing** (D5), not incidental.
- **Perl core modules only**, per `docs/conventions/perl.md`.
- **No new named artefact**, so `docs/conventions/design-alignment.md`'s naming audit is not
  triggered; recorded here so the omission is a decision rather than an oversight.

## Shape Walkthroughs (FR2)

Each shape: the window today, the window under this design, and why the difference is correct.

### Shape 1 — a re-run within a phase

- **Record**: Task 275.3 `f-` Pass 3, cited in `BACKLOG.md` and in that task's `j-`.
- **Today**: anchor resolves once per phase to `01aa9e21`. Pass 3 changed 107 lines; the helper
  measured **2080 production lines across 118 files**, breaching the 2000 cap. No reviewer
  launched; the fixes were reviewed by hand and the window waived.
- **Under this design**: Pass 2's terminal round recorded a `reviewed` end, so the mark sits
  there. Pass 3's window is `[mark, now)` — the 107 changed lines. No breach, reviewers launch
  normally, no waiver.
- **Why correct**: the 1973 lines in the measurement but not in Pass 3's changes had already been
  dispositioned under Pass 2's round. Re-presenting them does not add scrutiny; it removes it, by
  converting a reviewable 107-line change into an unreviewed waiver.

### Shape 2 — a phase re-run after its own checkpoint

- **Today**: `cwf-record-code-review-disposition` refuses to narrow once the successor's anchor is
  written (`NON-NARROWING`, exit 4). Correct as a guard, but the successor inherits the same
  anchor, so the breach reproduces rather than resolving — there is no route forward.
- **Under this design**: the successor's inherited anchor is now the *fallback*, not the
  determinant. Step 0 resolves from the mark regardless of whether the successor is anchored, so
  the phase can be re-entered and measured correctly. The guard is retained as a report (the
  ordering fact is still true and worth surfacing) but stops being terminal.
- **And the halt is now escapable without manufacturing a false record.** Previously the routes out
  were waive or defer, both of which record that review did not happen. Now a human who reads the
  code records a `manual` end (D8), and one who accepts it unread records a `waived` end (D7) —
  two different facts, both advancing the mark, neither pretending to be the other.
- **Why correct**: the guard was answering "can this disposition still influence the successor's
  anchor?" — which was the right question only while the anchor was the sole determinant. It no
  longer is.

### Shape 3 — child subtasks merged into the parent's branch

- **Record**: Task 275 `f-`. Figures confirmed against the recorded disposition below.
- **Today**: the parent measures from its own baseline across the whole merged range, so work
  already reviewed and dispositioned under each subtask's own phase is re-counted. `g-` carried
  the same anchor and would have halted identically.
- **Under this design**: each subtask's terminal rounds and waivers record ends. The parent adopts
  a subtask's end when that subtask's baseline equals the parent's current mark (D5), and the
  adoption composes across subtasks in order, so the parent's window ends up as its own
  integration work only.
- **Why correct**: the subtasks' content was *dispositioned* — read, or accepted unread by a named
  human — under records that name the content. Re-presenting it is what manufactures the next
  waiver.
- **Quantified, and the answer is not the one either draft assumed**: see
  [Task 275 measured](#task-275-measured-fr5a). Task 275 itself is **not** rescued, because its
  parent had no disposition to advance the mark past; the fix applies to tasks after it.

## Task 275 measured (FR5(a))

Every figure below is read from the recorded disposition blocks, not computed.

| Task | Phase | Kind | Window line (verbatim) |
|---|---|---|---|
| 275 | f | reviewed | `window 0dc151fca7a16f22e7753d782209b82c1ec131df phase f production 5522 cap 2000 files 261` |
| 275.1 | f | reviewed | `window ead017ff45909f37be5b64950715ba418d6b2cda phase f production 1140 cap 1000 files 19` |
| 275.2 | — | **none recorded** | — |
| 275.3 | f | waived | `window 01aa9e21133d8d391920f27db7f5ab0f3e220a13 phase f production 2080 cap 2000 files 118` |

**Correction to the figures this task was planned on.** `a-task-plan.md` and `b-` cite the parent
window as **5326 production lines across 255 files**, taken from the `BACKLOG.md` entry. The
recorded value is **5522 / 261**; 5326 and 255 appear nowhere in the 275 tree. The likely source
is the superseded *halted* measurement — the live record carries
`superseded halted unverified` — but whatever the provenance, the entry and the two earlier phase
files of this task carry a figure the record does not support. Recorded here rather than by
rewriting `a-`/`b-`, which would be shape 2 performed by hand. Fold into `BACKLOG.md` and the
retrospective.

**The seed entry's "≈85%" is approximately right in degree, and wrong in kind.** Of the parent's
5522 lines the great majority was dispositioned under the subtasks:

- 275.1 `f-` — **reviewed**, 1140 lines.
- 275.3 `f-` — **waived**, 2080 lines. Dispositioned on an explicit route, therefore behind the
  mark, therefore not re-presented.
- 275.2 — no disposition recorded, because it completed **under cap** and the old carrier only
  exists on the breach lifecycle. Under D1 its terminal round records a `reviewed` end. Never a
  coverage hole; an artefact of the carrier D1 replaces.

The entry called all of it *reviewed*, when 2080 of it was waived. That conflation is the thing
this task exists to end, and D7's three end kinds are what end it — but the entry's practical
complaint, that the cap was re-presenting content already dealt with, stands.

**The ancestry finding, which is what actually reshaped D5.** The subtask window starts are **not**
ancestors of the parent's window start; the relation runs the other way:

| Pair | `git merge-base --is-ancestor` | Exit |
|---|---|---|
| 275.1 `ead017ff` → parent `0dc151fc` | not an ancestor | 1 |
| 275.3 `01aa9e21` → parent `0dc151fc` | not an ancestor | 1 |
| parent `0dc151fc` → 275.1 `ead017ff` | is an ancestor | 0 |
| parent `0dc151fc` → 275.3 `01aa9e21` | is an ancestor | 0 |

The parent anchored 2026-09-09; 275.1 anchored 2026-09-15; 275.3 anchored 2026-09-17. **Each
subtask window opens strictly inside the parent's window.** That is what refutes the first draft's
"reviewed set is a prefix" premise, and it is why D5 is now an adoption condition rather than a
walk.

**How Task 275 runs under the corrected model.** The parent's mark starts at its baseline and can
only advance by one of D7's routes:

- The parent's own `a-`–`e-` phases run no changeset review, so the mark stays at the baseline
  through them. When 275.1 is created, its `**Baseline Commit**` (`ead017ff`, six days and several
  parent phases later) **does not equal** the parent's mark. D5's adoption condition fails, so
  the parent cannot adopt 275.1's end.
- The parent's `f-` round is therefore its **first** disposition, over `[baseline, now)` — 5522
  lines. **That is the correct window, and the mechanism was right.** What the first draft read as
  the design failing is the design having nothing yet to credit.

**So the honest result is narrower than either draft claimed.** The design does not rescue Task
275 retroactively, because Task 275's parent never had a disposition to advance its mark past.
What it changes is every task *after* it: once ends are recorded, a parent created at a subtask's
baseline adopts its end, and a phase re-entered after a review starts where that review finished.
Shapes 1, 2 and 4 are fixed outright; shape 3 is fixed for tasks whose subtasks are created at the
parent's mark, which is the ordinary case when a parent decomposes before doing its own work.

Two things follow that are worth stating plainly:

1. **The parent's own plan phases are what broke the join here.** Between the parent's baseline and
   275.1's creation, the parent wrote `d-` and `e-` — wf markdown, discounted from the cap but
   present in the window. So the join failed over content the cap does not even count. Whether the
   adoption condition should compare *counted* content rather than exact states is a real question,
   and it is recorded as open rather than answered: relaxing a state equality into a
   "nothing-material-between" predicate would make a project-configurable exclusion list into a
   coverage-skipping lever, which is the direction this project refuses.
2. **The parent's actual discharge was a hand-scoped window** (`0dc151fca7a1..008d575c`, recorded
   in `j-retrospective.md` as "26 files, ~1500 production lines" — an approximation, not a
   measurement). That is D8 performed without a mechanism: a human reviewed a bounded span and had
   nowhere to record it, so the record says the window was *waived*. D8 exists because of this
   case.

**Residual for `e-`/`g-`**: `e-`'s TC-7 re-measures the chain against these shas. Its stated
expectation must now be **no adoption, for the reason above** — not the first draft's "declines
because the chain has gaps".

### Shape 4 — a re-run that under-covers

- **Record**: Task 231, folded in as shape 4.
- **Today**: on a testing-exec re-execution, an amended already-committed phase file dropped out
  of the changeset entirely — staged *and* unstaged — while a co-present untracked file survived.
  **Mechanism, now exact**: tracked files come from `git diff --name-only <anchor>`
  (anchor-relative); untracked from `git ls-files --others` (anchor-**independent**). Once the
  amended file's content is contained in the anchor commit, the tracked half yields nothing for it
  while the untracked half always survives. The asymmetry is noted in the helper's own comments.
- **Under this design**: there is one reference point on each side of one diff (D3). The amended
  file differs between `<start>` and `<end-tree>`, so it is in the changeset. Commit state is not
  consulted at any point.
- **Why correct**: this is the shape that proves the design must not *only* narrow. A mechanism
  built solely to subtract would leave shape 4 exactly as it is.

## Adversarial Cases (FR4)

The three `b-` requires, each with the mechanism that rejects it:

1. **A narrowing claimed with no supporting record.** Hand-writing a narrower start into a wf
   file. *Rejected*: step 0 reads a recorded end, not a start; with no record there is no end and
   resolution falls through to step 1, which is wider. Hand-editing the `**Review Anchor**` is
   unchanged in effect from today and is still bounded by the four existing guards.
2. **A record that exists but attributes to different content (stale or replayed).** *Rejected by
   the tamper check*: the record's recorded start must equal the mark it claims to have been taken
   from. A stale end names a start that is not the current mark, so step 0 declines. This works
   because the value is a **content** identity; a record keyed by path or commit range could not
   detect it.
3. **A subtask's record replayed into a parent whose state is not the subtask's.** *Rejected by
   D5's adoption condition*: the subtask's baseline must equal the parent's mark. A transplanted
   record names a baseline that does not, so it cannot advance anything.

**What is not a defence, stated because the first draft got it wrong.** Contiguity is not what
makes forgery hard — producing a tree is one `git write-tree` on any worktree state, and a record
whose start equals the current mark chains by construction *whatever its end names*. The checks
above bound where a disposition **begins**, not what it may claim to cover. The actual controls
are (a) records are written only by the helpers, on a route D7 admits, and (b) the **digest
binding, verified at read time** (D6). An implementer who believes contiguity is the control will
not prioritise the digest check, which is the one that matters.

**Two residuals, stated rather than mitigated:**

- Replay of an honest record that *does* satisfy the equality is admissible — the same residual
  the existing digest binding has, neither widened nor closed.
- A waiver (D7) and a manual attestation (D8) are human self-certifications and can cover
  anything. This is deliberate: they are how a human takes responsibility, and the control is that
  the record names the span and the person. It is auditability, not prevention, and a design
  claiming otherwise would be claiming a technical control over a judgement it does not have.

## Terminology (FR8)

Four terms are load-bearing here and none is in `.cwf/docs/glossary.md` today.

**Who ships them — reallocated by the owner, 2026-09-18.** This section originally assigned the
glossary edits to the follow-on task. During the `d-` review two lenses showed that FR8 is a
**(D)** requirement whose acceptance names a glossary entry plus the hash refresh, so deferring
would close this task with a (D) acceptance unmet. The owner decided the glossary ships **here**,
in `d-`'s Step 2, with the `script-hashes.json` refresh in the same commit per
`.cwf/docs/conventions/hash-updates.md`. Recorded in place because this section is the follow-on
task's planning input: a follow-on planned from the original wording would re-add terms that
already exist.

The terms:

- **review window** — the interval of content-states a review covers, `[mark, end)`. Supersedes
  the informal use of "review anchor" to mean the window itself; the anchor is a *fallback start*.
- **mark** — the content-state up to which a task's content is dispositioned. Advances by any of
  D7's three routes; the window always begins here. **Its entry must disambiguate against the
  `-marker` family** (`run marker`, `writer marker`, `off-record evidence marker`, and
  `cwf-mark-off-record-evidence`, which uses "mark" as a *verb* for writing one of those). A
  reader meets "mark" and "marker" a paragraph apart meaning unrelated things, and the nearest
  neighbour in concept space is D8's attestation — which is the off-record-marker neighbourhood
  exactly. If the disambiguating entry cannot be made to carry its weight, rename the concept
  (*coverage point*, *disposition frontier*); the collision is real and this is the cheapest
  moment to act on it.
- **review end** — the tree object naming the content-state a disposition covered up to, carrying
  its kind (`reviewed`, `manual` or `waived`). New concept; nothing today records it.
- **disposition coverage** — the invariant in [The Invariant](#the-invariant-fr1): every line
  behind the mark is reviewed, attested or waived. Named "disposition" rather than "review"
  coverage deliberately: the latter would name the conflation the design exists to end.

**Five existing entries are revised**, because this design falsifies a claim each of them makes:

- **`review anchor`** reads "**The commit** a reviewer's changeset diffs from". True of the anchor
  itself (D4 keeps it commit-shaped) but no longer of the *window start*, which is a tree whenever
  step 0 fires. The entry must distinguish the two.
- **`changeset context`** points at the legend section that now gains the `credited` record type.
- **`code-review waiver`** says "**Alone among the dispositions** it advances the review anchor".
  Under D7 a terminal round and an attestation advance the mark too, so "alone" becomes false —
  even though the entry's underlying position is the one this design adopts.
- **`off-record evidence marker`** states its effect as "it does not advance the review anchor —
  **the phase's content stays in the next reviewer's window**". The *fact* is unchanged, but once
  step 0 exists the anchor no longer determines the window, so the stated consequence no longer
  follows from the stated fact. Restate against the mark.
- **`halt discharge`** says `(Reviewed)` is not evidence of review. That stays true and D7 now
  depends on it, so the entry should point at the rule rather than being left to be re-derived.

"Narrowing" is **not** proposed as a glossary term: under this design it is not an operation, only
a description of the chain advancing. Recording that as a decision so its absence is not read as
an oversight.

## Disposition of the Subsumed Entries (FR7)

- **"A re-run within a phase re-reviews the whole phase, because the anchor never moves"** —
  **subsumed**. D4 is its fix, generalised. Retire on implementation.
- **"security-review-changeset --wf-step=testing-exec misses tracked-file changes on
  re-execution" (Task 231)** — **subsumed**. D3 removes the two-reference-point asymmetry that
  causes it. Retire on implementation.
- **Manual-review capture gap** — **still needed, narrowed**. D7 settles which verdicts confer
  credit, which is the part this design reaches. The capture path's own defect — a review that
  happened but produced no machine-readable record — is untouched by this design and is
  independently live: it occurred in this task's own `b-` round (four of five lenses). Keep the
  entry, with its scope reduced to the capture path.

`BACKLOG.md` is updated to match in this task, per FR7's acceptance.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? — No; the design is written.
- [ ] **People**: Does this need >2 people working on different parts? — No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? — **No longer.** This is the signal
      that changed: `a-` and `b-` recorded it as triggered, because the question presented as four
      concerns (denominator, where the fact lives, parent/subtask, commit-state). Naming the
      missing endpoint collapsed them into one — D1 is the answer and D3–D5 are consequences of
      it. A design that reduces its own concern count is the outcome the task wanted.
- [ ] **Risk**: Are there high-risk components that need isolation? — No; nothing ships here.
- [ ] **Independence**: Can parts be worked on separately? — No.

**Verdict**: 0 of 5 triggered, down from 1 of 5. Do not decompose. The follow-on **implementation**
task is a separate matter and may warrant subtasks: D3 (tree-to-tree diff) and D5 (parent credits
subtasks) are independently shippable, and D3 alone fixes shape 4.

## Validation

Against `b-requirements-plan.md`. Every (M) requirement must have a stated answer, every (D) an
artefact.

- [x] **FR1** invariant as a property — § "The Invariant"; no anchor reference; all four shapes
      evaluate to definite.
- [x] **FR2** window walkthroughs — § "Shape Walkthroughs", four shapes, each from its record.
- [x] **FR3(a)** content identity — D2, a tree sha.
- [x] **FR3(b)** expiry on modification — D2/D3: a tree sha changes when any file under it
      changes, so edited content re-enters the window automatically. The property today's
      anchor→worktree diff gives for free is **preserved**, which is why a tree beat a blob list.
- [x] **FR3(c)** which verdicts count — D7, now on two axes: classifier token set *and* route
      (three advance the mark, three hold).
- [x] **FR3(d)** reuse, incumbent evaluated — D1/D2 evaluate the revision-set candidate and the
      blob-list alternative explicitly, and **the revision-set candidate does not win as posed**:
      a set of *commit* revisions cannot name a dirty worktree, which is the exact state a review
      covers. The tree is the smallest change that fixes that while keeping the candidate's whole
      appeal — no new artefact, integrity from git's own model.
- [x] **FR4** invariant testable + 3 adversarial cases — [The Invariant](#the-invariant-fr1) (the
      inductive step: a disposition's start equals the mark, one comparison) and
      [Adversarial Cases](#adversarial-cases-fr4).
- [~] **FR5(a)** applied to Task 275 figures — [Task 275 measured](#task-275-measured-fr5a); the
      answer is that Task 275 is not rescued and why. Residual below.
- [x] **FR5(b)** parentage derived, return path named — D5. The return value is the subtask's end;
      the adoption condition is what makes returning it sound.
- [x] **FR5(c)** attributable, non-transplantable — D5's baseline-equals-mark condition, plus the
      digest binding. The controls are named accurately in
      [Adversarial Cases](#adversarial-cases-fr4) rather than credited to contiguity.
- [x] **FR6(a)** uniform membership incl. delete/rename/mode — D3, with `--no-renames` stated and
      deletions carried by `git add -u` alongside the filtered untracked add.
- [x] **FR6(b)** exclusions and floor unchanged — D3 **and D2**: the recorded end names only
      non-excluded content, so excluded paths re-enter when the exclusion lapses. The earlier
      "exclusions are unaffected" claim was insufficient on its own.
- [x] **FR7** subsumed entries dispositioned — § "Disposition of the Subsumed Entries".
- [x] **FR8** terminology to glossary — § "Terminology".
- [x] **NFR1** bounded cost — step 0 reads a single record (D4) and D5 adds one read plus one sha
      comparison per candidate subtask; the temp-index build is seeded from the real index so it
      does not re-hash the worktree (D2). The walk NFR1 warned against is gone, not bounded.
- [x] **NFR2** in-band disclosure — the `# credited …` record, added to the legend enumeration and
      scrubbed to closed sets.
- [x] **NFR3** one owner + assertable invariants — `security-review-changeset` owns the window;
      D6 names the **test seam** (window-start resolution as a pure function returning a hashref
      `{ start, reason }`), covering disposition coverage, the fail-wide invariant **and** the
      unforgeability bar.
- [x] **NFR4** unforgeable, integrity, record paths — D2 (git object model), D6 (digest verified
      before use), D5 (constructed paths, symlink refusal). The earlier "record paths are
      unchanged" claim is **withdrawn**: D5 creates a cross-task read that does not exist today.
- [x] **NFR5** fail wide, named states, collision resolved — D6, including per-probe exit-status
      contracts so a failed probe is not disclosed as a confident negative.

**Open residual for `e-`/`g-`**: FR5(a) requires the post-design window shown line-for-line
against Task 275's recorded parent window. The recorded figures and the adoption analysis are in
[Task 275 measured](#task-275-measured-fr5a); the arithmetic of the post-design window requires
re-measuring against those shas, which is execution work. `e-`'s TC-7 carries it, with its
expectation corrected to "no adoption, because the parent had no disposition to advance its mark
past" — not the first draft's "declines because the chain has gaps".

**Second open question, deliberately unanswered**: whether D5's adoption condition should compare
exact states or "nothing material between". Task 275's join failed over wf markdown the cap does
not count, so the strict form costs real credit. The relaxed form would make a project-configurable
exclusion list into a coverage-skipping lever. Recorded in
[Task 275 measured](#task-275-measured-fr5a); the strict form is the design's position until
someone argues otherwise.

## Plan Review — design

Plan revision reviewed: `48f485e62dc91313262c6c2afca952f8f9663a2e`
Run key: `48f485e62dc9-1789737582`

**Three rounds ran on this file.** Round 1 reviewed the original draft. Round 2 reviewed the
disposition-coverage rewrite; **its five reports were destroyed** before preservation when the
author re-ran `plan-mechanical-check` after the MAP, sweeping the capture directory — the same
mechanism that destroyed `d-`'s round 1, repeated after the author had written the backlog entry
warning about it. Round 3 is the owner-directed re-run. Its reports are preserved; round 2's
findings were applied but are recoverable only through the dispositions recorded here.

**Round 3 found that round 2's fixes had created new defects**, which is the honest characterisation
— not that the design was converging on polish. The carrier question (D1) had been answered wrongly
three times, each time because *who writes* was decided before *who produces the value*. Round 3's
resolution — one producer, many corroborated transcribers — is the first that closes it.

Three lenses independently found the same three defects: the automatic end had no stated
provenance and `cwf-checkpoint-commit` runs after findings are applied; D1 and D6 gave opposite
tiebreakers for the same two-end case; and three passages still routed `manual` onto the
`reviewed` token. Three lenses independently found that **D9 duplicated `status-aggregator-v2.1`**,
which already performs that walk at both audiences D9 named — the reuse-before-addition constraint
violated by this design's own author.

**Owner decisions taken during this round**: D8's answer stands but its build defers to the
follow-on with D5; D9 reduces to a field addition on the existing aggregator walk.

**Round 1's block is not retained here.** Its five reports are committed at
`plan-reviews/design/441685865f66-1789726755/`, each carrying its own summary and author
dispositions, so the index would duplicate the artefacts. Its findings — the digest precondition,
D5's path constraints, the `.gitattributes` decision, the tree type check, the withdrawn forgery
claim, the allowlist consequence, the test seam, the per-probe status contracts — are all applied
and visible in the decisions above. Round 2's reports do not exist; see the destruction note.

### Improvements Review

**State**: findings

Summary: the proposed audit roll-up rebuilds a per-phase disposition reader the status aggregator already performs and renders at the same two audiences, and an unrequired human-attestation route plus that reader now outweigh the cross-task piece the plan deferred for being too large

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/design/48f485e62dc9-1789737582/improvements.md`

### Misalignment Review

**State**: error

error: capture stored the post-hand-back acknowledgement, not the report

Summary: the design's self-declared complete changed-file list leaves out the Perl module that owns the digest, anchor and round-verdict machinery it rewrites, and four features re-specify mechanisms that already exist — a record-failure vocabulary, a closure-policy token set, a parent-reads-child path resolver, and a per-task code-review roll-up in the retrospective

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/design/48f485e62dc9-1789737582/misalignment.md`

### Robustness Review

**State**: error

error: capture stored the post-hand-back acknowledgement, not the report

Summary: the ordinary under-cap path has no producer for the end value and the checkpoint writer runs after fixes are applied, so an automatic end can name content no reviewer saw; the new round gate drops the barring-disposition term and so advances past a deferred round; and two conflicting rules resolve the same multiple-end case

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/design/48f485e62dc9-1789737582/robustness.md`

### Security Review

**State**: findings

Summary: the automatic end's tree value has no stated origin so a checkpoint-time build would credit post-review edits, its carrier record has no start term or named digest scheme though three controls need them, two sections give opposite tiebreakers for the same two-end case, and the newly-mandatory corroboration file is trusted without asserting the ownership its own convention declines to assert

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/design/48f485e62dc9-1789737582/security.md`

### Best-Practice Review

**State**: findings

Summary: the newly added audit roll-up has no named producer, no output grammar, no test seam and no stated behaviour for records it cannot verify, so the only control backing self-certified review can under-report silently; separately the clean-filter refusal names no degraded-state token and no surviving wider path now that the two-half changeset assembly is retired

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/design/48f485e62dc9-1789737582/best-practice.md`

## Round 1 — archived index (not a review block)

Plan revision: `441685865f66f50319c7abce85a9f4f03e969343`, run key `441685865f66-1789726755`.
Reports committed at `plan-reviews/design/441685865f66-1789726755/`. Four of five captures held the
17-byte acknowledgement rather than the report; the **security** lens captured intact. Recorded
here without `**State**:` lines and under a heading outside the `Plan Review` namespace, so this
archive cannot be mistaken for the live round — the resolver reads the **last**
`## Plan Review — design` block, which is the one above.

This round changed the design substantially — the reviewers found three fail-open holes that would
each have credited code nobody read. That makes the lost bodies more costly than in `b-`, and it is
the second consecutive round paying it.

### Improvements Review (round 1, superseded)

Recorded state at the time: `error` — capture stored the post-hand-back acknowledgement, not the
report.

Summary: the tree-based end state retires an existing real-index mutation the design never says it removes, the parent-credit decision is the largest piece and the plan's own worked case shows it credits nothing, and window-start resolution is specified as an unbounded history scan against a requirement that forbids one

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/design/441685865f66-1789726755/improvements.md`

### Misalignment Review (round 1, superseded)

Recorded state at the time: `error` — capture stored the post-hand-back acknowledgement, not the
report.

Summary: the design changes hash-recorded documents it lists as unchanged (a documented three-step anchor ladder it makes four and narrower, a context-block legend, a window grammar with several enforcement points), leaves the glossary's commit-only definition of the window start unrevised while making it sometimes a tree, claims protection from commit-shaped validation guards that cannot run on a tree, and proposes a temp-index build without retiring the existing intent-to-add mechanism that already solves the same problem

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/design/441685865f66-1789726755/misalignment.md`

### Robustness Review (round 1, superseded)

Recorded state at the time: `error` — capture stored the post-hand-back acknowledgement, not the
report.

Summary: the reviewed end is recorded on a record that only exists when a review was skipped, and it names whole-worktree content while reviewers were shown an excluded subset — both credit code nobody read

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/design/441685865f66-1789726755/robustness.md`

### Security Review (round 1, superseded)

Recorded state at the time: `findings`.

Summary: end-of-window records gain a hand-editable field whose digest is never re-verified before it narrows, a cross-task read path with no symlink or path constraint, and a temp-index build whose stale-file failure narrows instead of widening

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/design/441685865f66-1789726755/security.md`

### Best-Practice Review (round 1, superseded)

Recorded state at the time: `error` — capture stored the post-hand-back acknowledgement, not the
report.

Summary: fail-wide and unforgeability are still asserted in prose with no test seam named, and each git probe's failure is indistinguishable from its negative answer, so the disclosed degraded reasons cannot be accurate

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/design/441685865f66-1789726755/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None — the sequencing decision is resolved (Option B, two tasks)

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
D1–D9 delivered; every FR and NFR checked off above. Two implementation backlog entries
carry the design forward. The design phase ran twice (`0ed35464`, `cfdb2866`).

**This file retains three known defects by owner decision.** It is a historic record and is
deliberately *not* corrected in place:

1. A mislabelled `Baseline Commit` in the Task 275 walkthrough.
2. The premise that a plan phase advances nothing over content, which contradicts this
   file's own D7. Both sides are asserted here, which leaves Task 275.1's outcome
   **undetermined by this specification**.
3. `[baseline, now)` written where `[anchor, now)` is meant.

**D5 is not implementable as written.** Its baseline-equals-mark condition cannot be met by
a subtask created at the parent's `e-` checkpoint — the ordinary decomposition point —
because a phase with no review concept moves `HEAD` without advancing the mark. Task 275.1
is exactly that case. Task 275.3's baseline is a sibling's completion commit and has no join
to evaluate at all. Anyone implementing D5 must read `g-` § "The structural finding this
surfaced" and `j-retrospective.md`, not this file alone.

## Lessons Learned
- A design that asserts both sides of a question will pass its own validation checklist.
  Defect 2 above sat under fifteen checked boxes. A checklist verifies coverage, not
  consistency — the same lesson `f-` Step 3 learned about existence checks.
- Reusing existing records (git tree shas, preserved run keys, disposition records) rather
  than inventing a ledger kept Risk 3 closed. D3 *retires* a mechanism (the `git add -N`
  sweep) rather than adding one.
- The walkthroughs were the most valuable part of this file and the part that contained the
  error. Deriving a shape from real recorded history is what makes a design checkable — and
  what makes a mis-derivation load-bearing.
