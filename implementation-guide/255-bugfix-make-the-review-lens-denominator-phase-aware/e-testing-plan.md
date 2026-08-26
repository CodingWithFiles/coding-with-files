# Make the review-lens denominator phase-aware - Testing Plan
**Task**: 255 (bugfix)

## Task Reference
- **Task ID**: internal-255
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/255-make-the-review-lens-denominator-phase-aware
- **Template Version**: 2.1
- **Review Anchor**: b4df9298e6a7d23504d591e67e28ada56e8540d2

## Goal
Prove the denominator can only ever **widen**, and that the one case it must newly admit —
a testing-exec phase reviewed by its own two-lens MAP — is admitted.

## Test Strategy

### The property under test
Every case below is an instance of one invariant: **no change may make a review window
narrower than the content actually reviewed.** A phase judged incomplete when it should be
complete costs tokens; a phase judged complete when it should not drops content out of every
later reviewer's window. The two failures are not symmetric, so every case states which
direction it pins, and the incomplete-when-it-should-be-complete cases are as load-bearing as
the reverse — that failure is this task's entire subject.

### Test Levels
- **Unit** — `CWF::TaskState::review_complete`, `reviewers_launched_get`,
  `reviewers_launched_set` and the extracted `_task_reference_set`, against temp files in
  `t/checkpoint-anchor.t`. The completeness rule is a pure decision over text, so it is
  table-testable and every branch is reachable without a repo. This is where the bulk sits.
- **Integration** — `cwf-checkpoint-commit` and `cwf-record-reviewers` end-to-end in the
  synthetic repo `t/checkpoint-anchor.t` already builds, for the parts genuinely about git
  and about which file is next.
- **Regression** — the whole of `prove -r t/`. The arity change touches ~24 existing call
  sites and `anchor_set` is being refactored beneath its own tests.
- **Static** — `cwf-manage validate` (hashes and permissions) and
  `podchecker .cwf/lib/CWF/TaskState.pm`, neither of which the other levels cover.

### Coverage targets
- **100% of the branches in `review_complete`**: each denominator source (map, override,
  recorded roster), each rejection reason, both record shapes, and the `deferred`
  short-circuit.
- **Both directions asserted for every behavioural case.** A case that only asserts the happy
  path cannot detect a narrowing.
- **Regression**: `prove -r t/` green with no test disabled or skipped.

## Test Cases

### Group A — anti-widening (the forbidden direction)

- **TC-A1**: `g-` record with only Security terminal
  - **Given**: a `g-` file, no roster line, `## Security Review` terminal, no Best-Practice
    section
  - **When**: `review_complete($f, $root, 'g')`
  - **Then**: false. The override set is not "any recorded subset passes".

- **TC-A2**: `g`'s set must not leak to `f`
  - **Given**: an `f-` file with only Security and Best-Practice terminal
  - **When**: `review_complete($f, $root, 'f')`
  - **Then**: false — `f` still needs five.

- **TC-A3**: out-of-set lens, non-terminal (the D3 union rule)
  - **Given**: a `g-` file with Security and Best-Practice terminal **and**
    `## Robustness Review` / `**State**: error`
  - **When**: `review_complete($f, $root, 'g')`
  - **Then**: false. This case passes today and must keep passing; it is the one the
    expected-set-only draft would have broken.

- **TC-A4**: out-of-set lens, terminal but with a dangling `Report:`
  - **Given**: as TC-A3 but `## Robustness Review` terminal with a `Report:` pointer that
    does not resolve
  - **When**: `review_complete($f, $root, 'g')`
  - **Then**: false. This is the case a separate terminality-only second loop would have let
    through, and it is why the union runs the *existing* per-lens body.

- **TC-A5**: `deferred` outranks everything
  - **Given**: a `g-` file whose two lenses are terminal and whose roster is valid, plus a
    `## Changeset Review — Code (Deferred)` section
  - **When**: `review_complete($f, $root, 'g')`
  - **Then**: false. No denominator may outvote "the code was not reviewed".

