# Make the exec skills own report preservation - Implementation Execution
**Task**: 274 (feature)

## Task Reference
- **Task ID**: internal-274
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/274-make-the-exec-skills-own-report-preservation
- **Template Version**: 2.2
- **Review Anchor**: 1443fb00d70156c02ee7104545e153e974d7a6d5
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute `d-implementation-plan.md`: one helper owning report preservation for both
review families, the marker and module changes it consumes, the two skill-side call
sites, and — last — the closure-gate narrowing that makes a refusal consequential.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Actual Results

### Step 1: Marker carries the reviewed-bytes identity (D2, D2a, D3)
- **Planned**: `rev` in the marker grammar; `ttl => 'exempt'`; relocate `$RUN_KEY_RE`
  into `CWF::Common` beside a `run_key` composer; `begin_review_run` passes `rev`
  through; both callers supply it.
- **Actual**: Done as planned. `$REV_RE` (40 lowercase hex, `/aa`) lives in
  `CWF::Common` and is **exported** — it began file-private, and the changeset review
  pointed out that leaving it there while two callers respelled the literal is the
  exact shape this task's own `$RUN_KEY_RE` relocation condemns. `rev` is optional to
  write and to read, validated at both ends.
  `_finish_marker` gained a fourth parameter, and the exemption waives the upper bound
  only — the `$age < 0` refusal stands, asserted by TC-274b.
  `plan-round-resolve` imports `$RUN_KEY_RE` and its tests are **unedited**, which is
  the gate the plan set for this step.
- **Deviations**: `security-review-changeset` passes `rev` **guarded** by a 40-hex
  match rather than unconditionally. Anchor resolution has three fallbacks, and a
  non-sha anchor reaching `run_marker_text` would fail the whole run boundary over a
  field that is optional by design — taking down a MAP for something the MAP does not
  use.

### Step 2: Extract the discovery loop into `CWF::SecurityReview` (D6, amended)
- **Planned**: capture the byte-identical baseline first; move the discovery block plus
  `classify_text`, `run_attribution`, `ledger_state` and `%VALID`; `run_epoch` a
  parameter; `context_state` stays; the script becomes a printer.
- **Actual**: Baseline captured before any edit — a fixture covering all five line
  shapes (findings, no-findings, an ambiguous two-block report, a dangling symlink, a
  non-report name, and an expected reviewer with no file). After the extraction the
  stdout and stderr are **byte-identical** to it, verified by `diff -u`, and
  `t/security-review-classify.t` is **unedited**.
  `classify_dir` returns an ordered `states` list, `missing`, `run_epoch`,
  `attribution` and `unreadable_dir`.
- **Deviations**: two, both small and both stated rather than silent.
  1. The moved `warn` calls take a `prog` option instead of closing over the script's
     `$PROG`, so the text is identical from either caller.
  2. A caller that supplies its own `run_epoch` gets `attribution => undef` rather
     than a `ledger_state` token. It did its own dating; inventing an attribution line
     for it would be a second answer to a question it already answered.
  Also: `use File::Basename ()` became unused in the script and was removed.

### Step 3: The helper (D1, D4, D5)
- **Planned**: `review-report-preserve`, rejection paths tested first, `O_NOFOLLOW`,
  `fstat`-derived length, header composed once and encoded before concatenation,
  `atomic_write_text`, size assert, `git add` through `capture_git`, staging verified.
- **Actual**: Done as planned, 0500, registered in `script-hashes.json` in the same
  commit. `t/review-report-preserve.t` covers the eleven causes plus the happy path,
  the D2a expired-marker case, byte exactness over both valid and invalid UTF-8,
  same-run re-invocation, and both families.
- **Deviations**: containment ended up asserted **twice**, not once after the `mkdir`
  as the plan said. The plan's reasoning for the ordering is right — `path_contained`
  treats an unresolvable path as not contained, so gating a not-yet-created directory
  always fails — but the changeset review pointed out the residual: `make_path`
  creates the tree *through* a symlinked task directory before the check refuses. The
  pre-`mkdir` check is applied to the deepest ancestor that already exists.

