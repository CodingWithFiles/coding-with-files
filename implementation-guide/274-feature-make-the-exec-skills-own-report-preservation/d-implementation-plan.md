# Make the exec skills own report preservation - Implementation Plan
**Task**: 274 (feature)

## Task Reference
- **Task ID**: internal-274
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/274-make-the-exec-skills-own-report-preservation
- **Template Version**: 2.1
- **Review Anchor**: 1443fb00d70156c02ee7104545e153e974d7a6d5
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement the design in `c-design-plan.md`: one helper (`review-report-preserve`) owning
report preservation for both review families, the marker and module changes it consumes,
the two skill-side call sites, and — last — the closure-gate narrowing that makes a
refusal consequential.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

Each step below writes its tests **before** its implementation bullets, in that order.
Where a step changes behaviour an existing test asserts, that assertion is amended first:
the amended test is the executable statement of the new rule.

## Amendments to the design this round
Three, recorded here rather than left as a silent divergence from `c-design-plan.md`:

1. **D6's extraction boundary was wrong.** The per-lens states the helper consumes are
   produced by the discovery loop in the `security-review-classify` script body, not by
   the three leaf subs D6 names. Extracting only those three would force the helper to
   re-implement the enumeration — the second enumerator D6 exists to prevent. Step 2 now
   extracts the loop.
2. **D3's epoch-advancing collision guard is deleted, not corrected.** The directory name
   is a pure function of the marker, so a re-run and a foreign collision are
   indistinguishable by name and the guard has no discriminator to branch on. `EEXIST`
   now always means *this run, again* — reuse the directory. The per-lens
   `destination-exists` refusal already covers a foreign occupant. This retires the search
   cap, the `allocation-capped` cause and `--now` with it.
