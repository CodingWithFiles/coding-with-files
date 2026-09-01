# Stop an empty phase set reading as terminal - Implementation Plan
**Task**: 264 (bugfix)

## Task Reference
- **Task ID**: internal-264
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/264-stop-an-empty-phase-set-reading-as-terminal
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement the `phase_set` contract per `c-design-plan.md`: a directory-taking hinge in
`CWF::WorkflowFiles`, one seam rename, eleven consumers converted, and a validator rule
guarding the twelfth.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/WorkflowFiles.pm` — **add** `phase_set_from_dir($templates_dir, $type)`
  beside `template_phase_entries` (which is unchanged). Owns the `eval`, the `carp` of the
  caught error, and the `@names ?` hinge. Export it via `@EXPORT_OK`.
- `.cwf/lib/CWF/WorkflowFiles/V21.pm` — **add** `phase_set($type)`: one line binding
  `$TEMPLATES_DIR`. `get_workflow_files` is unchanged and stays exported.
- `.cwf/lib/CWF/WorkflowFiles/V20.pm` — **add** `phase_set($type)`. It reuses the **same
  `@names ?` ternary** as the hinge rather than asserting `determined => 1` unconditionally:
  the invariant should be structural in both producers, not structural in one and argued in
  the other. It costs one line and cannot go wrong later. Unchanged otherwise.
- `.cwf/lib/CWF/TaskState.pm` — **rename** `expected_files` → `phase_set` (`:308`,
  `@EXPORT_OK` at `:22`, POD at `:293`); dispatch to the two backends' `phase_set`. Update
  `_get_all_statuses` (`:927`) to branch on `determined`. **Also `state_achievable`
  (`:145-165`) — a twelfth consumer, found at plan review.** It returns 0 at `:153` on an
  empty status list, which is the *same value* its "complete, no work left" cliff produces at
  `:162`: an unassessable child therefore ranks identically to a finished one. That is the
  defect's own conflation, one layer out from the gate. It is a ranking heuristic rather than
  a control, so the stakes are lower — but the earlier draft called this swap "behaviour
  unchanged" without having checked, which is the error worth not repeating. Disposition:
  return `undef` (not 0) for an undeterminable task, so callers rank it as *unknown* rather
  than as *done*; each `state_achievable` caller is checked for its `undef` handling in the
  same step. **Owner-confirmed in scope** — raised as scope drift by one function, answer:
  *"that's fine for this task, we'll be doing a refactor after which will clean up / review
  this anyway."* Tracked as AC11.
- `.cwf/lib/CWF/SubtaskGate.pm` — import `phase_set`; `_blocking_phases` (`:184`) returns
  `[ '(phase set)', 'undeterminable' ]` when `!$r->{determined}`; `nonterminal_children`
  (`:130-135`) records `determined`; `format_blocked` (`:157-161`) renders
  `phase set undeterminable` in place of the percentage for such a child **and suppresses
  the detail join for that child** — otherwise the line renders the same fact twice
  (`264 (bugfix) — phase set undeterminable — (phase set): undeterminable`). One statement
  per fact; the substituted percentage is the one that stays.
- **Import lists**: `cwf-checkpoint-commit:10` and `security-review-changeset:132` name
  `expected_files` in their `use CWF::TaskState qw(...)`. D2's compile-time failure catches
  these, so they are a completeness note rather than a risk — listed so the step is not
  surprised by them.
- `.cwf/scripts/command-helpers/security-review-changeset` — five sites (`:785, :897, :911,
  :1022, :1082`): replace the `ref $files eq 'ARRAY' && @$files` guard with the
  `determined` branch. Behaviour unchanged.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — `:259`: same swap; the existing
  "could not determine the phase set" warning stays.
- `.cwf/scripts/command-helpers/status-aggregator-v2.1` — `list_v21` (`:85-94`) calls
  `V21::phase_set`; on `determined => 0` the task is reported unassessable rather than the
  `:119` loop being skipped silently.
- `.cwf/scripts/command-helpers/context-inheritance-v2.1` — `:183`: calls `V21::phase_set`;
  on `determined => 0` emits "parent could not be read" rather than an empty structural map.
- `.cwf/lib/CWF/Validate/PerlConventions.pm` — add the belt rule. **This reverses the design
  phase's placement decision, on a correctness ground that only surfaced here.**
  `Validate::Consistency` has no source walker, no `@SCAN_ROOTS`, no file-selection predicate
  and no POD/comment stripper — all four exist in `PerlConventions` (`:52`, `:62-73`,
  `:86-88`, `:160`) — and, decisively, `Consistency::validate` opens with
  `return () unless -d "$git_root/implementation-guide"` (`:102-103`), so the rule would be
  **silently dead** in any checkout without task directories. A guard that can be switched
  off by an unrelated missing directory is not a guard. R1 outranks the naming tidiness that
  put it in `Consistency`, and duplicating ~40 lines of walker and stripper to keep that
  tidiness costs more than it buys.
  - The design's objection stands and is paid for, not waved away: `PerlConventions`' header
    claims its rules trace to `perl.md` and `git-path-output.md`. That sentence is **edited**
    to include the phase-set contract, and the rule is documented in
    `central-template-pool.md` as planned. One true sentence, versus a second scan root that
    can drift from the first.
  - **Rule**: a file under the existing `@SCAN_ROOTS` that *calls* `get_workflow_files`,
    exempting `TaskState.pm`, `Validate/TemplateRefs.pm`, **`WorkflowFiles/V20.pm` and
    `WorkflowFiles/V21.pm`**. The last two are not optional: they *define* and export the
    function, and `V20::phase_set` calls it — without them the rule fires on a clean tree,
    which puts a standing false positive on an integrity gate and teaches the operator to
    read it as noise.
  - **Call-shaped match, not bare name presence**: a `sub` definition, an `@EXPORT_OK` entry
    and a POD mention are not calls. Matched against `_strip_pod_and_comments` output, so a
    comment cannot satisfy it either.
  - Exemptions follow the existing `@GRANDFATHERED`/`%allow` idiom (`:45-49`) with its
    recorded rationale — adding one must be a source edit visible in review.

### Supporting Changes
- `.cwf/docs/abstractions/central-template-pool.md` — rewrite the "Where it leaks" entry
  (`:66-70`), whose stated rationale this change destroys; fix the stale
  `CWF::TaskState::expected_files` mention at `:74`; document the belt rule.
- `.cwf/scripts/command-helpers/template-copier-v2.1` — `:536`, stale name in a comment.
- `.cwf/security/script-hashes.json` — sha256 refresh for every edited recorded file, same
  commit as each edit (`hash-updates.md`).
- `t/workflowfiles-v21.t` — new subtests for `phase_set_from_dir` C1/C2/C3 against a temp
  tree, and the C4 determined-with-feature-set case.
- `t/workflowfiles-v20.t` — the FR4/AC3 assertion that v2.0 always reports determined.
- `t/subtask-gate.t` — the gate blocks on `determined => 0` (stubbed, see below), the C5
  end-to-end case (unstubbed), and the rendered message: names the child, says the phase set
  could not be determined, no percentage, and **the fact appears once**.
- `t/task-state.t` — the AC7 list/scalar-context subtest, and `state_achievable` returning
  `undef` rather than 0. **No new file**: the earlier draft proposed `t/taskstate-phase-set.t`
  for three assertions, two of which are written elsewhere in this same plan — the non-empty
  invariant is tested at the hinge in Step 1 where the branch actually lives, and the C5 path
  is subsumed by Step 4's unstubbed end-to-end case. That leaves one subtest, which belongs
  in the seam's existing test file. (The proposed name also broke the `<base>-<aspect>.t`
  convention: the module's tests are `t/task-state.t`.)
- `t/validate-perl-conventions.t` — the belt rule: a planted file under `.cwf/scripts`
  calling `get_workflow_files` **fires**; the four exemptions do **not** fire; and a file
  whose only occurrence is in a comment or POD does **not** fire. A source-matching
  validator's failure mode is silently never matching, which passes a clean tree whether or
  not it works — so the rejection path is the test that matters, and under D2 this rule is
  the only guard on the three backend-direct consumers.
- `t/status-aggregator.t` / `t/context-inheritance.t` (or their nearest existing homes) —
  the two new messages carry no path and no `$!`. That constraint regresses invisibly.

**Not modified, deliberately** (see `c-design-plan.md` D2): `template_phase_entries`, both
`get_workflow_files`, `.cwf/lib/CWF/Validate/TemplateRefs.pm`, `t/lib/CWFTest/Fixtures.pm`,
and the ~30 existing producer-test call sites.

- **Deletes**: expected_files

**The deletion sweep's live hits, adjudicated.** `plan-mechanical-check` reports the symbol
still referenced in 60+ files. All but the following are historical wf documents under
`implementation-guide/`, `CHANGELOG.md` and `BACKLOG.md`, which record what was true when
written and are **not** rewritten. The live set is exactly:
- Code, already listed above: `SubtaskGate.pm`, `TaskState.pm`, `cwf-checkpoint-commit`,
  `security-review-changeset`, `template-copier-v2.1` (comment),
  `central-template-pool.md`.
- Two stale comments the sweep found that the file list above did not:
  `t/checkpoint-anchor.t:799,804` (a subtest name and a comment) and
  `t/security-review-changeset.t:2348` (a comment). Renamed with the symbol — a subtest
  named after a function that no longer exists is a small lie that outlives everyone.
- **False positive**: `.cwf/scripts/validate-migration.sh:111,114` is a Bash array named
  `expected_files`, unrelated to the Perl symbol. Not touched.

## Implementation Steps
### Step 1: The hinge, test-first
- [ ] Write the failing `phase_set_from_dir` tests in `t/workflowfiles-v21.t` — C1 (missing
      dir), C2 (unreadable, with skip-with-reason), C3 (no phase entry), C4 (unsupported but
      well-formed type → determined, feature set), C5 (type failing `/\A[a-z]+\z/` → determined
      0, error carped)
- [ ] Add `phase_set_from_dir` to `WorkflowFiles.pm`, exported. Catching form is
      `eval { ...; 1 } or do { my $err = $@; ... }` — **not** `eval {}; if ($@)`
- [ ] `carp` the caught error. Fixed text only: the croaks at `:198`/`:200` interpolate
      neither the type nor the directory, so they are emitted verbatim. **Do not append the
      offending type.** Do not re-prefix either — `$err` already opens
      `[CWF] WorkflowFiles: `, so `"[CWF] WorkflowFiles: ... $err"` prints it twice
- [ ] **Add a comment at `WorkflowFiles.pm:198` and `:200`** recording that these croak
      texts must stay literal *because* `phase_set_from_dir` emits them verbatim into
      operator- and model-visible stderr. Today's safety is a property of the current text,
      not of the code; a later `die` interpolating `$dir`, `$!` or an entry name would
      reopen the unclamped-text category with nothing to stop it
- [ ] **Warned-set key for the C5 branch, specified here because there is nothing to
      reuse.** `%_warned_dirs` is keyed `"$dir\0$type"` built at `:209-210`, *after* both
      croaks — on this path no `$dir` exists and `$type` may be `undef`. Key on the offending
      `$type` (with a fixed sentinel for `undef`), **stored in the hash and never emitted**,
      giving one carp per distinct bad type. The two rejected alternatives, and why: an
      unkeyed carp fires per child per run and floods stderr into model context at eleven
      consumers; a single fixed key emits one context-free line per process for N distinct
      failures, which `WorkflowFiles.pm:231-233` already records as the hazard when two
      conditions share a key
- [ ] Confirm `template_phase_entries`' existing subtests still pass **unchanged**

### Step 2: The two backends
- [ ] `V21::phase_set` — one line; add to `@EXPORT_OK` alongside `get_workflow_files`
- [ ] `V20::phase_set` — always determined; add to `@EXPORT_OK`
- [ ] `t/workflowfiles-v20.t`: assert v2.0 never reports `determined => 0` (AC3)

### Step 3: The seam
- [ ] Rename `TaskState::expected_files` → `phase_set`: sub, `@EXPORT_OK`, POD
- [ ] Run the `design-alignment.md` §3 audit:
      `git ls-files | grep -v ^implementation-guide/ | xargs grep -l expected_files`
- [ ] `t/taskstate-phase-set.t`: same result in list and scalar context; `determined => 1`
      never carries empty `files`; the C5 path returns rather than dies

### Step 4: The gate (the defect)
- [ ] `t/subtask-gate.t`: stub `*CWF::SubtaskGate::phase_set` — **the importing package's
      glob**, not `*CWF::TaskState::phase_set`, which is inert because `SubtaskGate.pm:8`
      aliases the symbol at compile time. Stub carries a call counter the test asserts
      non-zero, so an inert stub fails rather than passes
- [ ] Assert the parent is blocked, the message names the child, says the phase set could
      not be determined, and prints **no percentage**
- [ ] Add the unstubbed C5 case: a child directory whose type fails `[a-z]+`, through the
      real dispatch into `_blocking_phases`
- [ ] **Name the pre-fix observation per test, and check it.** The earlier draft said
      "confirm these fail against the current code by *passing*", which inverts the
      write-a-failing-test-first rule and is false for both tests: the unstubbed C5 case
      *dies* on the producer's croak, and the stubbed case *dies* dereferencing a hashref at
      `_blocking_phases:204`. Neither passes. And since Step 4 follows the Step 3 rename,
      "against the current code" is a compile failure, not a red test — an unfalsifiable
      red. So: run each new test once before its production change lands and record the
      specific failure it produces
- [ ] Implement `_blocking_phases`' `determined` branch, the `nonterminal_children` field,
      and `format_blocked`'s percentage substitution
- [ ] Confirm the legacy `b-` carve-out (`:186-201`) still behaves identically

### Step 5: The seven remaining consumers
- [ ] `security-review-changeset` ×5 — swap the guard, behaviour unchanged
- [ ] `cwf-checkpoint-commit:259` — swap the guard, keep the warning text
- [ ] `TaskState::_get_all_statuses:927` — swap the guard, still returns `()`
- [ ] `TaskState::state_achievable:153` — return `undef`, not 0, so an unassessable task no
      longer ranks identically to a finished one; check each caller's `undef` handling
- [ ] `status-aggregator-v2.1` — new unassessable report. **Specify the shape, not just the
      intent**: what `list_v21` returns on `determined => 0`, who prints it, what
      `calculate_progress` (`:111-115`) reports in place of the `0%` that would otherwise sit
      beside it looking like a fresh task, and whether the exit status changes. For a
      machine-consumed helper an advisory line on stdout with exit 0 is not a degradation
      path. Message is fixed text plus `num`/`type` only
- [ ] `context-inheritance-v2.1` — new "parent could not be read". Same three: return shape,
      who prints, exit code. Same message constraint

### Step 6: The belt and the docs
- [ ] `PerlConventions` rule per Files to Modify: call-shaped match against
      `_strip_pod_and_comments` output, four exemptions in the `@GRANDFATHERED` idiom
- [ ] Edit `PerlConventions`' header sentence so its stated scope stays true
- [ ] `t/validate-perl-conventions.t` — fires, exempts, and does **not** fire on a comment
- [ ] Document the rule in `central-template-pool.md`, with the two stale-text fixes
- [ ] `template-copier-v2.1:536` comment; `t/checkpoint-anchor.t:799,804` subtest name and
      comment; `t/security-review-changeset.t:2348` comment
- [ ] **Contract documented once, at `phase_set_from_dir`** — both shapes, C1–C5, "never
      dies". The other three `phase_set`s get a one-line pointer to it, not a copy: four
      copies is what the design's own "a contract stated twice is a contract that will
      drift" rules out, and the copy above `V20::phase_set` would be wrong on arrival since
      that function cannot report C1–C5.
- [ ] In `TaskState.pm`, **rename the existing `=head2 expected_files` POD and extend it** —
      that file is uniformly POD, so the design's "comment block, not POD" ruling (reasoned
      from `WorkflowFiles.pm`'s house form) does not carry across to it

### Step 7: Close out
- [ ] `prove -r t/` green
- [ ] `cwf-manage fix-security` if any working perms drifted, then `cwf-manage validate`
      clean against the real tree
- [ ] sha256 refresh for every edited recorded file

## Code Changes
### Before — `WorkflowFiles/V21.pm:83-89`
```perl
sub get_workflow_files {
    my ($task_type) = @_;

    my @names = CWF::WorkflowFiles::template_phase_entries(
        $TEMPLATES_DIR, $task_type);
    return \@names;
}
```

### After — `get_workflow_files` unchanged; `phase_set` added beside it
```perl
sub phase_set {
    my ($task_type) = @_;
    return CWF::WorkflowFiles::phase_set_from_dir($TEMPLATES_DIR, $task_type);
}
```

### The hinge — `WorkflowFiles.pm`, new
```perl
sub phase_set_from_dir {
    my ($templates_dir, $type) = @_;

    my @names;
    eval { @names = template_phase_entries($templates_dir, $type); 1 }
        or do {
            my $err = $@;
            # The croak texts at :198/:200 are fixed literals interpolating neither
            # the type nor the directory, so $err is safe to emit verbatim — and it
            # already carries the [CWF] prefix, so do not add a second one.
            # Keyed on the offending type (stored, never emitted): one report per
            # distinct bad type, rather than one per call at eleven consumers.
            my $key = defined $type ? "\0croak\0$type" : "\0croak\0(undef)";
            carp $err unless $_warned_dirs{$key}++;
            return { determined => 0, files => undef };
        };

    # Empty and undeterminable are the same value. This is the invariant, not a
    # convenience: a determined-but-empty set reads as "terminal" to SubtaskGate,
    # which is the defect this contract exists to remove.
    return @names ? { determined => 1, files => \@names }
                  : { determined => 0, files => undef };
}
```

### The defect — `SubtaskGate.pm:180-218`
```perl
    my $expected = expected_files($task_dir, $child->{type});   # before
    # ... for my $file_name (@$expected) { ... }
    # empty @$expected => empty @blocking => child reads TERMINAL

    my $set = phase_set($task_dir, $child->{type});             # after
    return [ '(phase set)', 'undeterminable' ] unless $set->{determined};
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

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

