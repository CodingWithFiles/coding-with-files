# only copy symlink templates warn on non-symlink - Testing Execution
**Task**: 262 (bugfix)

## Task Reference
- **Task ID**: internal-262
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/262-only-copy-symlink-templates-warn-on-non-symlink
- **Template Version**: 2.2
- **Review Anchor**: 23a55b98a544d40e88f975384621c8578faf0027
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

Suite: `prove -r t/` — **`Files=93, Tests=1604, Result: PASS`**. Nothing skipped, nothing
disabled. `cwf-manage validate`: **OK**.

The two new files: `t/template-copier-symlink-refusal.t` (42 assertions, all pass) and
`t/validate-templates-classify-entry.t` (2 assertions, both pass).

### The red run is the evidence, and it is recorded first

AC11's premise is that a bugfix test which passes before the fix is testing the wrong thing.
The red run against the **unmodified** helpers is at
`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-262/red-run.txt`:
**14 assertions failed** in `t/template-copier-symlink-refusal.t`.

**Cited by TC label, not by ordinal.** The red run was made against a 32-assertion version of
that file; it now ships 42, because TC-6 and TC-7b were added afterwards and TC-8 gained an
assertion — so every ordinal from TC-7 onward has moved. Ordinals into a file whose numbering
has since rotated are not evidence. The red failures were in:

**TC-1, TC-2, TC-4, TC-5, TC-7, TC-8, TC-10, TC-11.**

Those eight are the AC11 proof. **TC-7 is the strongest**: before the change, a type
directory whose entries were every one of them bad produced a *silent success with an empty
task directory*.

Cases that were **already green in the red run** are *preservation* cases and carry no AC11
weight; their value is being green on both sides:

| Case | Why it must be green before AND after |
|------|----------------------------------------|
| TC-3 | `classify_entry` calls a dangling exact-form link *clean*, so only the copier's surviving `-f $pool_file` gate catches it. Four of five design lenses predicted a naive extraction would delete this gate. |
| TC-9 | The `\.template$` candidacy filter stays local to the copier (D1e-1); a `README` must stay silent. |
| TC-12 | Exit-status parity between a refused entry and an absent one. Green before and after — the refusal changes what is reported, not whether creation succeeds. |

`t/validate-templates-classify-entry.t` is in **neither** list. It did not pass in the red
run and it did not fail an assertion: it **bailed** at Exporter import
(`Wstat: 65280 … Tests: 0 Failed: 0`, `Bad plan. You planned 2 tests but ran 0`), because
`classify_entry` was not yet exported. Fail-by-absence demonstrates nothing about behaviour,
so it is neither AC11 evidence nor a preservation case. An earlier draft of this section
listed it under "passed", which was wrong in both directions at once — that error, and the
omission of TC-12, were caught by the best-practice reviewer of this phase.

