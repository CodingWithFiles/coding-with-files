# Make the exec skills own report preservation - Design
**Task**: 274 (feature)

## Task Reference
- **Task ID**: internal-274
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/274-make-the-exec-skills-own-report-preservation
- **Template Version**: 2.1
- **Review Anchor**: a482b2d60e415d9e547a47d913a10121e0374576
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for Make the exec skills own report preservation.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## The governing principle

The owner's division of labour decides the shape of this design before any of the
decisions below:

> Work is composed of two approaches, **deterministic** and **stochastic**. The
> deterministic should always be done by code. The stochastic divides again into
> **LLM/ML stochastic** — where a model does a better job — and **human
> stochastic** — where a human does a better job. CwF's default language for the
> deterministic half is Perl, because it is available wherever git is.

Every step of preservation — allocating a name, composing a header, copying bytes,
comparing byte counts, staging a path — is deterministic. None of it is a judgement.
So none of it belongs in skill prose, and B's FR10 covers the whole operation rather
than allocation alone: the narrow alternative would leave the *same* deterministic
work implemented twice, once in Perl and once as instructions to a model, with the
model as interpreter of half of it.

The principle also disposes of a mechanism the first draft of this design left open.
Where the per-lens verdicts reach the preserve step, the only routes are code-to-code
or a model retyping one component's stdout into another's argv. The second is a
stochastic hop through deterministic work, so D6 takes the first even though it costs
a module extraction.

Recorded in BACKLOG (*Discover a deterministic/stochastic work-allocation framework
for CwF*, updated by this task) rather than in a convention file, so
`alignment-resolve` cannot emit it and no reviewer of this design was judged against
it. Stated here so the reasoning is not invisible.

## Key Decisions

### D1 — One helper, both families: `review-report-preserve`

- **Decision**: a new Perl command-helper owning the whole preserve operation for
  **both** review families, invoked once per round:
  `review-report-preserve --family=changeset|plan --task-num=<n> --expect=<r1,...>`,
  plus `--help`. Everything else about the round is read from the run marker.
- **Named for the operation, not one family.** `changeset-review-preserve --family=plan`
  reads as the wrong helper at half its call sites, in a design whose point is one owner
  for both. (`security-review-classify` already carries that mismatch; not a reason to
  add a second.)
- **Rationale**: the operation is one deterministic sequence, and both families need it
  identically apart from one header field. A second entry point per family is the
  divergence NFR3 names as the defect.
- **Trade-offs**: a helper rather than a mode on `security-review-classify` keeps that
  component a pure classifier — several branches trust its output as read-only evidence,
  and putting a writer into it would change what that trust means. The cost is one more
  helper to register and hash.

### D2 — The run marker carries the reviewed-bytes identity

- **Decision**: `begin_review_run` gains a `rev => <40 hex>` argument, written into the
  marker as `rev=`. `parse_run_marker` validates it when present; `read_run_marker`
  returns it. The preserve helper reads **task, phase, run id, epoch and rev** from one
  validated call.
- **Full width, not 12.** The header records the identity of the reviewed bytes and
  today's committed headers carry the full 40 hex; the *directory name* abbreviates to
  12. Storing 12 would make the full-width header field unobtainable without a second
  derivation, which D2 exists to prevent — an implementer would silently narrow the
  header and nothing would notice.
