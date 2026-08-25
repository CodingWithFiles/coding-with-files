# Fix the Review Anchor tracked-file guard - Implementation Plan
**Task**: 254 (bugfix)

## Task Reference
- **Task ID**: internal-254
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/254-fix-the-review-anchor-tracked-file-guard
- **Template Version**: 2.1
- **Review Anchor**: 4cd02b1b5e8968cea2692698c7b9e017b08c87bb

## Goal
Implement the two-term anchor guard and the anchor-outcome diagnostic from
[D1](c-design-plan.md#d1-the-guard-tests-the-field-and-the-successors-own-status-not-the-file)
and [D2](c-design-plan.md#d2-the-checkpoint-states-its-anchor-outcome-on-every-run-that-reaches-the-decision),
red-first.

Restated because they are prohibitions and a citation would read as permission:
- **No new exit path.** Every anchor failure stays a `warn` or a no-op; the phase is
  already committed by the time this code runs.
- **No read-side change.** `security-review-changeset` is not touched (D3).
- **The no-successor path stays silent.** It emits nothing, so `t/checkpoint-anchor.t:393`
  keeps passing for the reason it was written.
- **`make_repo` is not given a `commit_task_dir` option.** New subtests commit the task
  dir themselves via the in-scope `git_in`. (`wf_file` *does* gain a `status` option —
  a different helper, a different reason: fidelity to the shipped templates, not
  convenience for one caller. See [Files to Modify](#files-to-modify).)
- **`next_wf_file`'s signature does not change.** It keeps returning a single scalar and
  emits its own diagnostics at the anomalous sites. A list return would silently break
  the scalar-context caller at
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit:102`, where `return ($path, $reason)`
  evaluates as the comma operator and binds the *reason* to `$next`.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — `record_review_anchor`: replace
  the `ls-files` probe with the two-term guard; add the outcome lines. `next_wf_file`:
  emit a diagnostic at each anomalous `return undef` site, and split the three cases
  currently merged at
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit:158`. Import `status_get` and
  `status_is_terminal` from `CWF::TaskState`.

### Supporting Changes
- `t/checkpoint-anchor.t` —
  - **`wf_file` gains a `status => …` option, defaulting to `'Finished'`**, and
    `make_repo`'s loop passes `status => 'Backlog'`. This is mandatory, not tidying:
    `wf_file` (`t/checkpoint-anchor.t:59-69`) appends `**Status**: Finished` to *every*
    stub unconditionally, so under term 2 every successor in every `make_repo` fixture is
    terminal, no anchor is ever recorded, and TC1 (`t/checkpoint-anchor.t:381`) and TC5e
    (`t/checkpoint-anchor.t:441`) go red while TC11 stays red after the fix. The fixture
    is also *wrong about production*: every `.cwf/templates/pool/*.md.template` ships
    `**Status**: Backlog`. The default stays `Finished` so the ~10 direct callers above
    line 290 are untouched.
  - Four new subtests (TC11–TC14 below); TC3's expected stderr wording updated.
- `.cwf/security/script-hashes.json` — `cwf-checkpoint-commit` is a hashed path
  (`.cwf/security/script-hashes.json:374-378`), so its `sha256` is refreshed in the same
  commit per
  [How (mechanical, in order)](../../.cwf/docs/conventions/hash-updates.md#how-mechanical-in-order)
  — edit, `sha256sum`, update the manifest entry in the same commit, validate.
  `t/checkpoint-anchor.t` is **not** hashed — verified, zero matches.
- `BACKLOG.md` — carries the entry filed during this phase's review
  (`plan-mechanical-check` reports every conforming `path:line` citation as a missing
  path). Unrelated to the fix; committed here because backlog edits are project history.

**Correction to [c-design-plan.md § Constraints](c-design-plan.md#constraints)**: it states
the recorded permission for `cwf-checkpoint-commit` is `0500`. The manifest records
**`0700`** (`.cwf/security/script-hashes.json:376`). Restore to `0700` after editing
**because that is the recorded value** — not because a lower mode would fail. Recorded
permissions are a *ceiling*: `validate` flags only files **more** permissive than recorded
and `fix-security` clamps `actual & recorded`, so `0500` would pass validation while
leaving the script unwritable for no reason. An earlier draft of this line inverted that
model.

No symbol is deleted: `capture_git` keeps its `rev-parse` caller, so there is no
`**Deletes**:` line.

## Implementation Steps

### Step 0: Fixture fidelity (must precede Step 1)
- [ ] `wf_file` gains `status => …` (default `'Finished'`); `make_repo` passes
      `'Backlog'`. Without this the red/green signal in every step below is meaningless.
- [ ] `prove t/checkpoint-anchor.t` still green against the **unfixed** helper. The
      fixture change alone must not move any existing result.

### Step 1: Red — the reproduction and the uncovered rows

**The red-first gate applies to TC11 and TC13 only, and that is a decision, not an
oversight.** TC12 and TC14 exercise cases the *old* guard also refuses — by
[truth-table](c-design-plan.md#guard-truth-table) row 3b the old and new guards agree —
so they are green today and green tomorrow. They are kept as regression guards against the
*rejected* anchor-presence-only design. Demanding a red state from them would mean either
faking one or dropping the gate wholesale, and the gate is the only thing standing between
this task and Task 252's outcome.

- [ ] **TC11 (row 3a, the bug) — red-first.** `make_repo` **with
      `body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) }`**, then
      `git_in($repo, 'add', '-A')` + `git_in($repo, 'commit', …)` so every template is
      tracked before any checkpoint. Checkpoint `a`; assert the next file carries a 40-hex
      anchor. The `body_for` is not optional: `make_repo`'s default body is empty, so
      `review_complete` is false, `anchor_get` is undef, and `record_review_anchor` returns
      at `.cwf/scripts/command-helpers/cwf-checkpoint-commit:130` — the subtest would fail
      both before *and* after the fix, for a reason unrelated to the guard.
- [ ] **TC13 (row 2) — red-first.** An *untracked* successor that already carries an
      anchor is not overwritten. The planted anchor must be a value that cannot equal the
      checkpoint's `HEAD` (`'0' x 40`), or the assertion cannot fail.
- [ ] **TC12 (row 3b, the invariant) — green today, kept as a regression guard.** Phase
      `b`'s file is committed and terminal but carries no anchor (checkpoint `a` while `a`
      is incomplete so nothing is inherited, then checkpoint `b`). Then make `a` complete
      **by rewriting its body to add the review block** — not merely by touching it:
      `status_set` is idempotent once `a` is `Finished`, so without a real content change
      the re-run exits at `git commit` before reaching the anchor decision and the subtest
      passes for the wrong reason. `t/checkpoint-anchor.t:412-416` carries this warning for
      the same trap; TC12 carries it too. Re-checkpoint `a`; assert `b` still carries no
      anchor and the refusal is stated.
- [ ] **TC14 (unreadable status) — green today, pins the fail-wide direction.** A
      committed successor with **no `## Status` section** must not receive an anchor. See
      Step 2's third bullet.
- [ ] **Observe TC11 and TC13 failing against the unfixed helper** and save the output to
      the scratch dir. This is the gate from
      [Test design implications](c-design-plan.md#test-design-implications-for-e--not-resolved-here):
      a reproduction whose red state is never demonstrated is indistinguishable from the
      subtests that passed over a dead mechanism.

### Step 2: Green — the guard
- [ ] Add `status_get status_is_terminal` to the `CWF::TaskState` import list.
- [ ] Replace the `ls-files` probe with the two terms; delete the stale comment block that
      argues the trackedness premise and replace it with one that argues the two terms
      **and names the fail direction of each**.
- [ ] **The status term refuses unless the status is affirmatively readable *and*
      non-terminal.** `status_get` returns the string `"Unknown"` — never `undef` — when
      `## Status` is absent, demoted, fenced, or the file is unreadable
      (`.cwf/lib/CWF/TaskState.pm:219-225`), and `status_is_terminal("Unknown")` is false.
      A bare `unless status_is_terminal(...)` therefore **writes** into a successor whose
      status could not be read: the narrowing direction, contradicting the invariant this
      function's own header states
      (`.cwf/scripts/command-helpers/cwf-checkpoint-commit:95-97`) and re-opening the case
      the deleted `ls-files` probe covered unconditionally. `"Unknown"` is a not-found
      sentinel, not a status; treat it as a refusal with its own outcome line. Template
      stubs carry `Backlog`, so TC11 is unaffected.
- [ ] **Term 2 covers `Skipped` and `Cancelled` as well as `Finished`**, and deliberately:
      the "a later sha would post-date its own checkpoint" argument only covers `Finished`,
      but a phase ended without one will never have an anchor consumer at all, and the
      chain already truncates there. Refusing is the safe direction. Assert one `Skipped`
      successor so the one-status argument is not silently doing three statuses' work.
- [ ] Re-run: TC11/TC12/TC13/TC14 green; TC1/TC2/TC3/TC4*/TC5e green.

### Step 3: Green — the diagnostic
- [ ] **`next_wf_file` keeps its signature** and emits its own `warn` at each anomalous
      `return undef`. The message then sits next to the condition that produced it, the
      single scalar-context caller at
      `.cwf/scripts/command-helpers/cwf-checkpoint-commit:102` is untouched, and no
      two-value contract has to be kept in step by the next change.
- [ ] **Split the three cases merged at
      `.cwf/scripts/command-helpers/cwf-checkpoint-commit:158`.**
      `return undef unless defined $idx && $idx < $#$files` conflates *"the checkpointed
      letter is not in this type's expected set"* (an anomaly — reachable via a leftover
      `b-` file in a `bugfix` task dir, which passes the `== 1` glob at
      `:49` and commits) with *"this is the last phase"* (by design). Only the latter is
      silent. Likewise `:164` merges zero matches with an ambiguous glob; they want
      different text because they want different repairs.
- [ ] Emit the outcome lines on **STDERR via `warn "$PROG: …"`** (see
      [Code Changes](#code-changes)).
- [ ] **The `recorded` line names the sha's source.** `$sha` comes either from this
      phase's `HEAD` or from the phase's own inherited anchor
      (`.cwf/scripts/command-helpers/cwf-checkpoint-commit:120-129`); an inherited value
      means the window did **not** advance, which is the condition a reader most needs to
      see, and D2 exists precisely so a healthy run and a stalled one stop looking alike.
      Same `if/else` that already computes it.
- [ ] **Red-first for the diagnostic too**, at least for the `successor unresolvable`
      branch — it is the branch the `next_wf_file` split exists to create, and an error
      path added without a test that first observed its absence is the same shape as the
      subtests this task exists to explain. The remaining outcome lines are asserted by
      TC11–TC14 and TC3, which already capture stderr.
- [ ] Update TC3's `like($err, qr/already tracked/)` to the new wording. It stays a stderr
      assertion, so the capture does not move.

### Step 4: Documentation
- [ ] The in-file comment block is the documentation for this mechanism; no separate doc
      update. `.cwf/docs/` says nothing about the trackedness premise — verified by grep
      at f-exec before claiming it.

### Step 5: Validation
- [ ] **Pre-refresh verification** (first, per
      [Pre-refresh verification](../../.cwf/docs/conventions/hash-updates.md#pre-refresh-verification)):
      `git log --oneline <last-hash-set-commit>..HEAD -- .cwf/scripts/command-helpers/cwf-checkpoint-commit`
      and confirm the intervening commits are this task's intended edits and nothing else.
- [ ] `sha256sum .cwf/scripts/command-helpers/cwf-checkpoint-commit` → update
      `.cwf/security/script-hashes.json` in the same commit.
- [ ] `chmod 0700` the helper (the recorded value).
- [ ] `prove -r t/` green.
- [ ] `.cwf/scripts/cwf-manage validate` clean.
- [ ] **Live proof**, with a pass condition a legitimate refusal can satisfy: after each of
      this task's own `e-` and `f-` checkpoints, either the successor's anchor equals that
      checkpoint's `HEAD`, **or** the outcome line names the term that refused. An
      unconditional "must carry a real anchor" would read a correct refusal — a re-run
      hitting term 1 — as the bug returning. `d-` already carries `4cd02b1`: the mechanism
      fired for the first time on this task's `c-` checkpoint, so the live signal exists
      and must be checked rather than assumed.

## Code Changes

### Before
```perl
    my $tracked = capture_git('ls-files', '-z', '--', $next);
    if (defined $tracked && length $tracked) {
        warn "$PROG: $next is already tracked; leaving its existing review anchor\n";
        return;
    }
```

### After
```perl
    # Two terms, because trackedness was a proxy for two different facts and was
    # false for both: a task whose a-phase commits the whole template set has every
    # later file tracked before it has an anchor.
    if (defined anchor_get($next)) {
        warn "$PROG: $next already records a review anchor; leaving it\n";
        return;
    }
    # Affirmatively readable AND non-terminal, never "not terminal": status_get
    # returns the STRING "Unknown" for a missing, demoted, fenced or unreadable
    # Status line, and "Unknown" is not terminal — so `unless terminal` would
    # WRITE into a successor whose status could not be read. Everything else in
    # this function degrades to a wider window; that one would narrow.
    my $status = status_get($next);
    if ($status eq 'Unknown') {
        warn "$PROG: cannot read a status from $next; not recording an anchor\n";
        return;
    }
    # The successor's own phase has ended, so any sha written now would be LATER
    # than its own checkpoint and would start its re-review after its own content.
    # Skipped/Cancelled have no checkpoint to post-date, but they will never
    # consume an anchor either; refusing is the safe direction for all three.
    if (status_is_terminal($status)) {
        warn "$PROG: $next is already a completed phase; not moving its anchor\n";
        return;
    }
```

Every reachable exit, refusals included. The claim this table makes is exhaustiveness, so
it carries the guard's own two refusals rather than leaving them to the snippet above:

| exit | line |
|---|---|
| no successor **by design** (last phase of the type's set) | *(silent — the only silent exit; pinned by TC2)* |
| checkpointed letter not in the type's expected set | `$PROG: <letter> is not a phase of this task type; no anchor recorded` |
| successor file missing | `$PROG: no wf file for phase <letter>; no anchor recorded` |
| successor glob ambiguous | `$PROG: phase <letter> matches N files; no anchor recorded` |
| successor already records an anchor | `$PROG: <next> already records a review anchor; leaving it` |
| successor's status unreadable | `$PROG: cannot read a status from <next>; not recording an anchor` |
| successor's phase already terminal | `$PROG: <next> is already a completed phase; not moving its anchor` |
| `rev-parse` failed after a good commit | `$PROG: could not read HEAD; no anchor recorded` |
| incomplete phase, nothing to inherit | `$PROG: <phase> is not review-complete and has no anchor to inherit; <next> keeps the baseline window` |
| `anchor_set` died | the existing `could not record review anchor in $next: $@` |
| recorded, window advanced | `$PROG: recorded review anchor <sha7> in <next> (this phase's checkpoint)` |
| recorded, window stalled | `$PROG: recorded review anchor <sha7> in <next> (inherited from <phase>)` |

## Test Coverage
**See e-testing-plan.md for complete test plan** — TC11–TC14 above are the
implementation-side statement of what must exist; `e-` owns the full matrix and the
regression sweep. `e-` must also decide where the `Skipped`-successor assertion and the
`successor unresolvable` red-first case live.

**Scope note on the diagnostic.** The design priced D2 at "three lines in a function
already being edited"; the table above is twelve outcomes. Keeping `next_wf_file`'s
signature (Step 3) puts most of that back where it belongs — a `warn` beside each existing
`return undef` — but the growth is real and is recorded here as deliberate rather than
accreted. The exit that earns D2 its keep remains
`.cwf/scripts/command-helpers/cwf-checkpoint-commit:130`: the one that is silently wrong
today.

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

Plan revision reviewed: `125fbfd3f56352f012e0b8e1886210feebb1b349`
Run key: `125fbfd3f563`

### Security Review

**State**: findings

Summary: The two-term guard's status term fails toward narrowing — status_get returns "Unknown" for an unreadable, missing, demoted or code-fenced Status heading, status_is_terminal("Unknown") is false, so the anchor is written into a successor whose status could not be read; that contradicts the function's own stated fail-wide invariant and is the case the deleted trackedness guard covered unconditionally. Refuse unless the status is affirmatively readable and non-terminal (template stubs carry "Backlog", so TC11 stays green), add the outcome-table row, and add a subtest for a committed successor with no readable Status. Minor: the plan's permission rationale inverts the ceiling model — restore 0700 because it is the recorded value, not because a lower mode would fail validate.

Report: `implementation-guide/254-bugfix-fix-the-review-anchor-tracked-file-guard/plan-reviews/implementation/125fbfd3f563/security.md`

### Best-Practice Review

**State**: findings

Summary: Step 3 changes next_wf_file to a list return without stating the shape or updating the scalar-context caller at :102, and leaves three `return undef` exits that PBP 124 forbids in list context; the diagnostic half of the change also enters as implementation with no red-first gate

Report: `implementation-guide/254-bugfix-fix-the-review-anchor-tracked-file-guard/plan-reviews/implementation/125fbfd3f563/best-practice.md`

### Improvements Review

**State**: findings

Summary: the shared test fixture writes **Status**: Finished into every stub, so D1 term 2 turns TC1 and TC5e red and leaves TC11 unfixable — fixture work the plan budgets nothing for; TC12 is green today by the design's own truth table so Step 1's red-first gate is unachievable as stated; and the next_wf_file two-value protocol can be replaced by warns at the two anomalous return sites, which also splits a third case the plan silently mis-files

Report: `implementation-guide/254-bugfix-fix-the-review-anchor-tracked-file-guard/plan-reviews/implementation/125fbfd3f563/improvements.md`

### Robustness Review

**State**: findings

Summary: the new guard reads only the successor's markdown and a missing status heading makes it fail open into the narrowing direction; the diagnostic cannot tell an advancing anchor from a carried-forward one; and the headline reproduction subtest would stay red after the fix because its fixture supplies no completed review lenses

Report: `implementation-guide/254-bugfix-fix-the-review-anchor-tracked-file-guard/plan-reviews/implementation/125fbfd3f563/robustness.md`

### Misalignment Review

**State**: findings

Summary: the plan reuses the checkpoint-anchor test fixture without accounting for its hardcoded terminal Status, which the new guard's second term now reads — breaking TC1/TC5e and TC11; plus an omitted pre-refresh hash verification and a superseded section-citation form

Report: `implementation-guide/254-bugfix-fix-the-review-anchor-tracked-file-guard/plan-reviews/implementation/125fbfd3f563/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned step executed; per-step Actual/Deviations are in `f-implementation-exec.md`.
Three things the plan did not contain:

1. **The guard shape changed twice** — once in the `f-` review round, once in `g-`. The
   final form is smaller than the planned one (one allowlist, one source).
2. **`opendir`/`readdir` replaced `glob` at both phase-file call sites**, and
   `capture_git` was deleted in favour of the already-tested `CWF::Common::resolve_head_sha`.
   Neither was in the plan; both came from changeset reviewers.
3. **Five outcome lines shipped from this phase unasserted** and were pinned in `g-`, with
   a mutation check added to prove the retro-fitted assertions were not vacuous (6/6 red).

`prove -r t/`: 90 files, 1,471 tests, all successful. `cwf-manage validate`: OK.

## Lessons Learned
- **A plan that names the files to touch does not price the review rounds.** The fix was
  correct in outline from `c-` and took minutes; the two review rounds took roughly as long
  as everything before them, and that is where the correctness was actually established.
- **When the plan adds new diagnostic output, the plan must also add its assertions.** This
  plan listed the outcome lines and did not list the subtests pinning them — the same
  "shipped with no evidence" shape as the bug under repair.
- **Hash-refresh discipline held.** `cwf-checkpoint-commit`'s sha was refreshed in the same
  commit on each of the three occasions its source changed, and its recorded `0700` was
  restored each time.