3. **D6's disposition for an un-captured lens was self-contradictory** — "preserve nothing
   and exit zero" and "a per-lens `missing:` … is a refusal" are the same condition under
   `--expect`. Exit zero wins: `capture-absent` is a terminal recorded state that D7 does
   not gate on, so refusing would hard-stop a phase over a legitimately recorded absence.

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/review-report-preserve` — **new**. The whole preserve
  sequence (D1): read marker TTL-exempt, cross-check task, resolve the task directory,
  classify via the shared module, allocate `<rev12>-<epoch>`, compose header, copy body
  `:raw`, verify length, `git add`, verify staged. Exit 0/1/3; `--help`.
- `.cwf/lib/CWF/SecurityReview.pm` — receives the **discovery loop** from the
  `security-review-classify` script as `classify_dir`, together with its callees
  `classify_text`, `run_attribution`, `ledger_state` and the file-scope `%VALID` that
  `classify_text` closes over (Step 2).
- `.cwf/scripts/command-helpers/security-review-classify` — reduced to a printer over
  `classify_dir`'s return. Output must be byte-identical.
- `.cwf/lib/CWF/Common.pm` — `rev=<40 hex>` in the marker grammar (`run_marker_text`,
  `parse_run_marker`, `read_run_marker`); the `ttl => 'exempt'` read option (D2a);
  **and both halves of the run-key grammar** — the composer and the `$RUN_KEY_RE` it
  asserts against, relocated here from `plan-round-resolve` and exported.
- `.cwf/scripts/command-helpers/plan-round-resolve` — drops its private `$RUN_KEY_RE` and
  imports it. The pattern is unchanged; only its address moves, which is what the design's
  "must not change" constraint is about.
- `.cwf/lib/CWF/ArtefactHelpers.pm` — `begin_review_run` accepts and records `rev`.
- `.cwf/lib/CWF/TaskState.pm` — `_lens_corroborated` vintage-scoped exec rule, covering
  `error` as well as `findings`, with tracked-ness (D7). Gains a dependency on
  `CWF::Common`, which it does not have today. **Lands last.**
- `.claude/skills/cwf-implementation-exec/SKILL.md`, `.claude/skills/cwf-testing-exec/SKILL.md`
  — the new step with its gotchas, and the `Report:` path shape edit under § "Changeset
  Review" in each (D8).
- `.cwf/docs/skills/plan-review.md` — **eight** passages, not two; see Step 5.

### Supporting Changes
- `.cwf/scripts/command-helpers/security-review-changeset` — passes the 40-hex anchor as
  `rev`; and gains the built-in `.review` exclusion default (Step 6).
- `.cwf/scripts/command-helpers/plan-mechanical-check` — passes the 40-hex `git hash-object`
  revision as `rev`.
- `.cwf/templates/cwf-project.json.template` — the two review-exclusion prefixes (D9), as
  documentation of the built-in default rather than as the only carrier of it.
- `.cwf/docs/glossary.md` — §§ "run key" and "preserved report": reference the helper's
  contract rather than restating it, and stop being plan-only.
- `.cwf/security/script-hashes.json` — the new helper registered, every edited recorded
  file refreshed, **in the same commit**. `cwf-manage validate` is allowlist-based, so an
  unregistered file is invisible to it. The two exec `SKILL.md` files are *not* recorded,
  so no obligation is being widened there.
- Tests: `t/review-report-preserve.t` (**new**), `t/run-marker-contract.t`,
  `t/artefacthelpers.t`, `t/security-review-classify.t`, `t/security-review-module.t`,
  `t/security-review-changeset.t`, `t/plan-mechanical-check.t`, `t/plan-round-resolve.t`,
  `t/checkpoint-anchor.t`, `t/closure-gate.t`, `t/cwf-project-template.t`,
  `t/validate-templates.t`.

No named symbol is removed from the repository: the extracted subs move home under the
same names, and `$RUN_KEY_RE` changes address, not existence. So no `**Deletes**:` sweep
line applies.

## Implementation Steps

Ordering is not cosmetic. Three constraints from the design fix it: **D7 lands after the
skills invoke the helper** (otherwise the first exec phase to run cannot close), the
plan-side conversion lands after this task's own b–e reviews are complete (self-hosting),
and preservation must complete before the next run boundary sweeps the capture output.

### Step 1: Marker carries the reviewed-bytes identity (D2, D2a, D3)
- [ ] Tests first. `t/run-marker-contract.t`: round-trip with and without `rev`; a
      malformed `rev` refused; `ttl => 'exempt'` reads an **expired** marker while the
      default still refuses it; and — the case an implementer will otherwise skip — a
      **future-dated** marker is still refused under `exempt`. `t/artefacthelpers.t`:
      `begin_review_run` records `rev`. `t/plan-mechanical-check.t` and
      `t/security-review-changeset.t`: each caller writes a marker that carries `rev`.
      `t/plan-round-resolve.t`: unchanged and passing after the regex relocation.
- [ ] `%RUN_MARKER` grammar gains `rev` — 40 lowercase hex, validated when present,
      **optional for readers** so an older marker still parses. Verify, do not assume,
      that `parse_run_marker` ignores unrecognised keys.
- [ ] `read_run_marker` gains `ttl => 'exempt'`. **It waives the upper bound only.** The
      bound in `_finish_marker` is two-sided by design, and its own comment says a
      far-future epoch would switch the lifetime off entirely — which is the one thing the
      field exists to prevent. The `$age < 0` refusal stands under `exempt`. That matters
      more here than elsewhere: this epoch becomes a committed directory name.
- [ ] Move `$RUN_KEY_RE` into `CWF::Common` beside a `run_key` composer, export both, and
      have `plan-round-resolve` import it — it already has a `use CWF::Common qw(...)` line,
      so this is one word in an existing list. Producer and recogniser in one file is the
      point; a composer added to a library while the validator stays private to a script is
      worse than either alternative.
- [ ] `begin_review_run` accepts `rev` and passes it through; absent `rev` is not an error
      at write time (it becomes a `no-rev` refusal at preserve time).
- [ ] Both callers pass it: `security-review-changeset` from `TaskState::anchor_get`,
      `plan-mechanical-check` from `git hash-object`. Never re-derived downstream.

### Step 2: Extract the discovery loop into `CWF::SecurityReview` (D6, amended)
- [ ] **Capture the byte-identical baseline before any edit begins.** Run
      `security-review-classify` over a fixture directory, save stdout and stderr. Once the
      code has moved this baseline is unrecoverable, and it is the whole of Step 2's gate.
- [ ] Tests first. `t/security-review-classify.t` unchanged and passing — a test needing
      edits here is evidence the factoring changed behaviour, not just structure.
      `t/security-review-module.t` extended to exercise `classify_dir` at the module
      boundary, including the age demotion.
- [ ] Move the **discovery block** — the `\A(.+)-review-output-<phase>\.out\z` name match,
      the deliberate absence of an `lstat` filter, the `O_NOFOLLOW` read, the
      mtime-versus-run-epoch demotion, and the `--expect` reconciliation that produces
      `missing:` — into `CWF::SecurityReview` as
      `classify_dir($dir, $phase, \@expect, run_epoch => $epoch)`, returning a lens→state
      map plus the attribution and ledger tokens. Move `classify_text`, `run_attribution`,
      `ledger_state` and the file-scope `%VALID` with it.
- [ ] **`run_epoch` is a parameter, not a second marker read.** `run_attribution` calls
      `read_run_marker` itself at the *default* TTL. Under D2a the preserve helper's own
      read is TTL-exempt, so in exactly the expired-marker case D2a exists for,
      `run_attribution` would fail `marker-expired`, no report would be dated, and a
      surviving previous-round report would be preserved as this round's evidence — FR4
      failing silently. `security-review-classify` passes what `run_attribution` returns;
      `review-report-preserve` passes the epoch it already holds.
- [ ] `context_state` does **not** move: the preserve helper never emits
      `changeset-context:`, and D4 takes the over-cap fact from `-e` on the docs `.out`.
- [ ] `security-review-classify` becomes a printer over the returned structure, reproducing
      the four line shapes and their emission order (`<who>:` in sorted-filename order, then
      `missing:`, then `changeset-context:`, then `run-attribution:`) and the `warn` text.
      Diff against the baseline.

### Step 3: The helper (D1, D4, D5)
- [ ] Tests first — `t/review-report-preserve.t`, the **rejection** paths before the happy
      one: `marker-unusable`, `task-mismatch`, `no-rev`, `task-unresolved`,
      `destination-exists`, `size-mismatch`, `not-staged`; an unknown `--expect` name as a
      usage error; a report whose mtime predates the marker epoch preserved **not at all**
      and reported `capture-absent`; and a same-run re-invocation writing only the missing
      lenses into the same directory.
- [ ] Preamble in full: `#!/usr/bin/env perl`, `use strict; use warnings; use utf8;`, core
      modules only, mode `0500`.