- **Rationale**: `read_run_marker` already validates grammar, family membership, phase
  membership against a pairwise-disjoint set, and lifetime — so FR8 (the phase is the
  run's, not a typed value) and FR3 (the key) are satisfied by one existing, tested call
  (`t/run-marker-contract.t`). Nothing parses another component's stdout.
- **The marker pins the identity at the run boundary, and that is the stronger reason
  than avoiding a third derivation.** A preserve-time `git hash-object` would re-derive
  a plan revision that moves if the plan file is touched after the reviewers launch,
  filing a report under a revision no reviewer saw. The cheaper-looking "derive it
  inside the helper" needs no grammar change and no contract-test edit, and is wrong for
  this reason rather than on style.
- **Where the value comes from**: the caller of `begin_review_run`, which already
  resolved it — `security-review-changeset` from `TaskState::anchor_get` with its
  documented three-step fallback; `plan-mechanical-check` from `git hash-object`. Never
  re-derived in the preserve helper, so there is no second anchor policy. The
  `anchor=<sha7>` stderr summary line is unchanged; the marker field is a separate value.
- **Task cross-check, not a redundant argument**: marker `task` must equal `--task-num`
  or the helper refuses with its own cause. The scratch parent is shared, and
  `run_attribution` already refuses `task-mismatch` for exactly this reason: an adjacent
  task's marker would otherwise supply the key and phase under which this task's reports
  are committed.

### D2a — The preserve read is exempt from the marker TTL, and that is a decision

- **Decision**: preservation reads the marker with the lifetime check disabled
  (`read_run_marker($family, ttl => 'exempt')`, a new named option), while every existing
  caller keeps the two-sided bound unchanged.
- **Why the bound cannot simply be inherited**: `RUN_MARKER_TTL`'s own derivation comment
  sizes it to exceed "the wall time from a run boundary to the LAST **capture** of that
  run". Preservation happens *later* than the last capture — after the REDUCE, and after
  the Author Response that goes into the header. `expired` is therefore reachable in
  exactly the state where the reports are on disk and valid and the marker has died, and
  the first draft's dismissal ("if the marker is unusable, nothing was captured") is true
  for `absent` and `malformed` and **false for `expired`**.
- **Why exempt rather than a longer TTL**: the TTL exists to stop a *stale* marker
  directing a *new* capture. At preserve time the marker's only job is naming the run the
  bytes on disk were captured under — the bytes are already there, and attributing them
  to the run that produced them is more correct than refusing them because a clock
  passed. Raising the constant instead would loosen the bound for the capture path too,
  which is the path it was sized for.
- **Consequence made explicit**: with D7, an inherited TTL would turn one slow round into
  a phase that cannot close with five good reports sitting in scratch. Note also that the
  two components degrade in opposite directions — `run_attribution` losing the marker
  degrades *open* (reports classified undated), preservation degrades *closed* — so the
  asymmetry is recorded rather than discovered.

### D3 — Run key grammar: one grammar, two derivations, epoch-advancing guard

- **Decision**: `<12 hex>-<epoch>` on both sides. Exec: the review anchor abbreviated to
  12. Plan: the `git hash-object` revision abbreviated to 12, as today. The remainder is
  the run epoch from the marker.
- **Grammar**: matches `plan-round-resolve`'s `$RUN_KEY_RE = qr/\A[0-9a-f]{12}(?:-[0-9]+)?\z/`
  unchanged, verified against the live regex.
- **The collision guard advances the EPOCH, never appends an ordinal.** That regex has
  exactly **one** optional numeric group and `-<epoch>` consumes it, so `<key>-<epoch>-2`
  does not match — and `plan-round-resolve` treats a non-matching key as *absent*, which
  would commit a collided run's reports while telling the next round "first round", with
  no signal. Incrementing the epoch keeps the candidate inside the grammar.
- **Only a collision advances**; every other errno is an immediate refusal naming the
  cause; the search is capped at 20 and the cap is itself a refusal. This is where the
  plan side's retired `EEXIST`-only rule and cap of 20 are re-homed, in code.
- **Migration — three pre-existing shapes, all left in place**:
  - plan side: bare `<rev12>` and `<rev12>-2` — still match the grammar, still resolve.
  - exec side: **flat**, with no key segment at all —
    `changeset-reviews/<phase>/<lens>.md`, **102 committed files** from task 260 onward
    (`git ls-files 'implementation-guide/*/changeset-reviews/*'`). These are not readable
    by any run-key consumer and stay as they are, each naming a pre-key run. The new
    directory level must not collide with a flat `<lens>.md` sibling.
  - task 272-era pointers into `/tmp/...` scratch paths, which resolve only while the
    scratch survives. Left alone.

### D4 — The header is composed by code, keeping the committed shape

- **Decision**: one function composes every preserved header, and it keeps the shape
  already in the tree: the `<!-- … -->` marker comment on line one, then the
  `# Author Response` stub, then the copied body. Fields, one per line, fixed order:
  reviewer, family-qualified phase/plan type, task, the reviewed-bytes identity
  (`Review anchor:` for changeset, `Plan revision:` for plan, full 40 hex), run key,
  producer, the handling instruction, and the over-cap field below.
- **No header terminator.** The first draft invented one. It has no code consumer —
  `plan-round-resolve` resolves predecessors from the wf-file block and never from report
  content, and reviewers consume the whole file — D5's arithmetic already gives FR7 its
  check, and decisively: `# Author Response` is **hand-edited in a later round**, so an
  invariant defended against untrusted model text would then be handed to free-form
  human text. B's FR6 asks for a terminator; this is the design pushing back on a
  requirements-level assertion, and FR6's boundary intent is met by the arithmetic
  instead. Keeping the committed shape also means zero migration for the reports already
  committed.
- **The over-cap field's source, which cannot be the marker**: `security-review-changeset`
  calls `begin_review_run` at line 430 and decides the cap breach around line 604 — the
  fact is not known when the marker is written, so `rev=`'s mechanism cannot carry it
  without a second marker write. The over-cap branch writes
  `security-review-changeset-<wf_step>-docs.out` into the scratch leaf, and that basename
  is already in `begin_review_run`'s `extra_sweep` list (line 435), so its presence is
  run-scoped by the sweep. `-e` on that constructed path is the helper-owned signal FR6
  asked for: no new argument, no marker field, no stdout parsing. The plan family always
  records it absent.
- **Octet discipline**: the header is encoded to octets *before* concatenation with the
  body. Composition happens in a `use utf8` file, so a non-ASCII header literal or field
  value would make the header a character string, promote the byte-string body as
  latin-1, and emit re-encoded bytes through the `:raw` handle. The length assert would
  catch it — as a refusal that blocks closure under D7, reported as a mysterious size
  mismatch. Encoding first removes the class.

### D5 — Copy semantics: named reuse, verified length, fail-if-exists

- **Decision**, with every path-forming step delegated to the existing single spelling:
  - source path from `CWF::Common::review_report_path($scratch, $reviewer, $phase)` — its
    own comment calls it "the one place the report filename is spelled", it validates the
    reviewer against `is_changeset_reviewer` and the phase by charset, and it already
    serves both families. The capture hook forms the path this way; a second spelling here
    is the defect the convention names.
  - scratch leaf from `CWF::Common::scratch_dir($task_num)`.
  - destination gated by `CWF::Common::path_contained` — **containment, not just
    provenance.** The first draft argued constructedness only, which is a lexical
    argument; `path_contained` is the existing gate that also catches a symlinked task
    directory, and `plan-round-resolve` documents it as "the second gate, and the one
    that also catches a symlink escape".
  - read: `sysopen` + `O_NOFOLLOW`, `binmode ':raw'`. Refusal *at open*, not
    `lstat`-then-open — the check-then-use pattern the plan-side prose accepted as an
    interim precisely because this task would replace it.
  - **expected length from `fstat` on the already-open descriptor**, before the header is
    composed, and the read checked against it. Taking the expectation from the buffer just
    read makes the assert a tautology: a short read yields a shorter buffer, a shorter
    expectation, and a pass — the failure direction that looks clean.
  - write: `CWF::ArtefactHelpers::atomic_write_text($path, $blob, mode => 0600)` —
    explicit mode, same-directory temp plus rename, which replaces a planted symlink
    rather than writing through it and cannot leave a half-written file.
  - final assert: `-s` on the destination equals header octets + `fstat` length.
- **Fail-if-exists is the helper's job, not the write's.** `atomic_write_text` with a
  numeric mode deliberately *replaces* the destination (`_resolve_mode`'s comment names
  two callers relying on that), so it cannot supply FR2's write-once. The helper refuses
  a destination lens file that already exists, with its own cause.
- **Re-invocation semantics, stated because FR9's recovery path needs them**: a re-run
  within the same run has the same `<key>-<epoch>`. It **reuses that directory** and
  writes only the lenses not yet present; an existing lens file is a refusal, not an
  overwrite, and the collision guard does **not** advance. Advancing there would leave a
  partially-populated directory plus a sibling for the same run, neither being the run's
  record.
- **Trade-off**: the whole report is held in memory (7–12k characters), which buys the
  atomic write. The property that matters for NFR1 is that the bytes pass through the
  *helper's* memory and never the model's context.

### D6 — Classification is shared code, not a relay through the model

- **Decision**: `classify_text`, `context_state` and `run_attribution` move from the
  `security-review-classify` script into `CWF::SecurityReview` (the existing shared home,
  which today exports only `classify_message`). The script and the preserve helper both
  `use` it. `security-review-classify`'s behaviour and output are unchanged.
- **Why this and not the alternatives**: the classification lives in a *script*, so a
  preserve helper has three routes and two are ruled out by decisions already made —
  parsing classify's stdout contradicts D2 and the Destination rule, and re-implementing
  it is a third verdict-block parser over the same scratch directory. Taking the tokens
  as arguments transcribed by a model is the stochastic hop the governing principle
  forbids. Extraction is the remaining route and it is a move, not new logic.
  (Considered and rejected: the helper *spawning* `security-review-classify` and
  re-emitting its lines. It works and would collapse two skill steps into one, but it
  makes the helper's stdout the model's only source of the state tokens it must record,
  so a refusal that suppressed those lines would leave the phase unrecordable. Worth
  revisiting as a separate simplification once the tokens have a second reader.)
- **The age refusal is inherited, not re-derived.** `run_attribution` already demotes a
  report older than the run epoch to `missing:` → `capture-absent`. So the stale-source
  hazard three lenses raised at requirements is closed **upstream**, and FR4's refusal is
  largely unreachable by construction. Stated explicitly, because an implementer who
  finds an unreachable refusal will otherwise re-derive dating in the helper to make it
  reachable — reintroducing the second enumerator this decision exists to avoid.
- **Which states preserve**: `findings` and `error` preserve bytes; `no findings` and
  `capture-absent` preserve nothing and exit **zero** — the recorded state doing its job.
- **A behaviour deletion, named**: `plan-review.md` today turns any preservation failure
  into a non-fatal `**State**: <token>: report not preserved (<reason>)` with the pointer
  omitted. D6 makes those conditions a non-zero refusal. That is what NFR5 and D7 need,
  but it is a deletion, and the implementation must not leave both.
- **Disposition for undated rounds**: `run-attribution: unavailable (<reason>)` and
  `ledger-absent` do **not** suppress preservation — the verdicts stand and the reports
  are preserved with their age unchecked, matching classify's own posture. What refuses
  is a per-lens `missing:` where the roster says the lens launched.

### D7 — Enforcement: narrow the exec carve-out, with a vintage discriminator

- **Decision**: in `CWF::TaskState::_lens_corroborated`, the exec shape requires disk
  corroboration — but **only for records that carry a `Report:` line, or whose phase
  block records a run key**. A pre-cutover exec record with no pointer keeps today's
  best-effort pass. No new `**State**:` token.
- **Why not the flat deletion the first draft proposed**: it is retroactive. The exec
  branch returns 1 when there is *no* `Report:` line at all, documented as "the legitimate
  shape for a phase whose scratch has been swept" — and tasks 240, 241, 242, 246, 247 and
  248 carry `**State**: findings` exec blocks in exactly that shape (verified;
  243–245 and 249 do carry pointers). `cwf-checkpoint-commit` gates anchor advancement on
  `review_complete`, and its own comment says re-checkpointing phase N after N+1 "is an
  ordinary thing to do" — so a flat deletion means re-checkpointing any of those phases
  inherits a stale window instead of advancing to HEAD, widening the next changeset and
  pushing its code review toward the cap. The escape hatch would require editing an
  already-committed prior-phase file.
- **`error` corroborates too.** The plan rule requires a report for `findings` only, but
  D6 preserves `error` as well — and `plan-review.md` argues an `error` report is
  "precisely the one a later reader needs". Leaving `error` uncorroborated is the same
  class of hole D7 exists to shut.
- **Corroboration includes being tracked, not merely present.** `-f` is an existence
  test; `plan-review.md` is explicit that "durability is a property of being *tracked*,
  not of being on disk", and a lens filename under the reviews tree matches neither
  `Stop` hook's pathspec, so an unstaged report has no other net. The helper verifies its
  own staging after `git add` (`git status --porcelain -z --untracked-files=all --` over
  the constructed paths, through `capture_git`, never a backtick) and refuses when a path
  it wrote is not staged.
- **What the gate is worth, stated rather than left to be found**: the check is that a
  recorded pointer resolves. The pointer is model-written markdown, so any resolvable
  path satisfies it — the gate detects an *accident* (a preservation that did not run),
  not an assertion. It is strengthened as far as is cheap by requiring the pointer to
  resolve under this task's own reviews tree at the marker's run key, which is
  information the helper holds at the moment it writes the pointer.
- **Trade-offs**: still the highest-risk decision here. It converts a silent pass into a
  hard stop for post-cutover phases. Mitigations: the off-record evidence marker remains
  the owner's escape hatch for a legitimately evidence-free round, and the change is one
  branch, so reversing it is one branch.
- **Ordering**: D7 lands *after* the exec skills invoke the helper. In the other order
  the first exec phase to run cannot close.

### D8 — The skill step carries its own gotchas

- **Decision**: the new step in both exec `SKILL.md` files states, in the gotchas
  position: that a refusal blocks phase closure; that hand-copying the reports is **not**
  the recovery; that the recovery is to fix the named cause and re-run, which reuses the
  same run directory (D5); and that the off-record evidence marker is owner-authorised
  only, never the step's own bypass.
- **Rationale**: D7 makes a refusal consequential, and a consequential step with no
  stated recovery invites the two obvious workarounds. This is the other half of the
  requirements round's finding that enforcement was being deferred — FR11 settled the
  mechanism, and this settles the wording that has to survive alongside it.
- **Also an edit, not an addition**: both skills already document the destination as
  `changeset-reviews/<phase>/<lens>.md` with no key segment, and that recorded `Report:`
  shape is *parsed*. Changing it is a contract edit in its own right, not a side effect
  of adding a step.

### D9 — Preserved reports must not become reviewer input

- **Decision**: name `security.review.exclude-paths.review` in the constraints, and add
  `plan-reviews/**` and `changeset-reviews/**` to the shipped
  `.cwf/templates/cwf-project.json.template`.
- **Rationale**: a re-round of an exec phase diffs from the *same* anchor, so round 1's
  preserved reports are committed content inside round 2's changeset — untrusted reviewer
  prose handed to reviewers as reviewed material. This repo's own `cwf-project.json`
  already declares both prefixes, but the template carries only the deprecated
  cap-class key, so a downstream project adopting this feature gets the feedback loop by
  default.

## System Design

### Component Overview
- **`review-report-preserve`** (new helper): the whole preserve operation — read marker,
  cross-check task, classify via the shared module, allocate the run directory, compose
  each header, copy each body, verify each length, stage, verify staging, report per-lens
  outcomes, exit non-zero on any refusal.
- **`CWF::SecurityReview`** (extended): gains `classify_text`, `context_state` and
  `run_attribution`, moved from the `security-review-classify` script (D6).
- **`CWF::Common`** (extended): `rev=` in the marker grammar (`run_marker_text`,
  `parse_run_marker`, `read_run_marker`), the `ttl => 'exempt'` read option (D2a), and the
  run-key composition with its charset rule. Existing `review_report_path`,
  `scratch_dir`, `path_contained` are consumed unchanged.
- **`CWF::ArtefactHelpers`** (extended): `begin_review_run` accepts and records `rev`.
- **`CWF::TaskState`** (narrowed): `_lens_corroborated` gains the vintage-scoped exec rule
  and covers `error` (D7).
- **`security-review-changeset`** (caller): passes the 40-hex anchor as `rev`.
- **`plan-mechanical-check`** (caller): passes the 40-hex revision as `rev`.
- **Both exec `SKILL.md` files**: the new step plus its gotchas, and the `Report:` path
  shape edit (D8).
- **`plan-review.md`**: §§ "Preserving the reports" and "Staging is part of this step"
  replaced by the invocation; the retired rules of D3/D5/D6 now live in code.
- **`glossary.md`**: § "run key" and § "preserved report" reference the helper's contract
  rather than restating it, and stop being plan-only.
- **`cwf-project.json.template`**: the two review-exclusion prefixes (D9).

### Data Flow
1. Run boundary: the caller resolves the identity of the reviewed bytes →
   `begin_review_run(family, task, phase, scratch, rev)` → sweep, compact ledger, write
   marker carrying `task`, `phase`, `run`, `rev`.
2. MAP: reviewers launch; `SubagentStart` ledgers each; `SubagentStop` captures each
   report into the scratch leaf.
3. Preserve: `read_run_marker(family, ttl => 'exempt')` → task (cross-checked), phase,
   run, epoch, rev → classify through `CWF::SecurityReview` → allocate `<rev12>-<epoch>`
   → per lens by state: compose header, copy body raw, verify length → `git add` → verify
   staged → per-lens lines on stdout, causes on stderr, non-zero on any refusal.
4. Record: the wf block's `Report:` pointer names the run-keyed path.
5. Closure: `_lens_corroborated` requires that pointer to resolve, for `findings` and
   `error`, for post-cutover records (D7).

## Interface Design

### `review-report-preserve`
```
review-report-preserve --family=changeset|plan --task-num=<n> --expect=<r1,r2,...>
                       [--now=<epoch>]     # tests only
                       --help | -h

stdout — the record only, one line per lens:
    <lens>: preserved <repo-relative-path>
    <lens>: nothing to preserve (<state>)
    <lens>: refused (<cause>)
  then: preserved <n> of <m> lenses into <run-key>

stderr — diagnostics, in the suite's existing dialect:
    [CWF] ERROR: review-report-preserve: <cause>: <detail>

exit 0  every lens either preserved or legitimately had nothing
exit 1  caller error (bad --family, --task-num, --expect, unreadable marker)
exit 3  at least one refusal; reports already written are kept and staged
```
**Exit polarity follows the suite, and 2 is deliberately skipped.**
`security-review-classify` documents `1` as a usage error, and
`security-review-changeset` uses `2` as the load-bearing cap-breach signal the exec
skills branch on — inside the same phase as this helper. Reusing `2` would give one code
two meanings in one phase; `3` is free. The mapping goes in the helper's header comment,
as both siblings do.

**Cause vocabulary** (closed, documented in the header so a caller can match a cause
without matching wording): `marker-unusable`, `task-mismatch`, `no-rev`,
`allocation-failed`, `allocation-capped`, `source-missing`, `source-unreadable`,
`destination-exists`, `write-failed`, `size-mismatch`, `not-staged`.

`--expect` is the launched roster, the same value the classify step is given: the lens
set is never discovered by listing the scratch directory, because a filename is not a
launch record.

### The marker grammar, extended
```
task=<n>
phase=<workflow step | plan type>
run=<epoch>-<pid>-<8 hex>
rev=<40 hex>            # new; optional for readers, written by both callers
```

### Destination
```
implementation-guide/<task-dir>/changeset-reviews/<phase>/<rev12>-<epoch>/<lens>.md
implementation-guide/<task-dir>/plan-reviews/<plan-type>/<rev12>-<epoch>/<lens>.md
```
Components are constructed or from a closed set — the resolved task directory, the fixed
lens set, the marker's validated phase, the derived key — and the result passes
`path_contained`. Nothing comes from stdout, a directory listing, or report content.

## Constraints
- Perl, core modules only; `use utf8;`; owner-only modes; the new helper and every edited
  recorded file refreshed in `.cwf/security/script-hashes.json` in the same commit —
  `cwf-manage validate` is allowlist-based, so an unregistered file is invisible to it.
- `plan-round-resolve`'s `$RUN_KEY_RE` must not change (D3 is designed to that, including
  its collision guard).
