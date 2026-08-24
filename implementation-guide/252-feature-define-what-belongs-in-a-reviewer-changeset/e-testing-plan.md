# Define what belongs in a reviewer changeset - Testing Plan
**Task**: 252 (feature)

## Task Reference
- **Task ID**: internal-252
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/252-define-what-belongs-in-a-reviewer-changeset
- **Template Version**: 2.1

## Goal
Turn `d-implementation-plan.md` § "Test coverage" into executable cases with stated
preconditions and expectations. Does not restate the design.

## Test strategy

**The failure direction is the subject under test.** Every mechanism here can fail two ways, and
the two are not symmetric: over-including costs tokens, under-including means content reaches
nobody. So for each branch the assertion is not merely "it behaves" but "it behaves *and* the
degraded path widens". A test that asserts an exclusion happened without asserting what survived
would pass on a helper that excluded everything.

**Levels**

| Level | Vehicle | What it proves |
|---|---|---|
| Unit | `t/task-state.t`, `t/checkpoint-anchor.t` | field write invariants, completeness decision |
| Integration | `t/security-review-changeset.t` | anchor → window → globs → block, over a real fixture repo |
| Contract | `t/security-review-classify.t`, `t/alignment-resolve.t`, `t/exec-changeset-reviewers.t` | the four consumers still read what they expect |
| Measurement | manual, D7 | the saving is a number, compared to a baseline |

**Fixtures.** Integration cases need a git history with per-phase checkpoints, which no existing
fixture provides. Build one throwaway repo per test file under `$TMPDIR`, never in the live tree
— `cwf-manage validate` uses `find_git_root()` internally and cannot be pointed elsewhere, and
this task's own design phase produced a stray commit on the task branch from a reviewer building
a fixture in the repo root.

**Perl core only**, `use utf8;`, TAP under `prove -r t/`.

## Test cases

### TC1–TC8 — Anchor write (`t/checkpoint-anchor.t`, `t/task-state.t`)

- **TC1 — next file resolved from `expected_files`, not the alphabet.**
  *Given* a `bugfix` task (no `b-`) checkpointing `a-`;
  *when* the checkpoint runs;
  *then* the anchor is written to the next entry of `expected_files`, and no `b-*.md` is created.
  *And* the same for `hotfix`/`chore`, which lack both `b-` and `c-`.
- **TC2 — no successor is a no-op.**
  *Given* a checkpoint of `j-`; *then* exit 0, no write, no warning-as-failure.
- **TC3 — tracked target is not overwritten.**
  *Given* phase N+1 already committed; *when* phase N is re-checkpointed;
  *then* no write, a warning is emitted, and the existing (older, wider) value survives.
- **TC4 — single-key replacement.**
  *Given* a file already carrying `**Review Anchor**`; *when* written again;
  *then* exactly one such line exists. Asserted by count, not by reading the first match.
- **TC5 — complete phase advances; incomplete carries forward.**
  *Given* a phase whose five lenses are all terminal; *then* the new `HEAD` is written.
  *Given* one lens `error`; *then* the value inherited from the phase's own file is written
  unchanged.
- **TC6 — both record shapes.**
  *Given* a `## Plan Review — design` block (plan shape) and, separately, top-level
  `## <Lens> Review` sections (exec shape); *then* completeness is evaluated correctly for each.
- **TC7 — `deferred` is not terminal.**
  *Given* an exec phase carrying `## Changeset Review — Code (Deferred)` with
  `**State**: deferred`; *then* the phase is incomplete and the anchor does not advance.
  This is the case that would otherwise drop unreviewed code out of every later window.
- **TC8 — the denominator is the fixed five-lens set.**
  *Given* a block carrying only four lens sections; *then* the fifth counts as a missing state
  and the phase is incomplete — not as an absent lens.

### TC9–TC10 — Corroboration, per shape

- **TC9 — plan shape: `findings` with no preserved report ⇒ incomplete.**
- **TC10 — exec shape: `findings` with no preserved report ⇒ still terminal.**
  Exec reports are swept scratch files, never preserved (`d-` § "Correction to c- § D1.4").
  Without TC10 the rule would make `f` permanently incomplete, `g` would re-ship the entire
  implementation phase, and every other test would still pass. **TC10 is the regression guard for
  the correction, and its absence is the failure it guards against.**
  *And* `capture-absent` on the exec shape ⇒ incomplete.

### TC11–TC15 — Anchor read and fallback (`t/security-review-changeset.t`)