`t/validate-templates.t` was **green in the red run** — the control was sound before Step 3
started, which is what cleared implementation to proceed.

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | Regular file in the entry's place | Refused; one warning; task created without it | rc 0, 1 warning naming the entry, `c-design-plan.md` absent, other phases present, no `ln -sfn` on stderr | PASS | 6 assertions. Red: silently skipped, stderr empty |
| TC-2 | Directory in the entry's place | Same as TC-1 | rc 0, 1 warning, not copied | PASS | |
| TC-3 | Dangling exact-form symlink | **exit 2**, nothing created | rc 2, `Broken symlink detected` preserved, no task dir | PASS | **Preservation case** — green red and green |
| TC-4 | Foreign target via `..` traversal | Refused | rc 0, 1 warning, not copied | PASS | Red: rc 2, see deviation below |
| TC-5 | Absolute target (`/etc/hostname`) | Refused; only consequence is the warning | rc 0, 1 warning, not copied | PASS | Red: **the file was copied into the task** |
| TC-6 | A `classify_entry` throw becomes the copier's exit 2, not a bare module die | exit 2, copier's message, reason rendered, nothing created | rc 2, `Cannot classify template entry`, `Reason: …simulated`, no task dir | PASS | 4 assertions. **Added during this phase** — see below |
| TC-7 | Every entry refused | exit 2, no destination directory | rc 2, no task dir, floor message, refusals named first | PASS | 4 assertions. Red: **silent success with an empty task dir** — the strongest AC11 evidence |
| TC-7b | Type directory holding no candidates | exit 2, no warnings, message names both causes | rc 2, no task dir, 0 warnings, both-causes text | PASS | **Added during this task** — see below |
| TC-8 | `b-` refused | **Two** stderr lines, second naming the lost standing-requirements injection | rc 0, exactly 2 warnings, second matches `/Standing requirements will not be injected/`, `b-` absent | PASS | The **content** assertion was added this phase: the count alone would be satisfied by a second line duplicating the first |
| TC-9 | `README` in the type dir | Silence | rc 0, 0 warnings | PASS | **Preservation case** |
| TC-10 | Name carrying newline + control char | Exactly one stderr line, escaped | 1 warning, `\x0a` rendered as an escape | PASS | Red: the raw newline forged a second plausible line |
| TC-11 | Name carrying a shell metacharacter | No `ln -sfn` text | 1 warning, no command text | PASS | Holds **by construction** — `fix` is omitted from the copier's line, not merely gated |
| TC-12 | Exit-status parity, refused vs absent | Same rc | Both rc 0 | PASS | AC3/FR3 |
| TC-13 | `my @v = classify_entry(...)` on a clean entry | Empty list, not `(undef)` | Empty | PASS | In its **own** file — see below |
| TC-14 | FR5 differential, pre- vs post-change | Byte-identical | 8/8 comparisons `OK` | PASS | Detail below |
| TC-15 | `t/validate-templates.t` unmodified and green at three points | Green each time | Green before any change, after `Templates.pm`, and at the end | PASS | Sequencing gate |
| TC-16 | AC4 — no surviving copier-local phase predicate | Inspection | Confirmed | PASS | Detail below |

### TC-14 — FR5 differential (the extraction must be invisible)

Pre-change and post-change scripts run against the repository's **real** templates, in both
`--format` modes, compared on four axes: stdout, exit status, created file set **with modes**,
and file content (`diff -r`). **All eight comparisons `OK`; all four stderr streams empty
(0 bytes).**

Run **twice** — once after Step 3, and again after the changeset-review findings were applied,
because the second round of edits touched the copier again. A differential that is only run
before the last edit proves nothing about the shipped code.

Method notes, recorded because they are load-bearing:
- The pre-change copy had to live **inside** `.cwf/scripts/command-helpers/`. The script does
  `use lib "$FindBin::Bin/../../lib"`, so from a scratch directory the `CWF::` modules are not
  found and the "before" run would die at compile time — the diff would then be comparing a
  failure against a success and would look clean.
- It was **deleted in the same step**, every time, verified by a follow-up listing returning
  zero matches. `cwf-manage validate` is allowlist-based: it checks only files recorded in
  `script-hashes.json` and never scans for unexpected ones, so a leftover copy would have been
  invisible to the gate.
- **Do not repeat this method as-is.** The security reviewer of this phase established that
  the necessity claim above is over-stated: `use lib` is additive, so running the copy from a
  scratch directory with `PERL5LIB=<repo>/.cwf/lib` resolves `CWF::` fine — the dead
  `FindBin`-derived entry is simply a non-existent `@INC` path. One environment variable buys
  the safer variant. The invariant that made the planted copy safe is *the same turn that
  creates it also deletes it*, and that does not survive an abort, a compaction, or an
  interrupt mid-differential; the failure mode is an unsigned executable copy of a
  security-relevant helper in the one directory whose contents are otherwise integrity-gated.
- **Baseline correction.** The third differential run initially used `HEAD`, which by then was
  the `f-` commit — comparing the change against itself. Re-run against `f185e9bf` (the `e-`
  checkpoint, the last commit before any code change), which is the real pre-task baseline.
  All eight comparisons `OK` there too.
- The destination path is normalised out before diffing: the two runs write to two different
  directories by construction.
