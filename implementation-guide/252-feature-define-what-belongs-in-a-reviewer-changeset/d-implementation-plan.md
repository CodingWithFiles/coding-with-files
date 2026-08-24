# Define what belongs in a reviewer changeset - Implementation Plan
**Task**: 252 (feature)

## Task Reference
- **Task ID**: internal-252
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/252-define-what-belongs-in-a-reviewer-changeset
- **Template Version**: 2.1

## Goal
Sequence the work `c-design-plan.md` specifies. Files, order, and what proves each step. Does
not restate the design's reasoning.

## Correction to `c-design-plan.md` § D1.4

**The disk-corroboration rule is plan-shape only.** D1.4 requires that a lens count terminal only
if its preserved report exists. That is right for `b`/`c`/`d` and **impossible** for `f`/`g`:
preservation to `plan-reviews/<type>/<run-key>/<lens>.md` is defined by `plan-review.md:138,530`
and is a plan-phase mechanism; `security-review.md` does not mention preservation at all (grep:
zero occurrences), and an exec record's `Report:` pointer is a scratch `.out`
(`cwf-implementation-exec/SKILL.md:109,116`) that is swept.

Applied uniformly, phase `f` could never complete, the anchor would never advance past it, and
`g`'s window would re-ship the whole implementation phase — the largest diff in the task and the
one D7 measures. It fails safe, so every test passes while the feature does nothing precisely
where it was justified.

For the exec shape the closed token set already carries the signal: D1.4 makes `capture-absent`
and `<token>: report not preserved (…)` non-terminal, which is the failure a `stat` would have
caught. The residue it does not catch — a mis-transcribed `Report:` path — is accepted for the
exec shape and stated here rather than left to discovery.

Recorded here rather than by editing `c-`: the design is checkpointed, and a phase correction
belongs in the phase that found it.

## Order of work

**doc → tests → code**, and the order is load-bearing rather than tidy: the rule is the
deliverable the backlog entry names first, and a rule written after the code it describes
documents the implementation instead of governing it.

### The section-citation constraint runs the opposite way to the obvious reading

`CWF::Validate::SectionRefs::_scoped_files` (`:173-179`) enumerates exactly `.cwf/*.md`,
`.cwf/*.md.template`, `.claude/agents/cwf-*.md`, `.claude/rules/cwf-*.md`,
`.claude/skills/cwf-*/*.md`, `.claude/skills/cwf-*.md`.

- **`docs/conventions/cross-doc-references.md` is out of scope.** Its `:20` citation of glossary
  § "changeset reduction" cannot turn `validate` red, so it may move at any point.
- **The citers that *are* in scope point into `security-review.md`**, which M1 edits:
  `.cwf/docs/glossary.md:261` cites its § "Changeset reduction", and `security-review.md:40` and
  `:346` cite it intra-file.

So retiring that heading in M1 breaks three in-scope citations, and deferring the glossary would
leave `validate` red from M1 until it landed. **The glossary and intra-file citers move *with*
M1**, not later.

### Commit granularity

**One checkpoint commit for the whole phase**, per the CwF norm — `cwf-checkpoint-commit` commits
once per phase and runs `validate` itself (`:70-73`). Consequences, stated because leaving them
implicit is how a mid-sequence red `validate` gets rationalised away:

- Digests are refreshed **as each registered file is edited**, per
  `.cwf/docs/conventions/hash-updates.md` ("same task **and commit** as the edit itself"). There
  is no trailing recompute sweep — that shape is what the convention names as smoothing.
- M9 is therefore a **gate**, not a step that does digest work.
- The `validate` runs inside M1–M7 are smoke checks against a tree that is not yet committed;
  the binding green is M9's.

## Files to modify

### Documentation (M1)

| File | Change | Registered |
|---|---|---|
| `.cwf/docs/skills/security-review.md` | § "Changeset coverage": the rule, three axes, per-lens answer, doc-over-POD precedence, **and the D4.3 committed-config invariant**. Retire § "Changeset reduction" (`:47`) and § "The disclosure block" (`:80`). Correct `:39-41`, and the intra-file citers at `:40` and `:346`. Re-key the over-cap docs branch at `:144-148` (see M4) | yes, `0444` |
| `.cwf/docs/glossary.md` | **moves with M1, not M6**: retire § "changeset reduction", § "review point", § "disclosure block" (`:274` — its text describes a "reduced changeset" and `reduction: absent`, both false after D2); fix the inbound links at `:219` and `:226`; repoint `:261`; add § "changeset context" | yes |
| `.cwf/docs/skills/cwf-agent-shared-rules.md` | `:111` `summary:` optional → mandatory, plus the three-layer contract (D3) with one worked positive and negative example | yes |
| `.cwf/docs/skills/plan-review.md` | record `Summary:` per lens in the block written by step 3 | yes |
| `docs/conventions/cross-doc-references.md:20` | repoint the worked example — unscanned, so unordered | no |

