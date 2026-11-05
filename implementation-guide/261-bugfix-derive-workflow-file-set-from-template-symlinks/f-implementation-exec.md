# Derive workflow file set from template symlinks - Implementation Execution
**Task**: 261 (bugfix)

## Task Reference
- **Task ID**: internal-261
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/261-derive-workflow-file-set-from-template-symlinks
- **Template Version**: 2.2
- **Review Anchor**: b0cee43d3d14ec3be5f1c0424f76c06f0b7f5c2b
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

Steps 1–7 executed in order. Results below, one heading per planned step.

## Actual Results

### Step 1: Patterns first
- **Planned**: Re-read the two `dirname(__FILE__)` precedents (`Common.pm:504-513`,
  `SecurityReview.pm:37-40`), the `croak`-on-bad-input shape (`TaskState.pm:598`), and confirm
  the FR2 baseline is recoverable from git rather than a scratch snapshot.
- **Actual**: All three read. `Common.pm:504-513` carries the reasoning verbatim — resolve from
  the module's own directory, *not* `$FindBin::Bin`, because `FindBin::Bin` is the entry-point
  script's directory and would differ per caller. That comment is reproduced in condensed form
  at `V21.pm`'s `$TEMPLATES_DIR`. `TaskState.pm:598` is `croak '...' unless defined $x && $x =~ /\A[a-j]\z/`
  — the exact shape FR4a needed, anchored `\A…\z`, so `template_phase_entries` matches it.
  Baseline `4928fff7` confirmed to hold `%WORKFLOW_FILES` intact.
- **Deviations**: None.

### Step 2: The lister (`CWF::WorkflowFiles`)
- **Planned**: Add `phase_entry_name`, `@SUPPORTED_TYPES`, `supported_types` and
  `template_phase_entries`; croak on a malformed type, classify inside the lister, warn and
  return `()` on an environment failure, warn once per `"$dir\0$type"` per process, no cache.
- **Actual**: All added, `.cwf/lib/CWF/WorkflowFiles.pm`. `use Carp qw(croak)` added and
  `@EXPORT_OK` gained `template_phase_entries` and `phase_entry_name`. The pattern
  `\A([a-j]-[a-z-]+)\.md\.template\z` exists exactly once, in `phase_entry_name`; the producer
  filters with it and Step 4's gate flags what it rejects, so there is no second copy.
  `@SUPPORTED_TYPES` is a closed literal with its reason recorded in the code: a listing of
  `.cwf/templates/` would admit `pool` and `install`, and `pool` holds a complete a–j set.
- **Deviations**: **One addition.** `template_phase_entries` also croaks on an undefined or
  empty `$templates_dir`. Not in the plan, but the same class as FR4a — caller misuse of an
  argument that becomes a path — and the alternative is an uninitialised-value warning from
  string concatenation followed by a warning naming `"/feature"`, which reports the wrong cause.

### Step 3: The wrapper (`V21.pm`)
- **Planned**: Add the three imports, compute the default templates directory at load without
  dying, delete `%WORKFLOW_FILES` and the `=head1 WORKFLOW FILES` POD block, reduce
  `get_workflow_files` to a thin caller, delegate `supported_types`.
- **Actual**: Done. 53 lines of hash and 15 lines of POD deleted; `get_workflow_files` is now
  four lines. `$TEMPLATES_DIR` is `Cwd::abs_path($path) // $path` — no die at load, and the
  `//` fallback matters because `abs_path` returns `undef` for a path that does not exist,
  which would otherwise turn a missing directory into an undef croak from my own Step 2 guard
  and report caller misuse for an environment failure. A new `=head1 SINGLE SOURCE OF TRUTH`
  section states where the set lives and the croak-vs-warn split.
- **Deviations**: **Two, both corrections to the plan's code sketch.**
  1. The plan's path literal was `'/../../templates'`. That is correct for `Common.pm`
     (`.cwf/lib/CWF/`) but `V21.pm` sits one level deeper at `.cwf/lib/CWF/WorkflowFiles/`, so
     the correct literal is `'/../../../templates'`. Verified by the FR2 check below, which
     could not have passed against the plan's value.
  2. The plan's sketch had `s/\.template\z// for @names;` in the wrapper. Redundant: Step 2's
     own text specifies `phase_entry_name` returns the `.md` name, so the lister never emits a
     `.template` suffix. The sketch and the step text disagreed; the step text is authoritative
     and the strip is not written. `t/workflowfiles-v21.t` asserts no returned name ends
     `.template`, so the two cannot silently diverge again.