- [ ] Header comment carries the exit mapping (0/1/3, and **why 2 is skipped**) and the
      closed cause vocabulary — it is also the single source of the `--help` text.
- [ ] Argument grammar matching `security-review-classify`'s: `--family=` / `--family <v>`,
      `--task-num=<n>`, `--expect=<r1,...>`, `--help`/`-h`. **No `--now`**: nothing in the
      sequence reads a clock once the collision guard is gone.
- [ ] Validate every `--expect` entry through `CWF::Common::is_changeset_reviewer` at parse.
      An unknown name is a usage error, exit 1; no unvalidated string ever reaches a
      constructed path.
- [ ] Marker read with `ttl => 'exempt'`; refuse `marker-unusable`; refuse `task-mismatch`
      when marker `task` ≠ `--task-num`; refuse `no-rev`.
- [ ] Resolve the task directory with `CWF::TaskPath::resolve_num`. A missing or ambiguous
      match is the named cause `task-unresolved` — the vocabulary is declared closed and
      pinned in the header, so this cannot be left to an unnamed die.
- [ ] Per-lens state from `classify_dir`, passing the marker epoch. `findings` and `error`
      preserve. `no findings` and `capture-absent` preserve nothing and **exit zero** —
      `capture-absent` is a terminal recorded state D7 does not gate on, so refusing there
      would hard-stop a phase over a legitimately recorded absence.
      `run-attribution: unavailable` and `ledger-absent` do **not** suppress preservation:
      age unchecked, verdicts stand.
- [ ] Allocate the run directory: `mkdir` `<rev12>-<epoch>`. **`EEXIST` means this run
      again** — reuse it, write only the lenses not yet present, refuse an existing lens
      file (`destination-exists`). No epoch advance, no search cap: the name is a pure
      function of the marker, so there is no discriminator by which a foreign collision
      could be told apart, and the per-lens refusal already covers a foreign occupant.
      Every other errno is an immediate refusal naming the cause.
