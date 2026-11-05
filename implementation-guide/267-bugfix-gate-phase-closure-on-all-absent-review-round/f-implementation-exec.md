# Gate phase closure on an all-absent review round - Implementation Execution
**Task**: 267 (bugfix)

## Task Reference
- **Task ID**: internal-267
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/267-gate-phase-closure-on-all-absent-review-round
- **Template Version**: 2.2
- **Review Anchor**: 350b8476edb2c47b0a2ff1e4742c91a31e1fa9d4
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

All nine steps executed, plus the two D9 steps (4b, 4c). See Actual Results below.

## Actual Results

### Step 1: The failing test first

- **Planned**: a fixture wf file for a phase with a recorded roster whose lenses are all
  `capture-absent`, closed through `cwf-checkpoint-commit`, asserting refusal; it must
  **fail** against current `HEAD`.
- **Actual**: added `TC-267-1` to `t/checkpoint-anchor.t`, reusing the existing
  `make_repo`/`run_checkpoint` harness. Against `HEAD` **all four assertions failed**:

  ```
  # Subtest: TC-267-1: a round in which EVERY reviewer was capture-absent refuses closure
      1..4
      not ok 1 - closure is refused with the documented exit code
      not ok 2 - and the refusal names the condition
      not ok 3 - the wf file is byte-identical: the gate runs BEFORE the status write
      not ok 4 - and nothing was committed
  ```

  That is the defect in full: exit 0 rather than 4, no refusal message, the file rewritten
  to `Finished`, and a commit made. After Steps 2–6 all four pass.
- **Deviations**: one, in the test rather than the code. The initial assertion looked for
  the literal token `evidence-free` on stderr; the implemented message says *"the review
  round produced no evidence"*, which is what an operator can act on. The assertion was
  changed to match the message rather than the message changed to match the assertion —
  the class name is an internal identifier and does not belong in operator prose.

### Step 2: `CWF::TaskState` — vocabulary and judgement

- **Planned**: nine constants; `_judge_round` extracted from `review_complete` preserving
  five guards in order; the recorded-launch test replacing `%PHASE_BEARS_REVIEW`; the loop
  changed from early-return to a tally; `review_complete` rewritten as
  `_judge_round(...) eq ROUND_COMPLETE`; `review_round_state` added.
- **Actual**: done as planned. **Ten** constants, not nine — `REFUSAL_CONFIGURED_STATE`
  from Step 4b makes five refusal classes. The five guards run in the planned order and
  each returns `ROUND_UNDECIDABLE`; the empty-lens-set guard is ordered before the launch
  test, as specified, and `TC-15` proves it still fires with terminal sections present.
  `_lens_corroborated` was extracted as a named sub so the two terminality notions —
  bare `%REVIEW_TERMINAL` membership, and membership *plus* corroboration — are two
  readable call sites rather than two branches of one loop.
- **Deviations**: `_judge_round` returns `($round, \@lines, \%states)` rather than the
  round alone. `closure_refusal` needs the fence state, the marker and the recorded states
  from the **same read** that produced the judgement; returning them is what makes the
  "one read" rule enforceable rather than aspirational.

### Step 3: `CWF::TaskState` — the marker

- **Planned**: `_marker_digest`, `off_record_evidence_get`, `off_record_evidence_set`,
  with the caller-side reason guard.
- **Actual**: done. The digest is the first 12 hex of SHA-256 over the file's lines with
  the marker's own line removed. The reason guard croaks on any C0 control character,
  `\x{2028}`/`\x{2029}`, a `/\A- \*\*/` shape, a blank reason, and anything over 200
  characters — one anchored class covering the line-forging, ANSI-escape and Unicode-
  separator cases together.
