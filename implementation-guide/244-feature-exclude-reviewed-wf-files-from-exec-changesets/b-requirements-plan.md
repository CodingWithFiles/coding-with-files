# Exclude reviewed wf step files from exec changesets - Requirements

**Task**: 244 (feature)

## Task Reference

- **Task ID**: internal-244
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/244-exclude-reviewed-wf-files-from-exec-changesets
- **Template Version**: 2.1

## Goal

Specify what an exec-phase changeset must and must not contain, and what must remain
true about review coverage once already-reviewed earlier-phase workflow prose stops being
supplied. The plan's goal is the reduction; this file's job is to state the conditions
under which the reduction is safe, so the design cannot buy the saving by quietly
dropping a check.

**Terminology.** "wf step file" throughout, per `.cwf/docs/glossary.md` § "wf". The
omittable set is this task's own a–j wf step files, enumerated by name — never "markdown
under the task-doc tree" (see FR5).

**Current behaviour being changed.** `security-review-changeset` today constructs the
changeset as "the full diff (anchor → working tree) over every changed file, plus every
untracked non-ignored file", with an explicit stated invariant: *"No path, directory, or
language filtering — the security review must see every line the task ships."* Every
earlier-phase wf step file is in the changeset because every one of them changed since
the baseline commit — they were authored during the task. That invariant is what this
task narrows, and FR5 below is the boundary of the narrowing.

**Two artefacts, not one.** The helper writes a second, differently-selected artefact:
on a cap breach it writes `…-<step>-docs.out` from a *pathspec* diff over the task-doc
base path (Task 223), so docs stay reviewable when code review is deferred. Requirements
below govern both, explicitly, because leaving it unstated is a defect either way — the
full prose would return on exactly the largest changesets, or a Task 223 invariant would
be narrowed with nothing authorising it.

## Functional Requirements

### Core Features