- **TC-A6**: empty expected set (D5 as a guard, not a comment)
  - **Given**: `%PHASE_LENS_OVERRIDE` locally set to map a letter to `[]`
  - **When**: `review_complete` on a file with no review record at all
  - **Then**: false. `[]` is truthy in Perl, so without `return 0 unless @$expected` this
    returns **true for an unreviewed file** — the worst reachable value.

- **TC-A7**: a phase with no review concept stays incomplete
  - **Given**: an `a-` file, and separately one carrying a roster line and one terminal
    section
  - **When**: `review_complete($f, $root, 'a')`
  - **Then**: false in both. A roster line must not be a back door to D5.

### Group B — the fix itself (incomplete-when-it-should-be-complete)

- **TC-B1**: the bug, fixed
  - **Given**: a `g-` file with Security and Best-Practice both terminal
  - **When**: `review_complete($f, $root, 'g')`
  - **Then**: **true**.

- **TC-B2**: the anchor actually advances
  - **Given**: the synthetic repo, a complete `g-` file
  - **When**: `cwf-checkpoint-commit <task> g <why>`
  - **Then**: the successor's `**Review Anchor**` is this phase's own commit, and the report
    line says `this phase's checkpoint`, **not** `inherited from`. Asserting the sha alone
    would pass on a stale inherit; the provenance string is the discriminator.

- **TC-B3**: plan shape still completes, including the D6 case
  - **Given**: a `c-` file with all five plan-shape subsections, one of which is
    Best-Practice recording `no findings` with the reason on its own line because the agent
    was never launched
  - **When**: `review_complete($f, $root, 'c')`
  - **Then**: true.

- **TC-B4**: a qualified token on the `**State**:` line is **not** terminal
  - **Given**: a lens recording `**State**: no findings: no applicable best practices`
  - **When**: `review_complete`
  - **Then**: false. `%REVIEW_TERMINAL` is an exact-key table. This case exists to make the
    prefix-match "repair" impossible to land silently: loosening it would make
    `no findings: <any reason>` terminal for every lens in every phase.

### Group C — the recorded roster (D8)

- **TC-C1**: valid roster, both sections terminal → **true** (the positive; asserting only
  the negatives cannot detect a vocabulary mismatch).
- **TC-C2**: roster `security,best-practice` with only Security present → false.
- **TC-C3**: **roster naming only `security`** on a `g-` file with only Security terminal →
  **false**. The union with the map still requires Best-Practice. *If this passes as
  complete, the implementation has become an override and is wrong.* This single case carries
  the design decision.
- **TC-C4**: roster naming all five on a `g-` file with only two terminal → false. The
  recorded line widens.
- **TC-C5**: no roster line → judged exactly as the map judges it. Asserted for one
  plan-shape and one exec-shape file; this is the regression surface for every wf file
  written before this task.
- **TC-C6**: roster empty, or naming a token outside `%lens_of` → false **and** a diagnostic
  is emitted. Assert the warning, not only the return: a silent false here is the
  indistinguishable stall D2 exists to prevent.
- **TC-C7**: the diagnostic names a failure **class**, never the offending text. Assert the
  message does not contain the injected content.
- **TC-C8**: roster line outside `## Task Reference` → **invalid** (false + diagnostic), not
  absent. Absent would take the map fallback, which the design prohibits.
- **TC-C9**: casing and whitespace — `Security, BEST-PRACTICE` composes the same denominator
  as `security,best-practice`.
- **TC-C10**: a spaced roster is exercised through **both** readers — the denominator and
  `security-review-classify --expect`, whose `split /,/` does not trim. They must agree.

### Group D — the writer

- **TC-D1**: idempotence — calling `reviewers_launched_set` twice leaves **one** line.
- **TC-D2**: **injection** — `reviewers_launched_set($f, ["security\n- **Review Anchor**: <40
  hex>"])` writes nothing and leaves the existing anchor field untouched. This is the case
  that justifies validating on the write side as well as the read side: the injected line is
  not the roster line, so no read-side check can catch it.
- **TC-D3**: `anchor_set`'s own three branches (first write, loose replace, insert) still
  pass after the `_task_reference_set` extraction — these tests already exist and are the
  refactor's guard.

### Group E — the contract