- **Deviations**: two, both corrections rather than simplifications.

  1. **`off_record_evidence_set` takes `($file_path, $reason)`, not
     `($file_path, $digest, $reason)`, and computes the digest itself.**
     `_task_reference_set` **normalises line terminators** on the way through
     (`_read_normalised_for_write` → `_write_normalised`). A digest computed by the caller
     from its own `_read_lines` therefore describes the file *before* normalisation, and
     on a CRLF file the marker would have been stale the instant it was written — the
     helper would have recorded an exemption that could never validate. Computing it from
     the same normalised lines the write is about to produce is the only shape in which a
     freshly recorded marker is guaranteed to validate. It costs one extra read on the
     **write** path; the "one read" rule is about the **judgement** path, where two reads
     can disagree about whether a phase may close.
  2. As a consequence the marker helper no longer reaches into
     `CWF::TaskState::_marker_digest` from outside the module. `d-` Step 7 had it calling
     a private sub across a module boundary; the two-argument signature removes both the
     private reach and the third argument a caller could get wrong.

### Step 4: `CWF::TaskState` — the composed answer

- **Planned**: `closure_refusal($file_path, $phase_letter)` — two arguments, no
  `$repo_root` — returning `undef` or a `REFUSAL_*` class, from one read.
- **Actual**: done, with the POD line recording why the signature differs from its
  siblings. The `$repo_root`-independence claim is **asserted**, not just argued: the
  `no-root` row of the no-false-refusal matrix passes `undef` and expects closure.
- **Deviations**: it returns `($class, \%detail)` in list context (`_refusal` centralises
  the scalar-or-pair shape). D9's `configured-state` message must name the lens and the
  token, and the evidence-free message names the roster; a bare class cannot carry either.
  Scalar context still yields the class, so `my $c = closure_refusal(...)` reads as `d-`
  wrote it.

### Step 4b / 4c: the strictness knob (D9)

- **Planned**: `REFUSAL_CONFIGURED_STATE`; `_refuse_on_state()` as the one cached,
  validated read of `workflow.closure.refuse-on-states`; the `carp`-and-degrade rules
  including the unparseable-config case; the single extraction; the `deferred` second
  clause; the domain being the denominator and never the roster; floor first, then the
  knob, with the marker consulted only on the evidence-free branch.
- **Actual**: all of it, and every listed property has a test (Group H, TC-40…TC-51).
  The match rule is implemented **as stated** — equality, or the token followed by a
  non-alphanumeric — and `TC-42` exercises every separator the corpus actually uses
  (bare, `—`, `.`, `,`, `(`, `→`). `%REVIEW_TERMINAL` is untouched, with `TC-50` as the
  regression guard.
- **Deviations**: one, and it is a fidelity correction. `d-` describes `_judge_round`
  returning each lens's "whole value *and* its bare token". A greedy `[a-z-]+` token
  extraction and the stated match rule **disagree** — on `findings-ish` the rule says
  match (token followed by a non-alphanumeric) and the extraction says no match. The
  stated rule is implemented directly, in one private `_state_matches`, and no "bare
  token" string is materialised. There is still exactly one parser and one walk, which is
  what the "single extraction" bullet was protecting.

  **Supporting change not in `d-`**: `CWF::WorkflowFiles::config_file_present` (plus
  `_config_search_paths`, extracted from `load_config`). D9 requires a `carp` when
  `load_config` returns `undef` *while a config file exists on a search path*.
  `load_config` alone cannot answer that, and duplicating its six-path list inside
  `TaskState` would have been a second copy of a fact `WorkflowFiles` owns.

### Step 5: `CWF::WorkflowFiles`

- **Planned**: `phase_letter_of`, beside `phase_stem_of`, same optional `.md`, added to
  `@EXPORT_OK`, derived from the same pattern rather than a second regex.
- **Actual**: done. `$PHASE_NAME_RE` was hoisted to a file-scope lexical and both subs now
  read it, so the naming convention has one pattern rather than two. `TC-39` covers all
  ten letters with and without `.md`, `k-`, a non-phase-shaped name, a path separator and
  `undef`.
