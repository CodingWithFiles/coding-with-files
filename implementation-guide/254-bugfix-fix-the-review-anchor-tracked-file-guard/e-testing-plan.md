# Fix the Review Anchor tracked-file guard - Testing Plan
**Task**: 254 (bugfix)

## Task Reference
- **Task ID**: internal-254
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/254-fix-the-review-anchor-tracked-file-guard
- **Template Version**: 2.1
- **Review Anchor**: 0277de32d8351e0bf0d7cfc4c2bcf727655ce315

## Goal
Prove the guard writes an anchor in the case that has never worked, still refuses in every
case the old guard refused, and fails **wide** on every unreadable input.

## Test Strategy

### Test Levels
- **Unit** — not applicable in isolation. `record_review_anchor` is a private sub of a
  script, not a module sub; there is no import surface to exercise. Stated so the absence
  is not read as an omission.
- **Integration** — the whole of this plan. `t/checkpoint-anchor.t` forks the real helper
  against a synthetic git repo (`t/checkpoint-anchor.t:345-363`), which is the only level
  at which "the anchor lands in the next file" is a meaningful assertion: the defect being
  fixed was a disagreement between the helper and *git state*, and a mock of git state is
  the thing that hid it for a whole task.
- **System / live** — this task's own remaining checkpoints (`f-`, `g-`, `j-`), per
  [Live proof](#live-proof) below.
- **Acceptance** — the `a-` success criteria, mapped in
  [Traceability](#traceability-to-success-criteria).

### Coverage targets
Coverage is stated as **cases**, not as a percentage. A line-coverage figure was the
misleading signal here: `record_review_anchor` was fully line-covered by fourteen passing
subtests while doing nothing at all, because no subtest ever put a *tracked* successor in
front of it.

- **Every row of the [guard truth table](c-design-plan.md#guard-truth-table)**: a subtest
  each. Rows 3a and 2 have none today; row 3b has none today.
- **Every outcome line in the
  [outcome table](d-implementation-plan.md#code-changes)**: reached by at least one
  subtest, except the two noted as deferred in
  [Explicitly not covered](#explicitly-not-covered).
- **Regression**: every existing subtest in `t/checkpoint-anchor.t` still passes, and
  `prove -r t/` is green as a whole.

### The red-first gate
**TC11 and TC13 must be observed failing against the unfixed helper before the fix lands**,
with the output saved to
`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-254/`. TC12, TC14, TC15 and
TC16 are **green today by construction** — they cover cases the old guard also refuses, or
that its `ls-files` probe covered incidentally — and are kept as regression guards against
the *rejected* anchor-presence-only design. Demanding a red state from them would mean
faking one. This split is the decision, not an oversight.

## Test Cases

### Fixture prerequisite (blocks everything below)
`wf_file` (`t/checkpoint-anchor.t:59-69`) appends `**Status**: Finished` to every stub
unconditionally, while every `.cwf/templates/pool/*.md.template` ships
`**Status**: Backlog`. Until `wf_file` takes a `status` option and `make_repo` passes
`Backlog`, the new guard's second term refuses in every fixture and no result below means
anything.

- **TC0**: fixture fidelity
  - **Given** the `status` option added and `make_repo` passing `Backlog`
  - **When** `prove t/checkpoint-anchor.t` runs against the **unfixed** helper
  - **Then** every existing subtest still passes — the fixture change alone moves no result

### Functional test cases

- **TC11**: the bug — a bulk-committed task dir still gets an anchor *(red-first)*
  - **Given** `make_repo` with
    `body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) }`, and every
    template committed via `git_in($repo,'add','-A')` + commit before any checkpoint
  - **When** phase `a` is checkpointed
  - **Then** the type's second file carries a 40-hex `**Review Anchor**`
  - **Note**: the `body_for` is load-bearing. Without it `review_complete` is false and
    nothing is inherited, so the subtest fails before *and* after the fix — passing the
    red-first gate for a reason unrelated to the guard.

- **TC13**: row 2 — an untracked successor that already has an anchor is not clobbered
  *(red-first)*
  - **Given** a successor carrying `**Review Anchor**: 0000…0` (40 zeros — a value that
    cannot equal any real `HEAD`, so the assertion can actually fail)
  - **When** the preceding phase is checkpointed
  - **Then** the planted value survives and the refusal is stated on stderr

- **TC12**: row 3b — a committed, terminal, anchorless successor is never anchored forward
  - **Given** phase `a` checkpointed while incomplete (so nothing is inherited), then
    phase `b` checkpointed — `b` is now committed, `Finished`, and anchorless
  - **When** `a`'s body is rewritten to add a complete review block and `a` is
    re-checkpointed
  - **Then** `b` still carries no anchor, and the refusal names the terminal-phase term
  - **Note**: the body rewrite is load-bearing. `status_set` is idempotent once `a` is
    `Finished`, so with no real content change the re-run exits at `git commit` before the
    anchor decision and the subtest passes for the wrong reason —
    `t/checkpoint-anchor.t:412-416` carries this warning for the identical trap.

- **TC14**: an unreadable status fails **wide**
  - **Given** a committed successor whose `## Status` section is absent
  - **When** the preceding phase is checkpointed
  - **Then** no anchor is written and stderr says the status could not be read
  - **Why it matters**: `status_get` returns the *string* `"Unknown"`, which is not
    terminal, so a bare `unless status_is_terminal(...)` would **write** here — the
    narrowing direction, and the one direction this helper's own header forbids.

- **TC15**: a `Skipped` successor is refused
  - **Given** a successor whose status is `Skipped`
  - **When** the preceding phase is checkpointed
  - **Then** no anchor is written
  - **Why separate from TC12**: term 2's argument ("a later sha would post-date its own
    checkpoint") only covers `Finished`. A skipped phase never had a checkpoint, so this
    asserts the decision rather than inheriting it from a one-status rationale.

- **TC16**: an unresolvable successor is reported, not silent
  - **Given** a task whose successor wf file has been removed (or whose phase glob matches
    two files)
  - **When** the phase is checkpointed
  - **Then** the checkpoint still exits 0, no anchor is written, and stderr names the
    unresolvable successor
  - **Why it matters**: today this collapses into the same silent `return undef` as a
    genuine end-of-set, which is this task's own failure mode in miniature.

### Regression cases (existing, must not move)
- **TC1** — the successor comes from `expected_files`, not the alphabet. Directly at risk:
  it asserts a 40-hex anchor and would go red if the fixture stayed terminal.
- **TC2** — no successor is a silent no-op. `unlike($err, qr/review anchor/i)`. The
  no-successor path deliberately stays silent so this keeps passing for its original
  reason.
- **TC3** — an already-anchored, tracked, terminal successor is not overwritten. Its
  `like($err, qr/already tracked/)` becomes the new wording; it remains a **stderr**
  assertion, so the capture does not move.
- **TC4/4b/4c** — single-key replacement, malformed replacement, invalid sha refused.
  TC4b is what makes the malformed-anchor trade-off in
  [D1](c-design-plan.md#d1-the-guard-tests-the-field-and-the-successors-own-status-not-the-file)
  safe.
- **TC5/TC6, TC5e, TC7, TC8, TC9/TC10, TC10b, TC31, TC-plan-supersede** — review-record
  parsing and inheritance. TC5e asserts an inherited anchor and is the second subtest at
  direct risk from the fixture.

### Non-functional test cases
- **Reliability / graceful degradation** — TC14 and TC16 are the two that matter, and both
  assert the *direction* of failure, not merely that it is handled. The property under
  test: **every unreadable input widens the window; none narrows it.**
- **Security** — no new input surface. The change removes the function's only consumer of
  git output; the surviving `rev-parse` value keeps its `/\A[0-9a-f]{40}\z/` check before
  reaching `anchor_set`, which re-validates (`.cwf/lib/CWF/TaskState.pm:367`). The outcome
  lines emit a glob-derived path, a phase letter and a validated sha7 — no successor
  *content* reaches agent context. No dedicated case.
- **Performance** — not applicable; two file reads replace one `git ls-files` fork.
- **Usability** — the outcome lines *are* the usability surface. TC12/TC13/TC14/TC16 each
  assert their text, so a message that stops naming its cause fails a test.

## Test Environment

### Setup requirements
- `t/checkpoint-anchor.t`'s existing harness: `make_repo` builds a synthetic repo with
  `git init`, a seed commit and the type's full wf file set; `run_checkpoint` forks the
  real helper with STDOUT/STDERR captured and returns `($rc, $err)`.
- No test database, no network, no fixtures outside `File::Temp`. Every repo is created
  under `tempdir(CLEANUP => 1)`.
- **Not to be invented**: no new harness, no `commit_task_dir` option on `make_repo`. New
  subtests commit via the in-scope `git_in`. The one shared-helper change permitted is
  `wf_file`'s `status` option, and its justification is fidelity to the shipped templates.

### Automation
- `prove -r t/` — bare, no inline `PERL5OPT`.
- Perl core modules only, `use utf8;`.
- Gate: `.cwf/scripts/cwf-manage validate` clean after the hash refresh.

## Live proof
The suite cannot demonstrate the thing this task is actually about — that the mechanism
works *on a real CWF task*. That is what defeated Task 252: fourteen green subtests over a
dead mechanism. So this task's own checkpoints are a test artefact.

- **Given** the fix committed
- **When** each of `f-`, `g-` and `j-` is checkpointed
- **Then** for each, either the successor's `**Review Anchor**` equals that checkpoint's
  `HEAD`, **or** the outcome line names the term that refused
- **Already observed**: `d-` carries `4cd02b1` and `e-` carries `0277de3` — the mechanism
  fired on the `c-` and `d-` checkpoints, the first two times on any task. Recorded in
  `g-testing-exec.md` as evidence, not assumed.

The disjunction is the point. An unconditional "must carry a real anchor" would read a
*correct* refusal — a re-run hitting term 1 — as the bug returning.

## Traceability to success criteria
| [`a-` criterion](a-task-plan.md#success-criteria) | Covered by |
|---|---|
| Anchor written regardless of how the file reached git | TC11 |
| Re-checkpointing does not move a recorded anchor forward | TC3, TC12, TC13 |
| A failing-first test exists | TC11, TC13 red-first gate |
| A missing anchor is visible to a reader of the consuming artefact | D3 — already shipped in the changeset context block; TC14/TC16 cover the write-side half |
| `prove -r t/` green, `validate` clean | Validation criteria below |

## Explicitly not covered
Named so silence is not read as coverage:
- **`rev-parse HEAD` failing immediately after a successful commit** — no non-invasive way
  to induce it in the harness; it would need a `git` shim on `PATH`. The outcome line
  exists and is unasserted. Accepted.
- **`anchor_set` dying on a missing `## Task Reference` section** — already covered
  indirectly by the existing `eval`/`warn`, and inducing it means writing a malformed
  successor that no template produces.
- **Concurrent checkpoints** — the helper has no locking and this task does not add any.
  Out of scope, unchanged from today.

## Validation Criteria
- [ ] TC0 green against the unfixed helper (fixture change moves no existing result)
- [ ] TC11 and TC13 observed **red** against the unfixed helper, output saved to scratch
- [ ] TC11–TC16 green after the fix
- [ ] Every pre-existing subtest in `t/checkpoint-anchor.t` green
- [ ] `prove -r t/` green
- [ ] `.cwf/scripts/cwf-manage validate` clean after the sha256 refresh and `chmod 0700`
- [ ] Live proof recorded for each remaining checkpoint of this task

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
`t/checkpoint-anchor.t` finished at 24 subtests, all passing. Results and the corrected
coverage arithmetic are in `g-testing-exec.md`.

Two departures from this plan:

1. **The whitespace test could not be written.** Measured under identical fixtures: a task
   dir named `1-feature-do a thing` fails with `invalid identifier`, and a repo at
   `<tmp>/my dir/repo` fails with `cannot enumerate tasks (not in a CWF repo?)`. CwF's task
   resolution refuses whitespace paths long before the `glob` this plan wanted to exercise.
   Recorded as NOT COVERED in the test file itself, with the measurement; the resolution
   failure is on the BACKLOG at `Very High`. The `opendir` change is hardening, **not**
   claimed as tested.
2. **The non-functional claim is not absolute.** This plan states *"every unreadable input
   widens the window; none narrows it."* One case does narrow — a successor that is
   anchorless and non-terminal but whose authored content is already committed. Bounded to
   that file's own markdown. Stated in the code as an accepted residual and filed.

Added beyond the plan: a **mutation check** — neuter each outcome line, confirm the
subtest claiming to pin it goes red. 6 of 6 red.

## Lessons Learned
- **Cases beat percentages, and the reason showed up.** Reporting coverage as enumerated
  cases is what let a reviewer find the arithmetic wrong (11 + 2 + 1 against a stated total
  of 13). A line-coverage figure offers nothing to check.
- **A planned test that cannot be written is a finding, not a gap to quietly drop.** The
  reason it was unwritable — task resolution refusing whitespace paths — is a worse defect
  than the one the test was for.
- **Assertions added after the code passes have never been seen to fail.** Where a plan
  retro-fits assertions, it should also plan how they will be shown non-vacuous.