### Step 4: Call sites — exec skills (D8)
- **Planned**: a new step in each exec `SKILL.md` with its gotchas; the `Report:` shape
  gains the run-key segment; the stale `TaskState.pm:882,885` citation replaced by a
  symbol reference.
- **Actual**: Step 8b added to both, identically. The citation now names
  `CWF::TaskState::_collect_review_states`, verified to be the enclosing sub of the two
  parse lines rather than assumed.
- **Deviations**: numbered **8b** rather than renumbering Steps 9 and 10, which are
  referenced by number from elsewhere in the same files.

### Step 5: Call site — plan side (D6 deletion)
- **Planned**: eight passages in `plan-review.md`, plus the glossary.
- **Actual**: all eight. §§ "Preserving the reports" and "Staging is part of this step"
  are replaced by the invocation; § 0e's retired degrade string is deleted **and the
  retirement argued** rather than silently dropped; § "The section block" now states the
  `<rev12>-<epoch>` grammar and says to copy the key from the helper's stdout; Gotchas 3
  and 6 rewritten; the intra-file reference removed with its target; §§ "Post-write
  self-check" and "Stated limits" re-argued against what the helper now guarantees —
  the staging admission is closed, and what remains advisory is *invoking* the step.
  Glossary §§ "run key" and "preserved report" now cover both families and point at the
  helper's contract; the run-key entry records why there is no collision guard.
- **Deviations**: one addition — a new § "The header, and the Author Response block",
  because the Author Response is still the author's to write and the retired section was
  where that was said.

### Step 6: Exclusion default (D9, widened)
- **Planned**: make the two review prefixes a built-in default; keep the template entry
  as documentation; assert the default holds with the key absent.
- **Actual**: `@BUILTIN_REVIEW_EXCLUDES` in `security-review-changeset`, unioned with
  any configured `.review` list (deduplicated by rule, since this repo declares both).
  `t/security-review-changeset.t` asserts it with **no** `exclude-paths` key at all.
- **Deviations**: two, one of them a bug this step caught.
  1. **A file-scope `my` initialises when execution reaches it.** The array was first
     declared beside `declared_rules`, ~500 lines *below* the call in the main body —
     so it was empty at the only call that matters, and the failure was silent: no
     rule, no exclusion, no diagnostic. Moved up beside `$SAFE_RULE`, with the reason
     recorded at the declaration.
  2. A rule matching **zero** files is no longer disclosed as `# excluded 0 files`.
     The built-ins are present on every run and most changesets touch no preserved
     report; a disclosure line on every one of them says nothing and trains a reader to
     skip the ones that do. `t/security-review-changeset.t` TC20 already asserted
     exactly this ("no exclusion is claimed" when nothing was excluded).

### Step 7: Closure gate (D7) — last
- **Planned**: vintage-scoped exec rule covering `error` as well as `findings`, with
  tracked-ness, discriminating on the task number against a cutover constant; tests in
  `t/checkpoint-anchor.t`, amending the `TC9/TC10` subtest.
- **Actual**: `REVIEW_PRESERVE_CUTOVER => 274`. This shipped first as a bare constant
  on the argument that "a project cannot have a different answer to it"; the changeset
  review showed that is the inverse of the truth and the value is now a **default**,
  overridable at `workflow.closure.preserve-cutover-task`. See § "What the review
  changed". The vintage comes from `_wf_file_task_num`, which parses the **directory** the
  wf file sits in; a subtask inherits its parent's vintage. An unparseable number takes
  the old rule, because a file outside the standard layout is a shape the gate cannot
  judge. TC9/TC10 was **re-scoped, not deleted** — its premise changed, its assertion
  did not — and TC9b adds the five cases the plan named plus the subtask case.
  The plan shape's `findings`-only rule is left as it is, and the asymmetry is now
  stated in the code: widening it would retroactively refuse closure to every
  already-committed plan phase that recorded an `error` lens.
- **Deviations**: tracked-ness uses `git ls-files -z -- <paths>` and reads back which
  paths came out, not `--error-unmatch`. `--error-unmatch` fails the whole call on the
  first untracked path, which loses the per-path answer the gate needs — and the plan's
  own requirement was one batched call, which this is. Fail-closed is preserved: a git
  call that could not run yields an empty set, so every pointer reads as untracked.

