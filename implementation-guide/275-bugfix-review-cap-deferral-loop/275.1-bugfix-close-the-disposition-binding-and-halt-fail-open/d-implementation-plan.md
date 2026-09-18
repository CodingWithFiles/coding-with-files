# Close the disposition binding and halt fail-open - Implementation Plan
**Task**: 275.1 (bugfix)

## Task Reference
- **Task ID**: internal-275.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.1-close-the-disposition-binding-and-halt-fail-open
- **Template Version**: 2.1
- **Review Anchor**: c6b57204011c16c3a308e96dbd8153a2cc345bba
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Execute `c-design-plan.md` D1–D8 test-first. The binding, the discharge record and the halt
refusal land in **one commit**, so no commit on this branch introduces a stricter binding
without its route out, or leaves the halt fail-open standing beside it.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskState.pm` — D1–D7:
  - new: `_task_num_of_path`, `_disposition_identity`, `_disposition_block`,
    `_disposition_state` (returns `verified` as well as `why`, D3 precedence below),
    `_validate_disposition_reason` (the disposition-local reason checks, shared by `set` and
    `clear`), `REFUSAL_DISPOSITION_UNVERIFIED` and its `closure_refusal_explain` entry (`:1137`);
  - changed: `_disposition_digest` and `_disposition_render` (checked named arguments),
    `_disposition_seal`, `_disposition_verify_digest`, `_wf_file_task_num`, `_judge_round`
    (4th return value), `closure_refusal` (D4 order), `$DISPOSITION_HEAD_RE` (`\A`, `/aai`,
    `Reviewed`), `$WINDOW_RE` (`/a`), `%DISPOSITION_TRANSITION`,
    `code_review_disposition_get`/`set`/`clear`, `use CWF::WorkflowFiles` (adds
    `phase_letter_of`);
  - comments rewritten: `:1400-1417` (transition table), `:1490-1502` (re-halt exemption),
    `:1682-1692` (digest scope, "runs to EOF"), `:2188` (completeness vs closure), and every
    comment naming a deleted symbol — `:684`, `:1382`, `:2509`, `:2561-2591`.
- `.cwf/scripts/command-helpers/cwf-record-code-review-disposition` — `--reason` optional with
  `--clear`; POD SYNOPSIS, DESCRIPTION, DIAGNOSTICS `3`.
- `.cwf/scripts/command-helpers/status-aggregator-v2.1` — JSON `code_review` (`:523-527`);
  text `DISCHARGED`, `phase` when windowless, `superseded:` suffix (`:557-561`).

### Supporting Changes
- `.cwf/docs/skills/security-review.md` — § "The over-cap halt": Review row (`:441`), `:446`,
  Gotcha 3 (`:464`), Gotcha 5 (`:466`), § "On resume" (`:454`), detects / does-not-detect (D8).
- `.cwf/docs/sandboxing.md` `:139-145` — states the binding is whole-file; false after this
  change. Rewritten to record scope and the two residual risks. Found at `d-`; not in the
  design's list.
- `.cwf/docs/glossary.md` — D8's new entries; amended `:900`, `:916`.
- `.cwf/docs/skills/retrospective-extras.md` Step 6a (`:34-45`) — `superseded`, `DISCHARGED`.
  **Not hash-registered**; registering it is parent S5 (275.2). Stated, not skipped.
- `.cwf/security/script-hashes.json` — re-record `TaskState.pm` (`:242`), helper (`:414`),
  `status-aggregator-v2.1` (`:484`), `security-review.md` (`:77`), `glossary.md` (`:167`),
  `sandboxing.md` (`:172`) in the commit that changes each.
- `t/lib/CWFTest/Fixtures.pm` — **new helper** `sealed_disposition($wf_path, $kind, %opt)`:
  writes through `code_review_disposition_set` with a canned valid window (or through `_clear`
  for `reviewed`). Also the one place a test obtains a parseable task directory for a
  disposition fixture.
- Tests: `t/task-state.t`, `t/closure-gate.t`, `t/cwf-record-code-review-disposition.t`,
  `t/checkpoint-anchor.t`, `t/fence-convergence.t` (`:7` comment and `:70/81` fixtures),
  `t/phase-set-consumers.t`.

- **Deletes**: _has_unreviewed_code_marker, _has_waived_code_review, _disposition_digest_line

**Out of scope, stated so it is not read as missed**: `security-review.md:431` and `:433`
argue from "the doc review has already recorded terminal lens sections" — Task 223 residue,
parent S5, 275.2. With the halt refusal unconditional they become over-explained, not wrong.

## Implementation Steps

**Ordering.** S0 (fixtures) is its own green commit and changes no production code. **S1, S2
and S3 land in one commit**: S1 makes every existing sealed record fail verification and needs
S3's `* → halted` as its route out; S2 depends only on S1's `_disposition_state` and closing the
halt fail-open in the same commit keeps the Goal true. S4 and S5 follow as separate commits.

**Cap.** Before committing S1–S3, run `security-review-changeset --wf-step=implementation-exec`
against the working tree and record the production count. S4 and S5 are the only separable
parts. **If S1–S3 alone is over the cap, the valve does not help**: stop, and the phase takes
the over-cap halt route to the owner like any other breach. Never defer unilaterally.

### S0: Fixture groundwork (own commit, no production change)
- [ ] **Patterns first**: `t/cwf-record-code-review-disposition.t`'s `create_task_dir`;
      `t/task-state.t` `disposition_file` (`:665-669`) and `t/closure-gate.t` `scratch_wf`
      (`:102-106`), both of which write into a **bare tempdir** — which `_task_num_of_path`
      cannot parse, so every writer test would refuse `<no identity>` once S1 lands.
- [ ] Move both builders under a parseable task directory (`<tmp>/<n>-bugfix-fixture/`);
      keep one bare-tempdir case to become S1's `<no identity>` test.
- [ ] Add `sealed_disposition` to `t/lib/CWFTest/Fixtures.pm`.
- [ ] **Build the unsealed-fixture list with `git grep -n 'Changeset Review — Code'` over `t/`**,
      not from a fixed list. Known at `d-` (≈20 sites in 6 files): `t/closure-gate.t` TC-46
      (`:676`, `:682`), TC-46b (`:703`, `:721` — asserts `ROUND_COMPLETE` for `(Waived)`), TC-46c/d/e,
      the no-false-refusal matrix (`:1004`); `t/task-state.t` `:872-873`, `:940`, `:947-948`,
      `:968`; `t/cwf-record-code-review-disposition.t` `:342-343`;
      `t/checkpoint-anchor.t` `:203`, `:219`, `:1435`; `t/fence-convergence.t` `:70`, `:81`;
      `t/phase-set-consumers.t` `:819`, `:825`.
- [ ] **Triage rule, per site**: a test *about something else* is re-sealed through
      `sealed_disposition`. A test *about* the absent-digest or tamper case stays hand-written
      and has its assertion inverted in S1. **A window test (`:940`, `:968`) is always re-sealed,
      never inverted** — inverting it to `<no digest>` would silently drop window coverage.
- [ ] Re-seal now where the current writer already produces a record the test accepts; mark the
      rest for S1. `prove -r t/` green. **Commit S0.**

### S1: The verified judgement and the binding (D1, D2, D3)
- [ ] **Patterns first**: `_disposition_locate` (`:1659`), `fence_map`'s return shape,
      `_wf_file_task_num` (`:2097`), `code_review_disposition_set`'s inline reason checks
      (`:1466-1483`).
- [ ] **Tests first** (`t/task-state.t`), marking those that fail against today's code:
  - in-record edit (reason, window, qualifier) → `<digest mismatch>`;
  - edit elsewhere → verifies; status line + review round + `## Actual Results` below →
    verifies; review-anchor field rewritten → verifies;
  - copy into another task, into its subtask, into a sibling phase → `<digest mismatch>`;
  - digest line removed → `<no digest>` (**fails today**); truncated block → `<no digest>`;
  - second fenced block, or second `digest` line → `<malformed>`; a second block holding a
    forged `superseded waived` → `<malformed>` and that entry `verified => 0`;
  - record last in a file with no final newline, then a non-heading line appended → verifies;
  - relative path → identity derived; bare tempdir → `<no identity>`;
  - **precedence**, one combined case each: bare tempdir + no digest → `<no identity>`;
    duplicated heading + second block → `<duplicated>`;
  - `set` (`--halt` included) and `clear` on a bare-tempdir path → refused, file byte-identical;
  - `_disposition_digest` / `_disposition_render` without `identity` or with an unknown key →
    croak;
  - reason beginning `window ` or `digest ` → refused by `set` and by `clear --reason`;
    `off_record_evidence_set`'s reason path unaffected;
  - window with Devanagari and with fullwidth digits → refused by the writer, `<no window>` in
    the reader (**fails today**).
