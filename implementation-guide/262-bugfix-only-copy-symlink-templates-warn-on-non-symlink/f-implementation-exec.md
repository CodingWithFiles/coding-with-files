# only copy symlink templates warn on non-symlink - Implementation Execution
**Task**: 262 (bugfix)

## Task Reference
- **Task ID**: internal-262
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/262-only-copy-symlink-templates-warn-on-non-symlink
- **Template Version**: 2.2
- **Review Anchor**: d87ee89bdfc4e8d18391de774166da7c09e310fc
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

Steps 1–5 of `d-implementation-plan.md`, executed in order. Results below.

## Actual Results

### Step 1: Patterns first — read before writing
- **Planned**: Re-read `validate` `:39-106` with both comment blocks, `discover_templates`
  `:238-289`, `main` `:706-722`, and the `make_repo`/`run_helper`/`create_task` harness in
  `t/template-copier-standing-requirements.t:40-129`.
- **Actual**: All read. Confirmed independently that `get_phase_sequence` and
  `compute_next_action` have exactly one caller between them — `compute_next_action` calls
  `get_phase_sequence`, and nothing calls `compute_next_action`. So the pair is a closed
  dead cycle, which is what makes D2 a safe deletion rather than a behaviour change.
- **Deviations**: None.

### Step 2: Tests, demonstrated red (AC11)
- **Planned**: Two new test files; run `prove -r t/` against unmodified helpers; record the
  failures; require `t/validate-templates.t` green as the control.
- **Actual**: Written and run. Red run at
  `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-262/red-run.txt`.

  **The red matched the predicted shape on all three axes:**
  1. `t/template-copier-symlink-refusal.t` — **14 of 32 assertions failed** (tests 2-3, 8,
     13-14, 17-21, 23, 28-30).
  2. `t/validate-templates-classify-entry.t` — **bailed** with
     `Can't continue after import errors ... BEGIN failed`, i.e. `classify_entry` not yet
     exported. Fail-by-absence, recorded as **not** part of the AC11 evidence, exactly as
     the plan required it be labelled.
  3. `t/validate-templates.t` — **ok**. The control was green before the change, so Step 3
     was cleared to proceed.

  The preservation cases behaved as preservation cases: **TC-3 (dangling exact-form
  symlink) passed in the red run**, confirming the `-f $pool_file` gate was live before the
  change — the regression detector for D1e that four of five design lenses flagged.
  **TC-9 (`README` silent)** likewise passed red.

  **Two red results corrected the e-plan's predictions**, both in the direction of a
  *larger* defect than predicted, and both are recorded rather than smoothed:
  - **TC-4 (foreign `..`-traversal target)**: the e-plan predicted the entry would be
    *copied*, so the case would fail on the file set. It actually failed on `rc` — today the
    copier **exits 2** on it, because `rel2abs` leaves the `..` unresolved and the resulting
    path does not exist, so the broken-symlink check fires. So the pre-change behaviour for
    a *non-existent* foreign target is an abort, not a silent copy. Post-change it becomes a
    refusal with `rc` 0. This is a deliberate exit-status change on that input, consistent
    with FR3/AC3 (one bad entry must not abort creation); AC9's frozen exit 2 is scoped to
    the *exact-form dangling* link, which TC-3 pins and which still exits 2.
  - **TC-5 (absolute target `/etc/hostname`)**: failed on "not copied" — i.e. the
    pre-change copier **did copy a file from outside the pool into the task**. That is the
    containment hole in its sharpest form. It is now closed **at the type-directory hop**;
    see the security lens's finding 3 under "Changeset Review" for the pool hop, which is
    guarded at laydown rather than at creation.

- **Deviations**:
  1. **TC-6 is not constructed.** Making `readlink` fail on an entry `lstat` has already
     confirmed to be a symlink needs root or a race with the run itself; removing search
     permission on the type directory does not produce it, because `lstat` fails first and
     the entry is classified as a `type` violation instead. The `eval` wrapper is retained
     as defence in depth and is recorded as **untested rather than falsely tested** — the
     reason is written into the test file beside the `plan` line so it is not re-discovered.
  2. **TC-4/TC-5 were written and run, not gated.** `e-testing-plan.md` made them
     conditional on the owner accepting the containment widening (OD-1). They are written
     because the widening is not separable from D1, which the owner accepted: once
     `classify_entry` is the copier's validity rule, a foreign or absolute target is refused
     with no additional code, and *excluding* the behaviour would cost extra code. AC2 is
     therefore **run, not deferred**. Recorded here as a decision taken during execution,
     not a silent scope change.

