# Fix the Review Anchor tracked-file guard - Testing Execution
**Task**: 254 (bugfix)

## Task Reference
- **Task ID**: internal-254
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/254-fix-the-review-anchor-tracked-file-guard
- **Template Version**: 2.2
- **Review Anchor**: 0277de32d8351e0bf0d7cfc4c2bcf727655ce315

## Goal
Execute the tests defined in `e-testing-plan.md` and verify the implementation from
`d-implementation-plan.md`.

## Execution Checklist
- [x] Read `e-testing-plan.md` and `d-implementation-plan.md` thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Status updated

## Test Results

### Functional Tests

`prove -v t/checkpoint-anchor.t` — **24 subtests, all PASS**. Red-first column is the
state observed against the **unfixed** helper, saved to
`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-254/red-first.out`.

| Test ID | Test Case | Red-first | Now | Notes |
|---|---|---|---|---|
| TC0 | fixture fidelity: `status` option moves no existing result | n/a | PASS | 14/14 green against the unfixed helper |
| TC11 | a bulk-committed task dir still gets an anchor | **RED** | PASS | the defect; `body_for` ALL_CLEAN is load-bearing |
| TC13 | a successor that already records an anchor is not clobbered | **RED** | PASS | planted `'0' x 40` so the assertion can fail |
| TC12 | committed, terminal, anchorless successor never anchored forward | green | PASS | row 3b; guard against the rejected anchor-presence-only design |
| TC14 | a status that is not canonical fails **wide** | **RED** | PASS | two inputs: no `## Status` at all, and `Finished (blocked on X)` |
| TC15 | every terminal successor is refused, not just `Finished` | **RED** | PASS | `Skipped` **and** `Cancelled`; added in the review round |
| TC19 | an unrecognised status is refused however it got there | **RED** | PASS | added in the review round; see the guard rework below |
| TC16 | an unresolvable successor is reported, not silent | **RED** | PASS | both halves: zero matches and an ambiguous glob |
| TC16b | the same message shape guards the checkpointed phase itself | **RED** | PASS | the `exit 1` call site; added in the review round |
| TC17 | an incomplete phase with nothing to inherit says so | **RED** | PASS | added in the review round |
| TC18 | a phase outside the type's set is named as such | **RED** | PASS | added in the review round |
| TC1 | next file comes from `expected_files`, not the alphabet | green | PASS | + new assertion on the `(this phase's checkpoint)` suffix |
| TC2 | no successor is a silent no-op | green | PASS | the only silent exit; unchanged reason |
| TC3 | an already-anchored, committed target is not overwritten | green | PASS | wording updated to the new refusal text |
| TC4 / TC4b / TC4c | single-key replacement, malformed replacement, invalid sha | green | PASS | TC4b is what makes D1's malformed-anchor trade-off safe |
| TC5e | an incomplete phase carries its inherited anchor forward | green | PASS | + new assertion on the `(inherited from …)` suffix |
| TC5/TC6, TC7, TC8, TC9/TC10, TC10b, TC31, TC-plan-supersede | review-record parsing and inheritance | green | PASS | untouched by this task |

**Deviation from `e-testing-plan.md`**: the plan predicted TC14 and TC15 green-today.
Both were **red**, because both leave the successor *untracked*, where the old `ls-files`
probe passes and the old helper writes an anchor into a successor whose status is
unreadable or already `Skipped`. Seven of nine new/changed subtests carry a demonstrated
red state; only TC12 and TC0 are green-by-construction, and both are stated as regression
guards rather than reproductions.

**Two subtests beyond the plan** — TC17 and TC18 — were added during the implementation
review round, when the best-practice reviewer established that five of the helper's own
outcome lines shipped with no test at all. That is the same defect shape this task exists
to repair, so it was closed rather than recorded.

### Non-Functional Tests