- `security.review.exclude-paths.review` must cover both reviews trees, in this repo and
  in the shipped template (D9).
- Preservation must complete before the next run boundary, which sweeps the capture
  output.
- Self-hosting: the plan-side conversion, D7 and D9 land in `f-`, after this task's own
  b–e reviews are complete.
- D7 lands after the skills invoke the helper, never before.
- `git` is invoked through `capture_git`, never an interpolated backtick.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [x] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [x] **Independence**: Can parts be worked on separately? If yes, consider decomposition

Three signals, unchanged from a- and b-. Round 1 of this review **added** two components
(the `CWF::SecurityReview` extraction in D6, the template default in D9) and one decision
(D2a), so the changeset is larger than the first draft implied — but none of it is a new
concern: D6 is the mechanism the first draft left blank, D2a is a disposition it left
unstated, D9 closes a feedback loop the feature itself creates. The recommendation stays
sequential steps in one task, with the ordering constraints as the isolation.

## Validation
- [ ] Design review completed
- [ ] Integration points verified against code: `read_run_marker` return shape and the new
      `ttl` option, `begin_review_run` signature, `atomic_write_text`'s replace semantics,
      `review_report_path`, `path_contained`, `scratch_dir`, `plan-round-resolve`'s
      `$RUN_KEY_RE` (including the collision candidate), `_lens_corroborated`'s two shapes