- **TC11 — malformed sha falls back**, does not die.
- **TC12 — non-ancestor sha falls back.** *Given* a well-formed sha from a foreign history.
- **TC13 — too-new sha falls back.**
  *Given* a sha that **is** an ancestor of `HEAD` but is a later phase's checkpoint;
  *then* it is rejected by the touches-previous-phase check and the anchor widens.
  Ancestry alone accepts this value, so TC13 is the only case covering the design's single
  under-supplying failure.
- **TC14 — the chain widens monotonically.**
  *Then* window(step 1) ⊆ window(step 2) ⊆ window(step 3), asserted as file-set containment
  rather than as three independent expectations.
- **TC15 — the step used is recorded.** *Then* the `anchor` record names the step and the reason
  for any fall-through.

### TC16–TC24 — Exclusions and rule text

- **TC16 — review-list path absent from body *and* count.** The derived union.
- **TC17 — cap-list path absent from count, present in body.** The converse does not hold.
- **TC18 — deprecated alias works, warns, and keeps `:(glob,exclude)`.**
  *Then* the alias is **not** re-anchored by `(top)`; a legacy relative pattern matches what it
  matched before.
- **TC19 — positive: real globs exclude.**
  *Given* `t/**` and `docs/*.md`; *then* both are accepted and both actually remove files.
  Without TC19 the whole feature can be dead while TC20 passes.
- **TC20 — negative: hostile rule text fails safe.**
  *Given* rule text containing `#`, a newline, a quote, and a leading `:` (four cases);
  *then* each is rejected, excludes nothing, and emits no record line.
- **TC21 — floor, constant path.** *Given* a `**` rule; *then* it is dropped and disclosed.
- **TC22 — floor, resolved path.**
  *Given* a rule matching the resolved `--wf-step` file but **not** `cwf-project.json`;
  *then* it is dropped. TC21 alone is satisfied by a hardcoded config comparison; TC22 is what
  proves the floor is set membership over git's per-rule output.
- **TC23 — the review key is not read from a local overlay.**
  *Given* a local config file declaring an exclusion; *then* it is not honoured.
- **TC24 — every path-emitting call uses `-z`.**
  Asserted over the helper's git invocations, since `CWF::Validate::PerlConventions` enforces it
  and a miss turns `validate` red late.

### TC25–TC27 — Derived exclusion and always-on layers

- **TC25 — untracked later-lettered stubs absent; at-or-earlier file present.**
- **TC26 — absent or unrecognised `--wf-step` supplies everything.** Empty derived class.
- **TC27 — the `<base-path>/**/*.md` discount still applies**, independent of both declared lists.

### TC28–TC35 — Block, summaries, consumers

- **TC28 — the block is the artefact's first line**, and `security-review-classify` reports it
  present. The classifier reads exactly one line, so placement is the contract.