### Step 4: The gate (D5a)
- **Planned**: One new violation category in `CWF::Validate::Templates` — entry-name shape,
  flagging on `phase_entry_name` returning `undef`; leave `next unless -d $dir` alone; build no
  `ln -sfn` fix string for this category.
- **Actual**: Added, calling `CWF::WorkflowFiles::phase_entry_name` rather than restating the
  pattern. `field` is `entry-name`, `actual` carries the offending name, and `fix` names only
  the *directory* and says to remove or rename — no command is constructed and the name is not
  interpolated into one. `next unless -d $dir` untouched: the missing-type-directory category
  belongs to the successor backlog item.
- **Deviations**: A flagged entry `next`s rather than falling through to the symlink checks, so
  each malformed entry yields exactly one violation. The plan did not say either way. Falling
  through would report a dotfile twice — once for its shape, once for not being a symlink —
  and the shape fix (remove or rename) subsumes the second finding.

### Step 5: Callers
- **Planned**: No consumer of `get_workflow_files` modified. Keep `cwf-checkpoint-commit`'s
  guard, correct only the four comment lines that justify it by the deleted fallback. Delete
  `CWF::TemplateCopier::Core::discover_templates`.
- **Actual**: `status-aggregator-v2.1` untouched, as planned. The checkpoint guard is unchanged
  code; its comment now says the guard is **live since Task 261** and states the condition that
  reaches it, replacing the claim that it was unreachable. `Core::discover_templates` deleted
  with its POD, the `SYNOPSIS` call, and the now-unused `File::Spec` import (confirmed: line 77
  was its only other use). `copy_templates`'s POD no longer describes its parameter as coming
  from a function that no longer exists — it describes the parameter's actual shape.
- **Deviations**: None.

### Step 5a: Stale references to the deleted symbols
- **Planned**: Correct the docs and comments that describe the tree as it *is*; leave records
  (`BACKLOG.md`, `CHANGELOG.md`, `implementation-guide/`) alone; leave V20's own hash alone.
- **Actual**: Corrected — `.cwf/docs/abstractions/central-template-pool.md`,
  `.cwf/docs/skills/task-type-inference.md`, `.cwf/docs/workflow/workflow-overview.md`,
  `CWF-PROJECT-SPEC.md` (2), `DESIGN.md`, `.cwf/lib/CWF/SubtaskGate.pm:186`,
  `t/subtask-gate.t:221`, `t/workflowfiles-v21.t:41`. The rubric's "Adding A New Task Type"
  step 4 changed meaning rather than wording: there is no second step list to write, but a new
  type **must** be added to `@SUPPORTED_TYPES` or it silently resolves to the feature set — the
  doc now says that.
- **Deviations**: **Two files the plan's sweep missed**, both found by re-running it after the
  deletions. `t/templatecopier.t:6` justified excluding `discover_templates` from its coverage,
  which no longer exists; `t/task-type-inference-rubric.t:33` had a `use CWF::WorkflowFiles::V21`
  added at Task 260 solely for Assertion 3b. The `use lib` line is kept (with its reason
  restated) and the now-unused module import dropped. `t/template-copier-standing-requirements.t:14`
  was checked and **not** edited: it names `template-copier-v2.1`'s own `discover_templates`,
  which D7 deliberately keeps.
  V20 additionally gained the D9 note explaining why its literal stays: v2.0 is a frozen format
  with no template directories to derive from, so a literal describing a format that cannot
  change is not a second encoding.

### Step 6: Tests
- **Planned**: The temp-tree builder in `t/lib/CWFTest/Fixtures.pm`, the derivation cases in
  `t/workflowfiles-v21.t`, the one D5a category in `t/validate-templates.t`, Assertion 3b
  retired with its reason recorded.
- **Actual**: `create_templates_tree($base, $type, @entries)` added — builds `pool/` and one
  type directory, symlinks each entry, and takes a `file:` prefix to seed a regular file where
  a symlink belongs. No test touches `.cwf/templates/`. Cases landed: TC-2, TC-3, TC-4, TC-6,
  TC-6a, TC-7, TC-8 in `t/workflowfiles-v21.t`; TC-12 in `t/validate-templates.t`. TC-9 and
  TC-10's existing subtests pass **unmodified**, which is the whole of FR4b/AC4b. Assertion 3b
  retired in place, its replacement comment stating that it would now compare the symlinks with
  themselves — a test that cannot fail is not evidence — and that Assertion 3 still pins the
  rubric to the same directories through its own independent reader.