- **FR1 — Reviewed-state is decidable before any reviewer launches.** The changeset can be
  constructed such that already-reviewed earlier-phase content is absent and post-review
  change is present, decided entirely from repository state, before any agent is spawned.
  - **AC**: the construction is verifiable with no agent invoked — see NFR1 (zero reviewer
    tokens) and NFR4 (no wf step file's content may influence whether it is omitted), which
    own those two properties; this FR does not restate them.
  - **Note**: deliberately not a *per-file* state requirement. A per-file reviewed-state
    determination is one candidate mechanism, not the requirement; see
    `## Design Input Carried Forward`.

- **FR2 — Unchanged reviewed content is not supplied.** An earlier-phase wf step file whose
  content is unchanged since it was reviewed does not appear in the exec changeset, neither
  as a diff hunk nor as file content.
  - **AC**: on a task with no drift, the changeset contains the production diff and the
    current phase's own record, and no earlier-phase wf step content.
  - **AC**: the changeset's reported line count equals the current helper's count for the
    same state, minus the omitted files' lines, minus the pre-review portion of each
    drifted file. The omission is real, not a display change.
    *(Restated during design. The original wording — "minus exactly the lines of the
    omitted files" — assumed drifted files keep their anchor-wide hunks. `c-` D3 anchors
    drift at the review point instead, which shrinks those hunks too, so the original AC
    was unsatisfiable by the better design.)*
  - **AC**: the current phase's own record — never reviewed — is always present, including
    when it is large and when every earlier phase is omitted.

- **FR3 — Drift is always supplied.** An earlier-phase wf step file that changed after it
  was reviewed reaches the exec reviewers. There is no threshold, sampling, or size cap
  below which drift is dropped.
  - **AC**: amend an earlier-phase file after its review; that change appears in the next
    exec changeset.
  - **AC**: drift in a file the current phase did not touch is still caught — the trigger
    is "changed since review", not "changed by this phase".
  - **AC**: deletion and rename are drift. An earlier-phase file absent from the working
    tree is supplied as a change, never treated as "nothing to include".

- **FR4 — The review point is sound, and moving it is not a way to defeat FR3.** The state
  a file is compared against must be the state a review actually consumed. It may not be
  established, advanced or amended by the phase requesting the omission.
  - **AC**: the resolved review point is verified to be an ancestor of `HEAD` and to
    actually contain the file; failure of either falls through to FR8.
  - **AC**: a review point that moved forward with no corresponding review record is an
    FR8 ambiguity — the file is supplied.
  - **Rationale**: without this, FR3 is satisfied literally while the check it exists to
    provide is gone. An exec phase amends `c-design-plan.md`, advances the review point,
    and the drift disappears. This repo rewrites history routinely (squash onto the task
    branch, `git branch -f`, cherry-picks into checkpoints branches), so a review point
    that resolves cleanly is not thereby a correct one.

- **FR5 — Production coverage is untouched, and the omittable set is bounded.**
  - **AC**: the set of non-wf-step files in the changeset is byte-identical to what the
    current helper would select for the same task state.
  - **AC**: the omittable set is this task's own a–j wf step files, enumerated by name. A
    file that merely occupies a wf-shaped path is not a wf step file, and "markdown under
    `directory-structure.base-path`" is never sufficient — the Task 223 lesson is that a
    loose base-path classifier is a whole-tree bypass.
  - **AC**: only regular files are ever omitted. A symlink, dangling symlink, or other
    non-regular file at a wf-step path is supplied. The helper's existing retention of
    symlinks so they stay reviewable is a deliberate invariant and must not be reversed.
  - **AC**: the scope is the task under review. For a subtask, whether a parent's or a
    child's wf step files are in the omittable set is stated explicitly, either way.

- **FR6 — Cross-phase consistency is checked by a route that cannot be skipped.** Whether
  the current phase's record is consistent with the plan it implements is answered by a
  route that does not depend on a reviewer electing to read the earlier phases.
  - **AC**: the answer is produced for every exec MAP; an absent answer is distinguishable
    from a "consistent" answer — silence is never read as consistency.
  - **AC**: the check can fail. Seed an earlier-phase file with a statement the current
    phase's record contradicts; the exec review reports it. A route that emits
    "consistent" unconditionally does not satisfy this FR.
  - **Preference recorded**: a mechanism discharges this in preference to prompt wording.
    A constraint expressed as a required sentence in a reviewer's instructions makes the
    outcome depend on how carefully that sentence was worded; this is the same argument as
    `a-task-plan.md` Risk 2 one level up.
  - **Open — owner decision**: see `## Owner Decisions Required`, item 1. What "a route
    that cannot be skipped" means is not settled: a helper-computed mechanical answer, or
    a reviewer obligation firing on every run.

- **FR7 — The omission is declared, in-band and out-of-band.** Whatever is left out is
  reported at construction time, named, with the reason. A reduction only observable as an
  absence is not acceptable.
  - **AC**: the declaration appears **inside the changeset artefact the reviewer reads** —
    not only on stderr, which goes to the calling skill. Without this, a reviewer receives
    a changeset with content silently absent and no in-band notice.
  - **AC**: the helper's stderr summary states how many earlier-phase files were omitted,
    with paths under the existing `--verbose`.
  - **AC**: the disclosure reuses the idiom `alignment-resolve` already implements and
    documents (`.cwf/docs/skills/alignment-review.md`) — disposition counts in a header
    line, named withheld entries, reason codes from a stated fixed set. Both helpers feed
    the same exec MAP; a second vocabulary for "omitted, and here is why" is gratuitous
    divergence.
  - **AC**: every field of the declaration is helper-derived (paths, counts, refs). It
    never quotes prose from an omitted file — that would reintroduce the injection surface
    FR2 removes.
  - **AC**: the declaration covers the `-docs.out` artefact too, per FR8's scope statement.

- **FR8 — Ambiguity fails towards inclusion.** When reviewed-state cannot be established —
  no resolvable review point, unreadable history, an unexpected path shape, a review point
  failing FR4's soundness checks — the file is supplied as it is today.
  - **AC**: a task with no per-phase review point produces exactly the current changeset,
    and says why the reduction did not apply.
  - **AC**: no error path yields a *smaller* changeset than current behaviour.
  - **AC**: the requirements state which artefact(s) the reduction governs — the primary
    `.out`, the cap-breach `-docs.out`, or both — and the answer is not left to design.
    Both outcomes are defects if unchosen.

- **FR9 — The saving is measured, and the measurement can fail.**
  - **AC**: the baseline is captured **before** the helper change lands, not reconstructed
    afterwards.
  - **AC**: AC-level bar is stated numerically in advance, so the measurement is failable.
    A reporting obligation with no bar is satisfied by any number.
  - **AC**: figures separate cache-read from cache-write/uncached input tokens, and hold
    model and reasoning effort constant across the compared runs (or record them alongside).
    Cache read is ~0.1× and cache write up to ~2×, a spread that dwarfs the effect being
    measured; `/model` and `/effort` are part of the cache key, so runs at different
    settings are not comparable at all.
  - **AC**: the reported unit is stated — per-reviewer or per-MAP. The MAP total is the
    reviewer count times the per-reviewer figure, and the MAP total is the number the
    task's premise rests on.
  - **AC**: the comparison controls for changeset size (`a-task-plan.md` Risk 6).
  - **AC**: the **net** is reported, not the reviewer figure alone — including adjudication
    cost (`a-task-plan.md` Risk 4), and an explicit sizing of findings lost
    (`a-task-plan.md` Risk 3). If either is accepted unmeasured, that is recorded as a
    decision here; a stated mitigation dropped silently is the invisible weakening the
    Constraints forbid.
  - **Provenance, stated plainly**: line counts come from the helper. Per-reviewer token
    costs come from the harness transcript and are read manually — no CWF artefact records
    them. This is not "no new instrumentation" in the sense of a metrics pipeline, and the
    design must not grow one to satisfy this FR.

### User Stories

- **As a** task owner **I want** exec reviewers to spend their context on the change
  rather than on prose they have already reviewed **so that** review cost tracks the size
  of the change instead of the size of the task's paperwork.
- **As a** reviewer **I want** to be told when an earlier phase changed after it was
  reviewed **so that** an exec phase quietly amending the plan it implements is caught
  rather than absorbed.
- **As a** future maintainer **I want** the omission and its reason stated in the record
  **so that** I can tell a narrowed review from a clean one when reading back.

## Non-Functional Requirements

### Performance (NFR1)

- The reviewed-state determination costs **zero reviewer tokens** — decided before any
  agent launches. This is the requirement the whole task rests on: a determination made
  inside a reviewer has already paid the cost it was meant to avoid (`a-task-plan.md`
  Risk 1).
- Construction cost stays bounded by the number of earlier-phase wf step files (single
  digits), not by their size.
- Added wall-clock at construction is not perceptible against the existing diff work.

### Usability (NFR2)

- A reviewer needs no special reasoning about what is missing: any omission is declared
  in-band (FR7), not inferred.
- The existing invocation is unchanged — `--wf-step=<step>` keeps working with no new
  mandatory argument.
- Diagnostics follow the helper's existing convention: one summary line on stderr, paths
  under `--verbose`.

### Maintainability (NFR3)

- Changeset construction stays **single-source**. `security-review-changeset` is documented
  as "single source of truth for changeset construction"; a second selection path alongside
  it is the parallel-implementation smell named in `.cwf/docs/dead-code-audit.md`. Note the
  `-docs.out` pathspec selection already exists as a second path — FR8's scope AC settles
  its relationship to the reduction rather than adding a third.
- The narrowing is statable in one sentence. If it needs a table of special cases per phase
  letter, the rule is wrong.
- Tests fail on both regressions: unchanged reviewed content reappearing, and drifted
  content ceasing to be supplied.
- Both copies of the invariant this change contradicts are updated in the same change: the
  helper header, and `.cwf/docs/skills/security-review.md:35` ("There is no path,
  directory, or language filtering: the security review must see every line…").
  `docs/conventions/design-alignment.md` is the checklist for finding any others.

### Security (NFR4)

- **The security lens keeps full sight of shipped code.** FR5 is a security requirement as
  much as a functional one.
- **Omission is not attacker-steerable.** Nothing read out of a wf step file may influence
  whether that file is omitted; the decision comes from repository state only. A file that
  could exclude itself by asserting it was reviewed is a redaction primitive. FR4 extends
  this to the review point itself.
- **No path *or ref* reaching git is derived from unvalidated file content.** The mechanism
  will derive a ref from file content (the baseline field, or a marker). The incumbent
  already handles this class — `git rev-parse --verify --quiet <sha>^{commit}` for the
  recorded baseline, `git check-ref-format --branch` for the trunk name. Reuse those
  validators; do not re-invent them, and never interpolate unvalidated content into a git
  argument list.
- **Prose is an injection surface**, so supplying less of it does not widen the surface —
  but the drift path must not become a new one: content newly reaching a reviewer is data,
  never instruction, on the same footing as the rest of the changeset. FR7's declaration is
  helper-derived text for the same reason.
- Path handling follows existing conventions (`git … -z`, validated shapes).

### Reliability (NFR5)

- Fail-open on every degradation (FR8): unresolvable *or unsound* state produces today's
  changeset, never a smaller one.
- Tasks predating whatever review point the design settles on continue to work, degrading
  to current behaviour with a stated reason.
- The drift signal has no silent-loss path. If drift cannot be computed, the file is
  supplied whole.
- Exit-code semantics are preserved: the existing `0` / `1` / `2` (cap breach) contract
  keeps its meaning. The cap already discounts task-doc markdown, so omitting prose must
  not change the production count at all — the reduction must not turn a cap breach into a
  pass.

## Constraints

- **Technical**: Perl, core modules only; `use utf8;`; git is the only source of historical
  state. The helper's existing anchor resolution (baseline commit, merge-base fallback) is
  the incumbent mechanism and a dependency of whatever review point is chosen.
- **Hash and permission gates**: `security-review-changeset` and all five
  `.claude/agents/cwf-*-reviewer-changeset.md` files are recorded in
  `.cwf/security/script-hashes.json`. Per `.cwf/docs/conventions/hash-updates.md`, hash
  entries are refreshed in the same commit as the edit, permission drift is clamped on
  sight, and violations are surfaced, never smoothed.
- **Integration**: five changeset reviewer agent definitions plus their instruction docs
  under `.cwf/docs/skills/`; the two exec skills that call the helper; the capture hook and
  `security-review-classify` roster reconcile.
- **Session caching**: agent-definition and skill edits do not take effect in the authoring
  session, so live end-to-end verification requires a fresh session (`a-task-plan.md`
  Risk 5). In-session verification must be possible against the helper alone.
- **Scope**: levers 3 and 4 of the folded backlog item are not build work here. Lever 3
  re-seeds as its own backlog entry at rollout. Lever 4 is carried into the maintenance
  phase as a standing measurement per `a-task-plan.md` `### Lever 4 → Maintenance` — an
  acceptance obligation of the task as a whole, discharged at maintenance, not a
  requirement this system can satisfy.
- **Visibility**: any weakening of a review gate must be visible in a diff.

## Decomposition Check

- [ ] **Time**: >1 week? No — requirements do not expand the 1–2 day estimate.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? Borderline, unchanged from planning. Selection
      (FR1–FR5, FR8), the consistency obligation (FR6) and measurement (FR9) are three
      faces of one decision — what counts as "already reviewed".
- [ ] **Risk**: high-risk isolable components? No.
- [ ] **Independence**: separable parts? No — FR6 is only needed because FR2 removes the
      content that used to discharge it; it cannot be built first or separately.

**Outcome**: 0 signals firmly triggered (1 borderline, unchanged). No decomposition.

## Acceptance Criteria

Each FR carries its own ACs above; this section is the checklist, not a second authored
copy of them.

- [ ] **AC1 — FR2**: unchanged reviewed content absent; line count falls by exactly the
      omitted lines.
- [ ] **AC2 — FR3**: drift, including deletion and rename, always supplied.
- [ ] **AC3 — FR4**: review point verified sound; an unsound one falls through to FR8.
- [ ] **AC4 — FR5**: non-wf-step selection byte-identical; omittable set bounded by name;
      non-regular files never omitted.
- [ ] **AC5 — FR6**: cross-phase consistency answered by a non-skippable route, and the
      answer can fail on a seeded contradiction.
- [ ] **AC6 — FR7**: omission declared in-band and on stderr, in the `alignment-resolve`
      idiom, helper-derived fields only.
- [ ] **AC7 — FR8**: degraded paths reproduce current behaviour and say why; artefact scope
      stated.
- [ ] **AC8 — FR9**: baseline captured first, bar stated in advance, cache/model/effort
      controlled, unit named, net reported.

## Owner Decisions Required

Two questions the review surfaced that are goal-adjacent — not mine to close.

1. **What does FR6's "cannot be skipped" mean in practice?** Today no exec reviewer is
   *obliged* to reconcile the phase record against the plan; the prose is merely present,
   and `a-task-plan.md` Risk 2 is exactly the observation that a discretionary read is not
   performed. So FR6 does not preserve a check the current changeset reliably buys — it
   creates one, and then pays for it on every task, in the no-drift case FR2 exists to make
   cheap. Two readings:
   - **(a) A non-skippable route exists** — the FR7 construction-time report *is* a
     mechanical cross-phase reconciliation, with an auditable artefact and zero reviewer
     tokens. The semantic reviewer check then fires only when drift is reported.
   - **(b) Each exec reviewer emits an extra answer on every run** — reviewer tokens,
     always.

   The two are not equivalent in what they catch: the helper's answer is byte-level ("did
   the plan change after review"), a reviewer's is semantic ("does the implementation match
   the plan"), and Risk 3 names exactly the findings that only surface once the
   implementation exists. Both readings satisfy `a-task-plan.md`'s success criterion
   ("whether or not any reviewer chooses to look"). The owner's own words were
   drift-conditional — *"if there is an issue then we make sure we get to the bottom of
   it"* — which points at (a), but (a) trades away a finding class that only the semantic
   check reaches.

2. **Should lever 2 (per-lens payload) be deferred until FR9's post-lever-1 figures
   exist?** `a-task-plan.md` puts it in scope. But after FR2 removes earlier-phase prose,
   what remains is the production diff plus the current phase's record — the residue the
   folded item measured at ~13%. Splitting that residue five ways yields five payload
   artefacts, five ways for the cap and the `-docs.out` contract to diverge, and pressure
   on NFR3's single-source rule. FR9's measurement is the natural gate: it shows what is
   left to save before the split is designed. This is a sequencing proposal, not a proposal
   to drop a named deliverable.

## Design Input Carried Forward

Not requirements — a mechanism the review surfaced, recorded so design does not re-derive
it, and so FR1 staying outcome-shaped does not lose it.

The helper already computes a doc-scoped diff over the task-doc pathspec and excludes that
same pathspec from the production count (`doc_pathspec()`). Diffing production files from
the existing anchor and task-doc markdown from a *later* anchor would make unchanged
earlier-phase prose fall out, drift appear, and the current phase's record appear — one
extra `git diff`, no per-file state, no marker. The trade-off to weigh: a second anchor is
coarser than per-file state and cannot express "this file drifted but that one did not",
which is precisely what FR7's per-file declaration wants — so a per-file `git diff
--name-only` pass may be needed for diagnostics regardless. That is a cheap read either
way, and it should not drive the *selection* mechanism.

## Open Decisions

Design-phase questions. Two that were open at planning are closed here.

- **Which ref answers "the state in which this file was reviewed"?** Open, but narrowed:
  the **checkpoint commit is the default** and a new marker requires justification. The
  checkpoint commit is a defined CWF term (`.cwf/docs/glossary.md`), produced by
  `cwf-checkpoint-commit` with a deterministic message shape staging only that phase's wf
  step file, and already consumed by `checkpoints-branch-manager`. A "recorded review
  marker" would be new state where existing repository state already answers the question.
  FR1 additionally rules out a marker written *inside* the reviewed file; FR4 constrains
  who may move whatever is chosen.
- **On drift, whole file or post-review diff only?** Open.
- **Which lenses get the reduced payload** — is misalignment special-cased as the
  cross-document lens? Open, and gated on `## Owner Decisions Required` item 2.
- **How is FR6 discharged?** Open, and gated on `## Owner Decisions Required` item 1.
  FR6 records a preference for mechanism over prompt wording.
- **Does a discretionary pull affordance survive?** Open. FR6 forbids it being *the*
  mechanism; it does not forbid it as an addition.
- **~~Does the reduction apply to the plan MAP?~~ CLOSED — exec-only.** Plan reviewers
  receive a single plan file, not a changeset, so the incumbent cost driver does not exist
  there and the helper is exec-only in its inputs.
- **~~Unconditional, or configurable per project?~~ CLOSED — unconditional.** No consumer
  need is stated, NFR3 requires a one-sentence rule, and a toggle adds config surface, a
  second code path, and a fail-open interaction with FR8 needing its own test. If a
  consumer later needs it, `security.review.*` in `cwf-project.json` is the established
  home, with the existing degrade-to-default-on-malformed semantics — not a new namespace.

## Status

**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All functional requirements met. FR8 (fail toward inclusion) held throughout: nine reason
codes shipped, exactly one of which omits. NFR3 ("no existing test modified") FAILED and
is recorded as a failure in `g-`, not footnoted into a pass — `TC-D2`'s exact-stdout
assertion was changed deliberately because `reduction: absent` is the correct report for
its fixture. NFR1's cost figure needed correcting: `2 + |drift|` git processes, not two.

Both Owner Decisions left open here were implemented under their stated assumptions and
remain one-line reversals: FR6's consistency check fires on drift rather than every run,
and lever 2 (per-lens payload) stayed deferred.

## Lessons Learned

FR8 turned out to be the requirement that did the most work. Every one of the eleven
review findings resolved to "does this case supply or omit?", and because the default was
fixed in advance none of them needed a judgement call — an ambiguity supplies the file
and costs tokens, which is always cheaper than a review not happening.

Recording the two undecided questions as explicit Owner Decisions, rather than resolving
them silently, is what let the deferral survive to retrospective as a live choice instead
of an undocumented omission.