### Step 8: Integration and validation
- `.cwf/scripts/cwf-manage validate` — **OK**. Scripts are back at their recorded modes
  (0500 for the helpers, 0600 for the `.pm` modules, 0400 for the two docs).
- `prove -r t/` — **109 files, 2093 tests, all passing.**
- One convention violation surfaced and was fixed properly rather than worked around:
  `classify_text`'s deliberate `split /\n/` moved with the code, so
  `.cwf/lib/CWF/SecurityReview.pm` was added to `%LINE_MODEL_EXEMPT` with the reason.
  The exemption follows the code because the argument is about what the parser does,
  not about which file it lives in.
- Self-hosting: this phase's own reports are preserved through the new helper, at
  Step 8b below.

## Blockers Encountered

**The changeset breached the cap** — 2084 production lines against a 1000 line limit,
exit 2. Per `a-task-plan.md` Risk 2 and FR12 the owner directed that on a breach the
changeset reviewers are launched **manually on the full changeset** rather than the code
review being recorded `**State**: deferred`. That is what was done: all five reviewers
received the full 4287-line artefact, not the 723-line docs subset.

No other blockers. Six test files failed on the first full run; every one was
hash-manifest fallout from editing recorded files, and all six passed once the manifest
was refreshed in the same commit.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed — with the three amendments
      `d-` records, which are divergences from `c-` that were argued, not silent
- [x] No planned work deferred without user approval
- [x] If work deferred: n/a

## Changeset Review

Run key `1443fb00d701-1788860542`. `changeset-context: present`,
`run-attribution: ok`. All five reviewers were launched **manually on the full
4287-line changeset** rather than the 723-line docs subset, per the owner's
standing directive for an over-cap breach — so nothing here is a deferred code
review.

Every finding below was **applied**, or applied with a correction stated. Nothing
was rejected outright; two residuals went to the backlog with their arguments
rather than being dropped.

### Pass 1 (superseded) — Security Review

State recorded in pass 1: findings

Summary: the new preserved-evidence closure gate keys its cutover on CwF's own task number 274 but tests it against the consumer's numbering, so the gate is silently off in every downstream install below that number

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/changeset-reviews/implementation-exec/1443fb00d701-1788860542/security.md`

### Pass 1 (superseded) — Best-Practice Review

State recorded in pass 1: findings

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/changeset-reviews/implementation-exec/1443fb00d701-1788860542/best-practice.md`

### Pass 1 (superseded) — Improvements Review

State recorded in pass 1: findings

Summary: preserve-step gotchas are duplicated into two skill files rather than the shared doc both already cite, and their "blocks phase closure" claim contradicts the gate in the same diff; tracked-path and 40-hex checks each land twice

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/changeset-reviews/implementation-exec/1443fb00d701-1788860542/improvements.md`

### Pass 1 (superseded) — Robustness Review

State recorded in pass 1: findings

Summary: the skills and plan-review doc promise that a preservation refusal blocks phase closure, but the gate only stalls the review anchor; and a report that writes then fails to stage prints "preserved", yet every re-run refuses destination-exists

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/changeset-reviews/implementation-exec/1443fb00d701-1788860542/robustness.md`

### Pass 1 (superseded) — Misalignment Review