- **Deviations**: none.

### Step 6: The two enforcement points

- **Planned**: `cwf-checkpoint-commit` gated before `status_set` using the already-
  validated `@ARGV` letter; `cwf-set-status` gated on all three conditions; both wrapping
  the call as `eval { …; 1 } or do { … }` with a thrown error refusing and `exit 4`.
- **Actual**: done. `cwf-set-status`'s containment test uses
  `CWF::TaskPath::task_type_of(dirname($file))` — the canonical strict dirname sniff, a
  pure string test, not a fourth copy of the pattern. `TC-34` asserts all three
  pass-through conditions, including a phase-shaped file **outside** a task directory.
- **Deviations**: two, both recorded rather than smoothed.

  1. **`cwf-set-status` now imports `CWF::TaskPath`**, which itself imports
     `CWF::Common`. `TC-35` asserts what `e-` specified — this script's own source
     imports no `CWF::Common` and spawns nothing — and that holds. The honest statement
     is that the script already reached `find_git_root` transitively before this task, via
     `status_set` → `_ensure_status_map` → `load_config`; the plan's "no subprocess" bound
     is about what this script adds, and it adds none.
  2. **The thrown-error path is not reachable from either script today.**
     `cwf-checkpoint-commit` validates `$letter` from `@ARGV` at parse time and
     `cwf-set-status` only calls the gate once `phase_letter_of` has returned a letter, so
     no argument either script can be given makes `closure_refusal` croak. Both wrap it
     anyway — defence in depth for a future caller or a change inside the module. `TC-32`
     therefore asserts the croak directly and states in the test why the integration path
     cannot be driven to it, rather than fabricating a fixture that reaches it.

  **Shared message body.** `closure_refusal_explain` was added to `CWF::TaskState` and
  both scripts append it to their own lead-in ("refusing to close 'f' — …", "refusing to
  set 'Finished' on <file> — …"). `d-` called for a per-script table keyed off the
  constants; two copies of the *remedy* text — the part an operator acts on — is exactly
  what drifts, so the dialect stayed per-script and the body was shared. The
  `use constant` hash-key trap is handled with `CONSTANT() =>` throughout, and `TC-27`
  asserts every class yields a non-empty, distinct message, which is where that trap
  fails.

### Step 7: The marker helper

- **Planned**: `.cwf/scripts/command-helpers/cwf-mark-off-record-evidence`, copying
  `cwf-record-reviewers`' shape; repo root resolved here; refuse unless the round is
  `ROUND_EVIDENCE_FREE`, naming the state; both outcomes printed distinctly; neither
  echoing the reason; `chmod 0500`.
- **Actual**: all of it. `TC-36` drives the refusal once per `ROUND_COMPLETE`,
  `ROUND_PARTIAL` and `ROUND_NONE` — which is also those two tokens' reachability case,
  as `d-` intended. `TC-37` asserts the two outcomes are distinguishable and that neither
  echoes the reason, using a sentinel so the assertion cannot pass vacuously.
- **Deviations**: the digest is not computed here (see Step 3).

### Step 8: Documentation

- **Planned**: the normative statement in `checkpoint-commit.md`; its Manual Procedure
  step 1 rewritten to `cwf-set-status`; one cited gist each in `security-review.md` and
  `plan-review.md`; a `glossary.md` entry cross-referenced from `acknowledgement`; the D9
  key documented in `checkpoint-commit.md` and added to `CWF-PROJECT-SPEC.md`; a clause
  naming the knob in both exec SKILLs.
- **Actual**: all of it. `checkpoint-commit.md` gains a "The closure gate" section
  carrying the definition, the stated boundary, the stop-and-ask instruction with the
  anti-rationalisation sentence, the marker's meaning and its single-use binding, and the
  knob with its union-not-replace rule. The Manual Procedure's step 1 now runs
  `cwf-set-status` and says why: editing the status by hand would have made the
  "reference" procedure the documented way around the gate. The glossary entry is
  cross-referenced **from** `acknowledgement`, stating the distinction at the point of
  confusion — an acknowledgement says where a report is, a marker says why there is none.
- **Deviations**: none. Confirmed again that **neither exec SKILL is in
  `script-hashes.json`**, so those two edits fired no sha256 mismatch and needed no
  manifest step — as `d-` Step 8 records, and contrary to a plan-review reviewer's claim.

### Step 9: Registration and validation

- **Planned**: `cwf-manage validate` after every hashed-file edit, permission drift
  fix-on-sight; the manifest updated through the documented per-entry path; no
  `.claude/settings.json` edit.
- **Actual**: `validate` fired **8 violations**, every one expected and attributable:
  seven sha256 mismatches on files this task authored changes to
  (`glossary.md`, `plan-review.md`, `security-review.md`, `TaskState.pm`,
  `WorkflowFiles.pm`, `cwf-checkpoint-commit`, `cwf-set-status`) and one **permission**
  violation on `cwf-set-status` (0700, excess 0200 — the Write tool's mode).

  The permission violation was fixed on sight with `cwf-manage fix-security`. The seven
  sha256 entries were refreshed one at a time from `sha256sum`, never by a blanket
  recompute. Two **new** entries were added: `cwf-mark-off-record-evidence` (0500) and
  `skill-doc-checkpoint-commit` (0444) — the latter verified absent from the manifest
  before this task, as `d-` predicted. A second `fix-security` clamped the newly recorded
  `checkpoint-commit.md` from 0600 to 0400. `cwf-manage validate` now reports **OK**.

  No `.claude/settings.json` edit: `cwf-claude-settings-merge`'s `partition_manifest`
  derives the `Bash(...)` allowlist entry for the new helper from its manifest entry.
  The owner runs the merge at their convenience; it affects whether the helper prompts,
  not whether the gate works.
- **Deviations**: none.

## Test results

`prove -r t/`: **102 files, 1812 tests, all successful.**

`t/closure-gate.t` is new: 26 subtests covering Groups C–H and the whole no-false-refusal
matrix. `t/checkpoint-anchor.t` gains the round taxonomy (TC-2…TC-15) and the Step 1
regression case, and runs 43 subtests.

**A pre-existing failure, resolved rather than inherited.** Measured at `HEAD` before any
change: `t/cwf-manage-fix-security.t` failed 2 of 13 (tests 1 and 9). The cause was the
working-tree permission drift on `cwf-set-status` (0700 against a recorded 0500) — the
same drift `validate` reported above. Clamping it fix-on-sight cleared both. This is
recorded as evidence rather than as a claim: the failure was measured before the work, the
cause identified, and the suite is green after.

**The over-cap assumption, settled.** `e-`'s no-false-refusal matrix left one row as an
assumption: whether an over-cap round records a non-terminal state for a lens it did not
launch, which would make the gate fire on a legitimate round. Read from the over-cap
branches of both exec SKILLs rather than imagined: they record five **terminal**
`no findings` sections plus a separate `## Changeset Review — Code (Deferred)` section.
The round is therefore `partial`, not `evidence-free`, and closes. The matrix row is built
from that shape and passes.

## Changeset Reviews

The changeset breached the production-line cap (1323 > 1000), so per the deferred-docs
contract all five reviewers ran on the **1204-line docs portion** and the code review is
deferred to a smaller changeset. `changeset-context: present`.

All five returned `findings`, and all were acted on. Three converged independently on the
same code defect, which is recorded below as the substantive outcome of this round.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/changeset-reviews/implementation-exec/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/changeset-reviews/implementation-exec/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/changeset-reviews/implementation-exec/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/changeset-reviews/implementation-exec/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/changeset-reviews/implementation-exec/misalignment.md`

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: deferred

cap exceeded: 1323 production lines > 1000

The docs half was reviewed in full; the code half is deferred to a smaller changeset, never
silently passed. `g-testing-exec`'s changeset starts from this phase's checkpoint, so the
code lands in that window.

## What the review changed

**One code defect, fixed.** `_refuse_on_states` (renamed from the singular
`_refuse_on_state`) degraded the **whole list** to `[]` on the first unrecognised entry, as
`c-` D9 and `d-` Step 4b both specified. Security, robustness and best-practice each
reached the same conclusion independently: that is fail-open on a security gate's
configuration, in the single most likely operator error there is —
`["findings", "not-a-state"]` silently stopped refusing on `findings` too, leaving a
project that *had* configured strictness quietly back at the floor. Per-entry degrade is
strictly stricter and free. The diagnostic now names the entry's **index** and the expected
vocabulary, never the offending value. `TC-40b` is the new case; every TC-40 sub-case was a
one-entry list, so the partial-list loss had been unobservable.

**One overclaim of mine, corrected.** Step 4 above originally read *"The `$repo_root`-
independence claim is **asserted**, not just argued"*. It is not, and two reviewers showed
why from this task's own diff: `_refuse_on_states` reaches `load_config`, which resolves a
git root from the process's **cwd**. Root-independence is a property of the **floor** —
which is all `closure_refusal`'s two-argument signature needs — not of the whole function,
and the `no-root` matrix row exercised nothing. `c-` D9 had already retracted the blanket
claim; `e-` and `f-` then restated it. Corrected in the POD, in `e-`'s matrix, and in the
test comment, and two residuals the retraction left unstated are now named in `c-` D9: a
root resolving to a *different* repository reads that repository's setting with **no
diagnostic at all** (a parseable config was found), and the config cache is unkeyed, so the
safe-direction argument is conditional on one root per process.

**One test-plan defect that would have hidden a whole group.** `e-`'s pass bar still read
`TC-2…TC-39` after Group H (TC-40…TC-51) was added — so a green run of the old range
satisfied the criteria with the entire knob group unrun, and that is the group `e-` itself
flags as not re-reviewed. Widened to `TC-2…TC-52`. `TC-27`'s "four `REFUSAL_*` classes"
was likewise stale at five, on the one checklist whose purpose is exhaustiveness and on the
exact class where the `use constant` trap would land.

**Two new test cases**: `TC-40b` (above) and `TC-52` — `closure_refusal`'s two contexts
agree on the class. The module had acquired two context-sensitive returns and tested one;
the contract is now in the POD as well, where the interface it changes actually lives.

**Documentation corrections.**

- The **echo rule was justified by provenance, and provenance does not hold.**
  `cwf-project.json` is in neither `script-hashes.json` nor `install-manifest.json`, so
  "owner-written config" is an assumption about who last wrote an unprotected file that
  nothing verifies. The bound that actually holds is **set membership** against a closed
  four-token vocabulary. This matters for the planned widening, whose key space is open and
  whose diagnostics the forward-compat note already plans to have echo *unrecognised*
  names — the one class the closed-set bound excludes. Restated in `c-` D9 and `d-` Step 6,
  with a fourth fixed forward-compat property: any widened key space is echoed only after
  validation against a closed set, otherwise named by class or position.
- **"closure gate" was a term collision.** The glossary already used the phrase for
  `CWF::SubtaskGate`'s *task*-terminality decision. Added a `## closure gate` entry using
  the glossary's own idiom for an overloaded word (the **"Second, unrelated sense."**
  paragraph, as `provenance` carries), separating a phase's review evidence from a task's
  children.
- **Four new cross-doc references used a retired form.** `docs/conventions/cross-doc-references.md`
  retired `§ "Heading"` and the prose `section "…"` variant in Task 253 in favour of a
  markdown link. The prose form is followable in no rendered view *and* invisible to
  `CWF::Validate::SectionRefs`, so a later rename of that heading would go uncaught. All
  four converted.
- **A merge rule for a tier system that does not exist** was published into the shipped
  `checkpoint-commit.md`. Union-not-replace is a real forward-compatibility commitment, but
  a user reading that doc cannot observe, exercise or violate it while there is one tier.
  Trimmed to what today's flat list does, with the commitment kept in `c-` D9 where it is a
  design record.
- **Two false claims in `c-`**: `wf_step_setting` "has no callers" (it has two, in its own
  module — the *dying* `read_config` half of that rejection was always the substantive
  half), and a duplicated `CWF::TaskState` component bullet whose newer half already
  described a "bounded token extraction" that Step 4b records as deliberately not built,
  sitting beside an older half still promising `%PHASE_BEARS_REVIEW`. Folded to one bullet,
  both claims corrected.
- **The diagnostic catalogue** listed only the two scripts' refusal lines. The module's own
  `carp`s — the two new degrade messages *and* the pre-existing roster one — are now in it.
- **`d-` Step 8's "Do not add one"** (on the exec SKILLs' absence from `script-hashes.json`)
  read as *coverage is adequate*. Reworded to the accurate statement: no manifest step is
  possible today because the whole SKILL class is unregistered.

