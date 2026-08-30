# Derive workflow file set from template symlinks - Implementation Plan
**Task**: 261 (bugfix)

## Task Reference
- **Task ID**: internal-261
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/261-derive-workflow-file-set-from-template-symlinks
- **Template Version**: 2.1
- **Review Anchor**: 807630311f7ce54149a65a2cc100a788b97d3759
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement Derive workflow file set from template symlinks following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify

### Primary Changes
- `.cwf/lib/CWF/WorkflowFiles.pm` — add `phase_entry_name($name)`,
  `template_phase_entries($templates_dir, $type)`, `supported_types()` and the lexical
  `@SUPPORTED_TYPES`. Add `use Carp qw(croak);`. `@EXPORT_OK` gains `template_phase_entries`
  and `phase_entry_name`. No cache and no `_reset_cache` — owner decision reversing D10.
- `.cwf/lib/CWF/WorkflowFiles/V21.pm` — delete `our %WORKFLOW_FILES` (lines 51-103) **and the
  `=head1 WORKFLOW FILES` POD block (lines 34-48)**, which enumerates all ten phase filenames
  in prose and is a third hand-maintained copy of the same fact; add the module-derived default
  templates directory (D2); reduce `get_workflow_files` to a thin caller; delegate
  `supported_types`. Add `use File::Basename ();`, `use Cwd ();` and
  **`use CWF::WorkflowFiles ();`** — the fully-qualified cross-module call does not load the
  module, and today V21 gets `CWF::WorkflowFiles` only transitively via
  `.cwf/lib/CWF/TaskState.pm` line 9. There is no circularity: `CWF::WorkflowFiles` does not
  load V21.

### Supporting Changes
- `.cwf/lib/CWF/Validate/Templates.pm` — **one** new violation category (D5a): an entry name
  that fails the shape check. It already imports from the family at line 24, so it calls
  `phase_entry_name` rather than restating the pattern. The missing-type-directory category is
  **not** added — that belongs to the successor backlog item.
- `.cwf/lib/CWF/TemplateCopier/Core.pm` — delete `discover_templates` (lines 46-97) and its POD
  block; **also** the SYNOPSIS call at line 11 and the `copy_templates` POD at line 178, which
  describes its parameter as coming from `discover_templates()` (that line needs the parameter
  re-described, not just the name dropped). Drop the `File::Spec` import — line 77 is its only
  other use, so it does become unused; confirm before removing.
- `.cwf/scripts/command-helpers/status-aggregator-v2.1` — **not modified** (D6). It contains no
  `eval` today and gains none.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — **the guard at lines 259-263 stays**
  and becomes reachable; only lines 250-253 of its comment change, because they justify the
  guard by a `%WORKFLOW_FILES` fallback that is being deleted. Lines 254-257 describe the
  unknown-type fallback D3 preserves and stay as they are. An earlier draft deleted the guard;
  under D4's warning it is live and correct.
- `.cwf/lib/CWF/SubtaskGate.pm` — comment at line 186 naming `%WORKFLOW_FILES`.
- `.cwf/lib/CWF/WorkflowFiles/V20.pm` — D9's POD line stating why it is frozen. Its own
  `our %WORKFLOW_FILES` (lines 39, 97) is **not** touched; the gate's report of it is a false
  positive.
- `.cwf/docs/abstractions/central-template-pool.md` — stop describing a two-encoding
  arrangement (NFR3).
- `.cwf/security/script-hashes.json` — sha256 refresh for every hash-recorded file above.
  **That includes `SubtaskGate.pm` (manifest line 211), `TemplateCopier/Core.pm` (line 227) and
  `WorkflowFiles/V20.pm` (line 295)**, which an earlier draft edited under Step 5a without
  refreshing — `cwf-manage validate` would have failed on them. `task-type-inference.md` and
  `workflow-overview.md` are **not** recorded and need no refresh.
- `t/lib/CWFTest/Fixtures.pm` — add the temp templates-tree builder (Constraints).
- `t/workflowfiles-v21.t`, `t/task-type-inference-rubric.t`, `t/validate-templates.t` — see
  Test Coverage.