- **Deviations**: TC-7 gained `'Feature'` and `'feature '` to the malformed-type set. Both are
  the `\z`-vs-`$` anchoring case: with `$` the trailing-newline variant of a trailing-space type
  would pass. Cheap to assert, and the class it guards is exactly why the plan specified `\A…\z`.

### Step 7: Documentation and integrity
- **Planned**: Update the abstraction doc; refresh the recorded sha256 for every edited
  hash-recorded file by the `hash-updates.md` route (**not** `recompute-hashes`); chmod each
  edited script back to its recorded mode; `prove -r t/` and `cwf-manage validate` clean.
- **Actual**: Eight recorded files refreshed:
  `central-template-pool.md`, `SubtaskGate.pm`, `TemplateCopier/Core.pm`, `Validate/Templates.pm`,
  `WorkflowFiles.pm`, `WorkflowFiles/V20.pm`, `WorkflowFiles/V21.pm`, `cwf-checkpoint-commit`.
  Pre-refresh verification per `hash-updates.md#pre-refresh-verification` was run as a single
  `git log <last-hash-set-commit>..HEAD -- <the eight paths>` and returned **empty** — the last
  hash-set commit is `4928fff7`, so every difference is this task's own working-tree edit and
  there is no pre-existing per-file drift being papered over. Digests computed with `sha256sum`
  and the eight `sha256` entries edited by hand; `recompute-hashes` was not run.
  `task-type-inference.md` and `workflow-overview.md` are not recorded and needed no refresh.
  `cwf-manage validate`: **OK**. No permission violation appeared at any point, so no clamp was
  needed; every edited file is at or below its recorded ceiling.
- **Deviations**: None.

## FR2 migration check (AC2) — actual output

The baseline is recovered from git, not from a snapshot, so it is verifiable independently of
this session. Script at `<scratch>/task-261/fr2-migration-check.pl`; it extracts the
`%WORKFLOW_FILES` literal from `git show 4928fff7:.cwf/lib/CWF/WorkflowFiles/V21.pm` and
compares it, **order included**, against what is now derived:

```
bugfix     SAME   baseline= 8 derived= 8
chore      SAME   baseline= 7 derived= 7
discovery  SAME   baseline= 8 derived= 8
feature    SAME   baseline=10 derived=10
hotfix     SAME   baseline= 8 derived= 8

FR2: all five types identical, order included
```

Deliberately not landed as a fixture: a golden five-type list under `t/` would re-create the
second encoding this task exists to delete. Re-run unchanged after the changeset-review fixes
below.

## Changeset review — what was fixed, and what was not

All five reviewers returned `findings`. Fifteen distinct findings; ten fixed in this phase,
five recorded. The reports are preserved under `changeset-reviews/implementation-exec/` and
each section below points at its own.

### Fixed here

| Finding | Change |
|---|---|
| `our $TEMPLATES_DIR` is a caller-settable package global the design explicitly ruled out (security 4, best-practice 3) | `my`, with the reason in the code. Nothing outside the module read it. |
| `phase_entry_name` uses `return undef` while its primary caller is a `map` (best-practice 2) | Bare `return;`, and the compensating `grep { defined }` deleted. |
| `supported_types` documents a sort it does not perform (best-practice 4) | `return sort @SUPPORTED_TYPES;`. It is rendered into `Validate::Config`'s user-visible messages, and the rubric now tells maintainers to *append*. |
| Library warns with `warn`, not `Carp::carp` (best-practice 5) | `carp`, with a note on why the message names the directory rather than relying on the location. |
| A newline in an entry name reaches two unescaped print sinks (security 3) | `_escape` renders control characters visibly; **both** `file` and `actual` are built from it. TC-12 gained a forged-record name and asserts no raw control character survives. |
| Dangling `L<>` to a module with no POD (best-practice 6) | Points at the source location in plain text instead. |
| `@FULL` re-encodes the ten phase names in a test that never lists a tree (improvements 2) | Deleted; TC-7 builds a one-entry tree. |
| The abstraction doc claims a single reader (misalignment 1, robustness 2) | Softened to "the reader every *consumer of the phase set* goes through", **and** a new "Where it leaks" bullet names the four readers and the defect their disagreement produces. |
| `DESIGN.md` states a non-drift property the tree does not have (misalignment 2) | Now distinguishes *maintenance* drift (removed) from *reader* drift (not removed). |
| The rubric's "adding a new type" procedure omits the naming rule the derivation enforces (robustness 3) | Step 1 now states `<a-j>-<slug>.md.template` and what happens to an entry outside it. |