- [ ] Extract `_task_num_of_path`; `_wf_file_task_num` calls it and strips.
- [ ] Add `_disposition_identity` (`File::Spec->rel2abs`, `phase_letter_of`).
- [ ] Add `_disposition_block` over the locator's `$fence`; delete `_disposition_digest_line`.
- [ ] Rewrite `_disposition_digest` and its comment.
- [ ] Add `_disposition_state`. **`why` is decided in this order, first match wins**:
      `<unreadable>` → `<duplicated>` → `<no identity>` → `<no digest>` → `<malformed>` →
      `<digest mismatch>` → `<no window>`. It sets `verified => 0` for every class except
      `<no window>`; **consumers read `verified`, never re-derive it from `why`**.
- [ ] Extract `_validate_disposition_reason` from `:1466-1483`, add the two prefixes; `set`
      calls it now, `clear` in S3. `_validate_reason` unchanged.
- [ ] `_disposition_seal`, `_disposition_verify_digest` over the new subs; writers refuse on
      `undef` identity before splicing.
- [ ] `$DISPOSITION_HEAD_RE` → `\A`, `/aai`, `Reviewed`. `$WINDOW_RE` → `/a`.
- [ ] `_judge_round`: state computed after `:1869`, returned 4th on every later path;
      `:1978-1989` read the state; delete the two predicates; rewrite `t/task-state.t:694-708`
      and `:992` against `_disposition_state`.