- **Reliability / graceful degradation** — the property under test is directional:
  *every unreadable input widens the window; none narrows it.* TC14 and TC16 assert the
  direction, not merely that the case is handled. TC14 is the one that matters most:
  `status_get` returns the **string** `"Unknown"`, which is not terminal, so a bare
  `unless status_is_terminal(...)` would have written. **The property is not absolute** —
  see [Known residual](#known-residual-the-property-is-not-absolute).
- **Security** — no new input surface; the change *removes* the function's only consumer
  of git output. The surviving `HEAD` read now goes through `CWF::Common::resolve_head_sha`,
  which validates 40 lowercase hex before `anchor_set` re-validates. Outcome lines emit a
  path, a phase letter and a validated sha7 — no successor *content* reaches agent
  context. No dedicated case, as planned.

  **One trade the earlier wording did not record** (security reviewer, finding 2): the
  deleted `capture_git` used list-form `open '-|'` and carried a comment saying so —
  *"never a shell, so a path cannot be reinterpreted"*. `resolve_head_sha` uses a
  backtick, which is `/bin/sh -c`. Safe **here**: the command string is a compile-time
  constant with zero interpolation and the result is regex-validated before use. But the
  reasoning that was in the deleted comment is now nowhere, and `PerlConventions` only
  flags backticks for *path-emitting* git subcommands, so `validate` stays green either
  way. The remediation belongs in `CWF::Common` — give `resolve_head_sha` the list-form
  `open` and carry the invariant comment across, fixing all three callers at once — and
  is **not** taken here: a shared module with three callers is its own change, not a
  testing-exec edit. Recorded rather than deferred silently.
- **Performance** — not applicable. Two file reads replace one `git ls-files` fork, and
  `opendir`/`readdir` replaces two `glob` calls.
- **Usability** — the outcome lines *are* the usability surface, and every one of them is
  now asserted (see the mutation check below), so a message that stops naming its cause
  fails a test.

### Mutation check — proof the new assertions are not vacuous

TC17, TC18, the TC16 ambiguous half and the two sha-source suffixes were written *after*
the fix, so they have no natural red state. A red state was manufactured for each:
neuter one outcome line in the helper, re-run, confirm the subtest claiming to pin it goes
red, restore. Script:
`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-254/mutate.pl`.

| Line neutered | Result |
|---|---|
| the `($root_cause)` suffix on the success line | RED |
| `is not review-complete and has no anchor to inherit` | RED |
| `'<letter>' is not a phase of this task type` | RED |
| `expected 1 wf file for phase …` | RED |
| `cannot read a valid status from …` | RED |
| `is already a terminal phase` | RED |

Six of six. Helper restored and re-verified: `git status` clean under `.cwf/`,
`cwf-manage validate` OK.

This check exists because line coverage was the misleading signal in Task 252 —
`record_review_anchor` was fully line-covered by fourteen passing subtests while doing
nothing at all.

## Test Failures

None outstanding.

**One failure was found and fixed during this task, by the mechanism under test** — see
[Live proof](#live-proof) below. It is recorded as a failure rather than folded into the
narrative because it is the only end-to-end evidence the task produced.

## Live proof

The suite cannot demonstrate the thing this task is actually about: that the mechanism
works *on a real CWF task*. Fourteen green subtests over a dead mechanism is exactly what
Task 252 shipped. So this task's own checkpoints are a test artefact, with the plan's
**disjunctive** pass condition — the successor's anchor equals that checkpoint's `HEAD`,
**or** an outcome line names the term that refused.

| Checkpoint | Outcome | Verdict |
|---|---|---|
| `c-` | wrote `4cd02b1` into `d-` | first firing of the mechanism on any task |
| `d-` | wrote `0277de3` into `e-` | second firing |
| `e-` | carried `0277de3` into `f-` | correct: `e-` has no review block, so its content stays in `f-`'s window |
| `f-` (first) | `recorded review anchor 0277de3 in g- (inherited from f-)` | **surfaced a defect — see below** |
| `f-` (second) | `g- already records a review anchor; leaving it` | term 1 refusing correctly |
| `g-` | recorded below after this file's own checkpoint | — |

**The `f-` checkpoint caught a defect in `f-` itself.** The line said `inherited from`,
not `this phase's checkpoint`, which means `review_complete(f-)` was false. The cause was
in that file: its five review sections had been written as `###` nested under a
`## Changeset Review` parent, while the exec shape `CWF::TaskState` reads is **top-level**
`## <Lens> Review`. Five recorded clean lenses were invisible to the completeness rule.

Under the old helper that run was silent, no anchor was written at all, and nothing would
have told anyone. Under the new one the phase stated which of two things it had done, the
answer was the wrong one, and the defect surfaced in seconds. That is the argument D2 was
accepted on, tested against a real case rather than a fixture.

The re-checkpoint then exercised **term 1**: `g-` already recorded `0277de3`, so the guard
refused rather than advancing it. Correct, and the reason the pass condition is
disjunctive — an unconditional "must carry a real anchor" would read that correct refusal
as the bug returning. `g-`'s window stays wider than it strictly needs to be, which is
the safe direction.

## Known residual — the property is not absolute

`e-testing-plan.md` § Non-functional states *"every unreadable input widens the window;
none narrows it."* That holds for unreadable inputs, and the `status_is_valid` term added
in the review round now makes it hold for non-canonical ones too. It does **not** hold for
one case, found by the security changeset reviewer:

A successor that is anchorless and non-terminal but whose **authored content is already
committed** receives `HEAD`, so its own review window starts after its own content.
Reachable because `cwf-checkpoint-commit` commits with no pathspec. The bound is the
successor wf file's own markdown — not production code, because the advance to `HEAD` is
separately gated on `review_complete($wf_file)`.

It is now stated in the code as an accepted residual rather than contradicted by a comment
claiming the function never narrows, and it is on the BACKLOG with its candidate fix
(compare the successor's committed blob against the shipped template). Recorded here so
the absolute wording in `e-` is not read as verified.

**A second residual was found in this phase and closed rather than accepted** — the
config-divergence hole between `status_is_valid` and `status_is_terminal`. See
[Security Review](#security-review). It is named here because the first version of this
section said "one residual", and a reader should not have to reconcile the two.

## Coverage Report

Coverage is reported as **cases**, not as a percentage — per `e-testing-plan.md`, because
a line-coverage figure was the misleading signal that let Task 252 ship.

- **Guard truth table** (`c-design-plan.md`): every row has a subtest. Rows 3a, 2 and 3b
  had none before this task.
- **Outcome lines** — the arithmetic, corrected. The best-practice reviewer found the
  first version of this paragraph did not add up (it claimed 11 asserted + 2 deferred + 1
  unfirable against a stated total of 13). The count is:

  | | count | which |
  |---|---|---|
  | asserted by a subtest | 9 | not-in-set, successor-unresolvable (**both** call sites, TC16 + TC16b), already-anchored, no-writable-status, terminal, nothing-to-inherit, recorded-advanced, recorded-stalled |
  | pinned as **silent** by TC2 | 1 | no successor by design — the only silent exit |
  | deferred, named in `e-` | 2 | `rev-parse` failing right after a good commit (needs a `git` shim on `PATH`); `anchor_set` dying on a missing `## Task Reference` |
  | **plan table total** | **12** | |
  | plus the thirteenth, added in `f-` | 1 | `could not determine the phase set …` — **cannot fire**, both `WorkflowFiles` backends end `\|\| $WORKFLOW_FILES{feature}`; kept as a contract guard, labelled as such, real anomaly on the BACKLOG |

  Note the zero-match and ambiguous-glob rows merged into one message shape during the
  implementation review (improvements finding 3), which is why nine lines now cover ten
  original rows. TC16b exists because merging them made **both** call sites look covered
  when only the successor-side one was.
- **Regression**: `prove -r t/` — **90 files, 1471 tests, all successful** (1467 before
  this task; +4 subtests).
- **Gate**: `.cwf/scripts/cwf-manage validate` → `[CWF] validate: OK`.

## Review: testing-exec

### Security Review

**State**: findings

Changeset: 14 files, 1496 lines (293 production), anchor `0277de3` (step 1), includes
uncommitted, 1 excluded. `changeset-context: present`.

Summary: the guard's term 2 (`status_is_valid`, consumer-config-driven) and term 3
(`status_is_terminal`, hardcoded) drew from different sources, so a project renaming its
terminal statuses passed both and reopened row 3b; plus the deleted `capture_git` traded
a documented list-form spawn for a shell backtick with no note, and the reviewer
scaffolding is still untracked in the worktree.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-254/security-review-output-testing-exec.out`

- **Finding 1 (the two terms disagree by configuration) — fixed, and it is a real hole
  this task's own review round opened.** `status_is_valid` reads the project's configured
  `status-values` map; `status_is_terminal` hardcodes `Finished`/`Cancelled`/`Skipped`. A
  consumer naming its terminal states `Done` or `Closed` passes both tests and gets an
  anchor written into a phase that has ended — row 3b, re-entered through configuration
  rather than code, and invisible to this repo's suite because
  `implementation-guide/cwf-project.json` happens to list exactly the eight defaults. The
  mirror case is cheaper still: a project adding a status named `Unknown` makes
  `status_get`'s in-band not-found sentinel look like a real state.

  Fixed the way the reviewer proposed — **one allowlist against one source** rather than
  two predicates that can disagree. The guard names the five states an anchor may be
  written into (`Backlog`, `To-Do`, `In Progress`, `Blocked`, `Testing`) and refuses
  everything else: terminal states, the `Unknown` sentinel, non-canonical values, and any
  status the helper does not recognise. A project with a legitimate extra non-terminal
  state loses the anchor **and is told why** — the wide direction. This collapses two
  terms into one, so the guard is now simpler than it was before the finding. TC19 pins
  it; `status_is_valid` is no longer imported.

  **This is a production change made during a testing phase, and that is a deviation.**
  Taken because it closes a narrowing hole in shipped code that this task introduced
  hours earlier, and because the fix reduces the guard rather than extending it. Recorded
  here rather than folded into the test narrative.
- **Finding 2 (list-form spawn traded for a shell backtick, comment lost) — recorded, not
  fixed.** See § Non-Functional / Security above. The remediation is in `CWF::Common` and
  affects three callers; it is its own change.
- **Finding 3 (reviewer scaffolding still in the worktree) — carried, still live.** See
  § Incident below. This phase's checkpoint again stages **explicit paths only**.

### Best-Practice Review

**State**: findings

Summary: the `File::Glob` word-splitting fix ships with no test at all — the same failure
shape as the defect the task exists to repair.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-254/best-practice-review-output-testing-exec.out`

- **Finding 1 (the glob fix is untested) — investigated, and the proposed test turns out
  to be unwritable; the reason is a bigger result than the test would have been.** The
  reviewer asked for one subtest under a task path containing whitespace. Attempting it
  produced, under an otherwise identical fixture:
  - task dir `1-feature-do a thing` → `cwf-checkpoint-commit: invalid identifier`
  - repo under `<tmp>/my dir/repo`, task dir space-free →
    `cannot enumerate tasks (not in a CWF repo?)`
  - neither → anchor recorded normally

  CWF's own task resolution refuses a whitespace path long before `next_wf_file` runs, so
  the glob cannot be reached end-to-end. The second row is the serious one — nothing
  about the *task* contains whitespace; an ordinary checkout under a directory with a
  space is enough. Filed **Very High**. The `opendir` change stays as correct hardening
  at the site where the class lives, explicitly **not** claimed as tested — a comment in
  `t/checkpoint-anchor.t` records the measurement and the reason. `make_repo`'s `slug`
  option is kept: it is what made the measurement possible.
- **Finding 2 (`Cancelled` untested on TC15's own argument) — fixed.** TC15 now loops
  `Skipped` and `Cancelled`. The reviewer is right that the one status `TaskState` goes
  out of its way to distinguish was the one with no case.
- **Finding 3 (coverage arithmetic does not close; one call site unasserted) — both
  fixed.** The count is corrected above and now closes at 12 + 1. TC16b covers the
  `exit 1` call site, which merging the two messages onto one shape had made *look*
  covered.

## Incident: reviewer scaffolding still in the worktree

`t.pl`, `t2.pl`, `gt/my dir/` and `g test/dir/` — created by the security reviewer in the
**repo root** during the implementation-exec round — are still present and untracked.
Deleting them was attempted and declined by the tool sandbox, so they remain on disk.

They are not in any commit: both this phase's checkpoint and `f-`'s stage explicit paths
only. The standing risk is unchanged and is why they stay named here — `cwf-checkpoint-commit`
commits the index with no pathspec, so a single `git add -A` would sweep in two executable
scripts at the repo root, one of which embeds an absolute path to this checkout. Filed
High: the scratch rule belongs in `cwf-agent-shared-rules.md`, where it binds every
Bash-holding reviewer at once. **They need deleting by hand before any `git add -A`.**

## Validation Criteria (from e-testing-plan.md)
- [x] TC0 green against the unfixed helper — fixture change moved no existing result
- [x] TC11 and TC13 observed **red** against the unfixed helper, output saved to scratch
- [x] TC11–TC16 green after the fix (plus TC17, TC18)
- [x] Every pre-existing subtest in `t/checkpoint-anchor.t` green
- [x] `prove -r t/` green
- [x] `.cwf/scripts/cwf-manage validate` clean after the sha256 refresh and `chmod 0700`
- [x] Live proof recorded for each remaining checkpoint of this task

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
- **Production code changed in a testing phase.** The `%ANCHORABLE` rework is
  implementation work, done here because the security reviewer's finding was real and
  holding it would have shipped a narrowing hole. Correct call, phase-boundary breach,
  recorded as a deviation rather than smoothed over.
- **Mutation checking converts plausible assertions into demonstrated ones.** Assertions
  retro-fitted after a fix lands have no natural red state and have never been observed to
  fail. Neutering each outcome line in turn took minutes and gave 6/6 red.
- **A test that cannot be written is itself a finding.** The whitespace case was
  unwritable because CwF's task resolution refuses whitespace paths — a worse defect than
  the one the test was for, and filed `Very High`. Measured against a control rather than
  assumed, and the `opendir` change is explicitly not claimed as tested.
- **The two-reviewer MAP could not satisfy `review_complete`**, which expects five lenses
  regardless of phase. Found by reading this phase's own checkpoint output
  (`inherited from g-`, not `this phase's checkpoint`) — the diagnostic added by the very
  task being tested. Filed `Very High`; `j-` inherits `g-`'s anchor as a result.