**Not** the ten `.claude/agents/cwf-*reviewer*.md`: all ten already link § "Report contract" and
none mentions `summary` (verified by grep, 10/10 and 0/10).

### Tests (M2) — written before the code they exercise

| File | Covers |
|---|---|
| `t/checkpoint-anchor.t` *(new)* | D1.1 write preconditions; D1.3 completeness-and-carry-forward; D1.4 both record shapes |
| `t/task-state.t` | the new field writer's single-key-replacement invariant (M3) |
| `t/security-review-changeset.t` | anchor read + D1.5 validation + D1.6 fallbacks; glob lists; floor; `$SAFE_RULE`; `$SAFE_PATH` negatives and `render_block` neutralisation, **migrated** from `t/changeset-reduction.t`; block emission in both artefacts |
| `t/security-review-classify.t` | new first-line header token; `summary:`-absent disposition; out-of-set state |
| `t/alignment-resolve.t` | block-only artefact is not a defect |
| `t/exec-changeset-reviewers.t` | the relocated empty-changeset signal (`:238-239`) and the over-cap deferred-docs contract (`:313-317`) |
| `t/changeset-reduction.t` | **deleted — after migration**, see M2 below |

### Code (M3–M6)

| File | Change |
|---|---|
| `.cwf/lib/CWF/TaskState.pm` | **new exported field writer** — `status_set` is status-specific (`:234-254`: validates against `status-values`, hard-codes the `**Status**:` line, dies otherwise). State whether `status_set` is rebased onto the general writer or left as a second path |
| `.cwf/scripts/command-helpers/cwf-checkpoint-commit` | completeness evaluation (D1.4, as corrected above) + `**Review Anchor**` write |
| `.cwf/scripts/command-helpers/security-review-changeset` | anchor resolution and validation; two glob lists; `$SAFE_RULE`; floor; disclosure; **assembly-time re-application of the D3 byte contract and closed-token `<state>` validation**; absorbs `$SAFE_PATH`/`render_block`; block emission in the primary **and docs** artefacts |
| `.cwf/lib/CWF/ChangesetReduction.pm` | **deleted**, with its `script-hashes.json` entry |
| `.cwf/scripts/command-helpers/security-review-classify` | first-line token; summary disposition; the `reduction:` output key (M6) |
| `.cwf/scripts/command-helpers/alignment-resolve` | block-only artefact is not a defect |
| `.claude/skills/cwf-implementation-exec/SKILL.md` | empty-changeset signal moves from line count to the confirmation line; docs-artefact `D == 0` branch re-keyed |
| `.claude/skills/cwf-testing-exec/SKILL.md` | same |
| `.cwf/security/script-hashes.json` | remove the `CWF::ChangesetReduction` entry (M5); digests as edited |

## Implementation steps

- [ ] **M1 — Write the rule**, with the glossary and both intra-file citers, per § "Order of
      work". `security-review.md` is `0444`: chmod writable, edit, chmod back to the **recorded**
      mode (not a bumped `0700`), refresh its digest.
- [ ] **M2 — Write the tests.** Red against current code. **Migrate before deleting**:
      `t/changeset-reduction.t` holds seven subtests whose subject survives relocation —
      `TC-U20`–`TC-U25` (`render_block` record lines, unsafe task dir, unsafe record path,
      defensive defaults, closed-set header scrub, empty record list) and `TC-U1`/`TC-U1b`
      (`$SAFE_PATH` unsafe path and control characters). Those move to
      `t/security-review-changeset.t`. The ladder cases `TC-U2`–`TC-U19` die with the ladder and
      are named here as **deliberately dropped**.
- [ ] **M3 — Field writer and anchor write side.** Add the `CWF::TaskState` writer with its
      single-key-replacement invariant. Then `cwf-checkpoint-commit`: resolve the next
      `expected_files` entry (`== 1` guard), evaluate completeness per D1.4-as-corrected, write or
      carry forward `**Review Anchor**`, honouring the four write preconditions.
