# Close the disposition binding and halt fail-open - Implementation Execution
**Task**: 275.1 (bugfix)

## Task Reference
- **Task ID**: internal-275.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.1-close-the-disposition-binding-and-halt-fail-open
- **Template Version**: 2.2
- **Review Anchor**: ead017ff45909f37be5b64950715ba418d6b2cda
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met (subtask gate passed; baseline `prove -r t/` green, 110 files / 2142 tests)
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

S0 fixtures → S1+S2+S3 (one commit) → S4 projections → S5 docs, each a green commit.

| Step | Commit | Suite |
|---|---|---|
| S0 fixture groundwork | `842d440c` | 110 / 2142 pass |
| S1+S2+S3 binding, halt refusal, discharge and supersession | `6d12cb0e` | 110 / 2167 pass |
| S4 projections | `681ad162` | 110 / 2169 pass |
| S5 documentation | `c04b953f` | 110 / 2169 pass |

`cwf-manage validate` OK after each hash re-record. Recorded hashes matched the committed files before every re-record, so no drift was smoothed.

## Step Results

### S0: Fixture groundwork
- **Planned**: builders under a parseable task directory; `sealed_disposition` helper; triage the unsealed fixtures (re-seal unless the test is about the absent-digest or tamper case; window tests always re-sealed).
- **Actual**: `disposition_file` and `scratch_wf` build `1-bugfix-fixture/`; `sealed_disposition` added to `t/lib/CWFTest/Fixtures.pm`. Re-sealed: closure-gate TC-46, 46b, 46c, 46d, 46e and the matrix over-cap row; checkpoint-anchor TC7 and the TC-8 row; fence-convergence's live deferral; phase-set-consumers TC-26's waiver; task-state's windowless record (as a windowless halt). Kept hand-written: duplication fixtures, fence-convergence's fenced example, cwf-record's exit-2 case.
- **Deviations**: task number `1`, not `275`, in the fixture directory, so report-preservation vintage stays pre-cutover as the bare tempdir's `undef` was. phase-set-consumers TC-26's windowless `(Deferred)` kept hand-written and inverted in S1 to `<no digest>`: the test is about surfacing an unverifiable record, which that class states better than `<no window>`.

### S1+S2+S3: Binding, halt refusal, discharge and supersession
- **Planned**: D1–D6 per `d-` S1–S3, tests first, one commit.
- **Actual**:
  - New in `TaskState.pm`: `_task_num_of_path`, `_disposition_identity`, `_disposition_block`, `_disposition_state` (`verified` plus `why`, precedence as planned), `_disposition_check_args`, `_disposition_text`, `_disposition_require_identity`, `_disposition_require_verified`, `_disposition_carry`, `_validate_disposition_reason`, `REFUSAL_DISPOSITION_UNVERIFIED` and its explain entry.
  - Deleted: `_has_unreviewed_code_marker`, `_has_waived_code_review`, `_disposition_digest_line`, and `_disposition_verify_digest` (replaced by `_disposition_require_verified`). The `git grep` for the deleted symbols is clean outside historical wf files.
  - `closure_refusal` follows the D4 order. `_judge_round` computes the state after the fence check and returns it on every later path.
  - Helper: `--reason` is optional with `--clear`; POD updated.
  - **Failing-first evidence**, run against the S0 library with a scratch probe:
    - TC-5a: digest deleted → closes; `review_complete` 1.
    - TC-12a: partial round + `(Halted)` → closes; complete round + `(Halted)` → closes.
    - TC-28: Devanagari window accepted by the writer.
    - All pass after the change.
  - **Cap** measured on the working tree before committing: 930 production lines, cap 1000.
- **Deviations**:
  1. **Encoding defect found and fixed.** The path from `@ARGV` under `-CA` carries the UTF-8 flag, and the module's own read yields bytes. Joining the identity with byte lines before encoding hashed the heading's em dash double-encoded, so an honest record verified in-process but failed in `cwf-set-status`. It surfaced as four closure-gate failures. The fix encodes each piece separately, and a regression test pins it.
  2. `_disposition_seal` takes `($lines, $file_path)` and re-locates the record through the reader's locator and block rule, rather than taking indices. The seal and the verification then read one extent.
  3. `clear` carries the existing window into `(Reviewed)`.
  4. TC-10's refusals exit `1` (kind `usage`), not `2` as `e-` wrote, matching every existing reason refusal.
  5. TC-5(b): a deleted closing fence reads `<no digest>`, but closure refuses at the unclosed-fence floor first (D4 step 1). Asserted as refused, with the class checked on the reader.
  6. closure-gate TC-46b's last assertion was inverted: a halt under a configured `deferred` now refuses as a halt.
  7. The halt transition over routes changed two tests that had asserted the old refusal (task-state transitions; cwf-record exit 3). Both now assert the new behaviour and the carried `superseded` line.