### Step 3: Core implementation
- **Planned**: Extract `classify_entry`; `validate` becomes push-if-truthy; copier gains the
  name-scoped import, the `eval`-wrapped call, `warn_msg`, the floor, and the D2 deletions.
- **Actual**: All done.
  - `Templates.pm`: `classify_entry($dir, $type, $name)` added to `@EXPORT_OK` and the
    header `Usage:`; entry-name check kept as the **first** gate with an early return
    (D1d); both comment blocks moved with the code they describe. The `:95-99` positional
    -safety comment was reworded from "which `next`s" to "which RETURNS" — the invariant
    is unchanged, but the mechanism it names had to change with the extraction, and a
    comment naming the wrong mechanism is how the invariant gets broken later.
  - `fix` for `entry-name` **kept as its existing command-free string**. The design's
    `undef` was not implemented, per the plan's explicit instruction and security finding
    S2.
  - Copier: `use CWF::Validate::Templates qw(classify_entry);` — name-scoped, with a
    comment recording *why* (the `validate` collision with `CWF::TaskPath`).
  - Copier: success-flag `eval` form used, not `if ($@)`.
  - Copier: `warn_msg` added beside `die_msg`, printing to **STDERR** so `--format=json`
    stdout stays parseable. One line, rendering `file`/`actual`/`expected`; `fix` omitted,
    with `cwf-manage validate` named as the repair route instead.
  - Copier: the floor added in `main` after `discover_templates`, before
    `standing_requirements_preflight` (hence before `copy_templates`' `make_path`).
  - Copier: `get_phase_sequence` and `compute_next_action` deleted (75 lines);
    `$templates_dir, $task_type` dropped from `copy_templates`' signature and call site.
- **Deviations**: One, small and necessary. `my $symlink_path = "$type_dir/$file";` is
  **retained**. The plan's "After" sketch dropped it along with the `-l` test, but the
  variable is still read by the broken-symlink message (`Symlink: $symlink_path`) that AC9
  freezes. Dropping it would have been an uninitialised-value warning inside a frozen
  message. Caught by TC-3, which is precisely the case that prints it.

### Step 4: Green, then verify no regression
- **Planned**: `prove -r t/` all green; FR5 byte-identical differential.
- **Actual**:
  - **`prove -r t/`: `Files=93, Tests=1594, Result: PASS`.** Nothing skipped, nothing
    disabled. (An intermediate run showed 15 failures across four `cwf-manage` files — that
    was the hash manifest drifting from the edited files, i.e. the integrity check doing its
    job, and it cleared on the Step 5 refresh. Recorded because a red that appears
    *after* the fix is exactly the kind of signal that should never be summarised away.)
  - **FR5 differential: clean on every axis.** Pre- and post-change scripts run against the
    repository's real templates, both `--format` modes, four axes compared —
    stdout, exit status, created file set **with modes**, and file content (`diff -r`).
    All eight comparisons `OK`; all four stderr streams empty (0 bytes).
  - The pre-change copy lived at
    `.cwf/scripts/command-helpers/template-copier-v2.1.pre262` (inside the helpers dir, so
    `FindBin`-relative `use lib` resolved) and was **deleted in the same step**, verified by
    a follow-up listing returning zero matches. This mattered because `cwf-manage validate`
    is allowlist-based: a leftover copy would have been invisible to the gate.
- **Deviations**: The differential normalises the destination path out of stdout and the
  file listing before diffing — the two runs write to two different directories by
  construction, so that difference is an artefact of the method, not of the change.

### Step 5: Documentation and integrity
- **Planned**: Copier header; `Templates.pm` `Usage:`; narrow the abstraction doc's leak
  bullet; rehash three recorded files; `cwf-manage validate` clean.
- **Actual**:
  - Copier header: exit-2 description now names the refusal floor, and a `# Warnings:`
    block describes the `[CWF] WARNING:` refusal (D7).
  - `Templates.pm` header `Usage:` gained `classify_entry`, with its "undef when clean"
    contract stated.
  - `central-template-pool.md` § "Where it leaks": **narrowed, not deleted.** It records
    that the worked example is closed and that **two readers survive** —
    `template-copier-v2.0` (deliberate, D6) and `template_phase_entries` (D8, no symlink
    test). The phrase "now enforced" is deliberately absent.
  - Rehashed all **three** recorded files in this commit:
    `.cwf/lib/CWF/Validate/Templates.pm`, `.cwf/scripts/command-helpers/template-copier-v2.1`,
    `.cwf/docs/abstractions/central-template-pool.md`. The last is recorded `0444`, so it
    was `chmod u+w` before editing and `0444` restored after; final modes verified as
    `0444` / `0600` / `0700`, each at or under its recorded ceiling.
  - **`cwf-manage validate`: `[CWF] validate: OK`.**
- **Deviations**: None.

### AC4 — dead-predicate audit (inspection, no runtime observation)
The copier no longer carries any phase-shape predicate of its own. Post-change grep for
`-l $`, `[a-j]` and `.template$` in `template-copier-v2.1` returns three matches, none of
them a validity test: `:270` is the **candidacy** filter (`next unless /\.template$/`,
deliberately kept local per D1e-1), and `:404`/`:549` strip the extension when naming the
destination file. The `[a-j]` pattern is gone entirely — it lived only in the two deleted
subs.

**Net production line count is negative**, as NFR3 requires: `Templates.pm` +18,
`template-copier-v2.1` −23, so −5 across the two production files while the copier gains a
refusal path and a floor. The whole of the new behaviour is paid for by deleted duplication.

## Blockers Encountered

None. Two things worth recording that were not blockers:

1. The intermediate 15-test failure after Step 3 was hash-manifest drift, resolved by the
   in-task refresh the plan already required. It is not a deferred item.
2. TC-6 could not be constructed in userspace (above). It is a coverage gap, recorded
   openly rather than closed with a test that would pass for the wrong reason.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable) — with the one
      documented exception the plan itself mandated: the design's `fix => undef` for
      `entry-name` was **not** implemented, because it would have voided
      `t/validate-templates.t:240`'s injection guard.
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked — n/a, nothing deferred.
      OD-1 (the `phase_entry_name` filter as the backlog entry states it) and OD-3
      (duplicate-letter invariant) remain **out of scope and open**, as recorded in
      `b-requirements-plan.md`; the originating `BACKLOG.md` entry survives this task and
      must not be retired by it.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Changeset Review — findings applied