- [ ] **M4 — Anchor read side, exclusions, blocks.** Read one field via
      `CWF::MarkdownParser::extract_field`; validate (format, ancestry, touches-previous-phase);
      fall back with the step recorded. Build both glob lists, `(top)` on the new keys only, read
      **through `read_config` only** — carry the D4.3 committed-config invariant as a comment at
      the read site. Add `$SAFE_RULE`. Per-rule enumeration for disclosure and floor, **`-z` on
      every path-emitting call**, NUL-split. Re-apply the D3 byte contract to each transcribed
      `Summary:` and validate each `<state>` against the closed token set. Emit the block first in
      **both** the primary and the docs artefact, and re-key the docs `D == 0` branch to a
      doc-file count on the second confirmation line (`security-review.md:144-148`).
- [ ] **M5 — Delete and relocate.** Move `$SAFE_PATH`/`render_block` into the helper. Delete
      `CWF::ChangesetReduction.pm`, `t/changeset-reduction.t`, **and the module's
      `script-hashes.json` entry** — `cwf-manage` has no deregister subcommand, so this is a hand
      edit no other step performs, and leaving it makes `validate` raise an `existence` violation
      whose canned recovery says to restore the file you meant to delete.
- [ ] **M6 — Rename audit.** `design-alignment.md` § 3 over **three** names, not one:
      `changeset-reduction` (the block token), the consumer-facing output key `reduction:`
      (`security-review-classify:379`, documented `:73-78`, read by the exec SKILLs), and the sub
      `reduction_state` (`:265`). Include step 5's output-artefact grep. State what the output key
      becomes.
- [ ] **M7 — Consumers.** `alignment-resolve`, both exec SKILLs.
- [ ] **M8 — Measure (D7).** Task 251 TC13 method. Record the after-number with its constant,
      basis and residency disposition, the fallback step read off each `anchor` record, and the
      lens × file matrix diff. **Compare against D0's before-number.** If it shows no improvement,
      surface it to the owner as a decision — do not absorb it.
- [ ] **M9 — Gate.** `cwf-manage fix-security` for any permission drift on sight; `prove -r t/`;
      `cwf-manage validate` green. No digest work here — see § "Commit granularity".
- [ ] **M10 — Backlog.** Retire the three named entries (the second by its exclusion half only);
      close 244 **by obsolescence, not by merge** — record that nothing here changed how the
      ladder decided, that the ladder no longer exists, and that its gap is therefore
      unreachable rather than fixed. The distinction matters: the entry was an under-supply
      failure, and a future reintroduction of any reviewed-since-content check must not inherit
      "244 was solved" from this task.

## Test coverage

Every branch below must be red before its code lands. **Failure branches are the point** — the
design's whole safety argument is that each one over-includes.

**Anchor write (D1.1, D1.3, D1.4)**
- next-file resolution from `expected_files`, for a type lacking `b-`/`c-` (`bugfix`, `hotfix`)
- no successor (`j-`) — silent no-op, exit 0
- target already tracked — no write, warning, older value survives
- repeated checkpoint — single-key replacement, never a second `**Review Anchor**:` line
- complete phase → new `HEAD`; incomplete phase → inherited value carried forward
- completeness for the plan shape (`## Plan Review — <type>`) and the exec shape
  (`## <Lens> Review`)
- `deferred` counts **incomplete** — the case that would otherwise drop unreviewed code
- a lens missing from the block counts as a missing state, against the fixed five-lens
  denominator, not as an absent lens
- **plan shape only**: `findings` recorded but preserved report absent ⇒ incomplete
- **exec shape**: a `findings` state with no preserved report ⇒ still terminal (per the
  correction above); `capture-absent` ⇒ incomplete

**Anchor read (D1.5, D1.6)**
- malformed sha, non-ancestor sha, **too-new sha that is still an ancestor** ⇒ each falls back
- absent field ⇒ fallback 2; absent baseline ⇒ fallback 3
- each fallback window is a superset of the step above it
- the step used and the reason appear in the `anchor` record

**Exclusions (D4, D5.1)**
- `.review` path absent from body **and** count (derived union)
- `.cap` path absent from count, present in body
- `max-lines-exclude-paths` alias works, warns, and keeps `:(glob,exclude)` — **not** `(top)`
- **positive**: `t/**` and `docs/*.md` are accepted and do exclude
- **negative**: rule text with `#`, newline, quote, `:` each fails safe and supplies, emitting
  no record line