- [ ] `closure_refusal`: D4 step 2 (`REFUSAL_DISPOSITION_UNVERIFIED`, explain entry naming the
      class and the re-halt route); configured layer reads `kind`.
- [ ] Apply S0's marked inversions.

### S2: The halt refuses closure unconditionally (D4) — same commit
- [ ] **Tests first** (`t/closure-gate.t`): `ROUND_PARTIAL` + `(Halted)` → `code-review-halted`
      (**fails today**: closes); `ROUND_NONE` + `(Halted)` → refused; complete lens sections +
      `(Halted)` → refused; unclosed fence + `(Halted)` → `undecidable-fence`; unverified
      `(Halted)` → `disposition-unverified`; evidence-free + `(Halted)` → class and message
      unchanged.
- [ ] Move the halt clause from `:1053` to after D4 step 2.

### S3: Discharge and supersession (D5, D6) — same commit
- [ ] **Tests first** (`t/task-state.t`, `t/cwf-record-code-review-disposition.t`,
      `t/closure-gate.t`):
  - `--clear` on `(Halted)`, `(Deferred)` → `(Reviewed)`, verifying;
  - `--clear` on an honest `(Waived)` → 0, file byte-identical;
  - **`--clear` on a sealed `(Halted)` whose heading was edited to `(Waived)` → refused, does
    not return 0** (guards the verify-before-waiver order, `:1608-1613`);
  - `--clear` twice → exit `3`; `--clear --reason 'digest …'` → refused;
  - `(Reviewed)` + complete round → closes, anchor advances; + partial → closes, anchor held;
    + evidence-free → refused;
  - `(Reviewed)` is not a bar, not a configured `waived` match, not in `%REVIEW_TERMINAL`;
  - `(Waived)`, `(Deferred)`, `(Reviewed)` each `--halt` → `(Halted)`, closure refused;
  - waiver → halt → clear → halt → `superseded waived`, `verified => 1`;
  - edited `(Halted)`→`(Waived)` + `--halt` → `superseded waived unverified`; edited
    `(Waived)`→`(Halted)` + `--halt` → `superseded halted unverified`;
  - two successive unverified supersessions → tags not doubled; a malformed carried line dropped;
  - reader on `<digest mismatch>` carrying `superseded waived` → `verified => 0`;
  - duplicated section + `--halt` → refused, message names the hand-edit route;
  - a record sealed under the **pre-change** recipe, shaped like Task 275's `f-` record →
    `<digest mismatch>`; `--halt` succeeds; `--waive` after it succeeds (FR5).
- [ ] `%DISPOSITION_TRANSITION` per D6; rewrite the `:1400-1417` and `:1490-1502` comments.
- [ ] `_disposition_render` gains `superseded`; `set` carries forward and appends per D6.
- [ ] `clear` renders and seals `reviewed`, calls `_validate_disposition_reason` when a reason is
      given, returns per D6.
- [ ] `code_review_disposition_get` → `{kind, window, phase, why, verified, superseded}`.
- [ ] Helper: `--reason` optional with `--clear`; POD.
- [ ] Rewrite every remaining comment naming a deleted symbol (`:684`, `:1382`, `:2509`,
      `t/fence-convergence.t:7`) and `:2188`.
- [ ] **Gate for the S1–S3 commit**: cap measured (above); `prove -r t/` green; re-record
      `TaskState.pm` and the helper; chmod the helper to its recorded mode;
      `cwf-manage validate` clean; `git grep` the three deleted symbols → historical wf files
      only. **Commit S1–S3.**

### S4: Projections (D7)
- [ ] **Tests first** (`t/phase-set-consumers.t`): JSON `code_review` is `null`, and an object
      with no reason text (**fails today**: absent); text prints `DISCHARGED`, `phase <x>` when
      windowless, and the `superseded:` suffix with `unverified` tags.