- **Recorded blind spot**: the differential runs over a well-formed tree, so
  `Target: $pool_file (not found)` never prints. That message is exactly what a careless
  change to the `rel2abs` derivation would alter. TC-3 is what guards it, which is why
  `File::Spec->rel2abs("../pool/$file", $type_dir)` was retained rather than concatenated.

### TC-16 — AC4 dead-predicate audit (inspection; a dead-code property has no runtime observation)

Post-change grep of `template-copier-v2.1` for `-l $`, `[a-j]` and `\.template$` returns
**three** matches, none a validity predicate:
- `:270` — the **candidacy** filter (`next unless /\.template$/`), deliberately kept local
  per D1e-1;
- `:404`, `:549` — extension-stripping when naming the destination file.

The `[a-j]` pattern is **gone entirely**; it lived only in `get_phase_sequence` and
`compute_next_action`, both deleted. Surviving mentions of those two names are confined to
`BACKLOG.md`, `CHANGELOG.md` and the wf files of Tasks 44/47/48/261 — the archaeological
record, which per dead-code-audit category 6 is appearance, not caller-ness, and must not be
edited.

**Net production line count is negative**, as NFR3 requires: `Templates.pm` +18,
`template-copier-v2.1` −23. The copier gains a refusal path and a floor while shrinking.

### Non-Functional Tests

- **NFR1 (performance)** — **no benchmark, deliberately.** The change adds one sub call and
  one `lstat`-class syscall per entry, over ~10 entries, once per task creation. A benchmark
  would measure scheduler noise and report it as a result. TC-14's exit-status and content
  parity is the relevant evidence that nothing regressed.
- **NFR2 (diagnosability)** — a refusal names the entry, what was found, what was expected,
  and the route to the full diagnosis (`cwf-manage validate`); refusing `b-` adds a second
  line naming the consequence, because the loss of standing-requirements injection is not
  inferable from the first. This section originally said the criterion was judged by
  **reading** the stderr rather than by matching a regex. That is the right way to judge
  whether a message is *good*, and the wrong thing to rely on as a *regression gate* — a
  human read does not survive the next edit. The best-practice reviewer of this phase pointed
  out that of the four-part contract only "names the entry" was actually asserted, so a later
  change could make the second warning a duplicate of the first and still pass 42/42. TC-8
  now asserts the second line's content, not just the count.
- **NFR4 (security)** — TC-5 (the untrusted-target stat stays existence-only: the run's only
  consequence is the warning), TC-10 (control bytes escaped, no forged line), TC-11 (no
  command text carries an untrusted name). No new `exec`/`system`, environment variable, hook
  registration or write path is introduced. **Two escaping holes were found by changeset
  security review, in two rounds**, and both are fixed:
  1. `f-` round: `$type` reached the *reported path* (`file`) unescaped, while the copier's
     new call widened its source from a hardcoded list to `cwf-project.json`'s
     `supported-task-types`, an arbitrary JSON array.
  2. `g-` round: the fix applied in round 1 was **incomplete**, and this record said the hole
     was closed when a residual remained. `$type` was still interpolated raw into all three
     `fix` strings, and `cwf-manage:690` prints `fix` with no escaping of its own. It was safe
     only because the invariant was split between two callers that neither of them states —
     the caller with a config-sourced `$type` never renders `fix`, and the caller that renders
     `fix` gets `$type` from the hardcoded list. Making `validate` honour the project's
     configured types is an obvious next step and would silently break that split. Now a
     single `$safe_type` is used in **every** rendered field, so the invariant no longer
     depends on which caller is which.

  `_escape` is a no-op on the real type names, so the FR5 differential is unaffected —
  confirmed by re-running it after each round.
- **NFR5 (atomicity)** — "a refusal never leaves a partial task on disk". TC-7 and TC-7b both
  assert `!-d $dest`. The floor sits after `discover_templates` and before
  `standing_requirements_preflight`, hence before `copy_templates`' `make_path`, so this is
  structural rather than aspirational.
- **NFR3 (no surface without a caller)** — green suite, negative net production lines, and the
  worked example: the planned `CWFTest::Fixtures::create_templates_tree` extension was
  **dropped** at planning once it was established that neither new test could reach it.

## Test Failures