All five reviewers returned `findings`. Reports are in the task scratch dir
(`<reviewer>-review-output-implementation-exec.out`); the dispositions are here so the
record does not depend on scratch surviving.

**Applied (code changed, suite re-run green, `validate` clean, FR5 differential re-run):**

1. **`$type` was not escaped** (security 1, and bp 4's contract half). `classify_entry` built
   the reported path as `".cwf/templates/$type/$safe"` with `$type` raw. That was sound while
   `validate` was the only caller — `supported_types()` is a hardcoded list — but the copier
   sources it from `cwf-project.json`'s `supported-task-types`, an arbitrary JSON array. A
   newline there forges a second `[CWF] WARNING:` line in the exact sink TC-10 protects.
   Now `_escape($type)`, and the comment says **three** untrusted inputs, not two, with the
   reason the third was added. `_escape` is a no-op on the real type names, so FR5 holds.
2. **`$@ // 'unknown error'` could never fire** (robustness 2, security 5, bp 3 — three
   lenses independently). `$@` is the empty *string* when unset, never `undef`. Changed to
   `||`. This matters more than a one-character fix usually would: it sits on the one new
   error path TC-6 could not cover, so nothing would have caught the empty `Reason:`.
3. **The floor asserted a cause it had not established** (robustness 1). `unless (@templates)`
   fires on three conditions — all refused, no candidates, or an empty directory — and the
   message claimed "every entry was refused" for all three, sending two of them to a
   `cwf-manage validate` that reports OK. The message now names both causes and asserts
   neither. **New case TC-7b** pins it: an emptied type directory exits 2, warns nothing, and
   gets the both-causes text. No counting machinery was added — the message was made true
   instead.
4. **The stale twin of the doc edit** (misalignment 1, security 4). `WorkflowFiles.pm:95-98`
   still said "the v2.1 and v2.0 template copiers each carry their own, looser, entry
   pattern" — false for v2.1 after this task, and in the worst possible place, since the
   comment declares itself the grep-discoverable statement of that fact. Updated to match
   the abstraction doc: v2.1 now calls `phase_entry_name` via `classify_entry`, two looser
   readers remain.
5. **The copier's reason for rendering `expected` raw was wrong** (security 2). It said
   "'expected' is its own text". For two categories it interpolates the **raw** entry name.
   It is safe, but by the *positional* entry-name gate, not by authorship — the same
   invariant `Templates.pm` documents for the `fix` string. Reworded to name the real
   invariant and point at it, because it now spans two files.
6. **The exit-status asymmetry was undocumented** (robustness 4). An exact-form link to an
   absent pool file still aborts (AC9, TC-3) while a link to `/etc/hostname` is merely
   refused (AC3) — the *more* broken input is the tolerated one, ten lines apart, with
   nothing saying which rule applies. Added a comment naming both ACs and saying not to
   "fix" the inconsistency.
7. **`classify_entry`'s contract documented the return path and not the throw** (bp 1). The
   only record of the `die` was the call site that catches it. The contract comment now
   states the throw, the `$type`/`$dir` correspondence, and the list-context guarantee; the
   header `Usage:` no longer says just "undef when clean", which was the scalar half of a
   contract this task's own test file exists to prove is list-context-sensitive.
8. **The new divergence class was not in the abstraction doc** (robustness 3). A refusal is
   transient; the task's missing phase file is permanent — `template_phase_entries` still
   counts it, so status reports that task as incomplete forever, and `nextAction` closes
   over the gap silently. Half of that predates this task, but the wrong-target class is
   **new**: those entries used to be copied, so copier and derivation agreed. Recorded as a
   third leak bullet, since it is not one of the two survivors already listed.
9. **Prefix inconsistency, and two smaller items.** The new bare-`Error:` block now carries
   a comment saying it matches every other message in `discover_templates` (including the
   AC9-frozen one) and that the whole block is the tracked `die_msg`-lifting item
   (misalignment 2). Postfix `if` governing `unlink … or die` replaced with a block (bp 5).
   The classify-entry test's second assertion renamed to say it pins list-context *arity*,
   not record shape, which `e-testing-plan.md` had scoped out (improvements 2).

**Corrected, not applied — my own prose overclaimed** (security 3). This file said the
containment hole "is now closed". It is closed at the **type-directory hop**. `-f $pool_file`
follows symlinks, and nothing on the creation path checks that `pool/<name>` is itself a
regular file, so a pool entry symlinked to `/etc/passwd` would still be copied. It is safe
today because `cwf-check-tree-symlinks` refuses absolute and `..`-escaping targets over the
whole tree at install/update laydown — a *laydown* guard, not a creation-time one. Any future
path that populates the pool without that guard (a manual `cp`, a vendored tarball) re-opens
it. The reviewer's optional belt-and-braces (`-f $pool_file && !-l $pool_file`) was **not**
added: it is out of this task's scope and is an owner decision, raised rather than taken.

**Raised, not applied — recorded in `BACKLOG.md`** (improvements 1). `run_helper` is now the
**third** copy of the harness driving this one script, and `make_repo`/`create_task` the
second. The rule of three is met, and this same lens raised it at planning too. It was
declined then because per-file private harnesses are the settled pattern here and the FR5
budget was spent on production code; that reasoning still holds for *this* task, so it is a
backlog entry rather than a silent expansion. Filed as a Low chore.

**Noted for retrospective, no action** (improvements 2). `t/validate-templates-classify-entry.t`
exists as a separate file for a **sequencing** reason — importing `classify_entry` into
`t/validate-templates.t` would have died at Exporter import against the unmodified module and
bailed the control. That reason is spent now the name is exported. AC5/FR5 pinned that control
byte-identical, so the file stays; but a file created for an expired reason is exactly what
nobody revisits, and it should be an explicit decision at `j-`, not silent permanence.

**Weighed and declined** (bp 2). Restructuring the five structurally-similar cases into a
`subtest` data table with `done_testing`. The gain is real (named TAP output, a
self-computing plan) but it is a rewrite of a file written this phase, and the suite carries
both idioms. Not worth spending the change budget on immediately after a red-green cycle.

## Review: implementation-exec

### Security Review

**State**: findings

### Best-Practice Review

**State**: findings

### Improvements Review

**State**: findings

### Robustness Review

**State**: findings

### Misalignment Review

**State**: findings

## Lessons Learned
**The five review sections of this file are the process gap this task found.** Each carries
`**State**: findings` and nothing more, so all five reached the next phase's reviewers as
`findings unresolvable` with blank summaries. The dispositions above are thorough and they are
in the wrong place — they serve a human opening this file, not the boundary the workflow
actually crosses. A verdict token without a summary line is a verdict with nothing behind it.

**A fix resting on an invariant no file states is not a fix.** The `$type` escaping applied
here was found incomplete at testing-exec: `$type` was still raw in all three `fix` strings,
safe only because the caller with a config-sourced type never renders `fix` and the caller
that renders `fix` gets its type from a hardcoded list. Neither caller says so. Making
`validate` honour the project's configured types — an obvious next change — would have broken
it silently.

**Three lenses found the same one-character bug from three directions.** `$@` is the empty
string when unset, never `undef`, so `//` could never fire. Lens overlap is convergence, not
redundancy; the reason to notice is that this sat on the one new error path the test plan had
declared uncoverable.

**The correction recorded above matters more than the eight applied findings.** This file
originally claimed the containment hole "is now closed". It is closed at the type-directory
hop; `-f $pool_file` follows symlinks and the pool hop is guarded only at laydown. Overclaiming
in an exec record is worse than an open finding, because the next reader stops looking.