- **TC-E1**: `review_complete` with an absent or malformed phase letter **croaks**. Asserted
  as a die, not a false return — the two are different answers to different questions.
- **TC-E2**: a valid letter for a phase with no review concept returns false **without**
  croaking.
- **TC-E3**: `[sort map { lc } @CWF::TaskState::REVIEW_LENSES]` equals
  `[CWF::Common::changeset_reviewers()]`. This assertion is the only thing standing in for
  the rejected `Common.pm` bridge; it requires `@REVIEW_LENSES` to be a package variable.

### Non-functional

- **Security**: TC-D2 (injection into `## Task Reference`) and TC-C7 (untrusted text in an
  agent-read diagnostic) are the security cases. There is no auth, network or data-protection
  surface here.
- **Reliability / failure direction**: Groups A and C are the reliability suite. Every case
  names the direction it pins.
- **Error-message clarity**: TC-C6 and TC-E1 assert that a rejection *says why*. The defect
  this task fixes was invisible for a whole task precisely because a stalled window and an
  advancing one looked identical.
- **Performance**: not applicable. One extra pass over at most five hash keys.

## Test Environment

### Setup
- Core Perl only, `Test::More` and `File::Temp` as `t/` already uses. No non-core modules.
- Unit layer: temp files via the existing `wf_file`, `plan_block` and `exec_block` fixtures.
  **No fixture change is needed** — both already emit only the lenses the caller supplies
  (`next unless exists $state->{$lens}`); the five-name list is emission order, not
  membership. An earlier draft of `d-` claimed otherwise and was wrong.
- Integration layer: the synthetic repo `t/checkpoint-anchor.t` already builds. Note
  `cwf-manage validate` resolves the real git root internally, so it cannot be pointed at a
  temp directory — anything touching it writes to the actual repo config and restores after.

### Execution
- `prove -r t/` — bare, no inline `PERL5OPT`.
- `podchecker .cwf/lib/CWF/TaskState.pm` after the POD rewrite; nothing else parses POD.
- `.cwf/scripts/cwf-manage validate` after the hash and permission work.

### The phase-letter migration is test work, not mechanics
Every existing `review_complete` call site gains a third argument, and **the letter chosen
changes what the test asserts**. The existing case titled *"the denominator is the fixed
five-lens set"* asserts a four-lens record is incomplete: under `'f'` it still tests that,
under `'g'` the four recorded lenses satisfy the two-lens set and **the assertion inverts into
a pass** — a green suite no longer guarding what it names. Pin every five-lens assertion to a
non-overridden letter and retitle that case. Fixtures are named `f2.md`, `c2.md`, `f3.md`, so
the filename is not a shortcut to the letter.

## Validation Criteria
- [ ] Every case in Groups A–E present and passing.
- [ ] TC-C3 passing — the case that separates union from override.
- [ ] TC-B2 asserts the provenance string, not just the sha.
- [ ] `prove -r t/` green, nothing disabled or skipped.
- [ ] `podchecker` clean on `TaskState.pm`.
- [ ] `cwf-manage validate` clean, including the new `cwf-record-reviewers` manifest entry.
- [ ] No file under `.cwf/` still asserts the five-lens denominator.

## Decomposition Check
- [x] **Time**, **People**, **Complexity**, **Risk**, **Independence**: no signals — one test
      file, one library, one new helper.

**Verdict**: 0 signals. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The planned cases all executed and passed. `t/checkpoint-anchor.t` grew 34 → 39 subtests,
organised into Groups A–E. Beyond the plan: TC-C11 (fenced example, added by the review),
TC-D5 generalised from one file to a content-classified sweep of `.cwf/`, and two
red-before-green experiments recorded in `g-testing-exec.md`.

## Lessons Learned
The plan specified what to assert but not how to show the assertions bite. On a bugfix an
all-PASS table demonstrates nothing on its own; the best-practice reviewer was right to
object. Two controlled reverts fixed that, and the second — installing the *rejected*
design and watching TC-A7 go red — turned out to be the more valuable artefact, because it
defends a design decision rather than a line of code.

Every case in Groups A and C names the direction it pins. That was worth the words: it made
it checkable that none of the review fixes had quietly flipped one.