- [ ] **Order the containment gate after the `mkdir`.** `path_contained` resolves both sides
      with `abs_path` and its contract states that an unresolvable path is *not* contained —
      so applied to a not-yet-created directory it returns 0 unconditionally, and the
      predictable response is to delete the "broken" gate. Assert containment on the run
      directory immediately after creation and before any write into it, and on each lens
      path once its parent exists. A false result is a named refusal, never a clamp.
- [ ] Source path from `CWF::Common::review_report_path($scratch, $reviewer, $phase)`;
      scratch leaf from `scratch_dir($task_num)`.
- [ ] Read: `sysopen` + `O_NOFOLLOW`, `binmode ':raw'`. Expected length from **`fstat` on
      the open descriptor**, taken before the header is composed; read checked against it.
- [ ] Header composed by one function, keeping the committed `<!-- … -->` + `# Author
      Response` shape, no terminator. Encode the header to octets **before** concatenation.
- [ ] Over-cap field: `-e` on `<scratch>/security-review-changeset-<wf_step>-docs.out`.
      Plan family always records it absent.
- [ ] Write with `atomic_write_text($path, $blob, mode => 0600)`; final assert `-s` equals
      header octets + `fstat` length (`size-mismatch`).
- [ ] `git add` through `capture_git`, never an interpolated backtick; then verify staging
      with `git status --porcelain -z --untracked-files=all --` over the constructed paths;
      refuse `not-staged`.
- [ ] stdout carries the record only; causes go to stderr as
      `[CWF] ERROR: review-report-preserve: <cause>: <detail>`.
- [ ] Register in `.cwf/security/script-hashes.json`.

### Step 4: Call sites — exec skills (D8)
- [ ] One new step in each exec `SKILL.md`, after classify, invoking the helper.
- [ ] Gotchas, in the gotchas position: a refusal blocks phase closure; hand-copying is
      **not** the recovery; the recovery is to fix the named cause and re-run, which reuses
      the same run directory; the off-record evidence marker is owner-authorised only.
- [ ] Edit the recorded `Report:` shape to carry the run-key segment — the `Report:` line
      under § "Changeset Review" in each of `.claude/skills/cwf-implementation-exec/SKILL.md`
      and `.claude/skills/cwf-testing-exec/SKILL.md`. That shape is **parsed**, so this is a
      contract edit in its own right, and it needs an assertion on the emitted shape rather
      than only the synthetic records in the consumer's tests.
- [ ] While editing those paragraphs, replace the stale `TaskState.pm:882,885` citation
      (those lines are POD now) with a symbol reference, per the cross-doc-references
      convention — do not re-pin a line number.

### Step 5: Call site — plan side (D6 deletion)
Sequenced after Step 4 and after this task's own b–e plan reviews are complete. **Eight
passages, not two** — leaving any of them is exactly the both-forms failure this step
exists to prevent:
- [ ] §§ "Preserving the reports" and "Staging is part of this step" — replaced by the
      invocation.
- [ ] § 0e — prescribes the retired `<token>: report not preserved (no plan revision)`
      degrade string on a different failure path. Delete the branch here too.
- [ ] § "The section block in the plan file" — states the run-key grammar as `<rev12>` or a
      suffixed `<rev12>-2`, `<rev12>-3`. This is a **live instruction** and step 0f treats
      that recorded line as the sole source of the key, so a stale grammar here records a
      key naming no directory. Update to `<rev12>-<epoch>`.
- [ ] § Gotchas item 3 — the non-fatal "pointer line is omitted" disposition, replaced by
      the refusal.
- [ ] § Gotchas item 6 — a prose copy of the run-key regex. The file already settled this
      class of question against itself when `plan-round-resolve` took ownership of the read
      side ("a prose copy of a Perl regex would bind nobody"); follow that precedent for the
      write side.
- [ ] The intra-file reference "Two further rules bind the copy itself and are argued in
      § 'Preserving the reports'" — re-point or delete with its target.
- [ ] §§ "Post-write self-check" and "Stated limits" — re-argue: the run-key-collision
      detector is retired, and "a preserved report that was written but never staged
      produces no warning" is precisely what Step 3's staging verification closes.
- [ ] `glossary.md` §§ "run key" and "preserved report": point at the helper's contract,
      drop the plan-only framing.