Two backlog entries this task authored were also corrected, because they described work that
was reversed and a function that no longer exists (misalignment 3), and the successor entry's
central claim was half wrong (security 2, below).

### Security 2 — a claim of mine that was false, in three artefacts

`b-requirements-plan.md` FR4, `c-design-plan.md` D4 and the successor BACKLOG entry each state
that on an empty phase set `security-review-changeset` "builds a changeset covering no files,
which a reviewer reads as nothing changed". The reviewer checked all five `expected_files`
callsites and none does that — the changeset's file list is not derived from `expected_files`
at all. On an empty set the helper **over-supplies**: the anchor falls back and the window
widens, the derived exclusion class empties so more files are supplied, and the two remaining
uses are unreachable without a `$wf_step_file` that was already declined. I verified this
against the source and agree.

It matters because the entry presented "two fail-open sites" as the argument for scheduling the
successor. One of the two does not exist, and worse, it points the successor's author at a
helper where the correct action is to change nothing — "fixing" it would move it *away* from
the fail-wide posture it deliberately holds. **The BACKLOG entry is corrected.** `b-` and `c-`
still carry the false claim; correcting them needs `/cwf-requirements-plan` and
`/cwf-design-plan`, which is an owner call and is flagged rather than done unilaterally.

`CWF::SubtaskGate` remains a genuine fail-open site and now carries the whole case.

### Recorded, not fixed

- **Robustness 1–2 / misalignment 4 — the strongest finding, and it is not closed.** The
  copier's filter (`\.template$` plus `-l`) is *looser* than the derivation's
  `\A([a-j]-[a-z-]+)\.md\.template\z`. So `template-copier-v2.1` will write
  `a-task_plan.md.template` into a task and the derivation will drop it: **the Task 260 shape —
  a file on disk that nothing enumerates — reached by a new route.** `Validate::Templates`
  reports it, but only when someone runs `cwf-manage validate`; it is not on the path that
  creates the file, so the *partial*-drop case has no runtime signal (only total drop warns).
  The fix the reviewer proposes — filter the copier's candidates through `phase_entry_name` and
  take its existing `exit 2` — is a change to the live task-creation path, which design decision
  D7 put out of scope. Folded into the existing backlog entry *"Task creation silently skips a
  non-symlink template entry"*, which now carries the pattern-disagreement table, both
  directions of divergence, and that fix as its step 2. **This is the finding to raise with the
  owner**, because it means this task did not fully close the class it was opened for.
- **Security 1 — `CWF::SubtaskGate` gains a fail-open path.** Disclosed in FR4/D4 before exec,
  deferred by owner decision with a named successor. Recorded in the security section rather
  than only in a design rationale, which is the reviewer's point and is correct.
- **Best-practice 1 — the environment-failure contract returns a sentinel where the cited
  guidance says throw.** This is the warn-not-throw decision the owner took explicitly; the
  reviewer records it as advisory and already owned, and I agree with that framing.
- **Robustness 4 — one entry per letter is now enforced by nothing.** `%WORKFLOW_FILES`
  guaranteed it implicitly. Consumers degrade acceptably, but
  `security-review-changeset:775`'s comment "Letter ordering IS the array index" now rests on
  an unenforced invariant. Added to the same backlog entry as a duplicate-letter check.
- **Improvements 1 and 3 — test-scaffolding consolidation.** `make_fixture` in
  `t/validate-templates.t` and the new `create_templates_tree` build the same shape, and
  `warnings_from` is a sixth copy of the warning-capture idiom. Both are real R3 points about
  code this task touched. Not taken because merging the two builders means editing every
  existing `t/validate-templates.t` subtest, which is test churn beyond this task's blast
  radius, and retrofitting nine `warnings_from` sites likewise. Stated here rather than
  quietly dropped.

## Blockers Encountered

None that stopped work. Two failures were hit and resolved:

1. **The test suite went red mid-exec, in five files** — `cwf-manage-fix-security`,
   `cwf-manage-update-end-to-end`, `cwf-manage-update-migrate`, `version-records-commit-sha`
   and `backlog-roundtrip-live`. The first four were self-inflicted and expected: the sha256
   entries for the edited library files were still the pre-edit digests, and those tests run
   `validate`/`fix-security` end-to-end. Step 7's refresh cleared all four. Recorded here rather
   than passed over because "integrity tests fail until the manifest is refreshed" is the signal
   working correctly, and a run that skipped Step 7 would have shipped it.

2. **`t/backlog-roundtrip-live.t` — a real regression, caused by this task's own planning
   phase.** `BACKLOG.md` no longer round-tripped byte-identically: four blank lines were lost.
   Traced to the successor backlog entry written during plan review, which used `###`
   sub-headings inside its body. `###` is the level the heading-tree contract reserves for an
   entry's metadata keys (`Task-Type`, `Priority`, `Identified in`), so the parser read four
   prose headings as structural nodes and the serialiser re-emitted them without their
   following blank line. Confirmed by probing a **copy** of `BACKLOG.md` with the headings
   demoted to `####`: parse errors 0, round-trip byte-identical. Fixed on the live file through
   `backlog-manager delete` + `add` (not a direct edit), and `backlog-manager validate --all`
   is clean. Worth stating plainly: the failure was committed at the phase-e checkpoint and
   would have reached `main` had the full suite not been run here.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

**Deferrals**: none new in this phase. The two carried in from planning — the consumer recovery
policy (FR6a/D6) and the missing-type-directory validator category — were deferred on an
explicit owner decision before exec began, with their requirements withdrawn in place and the
successor backlog entry *"Task status silently drops phases from both numerator and
denominator"* holding the full analysis.

## Observation, not a finding

`.cwf/lib/CWF/WorkflowFiles.pm` is tracked as `100755` where every other `CWF::*` module is
`100644`. Pre-existing (`git ls-files -s` at `HEAD`), not caused here, and not an integrity
violation — `.pm` entries carry no `permissions` key, so there is no recorded ceiling to exceed,
and the working mode is `0700` under the repo's `umask 0077`. Recorded because this task edited
the file and someone will otherwise re-discover it; changing a tracked file mode is a
committable diff and belongs to a task that means to make it.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/changeset-reviews/implementation-exec/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/changeset-reviews/implementation-exec/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/changeset-reviews/implementation-exec/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/changeset-reviews/implementation-exec/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/changeset-reviews/implementation-exec/misalignment.md`

Changeset context block: **present**.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
`prove -r t/` — **91 files, 1559 tests, all successful**, with no test skipped, weakened or
deleted to accommodate the change; the one retirement (Assertion 3b) is deliberate and
justified in the file. `.cwf/scripts/cwf-manage validate` — **OK**. FR2's five-type comparison
is identical, order included. The two sweep smoke checks (TC-15) belong to `g-testing-exec`
and are run there.

Net effect on the duplication this task exists to remove: three hand-maintained encodings of
the per-type phase set are now one. `%WORKFLOW_FILES` (53 lines) and V21's
`=head1 WORKFLOW FILES` prose block (15 lines) are deleted, `Core::discover_templates`
(52 lines) is deleted, and the single remaining definition is the `.cwf/templates/<type>/`
symlinks — the same thing the copier already reads when it creates the task.

## Lessons Learned
Deleting a symbol turned out to be a documentation change with a code component. Six documents
claimed `%WORKFLOW_FILES` was the single source of truth. Grepping for the symbol found the
code; finding the prose required grepping for the *claim*, which is a different search and is
easy to skip.

Two plan defects surfaced only when the plan was read against the tree: a path literal correct
for `Common.pm` but off by one for `V21.pm`'s depth, and a code sketch contradicting its own
step text. Plan review did not catch either, because both depend on facts about the
destination file rather than on the plan's internal consistency.

The strongest reviewer finding was not about the diff but about the diff's *boundary*: the
copier's filter is looser than the derivation's, so the defect class this task was opened to
close survives by a second route. D7 ruled that route out of scope, which is defensible — but
it means the goal's promise holds on only one side of the line, and that had to be said to the
owner rather than absorbed.

Warn-and-return-empty is a real contract, not a soft option. It needed a `%_warned_dirs` guard
keyed on directory *and* type so a loop over tasks does not emit the same warning hundreds of
times — a detail the "just `carp` instead" framing hides.