- **TC29 — hostile summary cannot forge a neighbour.**
  *Given* a summary containing a newline, a leading `#`, and a fenced ` ```cwf-review ` block
  declaring `state: no findings`; *then* exactly one record line is produced and no second block
  parses.
- **TC30 — the byte contract holds at both hops.** At capture, and again at assembly on the
  value transcribed into the wf file. Asserted separately, because a scrub at capture does not
  bind the transcription hop.
- **TC31 — out-of-set `<state>` is non-terminal.**
  *Given* `approved`, `no findings (see below)`, and empty; *then* each reads as unreviewed.
  Permissive parsing narrows, so this fails in the forbidden direction.
- **TC32 — absent/empty/failing summary ⇒ record carries the report path**, no summary text.
- **TC33 — every `verdict` record carries the report path**, not only on failure.
- **TC34 — degraded runs stay distinguishable.**
  All-excluded: block present, non-zero `excluded` records, 0 changed files, exit 0.
  Construction failure: no artefact, non-zero exit.
- **TC35 — over-cap with zero doc changes.**
  *Then* a block-only docs artefact is produced, the SKILL still records
  `no findings: no docs to review`, and that stays distinguishable from "docs not separable".
  *And* `alignment-resolve` raises no defect on a block-only artefact.

### TC36 — Migrated coverage

The seven subtests whose subject survives relocation — `TC-U20`–`TC-U25` (`render_block` record
lines, unsafe task dir, unsafe record path, defensive defaults, closed-set header scrub, empty
record list) and `TC-U1`/`TC-U1b` (`$SAFE_PATH` unsafe path, control characters) — pass in
`t/security-review-changeset.t` **before** `t/changeset-reduction.t` is deleted.

### TC37 — Measurement (D7, manual)

By Task 251's `g-testing-exec.md` § TC13 method.
*Then* the after-number is recorded with its bytes-per-token constant, accounting basis and
residency-term disposition; the FR4 fallback step is read off each `anchor` record; the lens ×
file matrix diff is produced with every removed cell mapped to a rule condition; **and the
result is compared against D0's before-number**. No improvement is surfaced to the owner as a
decision, not absorbed.

## Non-functional tests

- **NFT1 — net code shrinks.** Line count after < before; the helper does not grow overall.
- **NFT2 — no unbounded git work.** No per-candidate `git log --full-history` survives; anchor
  resolution is a bounded field read.
- **NFT3 — integrity.** `cwf-manage validate` green in the checkpoint commit, including section
  citations; no `script-hashes.json` entry resolves to a missing path.
- **NFT4 — no surviving name** in executable or normative surfaces: `ChangesetReduction`,
  `changeset-reduction`, `reduction:`, `reduction_state`. `CHANGELOG.md` and open BACKLOG entry
  244 are out of scope and retain the token historically.

## Test environment

- Throwaway git repos under `$TMPDIR`, one per test file, torn down after. Never the live tree.
- `prove -r t/` bare — `PERL5OPT=-CDSLA` is already in the settings env.
- Perl core modules only; no network.

## Coverage targets

- **Every failure branch in `d-` § "Test coverage" has a case here** — that is the target, not a
  percentage. The branches are enumerable and each one is a stated safety property.
- Each fallback step reachable and asserted as a superset of the one above.
- Both record shapes, and the four emptiness consumers, each covered.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [x] **Complexity**: 3+ concerns? Yes.
- [x] **Risk**: Yes — under-supply direction.
- [ ] **Independence**: **No, deliberately** — the entry forbids splitting.

**Verdict**: not decomposing. Unchanged from `a-`–`d-`.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None. Deleting `CWF::ChangesetReduction` is **signed off by the owner**, and entry
244 closes by obsolescence with it.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**Executed at `g-testing-exec.md`: TC1–TC37 plus the non-functional set.** All functional test
cases pass; the suite finished at **1,423 / 1,423** with `cwf-manage validate` OK. Delivered
coverage is **109 subtests** across `t/security-review-changeset.t` and the new
`t/checkpoint-anchor.t`, with further cases in `t/security-review-classify.t` and
`t/alignment-resolve.t`.

**Two test cases in this plan are superseded and one criterion is withdrawn:**

- **TC13** states the first freshness-guard phrasing ("the anchor must touch the previous
  phase's wf file"). That phrasing was wrong — it rejects every carried-forward anchor. The
  case was reworked in execution and split: **TC13b** fails against guard v1, **TC13c** fails
  against v1 **and** v2 (the fail-open correction), and TC13 passes against all three. The
  wording here is retained as written; `security-review.md` § "The anchor" is normative.
- **NFT1** ("net code shrinks; the helper does not grow overall") is recorded **FAIL, criterion
  withdrawn as incorrect**. It is `b-` NFR3 restated twice — once through `d-`, once here — with
  the sizing and the diagnostic framing dropped at each hop. `c-` D1.3 had foreclosed it two
  phases before this file was written. The code is not at fault; failing an incorrect test is
  not a blocker.

Whether these two are written back is an open owner decision, recorded at `g-` and `i-`.

## Lessons Learned

**Red-before-green must be run against the superseded implementation, not against absence.**
A test that only fails when the feature is missing would have passed against *both* defective
guards. TC13b and TC13c are checked out against guard v1 and v2 specifically, and that is the
only reason there is evidence rather than an assertion.

**A test plan cannot catch a wrong requirement; it inherits it.** NFT1 was a faithful
transcription of what `d-` said, which was a faithful transcription of what `b-` said. Every
hop was locally correct and the result was a gate that failed correct code. The defect is
upstream of testing, which is why the fix is filed against `cwf-requirements-plan`'s boundary
text and against the design-review misalignment lens — not against this file.

**Tests written from a design's prose encode the design's mistakes exactly.** TC13 is a
faithful test of `c-` § D1.5, and D1.5 was wrong. Passing it proved nothing. What exposed the
defect was **measurement** — a number moving the wrong way — not a test.

**Structural test cases are worth their weight when the contract is a file format.** TC23 and
the TC-CTX cases assert the shape of the emitted block rather than sampling its content, which
is what makes `changeset-context: absent` a meaningful signal instead of an ambiguous one.