## Decomposition Check
- [ ] **Time**: >1 week? No — seven steps, under a day.
- [ ] **People**: >2? No.
- [ ] **Complexity**: 3+ concerns? No — one contract, its consumers, and one validator rule.
- [ ] **Risk**: Needs isolation? No.
- [ ] **Independence**: Separable? Steps 1–2 could land alone, but the seam rename in step 3
      is what forces every consumer to be converted; splitting there would ship the
      half-converted contract the requirements rule out.

**Zero signals triggered.** No decomposition.

## Plan Review — implementation

Plan revision reviewed: `caf8f0e7e16e2861760d8ee8e9974c17a4ebbee0`
Run key: `caf8f0e7e16e`

**Two structural corrections and one new consumer.** The belt rule moves back to
`PerlConventions` — the third round on that placement across two phases, decided by the one
argument that is about correctness rather than taste: `Consistency::validate` early-returns
without `implementation-guide/`, so the rule would be conditionally dead. And
`state_achievable` (`TaskState.pm:153`) is a twelfth consumer, returning 0 for an
undeterminable set — the same value as its "complete, no work left" cliff. The plan had
called that swap "behaviour unchanged" without checking, in a task whose whole subject is an
unchecked equivalence.

### Security Review

**State**: findings

Summary: the Validate::Consistency belt rule does not exempt WorkflowFiles/V20.pm and V21.pm, the files that must define and export get_workflow_files, so it reports violations against a clean tree and puts a standing false positive on an integrity gate; the "$err is safe verbatim" constraint is recorded only in the plan and not at the croak sites or in a test, so a future interpolated die inside template_phase_entries leaks filesystem-derived text into model-visible stderr; and Step 1's "reuse the existing warned-set keying" is not possible on the C5 path because %_warned_dirs is keyed on a $dir that is not formed until after the croaks, leaving either an unbounded hash keyed on the unvalidated $type or an unkeyed carp on every call

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/implementation/caf8f0e7e16e/security.md`

### Best-Practice Review

**State**: findings

Summary: Step 4 tells the implementer to confirm the defect's own tests "fail by passing", inverting the write-a-failing-test-first rule and certifying something that is false for both tests (each dies pre-fix, and the symbol does not exist until Step 3); the C5 carp's warned-set key is unspecified with no existing key reusable before the croak, so the likely keying emits one context-free line per process for all failures; and Steps 5-6 add two new messages and a source-matching validator rule whose failure mode is silently never matching, with no test named for any of them

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/implementation/caf8f0e7e16e/best-practice.md`