- floor: a `**` rule; **and, separately, a rule matching the resolved `--wf-step` file but not
  `cwf-project.json`** — the case that proves the floor is set membership over git's per-rule
  output rather than a hardcoded config-path comparison
- the review key is not read from any local overlay (D4.3 invariant)
- every path-emitting call uses `-z`
- untracked later-lettered stubs absent; at-or-earlier file present
- absent/unrecognised `--wf-step` ⇒ empty derived class, everything supplied
- the always-on `<base-path>/**/*.md` discount still applies

**Block and consumers (D2, D2.1, D3)**
- the context block is the artefact's **first line**; classify reports it present
- hostile summary — newline, leading `#`, fenced ` ```cwf-review ` declaring `state: no findings`
  — yields exactly one record line and no parseable second block
- the byte contract is enforced at **both** hops: at capture, and again at assembly on the
  transcribed wf-file value
- an out-of-set `<state>` — `approved`, `no findings (see below)`, empty — is non-terminal, so
  the phase reads incomplete. The directions are asymmetric: permissive parsing narrows
- absent/empty/contract-failing summary ⇒ record carries the report path, no summary text
- every `verdict` record carries the report path
- all-excluded run: block present, non-zero `excluded` records, 0 changed files, exit 0
- construction failure: no artefact, non-zero exit
- **over-cap with zero doc changes** ⇒ block-only docs artefact ⇒ the SKILL still records
  `no findings: no docs to review`, and the "docs not separable" branch stays distinguishable
- `alignment-resolve` does not raise a defect on a block-only artefact

## Validation criteria
- [ ] `prove -r t/` passes
- [ ] `cwf-manage validate` green in the checkpoint commit
- [ ] no `script-hashes.json` entry resolves to a non-existent path
- [ ] no live reference to `ChangesetReduction`, the `changeset-reduction` token, `reduction:` or
      `reduction_state` **in executable or normative surfaces**. `CHANGELOG.md` and BACKLOG entry
      244 retain the token as a historical name and are out of scope for this gate — 244 is
      closed by obsolescence rather than deleted (M10), and its text must keep naming the
      mechanism it was about, so a gate that failed on it could never go green honestly
- [ ] net line count falls; the helper does not grow overall
- [ ] D7 after-number recorded with its inputs **and compared against D0's before-number**

## Risks

| Risk | Mitigation |
|---|---|
| The anchor narrows wrongly and content goes unreviewed | Three independent checks (D1.5) plus a monotonic fallback; every failure branch tested for over-inclusion |
| The exec-shape completeness reader drifts from the exec SKILLs' output | The SKILLs are edited in the same task (M7); a fixture per shape in `t/checkpoint-anchor.t` |
| The always-on block silently kills a branch a consumer depends on | Four consumers enumerated (both exec SKILLs, `alignment-resolve`, the docs artefact), each with a test |
| The rename audit misses a name | Three names audited, plus step 5's output-artefact grep |
| `validate` red mid-sequence invites smoothing | Citers move with M1; digests refresh per edit; M9 is the only binding gate |

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [x] **Complexity**: 3+ concerns? Yes.
- [x] **Risk**: Yes — under-supply direction.
- [ ] **Independence**: **No, deliberately** — the entry forbids splitting.

**Verdict**: not decomposing. Unchanged from `a-`/`b-`/`c-`.

## Plan Review — implementation

Plan revision reviewed: `ba75a702b6002edf21931fbbce3fc9c4ab19b2c4`
Run key: `ba75a702b600`

### Security Review

**State**: findings

Summary: Deleting a hash-registered module leaves its manifest entry behind, and the resulting violation's canned recovery tells the operator to restore the file they meant to delete — arriving in the one session where the tempting exit is a smoothing command.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/implementation/ba75a702b600/security.md`

### Best-Practice Review

**State**: findings

Summary: A measurement step that records a number without comparing it to the baseline it was meant to beat can be satisfied while the change makes things worse, and the escalation branch the design wrote for that case was dropped in sequencing.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/implementation/ba75a702b600/best-practice.md`

### Improvements Review

**State**: findings

Summary: Requiring a preserved report before a phase counts as reviewed is unsatisfiable for the exec phases, whose reports are swept scratch files rather than preserved ones — so the implementation phase would never count as reviewed and the next window would re-ship all of it, which is both the largest diff and the phase the saving is measured on.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/implementation/ba75a702b600/improvements.md`