- **Deletes**: %WORKFLOW_FILES, discover_templates

  Note for the gate: `discover_templates` also names the two *copier* copies, which this task
  deliberately does not delete (design D7), and `%WORKFLOW_FILES` names V20's own frozen hash.
  Expect the sweep to report both; that is the correct answer, not a stray reference. Hits in
  `BACKLOG.md`, `CHANGELOG.md` and under `implementation-guide/` are **records** and are not
  edited, for the same reason a past task's plan is not rewritten.

## Implementation Steps

### Step 1: Patterns first
- [ ] Re-read `.cwf/lib/CWF/Common.pm` lines 505-512 and `.cwf/lib/CWF/SecurityReview.pm`
      lines 37-40 — the two in-tree `dirname(__FILE__)` precedents D2 follows.
- [ ] Re-read `.cwf/lib/CWF/TaskState.pm` line 598 — the in-tree `croak`-on-bad-input shape D4
      follows.
- [ ] The baseline half of FR2's migration check comes from **git**, not from a pre-edit
      snapshot: `a-task-plan.md` records Baseline Commit `4928fff7`, where `%WORKFLOW_FILES` is
      intact at `V21.pm` lines 51-103, so
      `git show 4928fff7:.cwf/lib/CWF/WorkflowFiles/V21.pm` recovers it at any point during
      `f-`. No scratch artefact, and no unrecoverable ordering constraint.

### Step 2: The lister (`CWF::WorkflowFiles`)

**Owner decision, taken: no memo.** D10 is reversed — `template_phase_entries` reads the
directory on every call. `_reset_cache` is not written, `@EXPORT_OK` gains one name fewer, AC8
is withdrawn, and TC-14 and TC-2's reset go with it.

- [ ] Add `phase_entry_name($name)` — the **single** definition of the D5 pattern
      `\A([a-j]-[a-z-]+)\.md\.template\z`, returning the `.md` name or `undef`. The producer
      filters with it and Step 4's gate flags on its `undef`, so the pattern exists once. Two
      hand-maintained copies of it — one in the enumerator, one in the gate that exists to
      guard the enumerator's silent drop — would be this task's own defect, one level down.
- [ ] Add `my @SUPPORTED_TYPES = qw(bugfix chore discovery feature hotfix);` and
      `supported_types()` **here**, not in `V21.pm`. This is a placement amendment to D8, not a
      change of its substance: the canonical set has to sit where the lister can consult it,
      because D1 requires the lister to own the whole bound.
- [ ] Add `template_phase_entries($templates_dir, $type)`:
      - `croak` when `$type` is undef or fails `\A[a-z]+\z` (caller misuse, FR4a);
      - **classify inside the lister** — a well-formed type not in `@SUPPORTED_TYPES` resolves
        to `feature` (FR4b). This is D1/D3 as approved. An earlier draft moved it to the
        wrapper, which left a direct caller able to pass `pool` — an `[a-z]+` sibling directory
        holding a complete `a-`–`j-` set — and get a plausible ten-entry answer;
      - `opendir` or **`warn`** naming the directory, then return `()` (environment);
      - filter through `phase_entry_name`; sort ascending; **`warn` and return `()`** if none
        survive;
      - warn at most once per `"$dir\0$type"` per process (a warned-set, not a result cache) —
        without it a shared broken directory warns several times per task across a 260-task
        sweep;
      - return the list; the count in scalar context (free from `return @list`). No cache.
- [ ] POD all of it: the context contract, and the croak-vs-die split.

### Step 3: The wrapper (`V21.pm`)
- [ ] Add the three missing imports (see Files to Modify).
- [ ] Compute the default templates directory string once at load —
      `File::Basename::dirname(__FILE__) . '/../../templates'`, `Cwd::abs_path`-resolved — but
      **do not die at load**. `CWF::Validate::Config` and `CWF::Validate::Templates` import only
      `supported_types` and never read a directory; a load-time die would break them for a
      resource they do not use. The failure belongs at first use, where Step 2's warning already
      reports it.
- [ ] Delete `%WORKFLOW_FILES` and the `=head1 WORKFLOW FILES` POD block.
- [ ] `get_workflow_files` becomes: call `template_phase_entries($TEMPLATES_DIR, $task_type)`,
      strip `.template`, return a **fresh** arrayref — possibly empty, which is what
      `cwf-checkpoint-commit`'s existing guard is written for. All rejection and classification
      is the lister's.