### Step 6: Exclusion default (D9, widened)
- [ ] Make the two review prefixes a **built-in default** in `security-review-changeset`'s
      `.review` exclusion resolution, so it holds with no per-project config. The template
      alone reaches new installs only, which would leave every already-installed project
      feeding preserved reviewer prose back to reviewers as reviewed material.
      (This repo is itself configured — `implementation-guide/cwf-project.json` declares
      both prefixes and is the first path `WorkflowFiles` searches — so the gap is
      downstream, not here.)
- [ ] Keep the template entry as documentation of that default.
- [ ] Tests: `t/cwf-project-template.t`, `t/validate-templates.t`, and an assertion in
      `t/security-review-changeset.t` that the default holds with the key absent.

### Step 7: Closure gate (D7) — last
- [ ] Tests first, in `t/checkpoint-anchor.t` — **not** `t/closure-gate.t`. The subtest
      `TC9/TC10: disk corroboration is PLAN-SHAPE ONLY` is where the current rule is
      asserted, and TC10's comment states the premise D7 removes ("exec reports are swept
      scratch files, never preserved"). Re-scope that assertion to the vintage rule rather
      than deleting it; `t/closure-gate.t` contains no corroboration assertion at all.
      Without this, Step 8's `prove -r t/` cannot be green.
- [ ] Cases: a pre-cutover record passes; a post-cutover record with no pointer **fails**;
      `error` corroborates; a present-but-untracked report fails; a failed git call does not
      read as corroborated.
- [ ] **The vintage discriminator must be one the model cannot omit.** A `Report:` line and
      a recorded run key are both model-written, so a post-cutover phase where the step was
      skipped records neither and presents as pre-cutover — passing the gate in exactly the
      case it exists to catch. Discriminate on the **task number** of the wf file being
      judged, against a recorded cutover constant (274). That value is structural, and it
      must be passed down to `_lens_corroborated`, which today receives only the shape, the
      record and the repo root.
- [ ] The run key used for the under-this-task's-tree check comes from the **committed
      record**, never from a live marker: the marker is TTL-bounded and swept, and closure
      routinely happens after it is gone.
- [ ] Tracked-ness: `git ls-files -z --error-unmatch --` over all five paths in **one**
      batched call, through `CWF::Common::capture_git` — never an interpolated backtick.
      This adds a `TaskState` → `Common` dependency the module does not have today; state it.
      A failed git call is **not** corroborated (fail-closed): broken must never read as
      clean.
- [ ] Cover `error` as well as `findings` on the exec shape. The plan shape's `findings`-only
      rule is left as it is — stated explicitly so the asymmetry is a decision, not a
      leftover.
- [ ] No new `**State**:` token.

### Step 8: Integration and validation
- [ ] `.cwf/scripts/cwf-manage fix-security` if any working perm drifted; scripts back to
      their **recorded** modes (0500 for the helper, 0600 for `.pm`).
- [ ] `.cwf/scripts/cwf-manage validate` — clean.
- [ ] `prove -r t/` — full suite green.
- [ ] Self-hosting check: this task's own `f-` phase preserves its reports through the new
      helper.

## Code Changes
No before/after excerpts. The design carries the mechanism, and the two places where a
shape genuinely matters are already literal in `c-design-plan.md` (§ Interface Design,
§ Destination).

## Test Coverage
**See e-testing-plan.md for complete test plan**

The test set is the one enumerated under `## Files to Modify` — not repeated here, because
a second copy of the list is a thing that can go stale while the code cannot.

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

The known cap consequence: this changeset will breach `security.review.max-lines`, and the
owner has directed that on an exit-2 breach the changeset reviewers are launched
**manually** rather than the review being recorded `**State**: deferred` (a- Risk 2, FR12).

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Plan Review — implementation

**Plan revision reviewed**: 92176e4fc9f8378762381839a1e4dd00944267cd
**Run key**: 92176e4fc9f8
**Reports**: `plan-reviews/implementation/92176e4fc9f8/`

### Improvements Review

**State**: findings