### S4: Projections
- **Planned**: JSON `code_review`; text `DISCHARGED`, `phase <x>` when windowless, `superseded:` suffix.
- **Actual**: as planned. JSON is copied field by field, with `verified` as JSON booleans. TC-30 failed first: no `code_review` object. TC-31 failed first: `REVIEWED` was printed.
- **Deviations**: none.

### S5: Documentation
- **Planned**: `security-review.md`, `sandboxing.md`, `glossary.md`, `retrospective-extras.md`; AC11 grep.
- **Actual**: as planned. The binding section in `security-review.md` states what is detected and what is not.
- **Deviations**:
  - `checkpoint-commit.md` § "An over-cap halt is refused here too" was added. It described the halt refusal as evidence-free only, and the plan's own AC11 grep found it.
  - The helper's header comment still said "bound to the file as it stood" and was corrected.
  - AC11 grep residue:
    - the "as it stood" hits left are all about the off-record evidence **marker**, whose binding is still whole-file, which is correct;
    - `security-review.md` Over-cap guidance "If there is no `# breach ` line" and "The halt bar is written **before** the SKILL stops": out of scope per `d-` (Task 223 residue, 275.2).

### Owner decisions recorded
- 2026-09-15: the owner accepted the two residual risks the binding cannot detect: whole-section deletion, and same-file replay of an earlier honest record. They are pinned by TC-27 and stated in `security-review.md` and `sandboxing.md`.

## Blockers Encountered

**Over-cap halt at Step 8.** The phase changeset, `ead017f..worktree`, measures 1140 production lines against a cap of 1000, across 19 files. No reviewer was launched, and the halt is recorded below. S1–S3 alone measured 930 before its commit. The four docs and the aggregator added in S4 and S5 count as production, and the combined window was not measured again before S4 and S5 were committed. That second measurement was where the plan's release valve (S4/S5 separable) could still have been used.

**Resolved by the review route.** The owner raised the project cap to 2000 on 2026-09-16 (a standing policy decision, recorded as such), the phase re-measured at 1127, and the five-lens round ran on the whole changeset. The bar was then discharged with `--clear` on the strength of that round — not by the threshold having moved. The section below is the round; the three lenses that flagged the cap raise are answered there.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (subject to changeset review below)
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed (deviations above)
- [x] No planned work deferred without user approval
- [x] If work deferred: none

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Changeset Review — the round, and what was done with it

Run key `ead017ff4590-1789541544`, over `ead017f..worktree` (1127 production lines, cap 2000).

**Capture note.** The security reviewer's first stop stored its post-hand-back
acknowledgement (`Report delivered.`, 17 bytes) instead of its report, so the
classifier read it as `error`. The reviewer was resumed and asked to re-emit;
the second capture upgraded it to `findings`. The other four captured their
reports first and had their acknowledgements refused as non-upgrades, which is
the monotonic rule working. Same defect as the three plan rounds; see the
`BACKLOG.md` entry on the capture hook. `run-attribution` read `ledger-absent`
on the second reconcile, because resuming an agent is not a fresh launch.

**Applied from the findings:**

- **Per-class remedy in the unverified refusal** (robustness 2). The message
  prescribed a re-halt for every class, but the writers refuse a re-halt on
  `<duplicated>` and on `<no identity>` — the advised route was the one route
  those two cannot take. Each now names the remedy that works.
- **The writers refuse an unclosed fence** (robustness 3) with the class the
  closure gate uses, instead of reaching `_disposition_seal`'s croak, which
  reported a module defect and named the wrong thing.
- **`_disposition_seal` dies rather than croaks** (best-practice 2): its three
  failures are this module's own invariant, not caller misuse.
- **`_disposition_state` no longer returns `start`/`end`** (improvements 3): no
  consumer read them.