None outstanding.

Two failures occurred **during** execution and are recorded rather than smoothed, because a
red that appears after the fix is exactly the signal that must never be summarised away:

1. **15 assertions across four `cwf-manage` files failed** immediately after the Step 3 code
   edits — twice, once in each round of changes. Cause in both cases: the sha256 manifest had
   drifted from the edited files. That is the integrity check working, not a defect. Cleared
   by the in-task hash refresh the plan already required (`hash-updates.md:10` makes a
   deferred refresh a process error). Reproduction: edit any file recorded in
   `.cwf/security/script-hashes.json`, run `prove -r t/`.
2. The red-run failures themselves (14), which are the point of the exercise.

## TC-6 — the gap that was closed, and how the reasoning was wrong

This section originally recorded TC-6 as **not constructible**, on the grounds that producing
a `readlink` failure on an entry `lstat` has already confirmed is a symlink needs root or a
race. That much is true, and the obvious approximation — removing search permission on the
type directory — genuinely does not work: `lstat` fails first, `-l _` is false, and the entry
is classified as a `type` violation instead.

**The reasoning was still wrong, because it confused the trigger with the property.** TC-6's
subject is the copier's *translation* of a module `die` into its own `exit 2` — not the
production of a real `readlink` failure. The trigger is not constructible; the translation is,
with a stub. The best-practice reviewer of this phase made exactly that distinction.

TC-6 is now **written and passing**. The harness cost is real and is recorded rather than
glossed: the stub must be planted in the *copied* tree and the *copied* helper invoked,
because `use lib "$FindBin::Bin/../../lib"` makes the tree the script sits in authoritative
and `PERL5LIB` cannot outrank it. `make_repo` already builds a writable private copy of the
whole `.cwf` tree, so this is a different invocation, not a different fixture.

**Why it was worth the harness change**: the argument for closing this gap was already
realised as a cost. A dead expression — `$@ // 'unknown error'`, which can never fire because
`$@` is the empty string when unset, not `undef` — survived inside this exact path and was
caught by three review lenses rather than by a test. It is now `||`, and TC-6's third
assertion (`Reason: …simulated`) is what would catch its return.

## Coverage Report

- **Acceptance criteria**: AC1–AC11 all covered. **AC2 is run, not deferred** — TC-4 and TC-5
  were written despite `e-testing-plan.md` gating them on OD-1, because the containment
  widening is not separable from D1: once `classify_entry` is the copier's validity rule, a
  foreign or absolute target is refused with no additional code, and *excluding* the
  behaviour would cost extra code. Recorded as a decision, not a silent scope change.
- **AC4** is covered by recorded inspection (above), a dead-code property having no runtime
  observation.
- **Line coverage is not tracked.** `Devel::Cover` is not a core module and this project is
  core-Perl only.

## The five implementation-exec dispositions, carried forward explicitly

The security reviewer of this phase found that all five `implementation-exec` verdicts reached
it as `verdict implementation-exec <lens> findings unresolvable` with **blank summaries**:
`f-implementation-exec.md`'s review sections carry `**State**: findings` and nothing else, so
`contained_report_path` had no path to contain and there was no summary line to transcribe.
The prose dispositions in `f-` serve a human opening that file; they are not what crosses the
phase boundary. Recorded here so the next phase's reviewers get the substance rather than five
blanks:

- **security** — `$type` unescaped into the reported path while the new caller widened its
  source to `cwf-project.json`; the copier's stated reason for rendering `expected` raw was
  wrong (it is safe positionally, not by authorship); containment closed at the type-dir hop
  only. All three acted on. (The first was found **incomplete** this phase — see NFR4.)
- **robustness** — the floor asserted "every entry was refused" for three distinct conditions,
  two of which warn nothing; `$@ // 'unknown error'` could never fire; the refusal's durable
  consequences (status reporting the task incomplete forever) were unrecorded; the exit-status
  asymmetry between AC9 and AC3 was undocumented. All four acted on.