**Two findings recorded rather than fixed**, both filed on the BACKLOG:

1. **The SKILL class is entirely unregistered** — zero entries in `script-hashes.json` and
   zero in `install-manifest.json`. Pointed, because this task registers
   `checkpoint-commit.md` for carrying the gate's normative contract while the two files
   that tell an agent to honour it get nothing, and `cwf-manage validate` is allowlist-based
   so a silent revert produces no diagnostic. The scope is the class, not two files.
2. **`_has_deferred_code_review` scans the whole file** while its sibling
   `_collect_review_states` reads only the last block. Harmless before D9 (deferred → partial
   → closes); with `deferred` configured it refuses, and a `configured-state` refusal is not
   markable. Currently a boundary rather than live damage — the documented retention rule
   produces `## Plan Review` blocks, which carry no `## Changeset Review` heading — so it is
   recorded rather than fixed inside a function whose scope also feeds the review anchor.

**One finding discharged by inspection**: best-practice #5 asked whether the exec-SKILL
clause names the *observable consequence* rather than asking an agent to condition on
config it cannot read. It does — "`cwf-checkpoint-commit` exits 4 and writes nothing".

**One reviewer observation not acted on**: `e-` TC-5 calls the colon-qualified
`capture-absent: …` form "the form `plan-review.md` prescribes" while `c-` D9 calls that
same example a self-contradiction to be backlogged. Both are true of different sentences in
that document; the backlog entry filed during the design phase owns the reconciliation, and
behaviour is fail-safe either way.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked — nothing deferred

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
**`use constant` names are inlined subs, so a bare hash key autoquotes to the literal
constant name.** Every table in the new code uses `CONSTANT() =>`. The failure mode is silent
and total — the table is built with the wrong keys and every lookup misses — which is exactly
the shape a gate must not have.

**A normalising writer and a caller-computed digest cannot coexist.** `_task_reference_set`
normalises line terminators on write, so a marker digest computed by the caller would be
stale on a CRLF file the instant it was written. `off_record_evidence_set` computes it itself
from the normalised lines. Found by reading the writer rather than by a failing test — the
repo has no CRLF fixture that would have caught it.

**I narrowed a refuted claim instead of re-deriving it.** Two reviewers refuted the
root-independence claim; this phase corrected it to "the floor only" with the residual named
as "a different repository" — shrinking the wording to fit the counter-example that had just
been shown. `g-` showed that was still too narrow. Re-read the source, then write the test.

**A reviewer claim was refuted from source, correctly.** Security asserted both exec SKILLs
are hash-registered; a grep over `script-hashes.json` shows the whole skill class is
unregistered. Acting on it would have added a phantom hash-update step. Reviewer output is
data, and that cuts both ways.