- [ ] `security-review-classify`'s output is byte-identical after the D6 extraction
- [ ] A missing `rev=` degrades to a named refusal, not a bare directory
- [ ] The collision candidate `<rev12>-<epoch+1>` matches `$RUN_KEY_RE`
- [ ] The flat exec `<lens>.md` files do not collide with the new directory level

## Plan Review — design

Plan revision reviewed: `986913e5a23c5670ee9f8633eebb751058c49baa`
Run key: `986913e5a23c`

### Improvements Review

**State**: findings

Summary: D4's header terminator is a new invariant with no code consumer that the hand-edited Author Response block defeats — keep the committed <!-- … --> shape and D5's arithmetic; D6's classification has no channel in the stated interface (have the helper spawn security-review-classify and re-emit its lines, collapsing two steps into one); FR6's over-cap docs-subset field is absent from the "one field table" and cannot ride the marker (begin_review_run runs before the cap is decided) — test for the run-swept docs .out instead; --task-num contradicts D1's marker-only claim and the plan side's "report not preserved" degrade branch is retired without being named.

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/plan-reviews/design/986913e5a23c/improvements.md`

### Misalignment Review

**State**: findings

Summary: the design drops two named reuse targets (the single spelling of the capture filename, and the existing containment gate) without a reason and leaves the source-path and containment steps unspecified; the classification is said to be reused but by no stated mechanism, so a second enumerator could commit a stale report the classifier deliberately refused; and the already-documented exec destination shape plus 102 existing files at it are outside both the edit inventory and the migration

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/plan-reviews/design/986913e5a23c/misalignment.md`