- **improvements** — `run_helper` reached a third copy for this one script; the classify-entry
  test's second assertion was named as record-shape coverage the plan had scoped out. First
  filed to `BACKLOG.md` (rule of three now met, but out of this task's budget); second
  reworded.
- **misalignment** — `WorkflowFiles.pm`'s `phase_entry_name` comment still said the v2.1 copier
  carries its own looser pattern, contradicting the abstraction doc the same change updated;
  the new diagnostic used the deprecated bare `Error:` prefix without saying why. Both acted
  on.
- **best-practice** — `classify_entry`'s contract documented the return path and not the
  throw; the five structurally-identical cases could be a data table; `//` vs `||`; the
  `$dir`/`$type` correspondence was unstated. All acted on except the data-table restructure,
  which was weighed and declined.

**Process gap, stated as such**: a review section carrying only `**State**:` is a verdict with
nothing behind it. The summary contract in `cwf-agent-shared-rules.md` is only effective if
the exec skill's recorded section carries a summary line too.

## Deviations from e-testing-plan.md

1. **TC-6 constructed after all**, contradicting this phase's own first assessment (above).
2. **TC-4/TC-5 run rather than gated on OD-1** (above). Both test blocks now carry a comment
   marking them **provisional on OD-1** — the widening falls out of D1 at zero cost, but
   asserting it in a test converts an incidental consequence into a pinned requirement before
   the owner has decided it is one. If OD-1 lands the other way, those two blocks are deleted;
   nothing else depends on them.
3. **TC-7b added.** Not in the plan. The robustness reviewer showed the floor fired on three
   distinct conditions — every candidate refused, no candidates, an empty directory — while
   its message asserted "every entry was refused" for all three, sending two of them to a
   `cwf-manage validate` that would report OK. The message was made true instead of a
   counter being added, and TC-7b pins the distinction.
4. **Two of the plan's red-shape predictions were wrong**, both in the direction of a larger
   defect than predicted; both are recorded in `f-implementation-exec.md`. TC-4's foreign
   target aborted rather than being copied (`rel2abs` leaves `..` unresolved), and TC-5's
   absolute target **was copied into the created task** — the containment hole in its sharpest
   form.

## Review: testing-exec

### Security Review

**State**: findings

Summary: `$type` is escaped into the report path but was still raw in all three `fix` strings,
which `cwf-manage:690` prints unescaped — safe only via an unstated split between two callers.
Fixed with a single `$safe_type`. Also: do not repeat the planted-pre-change-copy method
(`PERL5LIB` is the safer variant); and the five `implementation-exec` verdicts crossed into
this phase with blank summaries, now carried forward explicitly above.

### Best-Practice Review

**State**: findings

Summary: the red-run table counted an import abort as a pass and omitted TC-12, which was
genuinely already green; TC-8 promised message wording the suite never asserted; the red
failures were cited by ordinal into a file whose numbering had since moved; TC-4/TC-5 pinned a
contract OD-1 has not settled; and TC-6 was foreclosed as "not constructible" when only its
trigger is. All five acted on.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None. OD-1 and OD-3 remain open owner decisions, out of this task's scope and
recorded in `b-requirements-plan.md`; the originating `BACKLOG.md` entry survives this task
and must not be retired by it.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
**A second security round found the first round's fix incomplete.** That is the single most
useful thing this phase did, and it only happened because the phase ran its own changeset
review rather than treating the previous phase's verdict as settled. A fix and its
verification should not both live in the phase that authored the fix.

**Reopening a foreclosed test was worth more than its cost.** TC-6 had been declared not
constructible; the distinction between an untriggerable *cause* and an unobservable *effect*
was made by a reviewer, not by the author who wrote the foreclosure. Confidence in a negative
is the cheapest thing for a review to overturn and the most expensive thing to leave standing.

**Transcribing the five blank upstream summaries by hand is a workaround, not a fix.** It
worked here because one person held both phases in context. It will not work when the phases
are separated in time, which is the normal case.

**The provisional test block is reusable.** TC-4/TC-5 assert a behaviour that falls out of D1
at zero cost but that OD-1 has not ratified. Marking them contingent — with an explicit "delete
these two blocks if OD-1 lands the other way" — takes the free consequence without converting
it into a contract by default.