State recorded in pass 1: findings

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/changeset-reviews/implementation-exec/1443fb00d701-1788860542/misalignment.md`

## What the review changed

Four reviewers converged on two defects, and both were in work this phase had just
finished. Recorded here because the corrections are larger than the original code.

**1. The documentation claimed a gate that does not exist.** Both exec SKILLs and
the rewritten `plan-review.md` § "Stated limits" said a preservation refusal
"blocks phase closure". It does not: `closure_refusal` refuses on an undecidable
record, an evidence-free round and configured states; a round with some evidence
and some missing is `partial`, and `partial` closes. What an uncorroborated lens
actually does is stop `review_complete`, so the **review anchor does not advance**
— which widens the next changeset and can push its code review over the cap. The
design (`c-` D7) made the same assumption when it said the change "converts a
silent pass into a hard stop", so this is a design-level correction, not just a
prose one. Every claim is now stated as what the gate does, in
`security-review.md` § "Preserving the reports" and in `plan-review.md`. A doc
that overstates a gate is worse than one that understates it — a reader who
believes closure is guarded stops looking for the widening.

**2. The cutover constant asks a question in CwF's numbering and reads the answer
in the consumer's.** `.cwf/lib/` ships, so a project adopting this version at its
own task 40 gets `40 < 274`, reads every phase as pre-cutover, and runs with the
gate off for its next ~230 tasks — permissively, and with nothing printed. The
comment defending the choice ("a project cannot have a different answer to it")
asserted the inverse of the truth. The value is now a **default**, overridable at
`workflow.closure.preserve-cutover-task`, with the residual stated in the code and
a backlog entry for the real fix: a CwF version stamped into each wf file by code
at MAP launch, which is a wf-format change and outside this task.

**Also applied, each from a single reviewer:**

- **The corroboration check accepted any tracked path in the repo** — `README.md`
  would have corroborated a lens. `c-` D7 explicitly asked for scoping to this
  task's reviews tree at the run key and the implementation omitted it. Now
  enforced by pattern, with TC9c covering a foreign task's report, a non-report
  path and a malformed run key.
- **A report that wrote but failed to stage printed `preserved`** on the very
  stdout the skills tell a model to copy pointers from, while the exit code said
  3 and the cause went to stderr — and it left a file behind, so the documented
  re-run then refused `destination-exists` with no way forward. The record now
  prints *after* the staging check, and a file that fails its length or staging
  assert is removed so the re-run can rewrite it.
- **The phase was taken from the marker with no cross-check.** `f` and `g` share
  one changeset marker, so a skipped or failed `g` changeset leaves `f`'s marker
  current and this round is filed under the wrong phase — and because the helper
  passes `run_epoch` into `classify_dir` it also bypasses `run_attribution`'s own
  phase-mismatch guard. `--phase` is now accepted and cross-checked, and both
  skills pass it.
- **The new helper had no `Bash(...)` allowlist entry**, so Step 8b would have
  raised a permission prompt on every exec phase until someone noticed.
- **The Step 8b prose was duplicated verbatim into two SKILL.md files** while the
  plan side did the opposite in the same diff — retiring its prose into the helper
  contract. The asymmetry was the argument. The step now lives once in
  `security-review.md` (hash-recorded, which the two SKILLs are not) with a
  pointer from each skill.
- **`security-review.md` still declared exactly one source for `.review`
  exclusions** while this diff added a second, and its "every exclusion is
  disclosed" sentence no longer held after the zero-count suppression. Both
  corrected, with the built-in list argued as *not* a second config source: it is
  a fixed list in a hash-recorded helper, so changing it is a manifest diff too.
- **`$REV_RE` was private while two callers respelled the literal** — the exact
  shape this task's own `$RUN_KEY_RE` relocation condemns. Exported.
- **The preserved path had two independent spellings**, the writer's and
  `plan-round-resolve`'s reader. Now one, `CWF::Common::preserved_report_path`.
- **`make_path` ran before the containment check**, so a symlinked task directory
  was followed before being refused. Containment is now checked twice: on the
  deepest existing ancestor before the `mkdir`, and on the run directory after it.
- **Two interpolated git backticks in the tests** (`docs/conventions/perl.md` bans
  the form and notes its validator does not scan `t/`, so review is the only
  catch). Both now `capture_git`.
- **`_tracked_set`'s argument list autovivified the caller's `%states`**, changing
  the shape of a structure returned to `closure_refusal` as a side effect of a
  tracked-ness check. Inert today; fixed anyway.
- **`closure_refusal` passed `undef` for the repo root**, so the two callers
  computed different corroboration answers about the same file. Resolved once,
  shared.
- **`script-hashes.json` carried ~200 lines of alphabetical churn** around 8
  substantive changes, because the first refresh script re-encoded the file
  `canonical`. Redone as a targeted in-place edit: 18 lines changed, not 249.
- **`session-hygiene.md`'s compaction preservation list was still plan-only**
  while the exec side now carries the identical exposure. Widened.

Two residuals went to the backlog rather than into this task: the wf-format
version stamp above, and three second-spellings (a shared tracked-path predicate,
a `docs_artefact_path` helper, and `O_CREAT|O_EXCL` for write-once by construction
rather than by check).

## Pass 2 Results

Two findings this task raised and did not fix in pass 1, fixed here on the owner's
instruction, plus what reviewing that fix turned up. Pass 1's record above is left
intact as the audit trail.

### The two carried findings

**1. The built-in `.review` prefix was hardcoded to `implementation-guide`.**
Fifty lines from a `base_path_checked` call doing the same job for the cap
discount. A project that configures `directory-structure.base-path` got **no
built-in exclusion at all**, and silently — a rule matching nothing emits no
disclosure line, so the context block reads identically to a run where it worked.
Now derived, with the literal as fallback and both emitted when they differ. The
fallback direction is deliberately not `doc_pathspec`'s: there, failing toward
no-exclude prevents a cap bypass; here the two prefixes can only ever match
preserved reports, so falling back to the literal cannot hide code from a
reviewer.

**2. `git add`'s exit status was discarded.** New `stage-failed`, distinct from
`not-staged`. Writing the test corrected the premise both the reviewer and I had
held: `git add` **errors** on an explicitly-named ignored path rather than
silently no-opping, so the `.gitignore` case was always a failed add. The existing
assertion was updated to the cause that is actually produced, and the vocabulary
now names the ignore case under `stage-failed` where it belongs.

### The index-lock problem, which the owner named and the fix had to answer

`stage-failed` is not a theoretical cause here: the harness runs git in the
background and takes `.git/index.lock`, so a legitimate round can lose to a
collision it had nothing to do with. The first cut made that worse — it deleted
the written reports and refused. Three changes:

- **A targeted retry.** One retry after a one-second pause, and only on a matched
  lock message. Not a pre-emptive sleep (that pays on every run to avoid a failure
  most runs never hit), not a backoff loop (a lock held past a second is not
  transient any more). The child's locale is pinned to `C`, because git translates
  those messages and `capture_git` scrubs `GIT_*` but not `LC_ALL` — without the
  pin the regex misses under any non-English locale and nothing says the
  mitigation declined to engage.
- **The file stays.** A report whose bytes are good is never deleted. Only a
  `size-mismatch` — a file that failed its own integrity assert, and so is
  evidence of nothing — is removed, and that `unlink` is now checked.
- **The re-run is made to work instead.** An occupant whose bytes are identical to
  what this run would write is re-staged rather than refused; only *different*
  bytes are `destination-exists`. That is what makes "never an overwrite" and "a
  re-run works" both true at once, which deleting the file only ever traded one
  for the other.

### What the pass-2 review changed

**The staging oracle was the wrong tool, and it was my own idempotency change that
made it matter.** `git status --porcelain` is a *difference* view: a tracked,
committed, unmodified path emits no record at all. Reading an absent record as
"not staged" meant a re-run at the same run key *after the checkpoint commit* —
which the idempotent-occupant branch deliberately supports — reported
`not-staged` for committed evidence and withheld the `preserved <path>` line the
skills tell a model to copy the `Report:` pointer from. A missing pointer is
exactly what stalls the anchor. Now `git ls-files -z`, which answers the question
actually being asked and is the same call `_tracked_set` makes, so the two
spellings that went in together are one.

**The probe's own exit status was unchecked** — the same guard I had just written
an argued comment about in `_tracked_set`, omitted in its sibling twenty lines
away. A failed probe was indistinguishable from "nothing is staged". New
`stage-unverified`, which is the *absence* of a claim rather than a claim about
the index.

**Also applied:** the built-ins moved into `declared_rules`, lazy, passing the
config the caller already read to `base_path_checked`'s third parameter — which
existed for this and had no production caller — deleting a file-scope array and
the six-line comment about the initialisation hazard that array was the sole cause
of, and stopping `--help` reading a project config. They now carry their own
disclosure class `builtin-review`, so a project that declared nothing is not sent
looking through its config for a rule it did not write. `review-report-preserve`
was hardcoding the task tree **twice** — in the file arguing against exactly that
— which would have refused `task-unresolved` on every round of a configured
project; now one derived lexical. `$RUN_KEY_ATOM` was split out of `$RUN_KEY_RE`
so the closure gate interpolates the grammar instead of respelling it (the anchors
were quietly turning one home back into three), and `@REVIEW_FAMILIES` does the
same for the family enum. `_wf_file_task_num` now calls
`CWF::TaskPath::parse_dirname`, whose own comment says a third reader in a third
file is what Task 265 removed. `_one_line` strips control bytes, matching the
sanitiser guarding the same sink. Three `§ "Heading"` citations I had authored are
now link form, per the convention that retired that form. The template's seeded
`exclude-paths.review` literals are **gone** — redundant with the built-in and
inert under a moved base-path — replaced by a note that documents the mechanism.

### Two causes with no test, annotated rather than faked

`stage-unverified` and `not-staged` have no test, and the reason is recorded in
`t/review-report-preserve.t`. I looked for a lever for the first and there is
none from outside the process: an unreadable HEAD, an unreadable object store and
a HEAD that is a directory all fail **both** `add` and the probe (128/128); a
dangling HEAD ref and an unreadable `refs/heads` fail **neither** (0/0). The
realistic trigger is transient. The alternative is a seam — an environment
variable that forces the probe to fail — which is new mechanism inside a
security-relevant helper existing only for a test. Not worth it. `not-staged` is
now a defensive branch with no known ordinary trigger, since the obvious candidate
turned out to be `stage-failed`.

An earlier draft of the `stage-unverified` test used a fixture that always
skipped. A test that always skips is worse than no test, because it reports as
coverage; it was replaced by the annotation above.

### Pass 2 Changeset Review

Run key `1443fb00d701-1788863462` — a second directory beside pass 1's
`1443fb00d701-1788860542`, same reviewed bytes, different run. That is the run key
doing what it exists for: both rounds are preserved, neither overwrote the other.

`changeset-context: present`, `run-attribution: ok`. Five reviewers, launched
manually on the full changeset per the owner's over-cap directive. Pass 1's
sections above are demoted to `###` prose so they no longer carry live states —
the sections below are the current record.