- [ ] `status-aggregator-v2.1` JSON and text.
- [ ] `prove -r t/` green; re-record; chmod to recorded mode; `cwf-manage validate` clean.
      **Commit.**

### S5: Documentation (D8, FR7)
- [ ] `security-review.md`: Review row writes `(Reviewed)`; `:446` "never removed **silently**";
      Gotcha 3; Gotcha 5 unconditional; § "On resume" — an unverified record is re-halted, then
      routed; detects / does-not-detect beside "detection, not prevention".
- [ ] `sandboxing.md:139-145`; `glossary.md` per D8; `retrospective-extras.md` Step 6a.
- [ ] `git grep` installed docs for `workflow file as it stood`, `removes the bar`,
      `evidence-free` in the halt context, and `HALTED`/`REVIEWED` output wording.
- [ ] Re-record the three hashed docs; `cwf-manage validate` clean. **Commit.**

### Standing gates
- [ ] `prove -r t/` green at every commit. Never `cwf-manage recompute-hashes`; permission
      drift clamped with `fix-security` on sight; sha256 drift surfaced.

## Code Changes

### The digest

```perl
# Before: whole document, positional, absent line passes.
sub _disposition_digest { my ($lines, $skip_idx) = @_; ... for my $i (0 .. $#$lines) ... }
return 1 unless defined $idx;            # in _disposition_verify_digest

# After: record-scoped, identity-prefixed, terminator-normalised, checked keys.
my $buf = join "\n", $args{identity},
          map { my $t = $lines->[$_]; chomp $t; $t }
          grep { $_ != $args{skip} } $args{start} .. $args{end};
```

### Closure order

```perl
# After, in closure_refusal ($d is _judge_round's 4th value):
return _refusal(REFUSAL_UNDECIDABLE_...) if $round eq ROUND_UNDECIDABLE;   # 1
return _refusal(REFUSAL_DISPOSITION_UNVERIFIED, {class => $d->{why}})
    if $d && !$d->{verified};                                             # 2
return _refusal(REFUSAL_CODE_REVIEW_HALTED) if $d && $d->{kind} eq 'halted'; # 3
```

## Test Coverage
**See e-testing-plan.md for complete test plan.** Every step is test-first; the negative cases
are the substance.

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

## Plan Review — implementation

Plan revision reviewed: `9897188efd9d268280d17f4c88533e71dcc05474`
Run key: `9897188efd9d-1789471872`

Capture note: as at `b-` and `c-`, first captures stored post-hand-back acknowledgements; each
reviewer was resumed to re-emit; `run-attribution: ledger-absent`.

### Security Review

**State**: findings

Summary: untested security negatives — writers refusing a path with no task identity, and clear refusing a record whose heading was edited from Halted to Waived rather than returning 0 — plus the ASCII-only window regex landing a commit before its test

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/plan-reviews/implementation/9897188efd9d-1789471872/security.md`

### Best-Practice Review

**State**: no findings

Summary: implementation plan is consistent with the Perl best-practice sources; last phase's digest key-check and ASCII-safe heading-regex findings are both applied

### Improvements Review

**State**: findings

Summary: unsealed test fixtures that the new digest rule breaks are undercounted (about 20 sites in 6 files, not 8) and are re-sealed one by one where a single shared seal helper in the test fixtures library would serve; the closure-order code introduces an unlisted verification-failure predicate

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/plan-reviews/implementation/9897188efd9d-1789471872/improvements.md`

### Robustness Review

**State**: findings

Summary: record identity now requires a parseable task directory, but the test fixture builders write into bare temp dirs, so every existing disposition writer test will refuse; the unsealed-fixture list misses the no-false-refusal matrix and window tests; failure-class precedence is unstated; the cap is measured only after the unsplittable bulk commit

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/plan-reviews/implementation/9897188efd9d-1789471872/robustness.md`

### Misalignment Review

**State**: findings

Summary: an unlisted verification-failure predicate is left for each consumer to re-derive; the new window/digest reason refusal has no home, and clear's optional reason would miss the disposition-specific reason checks or copy them

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/plan-reviews/implementation/9897188efd9d-1789471872/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 275.1
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every step executed. S0 (fixture groundwork) first, then S1 test-first ahead of S3 as the
milestone ordering required, then S2, then S6's four fixes. The correction this plan carried
— named arguments, and identity from task number and phase letter only, overriding the
parent plan's positional signature and anchor sha — was implemented as stated, so exec had
nothing to arbitrate.

## Lessons Learned
Carrying the parent plan's self-contradiction forward as an explicit correction here, rather
than leaving it for exec, cost a paragraph and saved a decision under time pressure. The
plan's one gap was procedural: it specified measuring the window at each milestone boundary
but did not make that a step, so the measurement after S4/S5 was simply not run.