### Improvements Review

**State**: findings

Summary: the validator belt rule is placed in a module with no source walker or comment stripper, so it silently duplicates ~40 lines of an existing checker's machinery and lands behind an unrelated early return; its exemption list also omits the two backend files it will fire on, and a new test file duplicates two assertions the same plan already writes elsewhere

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/implementation/caf8f0e7e16e/improvements.md`

### Robustness Review

**State**: findings

Summary: The belt rule has no walker/strip infrastructure in Consistency.pm (which also early-returns without implementation-guide/) and no test, despite being D2's sole guard on the three backend-direct consumers; _get_all_statuses' "behaviour unchanged" swap leaves state_achievable scoring an undeterminable task identically to a finished one; the status-aggregator/context-inheritance reports lack return shape, percentage disposition and exit code; the C5 carp's warned-set key is unspecified and the obvious choice is the unvalidated type; Step 4's red-state instruction is self-contradictory; Step 3's audit leaves three grep hits undisposed.

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/implementation/caf8f0e7e16e/robustness.md`

### Misalignment Review

**State**: findings

Summary: Step 6's belt rule re-implements the File::Find walk, the identical @SCAN_ROOTS, the POD/comment stripper and the @GRANDFATHERED exemption idiom that CWF::Validate::PerlConventions already owns, without stating replace-or-duplicate (dead-code-audit Parallel implementation); the rename inventory misses three stale expected_files references in t/checkpoint-anchor.t and t/security-review-changeset.t while declaring the test surface closed; the phase_set_from_dir sample carps unconditionally against the module's established %_warned_dirs once-per-process convention and against Step 1's own instruction; and the new test file name breaks the <base>-<aspect>.t pattern set by t/task-state.t

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/implementation/caf8f0e7e16e/misalignment.md`

Mechanical check: 4 findings. The `path-high` (`Validate/TemplateRefs.pm`) is applied. Two
`path-advisory` are rejected as false positives (a new file this task creates; a line
reference). The `[symbol]` sweep on `expected_files` is adjudicated in full under
**Files to Modify**.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 264
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All eight planned steps executed. Three deviations, all recorded in
`f-implementation-exec.md` at the point they occurred:

1. **Twelve call sites, not eight.** `security-review-changeset` carried five duplicated
   three-line guards (collapsed to one file-local `phase_files` wrapper), and two helpers
   reach a version backend directly and had never been tested.
2. **The exemption list was wrong in both directions.** Two of the four planned exemptions
   (`V21.pm`, `TaskState.pm`) were dead — the POD stripper already handles them. A fifth
   exemption that seemed necessary (`PerlConventions.pm` matching itself) turned out to be
   self-inflicted by two characters: dropping the parentheses from the violation message
   literals removed the need entirely. `%PHASE_SET_EXEMPT` ships with exactly two entries.
3. **TC-18 replaced, not dropped**, once FR9's premise was disproved.

Review changed real code, not just the record: the gate had been re-parsing a magic string
for a fact the contract already carried; two new diagnostics blamed the task directory when
the fault is the *type's* template directory; and the security reviewer found that the
"literal croak texts are safe verbatim" invariant fails under `$Carp::Verbose`.

## Lessons Learned
**The omission guard should have been written before the survey, not after it.** The
`phase_set_contract` rule is a mechanical enumeration of exactly the call sites the manual
survey was trying to produce by hand — and it found the four the survey missed. Ordering
the plan the other way round would have made step 5 a checklist rather than a search.

**An exemption list is where a source-matching rule tells the truth or does not.**
Reasoning about which files "define and export" the symbol produced the wrong list twice
over. Running the validator against the real tree, and then being asked *why* each
exemption was needed, produced the right one — and the answer to "why" was, in the
awkward case, "because of a formatting choice I made ten minutes ago".

**Clamping a diagnostic leak at the wrong frame looks like a fix.** `local $Carp::Verbose
= 0` immediately before the `carp` reads correctly and does nothing, because the longmess
is rendered by the `croak` one frame down. The scope belongs around the `eval`.
