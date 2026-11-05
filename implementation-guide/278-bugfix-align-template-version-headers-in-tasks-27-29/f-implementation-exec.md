# Align template-version headers in tasks 27-29 - Implementation Execution
**Task**: 278 (bugfix)

## Task Reference
- **Task ID**: internal-278
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/278-align-template-version-headers-in-tasks-27-29
- **Template Version**: 2.2
- **Review Anchor**: d5864a7ffa38100c3e259ebc551857b377873f53
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

All twenty-one numbered steps executed in order. Step 13 is a tombstone in the plan
(the per-path `TaskPath.pm` diff, deleted in favour of step 16's tree-wide form) and
was correctly not executed.

## Step Results

### Step 1 (items 1-7): S7 lands first, and is seen to fail
- **Planned**: amend `t/task-reference-template-version.t` so S7 asserts the mismatch
  warning as well as the return value; demonstrate the new assertion has teeth by
  inverting one case; restore and re-run green.
- **Actual**:
  - `@CASES` gained a fourth column, the expected warning count, stated per case rather
    than derived. Values checked against the fixture bodies, not re-derived from the
    plan's prose: cases 1, 2 and 5 read a `2.1` header from inside the Task Reference
    section against an `a-plan.md` file set (2.0) and so mismatch -> **5**; cases 3, 4
    and 6 carry the string but deliberately unread (two fenced, one past a level-1
    heading) and case 7 has no field -> **0**.
  - A local `warnings_from` was defined in the file, its shape copied from
    `t/workflowfiles-v21.t:23`. It is a copy, not a call: that one is a file-scoped
    `sub`, neither exported nor in `t/lib/CWFTest/`. Because it discards the code's
    return value, `detect_format`'s return is captured separately through a closure.
  - S7's `plan tests => scalar @CASES` was deleted and the subtest now closes with
    `done_testing;`. The assertion set is asymmetric — three per firing case, two per
    silent one, so `3 * 3 + 2 * 4 = 17` — and no multiplier of `@CASES` matches it.
    A single `is($n, scalar @CASES, 'every case ran')` was added before `done_testing`
    in response to the robustness review (see below), bringing the subtest to **18**
    assertions: the 17 per-case ones `e-` TC-5 prescribes, plus one that counts
    iterations rather than assertions.
  - Per case: the existing `detect_format` return assertion (**retained**), the
    collected warning list's length, and for the three firing cases a match of
    `$warnings[0]` against `/^WARNING: Version mismatch in \Q$dir\E$/` built from the
    per-case `$dir`. Length rather than the five texts: three of the five are advisory
    prose whose rewording is not a defect, and a filtered count would still pass with
    four fifths of the diagnostic deleted.
  - The header comment at `:3-14` now describes both halves of what S7 covers.
  - **Teeth demonstrated**: case 1's expected count inverted 5 -> 0, `prove -r t/`
    captured to `baseline/prove-inverted.out`. Observed:

    ```
        #   Failed test 'warnings emitted: normal'
        #   at t/task-reference-template-version.t line 130.
        #          got: '5'
        #     expected: '0'
        # Looks like you failed 1 test of 16.
    Result: FAIL
    ```

    16, not 17, because the inverted case's `next unless $want_warnings` skips its own
    first-line match — which is itself evidence the asymmetry is real.
  - Restored and re-run to `baseline/prove-pre-edit.out`: `Files=114, Tests=2281`,
    `Result: PASS`.
- **Deviations**: none.

### Step 2 (items 8-9): the eighteen rewrites
- **Planned**: one `Edit` per file, `- **Template Version**: 2.0` plus its trailing
  newline -> `2.1`, `replace_all` unused.
- **Actual**: eighteen `Edit` calls, all succeeded first time. Every target sat at
  line 8 of its file, confirmed by a pre-edit grep. No `sed -i`, no `perl -pi`, no
  substring widening. The six `f-`/`g-` headers already reading `2.1` were not touched.
- **Deviations**: none. Step 9's diagnostic path was not reached.

### Step 3 (items 10-15): one post-change capture, then assertions over it
- **Planned**: create `after/`, re-run the capture script into it, assert over the
  captured files.
- **Actual**:
  - `mkdir -m 0700 -p /tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/after`
    — written in full, since the plan's Literals block forbids the `…` abbreviation and
    an earlier revision of this record carried one.
  - `capture-baselines.pl` was edited to take its output leaf from `$ARGV[0]`
    (defaulting to `baseline`) and to `use POSIX ()` so the forked child's
    `POSIX::_exit(127)` after a failed `exec` exits rather than dying confusingly.
    Re-run as `capture-baselines.pl after` — the same argv, filenames and manifest
    format as the pre-edit pass, not eleven retyped invocations. Its own `mkdir` now
    carries `0700` as well: the plan reasoned that step 10's explicit
    `mkdir -m 0700 -p` made the script's mode-less `mkdir` harmless, which is true of
    this run and not of the next one to call the script first. The guard belongs in
    the writer, so it was put there rather than routed around.
  - **`after/manifest.txt` against `baseline/manifest.txt`**:

    | capture | baseline stderr | after stderr | exit (both) |
    |---|---|---|---|
    | `status-{27,28,29}` | 474 / 520 / 478 | **0 / 0 / 0** | 0 |
    | `status-{27,28,29}-wf` | 474 / 520 / 478 | **0 / 0 / 0** | 0 |
    | `hierarchy-{27,28,29}` | 736 / 736 / 736 | **0 / 0 / 0** | 0 |
    | `task-context-inference` | 736 | **0** | 1 (matches manifest) |
    | `cwf-manage validate` | 0 | 0 | 0 |

    All six per-task `status` stderr streams empty — the per-task evidence AC2 turns
    on, distinct from `hierarchy`'s shared whole-tree block. No exit status moved.
  - **`hierarchy-{27,28,29}.stdout` diffed against their baselines**, not a containment
    check. Each yields exactly one hunk and the sole differing line is `Format:`:

    ```
    3c3
    < Format: v2.0
    ---
    > Format: v2.1
    ```

    This is FR2's positive control: a truncated or partial capture would fail it.
  - `after/validate.stdout` **byte-identical** to baseline (`cmp` clean, 914 bytes).
  - Plain `status` stdout byte-identical for all three tasks.
  - **Two stdout streams changed, both expected and explained**:
    - `status-{27,28,29}-wf` grew (64 -> 386, 87 -> 547, 66 -> 388). At baseline the
      v2.0 aggregator gave `--workflow` output byte-identical to the plain form because
      it had no v2.0 names to apply; with the header at 2.1 the form now enumerates the
      phases it always should have. Task 27, for instance, now lists its seven files at
      `Finished (100%)`. This is the correction, not a regression.
    - `task-context-inference` stdout differs only in candidate ordering and the named
      workflow step (`f-implementation-exec` now leads). That is this session's own
      progress, not the header change.
  - **Grep over the three directories**: `^- \*\*Template Version\*\*: 2\.1$` -> **24**
    matches (18 rewritten + 6 already at 2.1); `^- \*\*Template Version\*\*: 2\.0$` ->
    **0**.
  - **The two `2.0`-pinned helpers were not touched.**
    `.cwf/scripts/command-helpers/context-manager.d/version` and
    `.cwf/scripts/validate-migration.sh` will now report tasks 27-29 exactly as they
    already do every other v2.1 task. No header was reverted to quiet them, and the
    mismatch detector in `.cwf/lib/CWF/TaskPath.pm` was not modified — step 16's
    tree-wide diff proves it by that path's absence.
- **Deviations**: none.

### Step 4 (items 16-18): changeset shape
- **Planned**: one tree-wide `--numstat -z` against `3baff304` with both exclusion
  pathspecs written out; a scoped line-shape check; a scoped porcelain assertion plus a
  whole-tree observation.
- **Actual**:
  - Tree-wide `git diff --numstat -z 3baff304 -- . ':(exclude)implementation-guide/278-…' ':(exclude)BACKLOG.md'`
    -> **exactly 19 entries**: the eighteen header files at `1 1` each, plus
    `t/task-reference-template-version.t` at `51 13`. 19 and not 18 because step 1
    lands the test file first. `.cwf/lib/CWF/TaskPath.pm` does not appear, which is
    what proves D6 was honoured.
  - `git diff 3baff304 -- <3dirs>` captured to `after/diff.out`; every `+`/`-` content
    line matches `^[-+]- \*\*Template Version\*\*:` — no other content moved in those
    three directories.
  - `git status --porcelain=v1 -z -uall -- <3dirs>` -> eighteen ` M` entries, **no
    added file**.
  - Whole-tree `git status --untracked-files=all` read by eye as an observation, not a
    gate: the twenty modified files plus this wf file, and seventeen `??` dotfiles in
    the repo root. Those are the sandbox's null-routed config bind mounts, not stray
    files — nothing was staged from them and `git add -A` was not used.
- **Deviations**: none.

### Step 5 (items 19-21): close
- **Planned**: final green suite, checkpoint commit, clamp any permission drift on
  sight.
- **Actual**: `prove -r t/` to `after/prove-final.out`: **PASS**, `Files=114,
  Tests=2281`. `cwf-manage validate` is byte-identical to baseline, so no permission or
  sha256 violation arose — nothing to clamp and nothing to surface.
- **Deviations**: none.

## Blockers Encountered

None. The standing stop condition was never triggered: no output was empty or
malformed, no exit status moved from its manifest value, no phase was reported absent,
and S7 failed under inversion as required rather than passing.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

Nothing deferred. Two findings already recorded in `BACKLOG.md` during the plan rounds
(the damaged task-30 Before/After record; `warnings_from` now held in a third private
copy) remain there by design — but the reason recorded for the second one was wrong,
and both the improvements and the misalignment reviewer caught it. See
`## Misalignment Review` below for the correction.

## Review: implementation-exec

### Security Review

**State**: no findings

No report artefact: `review-report-preserve` writes none for a `no findings` lens
("security: nothing to preserve (no findings)").

### Best-Practice Review

**State**: findings

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/changeset-reviews/implementation-exec/d5864a7ffa38-1789916073/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/changeset-reviews/implementation-exec/d5864a7ffa38-1789916073/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/changeset-reviews/implementation-exec/d5864a7ffa38-1789916073/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/changeset-reviews/implementation-exec/d5864a7ffa38-1789916073/misalignment.md`

### Capture note for this lens

The discovery-mode reconcile classified `misalignment` as **`error`**, and that is the
honest reading of what is in scratch: the capture hook stored the reviewer's trailing
acknowledgement ("Report delivered.", 17 bytes) in place of its report, so
`misalignment-review-output-implementation-exec.out` carries no verdict block. The
report itself was recovered from that same agent's own transcript into the preserved
file above, and `security-review-classify` was then run over the restored artefact in
its single-file form and returned `findings`. The `findings` recorded above is that
helper's verdict on the restored report, not a disposition assigned here. The other
four lenses captured cleanly. This is the defect already carried as a Very High
`BACKLOG.md` entry ("the review capture hook stores a reviewer's post-hand-back
acknowledgement instead of its report") — one lens in five this round, against twelve
in fifteen across the plan rounds.

### Findings and their disposition

**Applied.**

- **Robustness 1 — S7 lost its loop-completeness guard.** Correct, and the remedy was
  the right shape: deleting `plan tests => scalar @CASES` removed the arity coupling
  (which had to go) *and* the assertion that every case ran (which did not).
  `is($n, scalar @CASES, 'every case ran')` now sits before `done_testing`. It counts
  iterations rather than assertions, so it is immune to the asymmetry that ruled out a
  plan count and unaffected by TC-6's inversion. S6 and S8 keep their `plan tests`, so
  S7 was the only subtest in the file where truncation had become silent.
- **Misalignment 3 — a mode-less `mkdir` left in a scratch writer.** Applied at source:
  `capture-baselines.pl`'s `mkdir` now carries `0700`. The plan's reasoning (step 10
  pre-creates the directory, so the script's `mkdir` never fires) holds for this run and
  not for the next caller, which is exactly the shape of a guard that silently does not
  hold.
- **Misalignment 5b — an undefined `…`/`...` in a cited scratch path.** Applied; Step 3
  now writes the path in full. The plan's own Literals block forbids the abbreviation
  and this record had reintroduced it.

**Declined, with the reason recorded rather than assumed.**

- **Improvements 1 / Misalignment 1 — `warnings_from` is a third private copy.** The
  decline stands; the *reason* recorded for it did not, and both reviewers were right to
  say so. The BACKLOG entry and this file said lifting it "would rewire two unrelated
  test files"; the minimal move — export it from `t/lib/CWFTest/Fixtures.pm` and import
  it here — touches two files and rewires neither `t/tasklayout.t` nor
  `t/workflowfiles-v21.t`, and the file the copy was taken from already imports that
  module. The real reason to decline is narrower and is now recorded: `b-` AC3 and `d-`
  step 16 pin this changeset at **exactly 19 entries**, and adding `Fixtures.pm` makes
  it 20. Changing an acceptance criterion during its own execution phase is not a call
  this phase gets to make. `BACKLOG.md` is corrected to say that.
- **Misalignment 2 — the changeset-shape check re-derives what `security-review-changeset`
  owns.** Declined, and the missing decision record is the actual finding — so here it
  is. The improvements reviewer examined the same candidate independently and reached
  the opposite conclusion on reuse: `list_changed_files` and `list_untracked_files` are
  private subs inside a CLI, not library functions, and the helper emits a review
  changeset anchored on the Review Anchor with its own exclusion and cap machinery — not
  a `--numstat` against a branch baseline. Driving it to answer "is this 19 entries
  against `3baff304`" is the larger construction, not the smaller one.
- **Misalignment 4 — the whole-tree `git status --untracked-files=all` drops `-z`.**
  Declined: `d-` step 18 splits this deliberately into an assertion (`--porcelain=v1 -z
  -uall`, scoped, parsed — which does carry `-z`) and an observation read by eye, which
  cannot be a gate because it necessarily lists this task's own files. Nothing parses
  it. The reviewer noted the mitigation itself.
- **Misalignment 5a — `b-` FR4 named by phase letter.** Declined. That line is in
  `e-testing-plan.md`, a phase committed two checkpoints ago; the reviewer records that
  letter shorthand has precedent in `.cwf/docs` prose and rates the finding weak.
  Reopening a closed phase to change a shorthand is the wrong trade.
- **Improvements 2 — the same rationale authored in three places.** Declined. The code
  comment and the `e-` prescription both earn their place by the reviewer's own
  reasoning; the disagreement is only about this file's restatement. A wf exec record is
  read at retrospective without the plan files open, and the scratch captures it cites
  are disposable, so it is written to stand alone. That is a deliberate property of the
  artefact, not drift.

**Recorded to `BACKLOG.md`, not actioned here.**

- **Robustness advisory — the warn-once memo is documented but not covered.** The count
  of 5 holds only on the first `detect_format` call per path. A second call on one
  fixture asserting 0 warnings would turn a documented landmine into a covered contract.
  Not taken here because it changes the *per-case* inventory that `e-` TC-5 prescribes
  as 17, and `e-` is closed. The one assertion that was added above sits outside that
  set — it counts iterations, not per-case behaviour — which is why it did not need the
  same treatment.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Tasks 27, 28 and 29 now declare `Template Version: 2.1`, which is what their file sets
have indicated since the v2.1 migration. The detector that reported the discrepancy was
not modified, and it now falls silent for these three because there is no discrepancy
left to report — not because it was quieted. `detect_format`'s warning is, for the first
time, covered by a test that fails when it stops firing.

## Lessons Learned
Two findings changed the code, and the second was about the first: robustness showed
that deleting S7's `plan tests` dropped the guarantee every fixture ran, and
best-practice then showed the guard added in response had shipped without the
demonstration the test plan requires of every other assertion in that subtest. Neither
would have been found by re-reading the eighteen header edits, which is where most of
the changeset's bytes are and where none of its risk was.

One reviewer claim was wrong and was measured rather than argued down: `Tests=2281` does
not move when an assertion is added inside a subtest, because `prove` counts top-level
results. Its adjacent point stood — the closing number had been quoted, not captured —
and was fixed.

The misalignment lens hit the capture defect: a 17-byte stub in its `.out`, classified
`error`, restored from the agent's own transcript to 7,641 bytes. The restored file was
handed back to `security-review-classify` for its verdict rather than self-certified,
and both the original `error` and the restored `findings` are recorded above. That is
the shape any future recovery should take.