- [ ] `supported_types` delegates to `CWF::WorkflowFiles::supported_types()`. The exported name
      and result are unchanged, so `Validate::Config` and `Validate::Templates` are untouched.
- [ ] Update the POD's single-source-of-truth claim to name `.cwf/templates/<type>/`, and state
      the croak-on-bad-type / warn-on-environment contract.

### Step 4: The gate (D5a)
- [ ] `CWF::Validate::Templates`: add an entry-name-shape violation, flagging on
      `phase_entry_name` returning `undef`. Keep the existing symlink-target check unchanged,
      and **leave `next unless -d $dir` (line 33) alone** — the missing-type-directory category
      is the successor backlog item's, not this task's.
- [ ] **Do not build the `ln -sfn` fix string for the shape violation.** `_v` at lines 72-77
      interpolates the raw entry name into an unquoted shell command, and this is the one
      category whose trigger condition selects for odd names — a name carrying a quote, `;` or
      a newline would produce a copy-pasteable command, and a newline could forge an extra
      violation line in output an agent reads. For this category put the offending name in
      `actual` only, and make `fix` name the *directory* and say to remove or rename the entry.

### Step 5: Callers
**No consumer of `get_workflow_files` is modified** (D6). `status-aggregator-v2.1` is not
touched — it has no `eval` today and gains none. The per-caller recovery policy an earlier
draft specified here belongs to the successor backlog item, which carries its analysis.

- [ ] `cwf-checkpoint-commit`: **keep** the guard at lines 259-263 — under D4's warning it is
      live and does exactly the right thing (warn, record no anchor). Correct only lines
      250-253 of its comment, which justify the guard by a `%WORKFLOW_FILES` fallback that is
      being deleted; keep line 258 and lines 254-257 as they are.
- [ ] `.cwf/lib/CWF/TemplateCopier/Core.pm`: delete `discover_templates` and its POD.

### Step 5a: Stale references to the deleted symbols
The mechanical gate's symbol sweep found live references beyond the code above. Historical wf
files under `implementation-guide/` are **records and are not edited** — a past task's plan
described the tree as it was. What must be corrected, because it describes the tree as it *is*:
- [ ] `.cwf/docs/abstractions/central-template-pool.md` (already in scope for NFR3).
- [ ] `.cwf/docs/skills/task-type-inference.md` (3 references) — the rubric's own description
      of where the per-type set lives.
- [ ] `.cwf/docs/workflow/workflow-overview.md` (1), `CWF-PROJECT-SPEC.md` (2), `DESIGN.md` (1).
- [ ] `.cwf/lib/CWF/SubtaskGate.pm` line 186 — a comment naming `%WORKFLOW_FILES`.
      Hash-recorded: needs the sha256 refresh.
- [ ] `t/subtask-gate.t` line 221, `t/task-type-inference-rubric.t` (6),
      `t/workflowfiles-v21.t` line 41 — resolved by the Step 6 test work; confirm none remains.

Not edited, and why: `.cwf/lib/CWF/WorkflowFiles/V20.pm`'s two hits (lines 39, 97) are its own
frozen hash (D9) — a false positive. `BACKLOG.md`, `CHANGELOG.md` and everything under
`implementation-guide/` are records of the tree as it was.

### Step 6: Tests
- [ ] Per Test Coverage below.

### Step 7: Documentation and integrity
- [ ] Update `.cwf/docs/abstractions/central-template-pool.md`.
- [ ] `.cwf/scripts/cwf-manage recompute-hashes` is **not** the tool here — refresh the
      recorded sha256 for the edited files by the route `.cwf/docs/conventions/hash-updates.md`
      prescribes, and chmod each edited script back to its **recorded** mode (0500), not 0700.
- [ ] `prove -r t/` and `.cwf/scripts/cwf-manage validate` both clean.

## Code Changes

### Before — `V21.pm` (the two encodings)
```perl
our %WORKFLOW_FILES = (
    feature => [ 'a-task-plan.md', ..., 'j-retrospective.md' ],
    bugfix  => [ ... ],           # 53 lines, hand-maintained
    ...
);

sub get_workflow_files {
    my ($task_type) = @_;
    return $WORKFLOW_FILES{$task_type} || $WORKFLOW_FILES{feature};
}

sub supported_types { return sort keys %WORKFLOW_FILES }
```