### Robustness Review

**State**: findings

Summary: the new helper is given no input carrying the per-lens verdict or the full-width anchor it must write, so an implementer will either re-implement classification or transcribe it through the model; the run-key now depends on a scratch marker whose two-hour lifetime was sized for an earlier moment than preservation, and deleting the closure carve-out both retroactively un-completes historical exec phases and still lets an untracked or error-state report close

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/plan-reviews/design/986913e5a23c/robustness.md`

### Security Review

**State**: findings

Summary: the design never says how a report's belonging-to-this-run is established before it is copied, so the default implementation commits a previous round's readable report as this round's evidence; the destination also derives its task component from an argument rather than the run, drops the containment check, uses a write that replaces rather than fails-if-exists, and its collision fallback name would be invisible to the existing key resolver

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/plan-reviews/design/986913e5a23c/security.md`

### Best-Practice Review

**State**: findings

Summary: the new helper's exit codes invert the sibling helper it runs after and reuse a code that already carries a different load-bearing meaning in the same phase; refusal causes go to stdout with no documented cause set; and the byte-length check can be satisfied by a short read

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/plan-reviews/design/986913e5a23c/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 274
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All nine decisions shipped as designed, with two amendments recorded in `d-` and one
correction found in implementation:

- **D5 (copy semantics: fail-if-exists)** was relaxed once, deliberately: an occupant
  whose bytes are **identical** is re-staged and reported preserved. Refusing it made a
  re-run after a checkpoint commit impossible, and the first attempt to fix that deleted
  good bytes. The invariant survives — no *different* bytes are lost.
- **D6 (classification is shared code)** landed as a larger lift than designed:
  `classify_text`, `run_attribution`, `ledger_state`, `%VALID` and the discovery loop all
  moved into `CWF::SecurityReview`, taking 271 lines out of `security-review-classify`.
- **D7 (vintage discriminator)** is the decision with the residual. The cutover is CwF's
  own task number and the gate fails **off** on a host below it. Mitigated by
  `workflow.closure.preserve-cutover-task`; the real fix is filed **High**.

D1's choice of one helper for both families was load-bearing: `@REVIEW_FAMILIES` and
`preserved_report_path()` exist because two consumers landed together.

## Lessons Learned

- **A design decision that names a number from the producing project's own history is a
  coupling, and it is invisible from inside that project.** D7 reads as a fact about the
  feature and is a fact about CwF. Two reviewers caught it; the design did not.
- **"Written once, never rewritten" and "a re-run works" are not both achievable if a
  repeat write counts as a write.** D5 was right about what must not happen and imprecise
  about what a write is, and the imprecision cost three drafts.
- **The right size for a lift is decided by the second consumer, not the first.** D6
  scoped the extraction to the discovery loop; the helper needed the classifier too, and
  the line count says that was extraction rather than duplication.