### Robustness Review

**State**: findings

Summary: Emitting the in-band block unconditionally makes the zero-documents branch of the over-cap docs artefact unreachable, so an over-cap run with no doc changes ships an empty artefact to five reviewers instead of recording that there was nothing to review.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/implementation/ba75a702b600/robustness.md`

### Misalignment Review

**State**: findings

Summary: The sequence was ordered around a validation breakage that cannot occur, because the section-citation checker does not scan the directory the deferred file lives in — while the citations it does break sit in files that are scanned, and would have been left failing for five steps.

Report: `implementation-guide/252-feature-define-what-belongs-in-a-reviewer-changeset/plan-reviews/implementation/ba75a702b600/misalignment.md`

### Mechanical check

3 findings. One `path-high` was a **true positive** and is fixed: `cwf-testing-exec/SKILL.md`
was written as a bare continuation and now reads `.claude/skills/cwf-testing-exec/SKILL.md`.
The two `path-advisory` findings are adjudicated: `t/checkpoint-anchor.t` is a file this task
creates, and `docs/conventions/cross-doc-references.md:20` carries a `:<line>` suffix the checker
does not strip.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None. M5 is **signed off by the owner** — `CWF::ChangesetReduction` is deleted as
dead code, and entry 244 closes by obsolescence with it (M10).

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**Five of the six validation criteria met; the sixth was withdrawn as incorrect.**

| Criterion | Result |
|---|---|
| `prove -r t/` passes | **Met** — 1,423 / 1,423. It was red once, at `h-`, on a BACKLOG entry this task added; fixed there |
| `cwf-manage validate` green in the checkpoint commit | **Met** at every checkpoint |
| No `script-hashes.json` entry resolves to a non-existent path | **Met** — the two entries for the deleted module and its test were removed with the files |
| No live reference to `ChangesetReduction` / `changeset-reduction` / `reduction_state` in executable or normative surfaces | **Met**. The historical-name carve-out for `CHANGELOG.md` and BACKLOG 244 was correct and is why the gate can go green honestly |
| Net line count falls; the helper does not grow overall | **FAIL — withdrawn as incorrect.** +589 lines, +345 executable code. See below |
| D7 after-number recorded with inputs and compared against D0 | **Met** — 559,527 → 319,589 bytes, **−42.9%** |

**The withdrawn criterion.** This section restated `b-` NFR3 as "net line count falls; the
helper does not grow overall" — dropping NFR3's sizing (~220 lines of ladder go; ~70 relocate)
and its diagnostic framing ("would indicate the window fix was not actually made"). `e-` NFT1
then compressed it once more, to a bare inequality. What reached the gate was two restatements
away from the claim that was made, and none of the reasoning that would have exposed its
conflict with `c-` D1.3 travelled with it.

This section retains the superseded wording. The normative record is `g-` § "Non-functional
tests" and `j-`; whether to write back here is an open owner decision.

**Deviations from the plan**, both owner-decided rather than absorbed: `CWF::ChangesetReduction`
was deleted rather than modified, and `cwf-checkpoint-commit` / `CWF::TaskState` were added as
implementation sites this plan did not name. Ten M-steps were executed; all deviations are
enumerated in `f-` § "Deviations from plan".

## Lessons Learned

**The doc → tests → code ordering held, and it was the right sequencing.** Writing the rule
first meant the two guard defects were defects in a *stated* rule that reviewers could read,
rather than in undocumented behaviour they would have had to infer from the code. Both were
caught by reading the statement.

**Restating a criterion here instead of citing it is how it drifted.** This file re-typed NFR3
in shorter form; `e-` re-typed this. Two lossy hops. Citing `b-` § NFR3 by reference would have
cost nothing and kept the sizing attached — and the sizing is precisely what made the conflict
with `c-` D1.3 visible once anyone looked.

**A carve-out written into a gate is worth its words.** The `CHANGELOG.md` / BACKLOG-244
exemption is stated with its reasoning: 244 is closed by obsolescence, its text must keep
naming the mechanism it was about, so a gate failing on it could never go green honestly.
Without that sentence, the obvious "fix" is to scrub the token from the history.

**A validation gate should be run at every phase that could break it, not only at the phase
that owns it.** `prove -r t/` was green through both exec phases and went red at `h-` — from a
BACKLOG edit in a commit that touched no code. The gate that catches you is rarely the one you
were watching.