### After — `CWF::WorkflowFiles` (the whole bound in one place)
```perl
my @SUPPORTED_TYPES = qw(bugfix chore discovery feature hotfix);

sub template_phase_entries {
    my ($templates_dir, $type) = @_;

    croak "[CWF] task type must match /\\A[a-z]+\\z/"
        unless defined $type && $type =~ /\A[a-z]+\z/;

    # An unrecognised type resolves to the feature set — preserved behaviour,
    # not a hash-miss side effect. Here, not in the wrapper, so a direct caller
    # cannot reach `pool` (an [a-z]+ sibling with a full a-j set). See D1/FR4b.
    $type = 'feature' unless grep { $_ eq $type } @SUPPORTED_TYPES;
    ...
}
```

### After — `V21.pm` (a thin caller)
```perl
sub get_workflow_files {
    my ($task_type) = @_;
    my @names = CWF::WorkflowFiles::template_phase_entries($TEMPLATES_DIR, $task_type);
    s/\.template\z// for @names;   # may be empty — the lister has already warned
    return \@names;                # a fresh arrayref per call, unlike the old shared one
}

sub supported_types { return CWF::WorkflowFiles::supported_types() }
```

### Unchanged — the caller that was already written for this
```perl
# cwf-checkpoint-commit:259-263, kept exactly as it is. Its comment calls it
# "Defensive, and NOT reachable today"; D4's warning makes it reachable.
my $files = expected_files($task->{full_path}, $task->{type});
if (!ref $files || ref $files ne 'ARRAY' || !@$files) {
    warn "$PROG: could not determine the phase set for task type "
       . "'$task->{type}'; no anchor recorded\n";
    return;
}
```

## Test Coverage
**See e-testing-plan.md for the complete test plan.** What the implementation must leave in
place for it:

- `t/lib/CWFTest/Fixtures.pm` — a builder that creates `<tmp>/<type>/` with a given set of
  phase entries, so no test touches `.cwf/templates/`.
- `t/workflowfiles-v21.t` — the derivation cases; the existing unknown-type subtest at lines
  62-67 must pass **unmodified** (FR4b/AC4b is exactly that assertion).
- `t/task-type-inference-rubric.t` — Assertion 3b (lines 164-192) retired with the reason
  recorded in the file; Assertion 3a untouched.
- `t/validate-templates.t` — the one new D5a category (entry-name shape).
- One-shot migration check (FR2/AC2): the baseline recovered with
  `git show 4928fff7:.cwf/lib/CWF/WorkflowFiles/V21.pm`, compared against the derived output,
  run once, output pasted into `f-implementation-exec.md`. Not a landed fixture — a golden
  five-type list in `t/` would re-create the second encoding this task deletes.

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results.** The implementation is not
done until:
- `prove -r t/` passes with nothing skipped, weakened or deleted to accommodate the change.
- `.cwf/scripts/cwf-manage validate` reports OK, with permissions clamped to recorded modes.
- The FR2 migration check is recorded in `f-implementation-exec.md` with its actual output.
- A `cwf-status` run over the full tree completes, **and** a
  `workflow-manager status <n> --workflow` run does — the plain run does not exercise the
  enrichment path at `status-aggregator-v2.1` lines 326-330, and both paths reach the new
  code even though neither is edited.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

**Deferrals in this task, all four steps satisfied before exec began.** The consumer recovery
policy (FR6a/D6) and the missing-type-directory validator category were deferred on an explicit
owner decision, the affected requirements and acceptance criteria were withdrawn in place rather
than left standing, and the successor exists and carries the full analysis: the backlog entry
*"Task status silently drops phases from both numerator and denominator"*. This is the pattern
the paragraph above warns about, done the way it warns it should be.

## Decomposition Check
- [ ] **Time**: >1 week? No — six files, one new sub, two deletions.
- [ ] **People**: >2? No.
- [ ] **Complexity**: 3+ concerns? No — one concern with a stated blast radius.
- [ ] **Risk**: Isolation needed? No.
- [ ] **Independence**: Separable? No — Steps 2, 3 and 5 must land together.

**Result**: 0 of 5 signals triggered. No decomposition.

## Plan Review — implementation

Plan revision reviewed: `46f3f140524710cc218a61bfa2d941b9f7283d54`
Run key: `46f3f1405247`