- **The detected/not-detected account has one home** (improvements 1,
  best-practice 3). `security-review.md` keeps it; `sandboxing.md` and both PODs
  now state the risk in a sentence and link. The failure-class list likewise
  lives in `glossary.md`, and `retrospective-extras.md` names the behaviour and
  links (improvements 2, misalignment 5) — the two copies had already drifted by
  one class in the commit that created them.
- **The identity claim is narrowed** (robustness, closing note): the binding
  distinguishes a different task number or phase letter, not a same-numbered
  task in another checkout. Said so where the claim is made.
- **Supersession keeps only the fact** (robustness 4): `retrospective-extras.md`
  now says the superseded record's reason and window are in `git log -p`, not in
  the file, so a reporter cannot be asked for an account that no longer exists.
- **`retrospective-extras.md` registered and clamped to `0400`** (security 2,
  misalignment 4). It now carries the instruction to flag an unverified record,
  which makes it a control; the plan had deferred registering it to 275.2.
- **`§` cross-reference rewritten in link form** (misalignment 2).
- **The `**Branch**` field corrected** in `f-`, `g-` and `j-` (misalignment 3).
  The generator's subtask-slug defect that produced it stays filed in
  `BACKLOG.md`; only the recorded values are fixed here.
- **Out of scope of the changeset, fixed because it corrupted the evidence this
  round relied on**: the capture hook wrote its diagnostics log through a
  script-relative path, so `prove -r t/` appended every test fixture's
  manufactured failure to this repo's live log. Rooted at the stop's own
  repository now.

**Recorded, not applied:**

- **The cap raise** (security 1, misalignment 1, robustness 1 — three lenses
  independently). The cap moved from 1000 to 2000 while this phase's `(Halted)`
  record stood, and the same commit cut comment lines, so the threshold rose
  while the measurement fell. The reviewers are right that raising the cap is
  not a route; the owner directed the change on 2026-09-16 as a standing policy
  decision, after the audit showed the phase's 1140 lines were 38% code and that
  rewriting a comment costs two lines against the cap. The bar itself is
  discharged below through the helper, on the strength of this round, not by the
  cap having moved.
- **`ROUND_NONE` does not refuse closure** (security 3). Latent: reachable only
  if a halt could not be recorded, which needs a task directory that does not
  parse. Backlogged rather than changed under a halt.
- **The duplicated write tail and the three locates per write** (improvements 3),
  and a `task_tempdir()` test helper for nine hand-rolled fixture directories
  (improvements 4). Both are refactors with no behaviour change; backlogged.
- **`_disposition_check_args` at two call sites** (improvements 5). Kept. The
  alternative is four inline checks across two subs, and the unknown-key half is
  what makes `_disposition_render`'s removed `phase` argument fail loudly rather
  than be ignored.
- **Three lines at 94–97 columns** (best-practice 1) were re-wrapped; the
  `return undef` form (best-practice 4) is kept, matching the module's existing
  house pattern, with every call site scalar or `defined`-wrapped.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/changeset-reviews/implementation-exec/ead017ff4590-1789541544/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/changeset-reviews/implementation-exec/ead017ff4590-1789541544/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/changeset-reviews/implementation-exec/ead017ff4590-1789541544/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/changeset-reviews/implementation-exec/ead017ff4590-1789541544/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/changeset-reviews/implementation-exec/ead017ff4590-1789541544/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec 275.1
**Blockers**: None — the over-cap halt was discharged by the five-lens round recorded above

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
S0, S1+S2+S3, S4 and S5 all landed as planned, across five commits (`842d440c`, `6d12cb0e`,
`681ad162`, `c04b953f`, `05330c86`). No planned work was deferred. Two changes were added
that the plan did not name and correctness forced: registering and clamping
`retrospective-extras.md` (it became a control in this task), and rooting the capture hook's
diagnostics log at the stop's own repository. The phase halted over the cap at 1140
production lines and was discharged by an actual review round, not by the threshold moving.

## Lessons Learned
The window was measured at 930 after S1–S3 and then not measured again before S4 and S5 were
committed. That missing second measurement is where the plan's release valve — move S6 to
275.2 on an owner decision — was still available, and it was lost by not measuring rather
than by a decision. A mitigation that depends on remembering to run a command is the kind
that fails.

## Review: Owner Choice (Reviewed)

**State**: reviewed

reviewed by five lenses at run ead017ff4590-1789541544; findings applied or recorded

```text
window ead017ff45909f37be5b64950715ba418d6b2cda phase f production 1140 cap 1000 files 19
digest ed52e50fd9ec
```