Step 2 extracts the wrong subs — the readdir/staleness/reconciliation loop the preserve
helper needs is in `security-review-classify`'s discovery-mode body, not in the three named
leaf subs, so Step 3's one-line "per-lens state from the shared module" becomes a second
enumerator, the exact duplication D6 and NFR3 exist to remove; extract the block itself as
`classify_dir(dir, phase, expect)` with the script as a printer over it, drop
`context_state` from the move (no consumer) and add the missing `ledger_state`. Relatedly,
`run_attribution` re-reads the marker at the default TTL, so under D2a's expired-marker case
the inherited staleness demotion silently vanishes and stale bytes are preserved as this
run's evidence (AC3) — pass the run epoch the helper already read TTL-exempt as a parameter
instead. The `Common.pm` run-key composer has one caller and leaves `$RUN_KEY_RE` in
`plan-round-resolve`, so it does not deliver NFR3's one-place grammar: either compose in the
helper or move the regex beside it. `--now` has no consumer.

Report: `plan-reviews/implementation/92176e4fc9f8/improvements.md`

### Misalignment Review

**State**: findings

The skill document that the change is meant to hand over to the new helper is only partly in
the edit list — the retired failure-branch wording and the old directory-name grammar survive
in six other passages of the same file, one of them the live instruction telling the author
what name to record; the name grammar also gains a second home in a library while the
matching pattern stays private to a script; and the new must-be-tracked check adds a git call
to a module that today has none, with no stated invocation route.

Report: `plan-reviews/implementation/92176e4fc9f8/misalignment.md`

### Robustness Review

**State**: findings

The step that extracts shared code moves a text parser but not the per-lens discovery loop
the new helper is told to consume, so the implementer must duplicate a second copy of the
report-enumeration policy; an un-captured lens is given both "exit zero" and "refuse" in one
bullet; the TTL waiver as written also discards the future-dated-marker guard whose value
becomes a committed directory name; the new closure gate's vintage test is model-written and
so passes by omission in exactly the case it exists to catch; and the reviewer-input
exclusion is added only to the new-install template, leaving this repo and every existing
install feeding preserved reviewer prose back to reviewers.

Report: `plan-reviews/implementation/92176e4fc9f8/robustness.md`

### Security Review

**State**: findings

The three subs the plan extracts do not include the report-age demotion the helper's per-lens
states are said to inherit, so preservation will copy a surviving previous-round report as
this round's committed evidence; the containment gate is also ordered so that it can only
fail on a directory that does not exist yet, and the collision guard names no way to tell a
re-run from a different run.

Report: `plan-reviews/implementation/92176e4fc9f8/security.md`

### Best-Practice Review

**State**: findings

The closure-gate step inverts an existing assertion in a test file the plan lists nowhere, so
the "full suite green" gate cannot hold as written; the new helper has no scheduled test
bullet at all; and the two call sites that must supply the new marker field are unasserted.

Report: `plan-reviews/implementation/92176e4fc9f8/best-practice.md`

## Actual Results

All eight steps executed in the planned order, and the order mattered: Step 7 (the
closure gate) landing **last** meant no earlier step ran against a gate that could
refuse it. Step 5's plan-side deletion landing after this task's own b–e plan reviews
was the Risk 1 mitigation, and it held.

Deviations, all recorded in `f-`:

- **Step 3** grew the index-lock retry, which no step planned. The owner raised
  background-git contention after the first `stage-failed` implementation.
- **Step 6** shipped **derived** from `directory-structure.base-path` rather than as a
  hardcoded prefix, after the owner asked for it before rollout. The hardcoded version
  was also present twice inside the helper itself and would have refused
  `task-unresolved` on every round of a configured project.
- **Step 2** took `classify_text`, `run_attribution` and `ledger_state` as well as the
  discovery loop — `security-review-classify` lost 271 lines.

Two genuine defects were found by the tests while writing them: a file-scope `my`
declared below its only call site (empty at the call, no warning), and a
`# excluded 0 files` disclosure `t/security-review-changeset.t` TC20 already forbade.

## Lessons Learned

- **Ordering a step last because it can refuse the others is a real mitigation, not
  bookkeeping.** Step 7 would have stranded the task had it landed first.
- **Refresh the hash manifest before the first full test run.** Six test files failed on
  the first `f-` run for manifest reasons alone. The gotcha is written down; it was
  followed a beat too late.
- **Never re-encode `script-hashes.json`.** The first refresh churned 249 lines through
  `JSON::PP ... canonical` where 18 had changed. An unreviewable diff on an integrity
  manifest defeats the manifest.