### Improvements Review

**State**: findings

Summary: a pre-edit baseline snapshot duplicates what the recorded baseline commit already holds; the entry-name pattern is written twice, in the producer and in the very gate meant to guard its silent drop; a test-only reset lands in the public export list; one stale-reference target is a false positive; the per-process cache is still an unanswered owner decision being built anyway; and a promised reconciling assertion is absent, where widening the shipping validator would cover it instead

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/implementation/46f3f1405247/improvements.md`

### Misalignment Review

**State**: findings

Summary: the new entry-name regex would be hand-copied into a second module (the same duplicate-encoding defect the task removes); type classification silently moved out of the shared lister into the wrapper against the approved design; two hash-recorded files edited without a sha256 refresh; a ten-filename POD list and two POD references to a deleted sub left behind

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/implementation/46f3f1405247/misalignment.md`

### Robustness Review

**State**: findings

Summary: the wrapper sketch quietly stops rejecting a malformed task type and hands back the full feature phase set instead, one status-sweep path still reaches the new exception outside the recovery wrapper and aborts the whole run, and the error path drops the failed task's entire subtree

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/implementation/46f3f1405247/robustness.md`

### Security Review

**State**: findings

Summary: the implementation plan moves the canonical-set classification out of template_phase_entries and into the wrapper, reverting half of D1's "all validation lives in the lister" without recording it as a decision — a direct caller passing the [a-z]+ sibling directory `pool` gets a plausible complete ten-entry phase set; separately, Step 4's new entry-name-shape violation is the one category whose trigger selects for adversarial names and it feeds them into Validate::Templates' unquoted `ln -sfn` fix string and into validate's agent-read output

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/implementation/46f3f1405247/security.md`

### Best-Practice Review

**State**: findings

Summary: V21.pm gains three dependencies (File::Basename, Cwd, CWF::WorkflowFiles) that the plan never declares, so the new cross-module call resolves only by accidental transitive loading from TaskState; and the load-time die on the templates directory fires at compile time, outside the per-task eval this same task adds and in callers that only want supported_types

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/implementation/46f3f1405247/best-practice.md`

### Mechanical check

3 findings: one `path-high` (a bare `TemplateCopier/Core.pm`, since rewritten in full) and two
`symbol` sweeps for the declared deletions. Both symbol reports are adjudicated in
§ "Files to Modify" — the surviving `discover_templates` copies and V20's own
`%WORKFLOW_FILES` are deliberate, and `implementation-guide/`, `BACKLOG.md` and `CHANGELOG.md`
hits are records.

### What changed as a result

The plan had introduced a **regression against its own approved design**: it moved the
canonical-set classification from the lister into the wrapper, which security and misalignment
caught independently and robustness caught by its consequence (a malformed type returning the
feature set). Classification is back in the lister, and `@SUPPORTED_TYPES` moved to
`CWF::WorkflowFiles` so it can be. Three other defects would have shipped: the D5 pattern
duplicated into the very gate meant to guard it, three undeclared dependencies in `V21.pm`, and
a second uncaught path in `cwf-status --workflow`.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All steps executed. Two defects in this plan were found and corrected during exec:

1. **The path literal was wrong.** The plan specified `'/../../templates'`, which is correct
   for `Common.pm` but off by one for `V21.pm`'s depth. Corrected to `'/../../../templates'`;
   FR2 could not have passed against the planned value.
2. **The code sketch contradicted its own step text.** The sketch carried
   `s/\.template\z// for @names;` in the wrapper, while Step 2 specifies that
   `phase_entry_name` returns the `.md` name. Step text was taken as authoritative, the strip
   was not written, and a test now asserts no returned name ends in `.template`.

Beyond the plan: control-character escaping in `CWF::Validate::Templates`, a documentation
correction sweep across eight files, and `changeset-reviews/**` added to
`exclude-paths.review`.

## Lessons Learned
A plan's prose and its code sketch are two encodings of the same intent — the exact failure
mode this task existed to remove — and they had already diverged inside this file. Where they
disagree, the step text is the specification and the sketch is illustration; that ordering
needs stating rather than assuming.

Both defects were caught by reading the plan against the tree at exec time, not by plan
review. A path literal's correctness depends on the depth of the file it lands in, which is a
fact about the destination, not about the plan.