## Review: implementation-exec

### Security Review

**State**: findings

Summary: the shipped exclusions doc describes behaviour the code no longer has, and the staging probe's exit status is unchecked so a failed `git status` reports and then deletes reports that were successfully staged

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/changeset-reviews/implementation-exec/1443fb00d701-1788863462/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/changeset-reviews/implementation-exec/1443fb00d701-1788863462/best-practice.md`

### Improvements Review

**State**: findings

Summary: the derived base-path work skips the config-passing parameter the shared resolver already offers and pays for it with a file-scope constant, the new preserve helper hardcodes the task tree twice while its sibling derives it, and the closure gate re-spells the run-key and family grammars this same change relocated to one home

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/changeset-reviews/implementation-exec/1443fb00d701-1788863462/improvements.md`

### Robustness Review

**State**: findings

Summary: a `git add` lock-retry keyed on English git stderr goes silently inert under any other locale, and the staging check uses a diff view (`git status`) as an index oracle, so a re-run after the commit calls committed evidence not-staged and withholds its pointer

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/changeset-reviews/implementation-exec/1443fb00d701-1788863462/robustness.md`

### Misalignment Review

**State**: findings

Summary: the shipped exclusions doc still calls the built-in review-exclusion list two fixed literals in a hash-recorded helper after the code made one of them config-derived, so the agent-facing rule and the code now disagree

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/changeset-reviews/implementation-exec/1443fb00d701-1788863462/misalignment.md`

Every finding was applied. The robustness reviewer also noted that the worktree
had moved ahead of the changeset it was handed — the lock-retry and
no-unlink changes landed while it was reading — and reviewed the newer code,
which is the right call and is why its findings cite worktree lines.

### Pass 2 validation

- `prove -r t/` — **109 files, 2104 tests, all passing.**
- `.cwf/scripts/cwf-manage validate` — **OK**.
- One convention violation was caught and fixed properly rather than exempted: a
  `git status` mention in a diagnostic string tripped the `git_z` rule. The
  references now name the invocation with its `-z`.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
