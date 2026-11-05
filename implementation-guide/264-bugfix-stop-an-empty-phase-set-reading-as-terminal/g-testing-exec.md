# Stop an empty phase set reading as terminal - Testing Execution
**Task**: 264 (bugfix)

## Task Reference
- **Task ID**: internal-264
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/264-stop-an-empty-phase-set-reading-as-terminal
- **Template Version**: 2.2
- **Review Anchor**: 317acf716d99b1867a4002e10326c4e4684a3370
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

Suite: `prove -r t/` — **95 files, 1685 tests, all successful**.
Second gate: `cwf-manage validate` — **OK**.

Four of the plan's cases had no test when this phase began (TC-16, TC-19, TC-20,
TC-21). They were written here rather than recorded as a gap; robustness review
had flagged the two helpers as untested at the f- changeset review.

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | C1 missing template directory | `determined 0`, `files undef`, one carp | as expected | PASS | `t/workflowfiles-v21.t` |
| TC-2 | C2 unreadable directory | as TC-1, or skip with reason | **ran, did not skip** | PASS | mode-0000 unreadable under the developer's uid; NFR5 satisfied by execution |
| TC-3 | C3 no phase entry | as TC-1 | as expected | PASS | |
| TC-4 | C4 unsupported but well-formed type | `determined 1`, feature set | as expected | PASS | over-blocks, deliberately |
| TC-5 | C5 malformed type | returns rather than dies; carps | as expected | PASS | |
| TC-6 | C5 diagnostic hygiene | no type, no directory, one `[CWF]` | as expected | PASS | |
| TC-6b | **same, under `$Carp::Verbose`** | no type, no directory | as expected | PASS | **added at review**; see Test Failures |
| TC-7 | C5 suppression | one carp per distinct bad type | as expected | PASS | |
| TC-8 | Context identity | list == scalar, both branches | as expected | PASS | hinge and seam both |
| TC-9 | The invariant | `determined 1` never empty | as expected | PASS | all five types, real tree |
| TC-10 | AC3, v2.0 always determined | `determined 1` for six types | as expected | PASS | `t/workflowfiles-v20.t` |
| TC-11 | Gate blocks (stubbed) | blocked; counter non-zero | as expected | PASS | `t/subtask-gate.t` TC-16 |
| TC-12 | Gate blocks (unstubbed C5) | — | **case does not exist** | REPLACED | premise false; see below |
| TC-13 | The refusal message | no percentage; fact stated once | as expected | PASS | `t/subtask-gate.t` TC-17 |
| TC-14 | Legacy `b-` carve-out | unchanged | as expected | PASS | `t/subtask-gate.t` TC-19 |
| TC-15 | `security-review-changeset` ×5 | changeset still widens | 95 subtests pass **unchanged** | PASS | behaviour-preserving by construction |
| TC-16 | `cwf-checkpoint-commit` warning | warns, records no anchor | as expected | PASS | **new**; carries a negative control |
| TC-17 | `_get_all_statuses` → `()` | `state_done` 0 | as expected | PASS | `t/task-state.t` |
| TC-18 | `state_achievable` → `undef` | not 0 | as expected | PASS | scalar context, deliberately |
| TC-19 | `status-aggregator-v2.1` unassessable | `?`, no `0%`, JSON `null`, exit 0 | as expected | PASS | **new**, three subtests |
| TC-20 | `context-inheritance-v2.1` | "could not be read", not empty map | as expected | PASS | **new**, two subtests |
| TC-21 | `TemplateRefs` untouched | still `get_workflow_files`, exempt by name | as expected | PASS | **new** |
| TC-22 | Belt rule fires | one `phase_set_contract` violation | as expected | PASS | planted positive |
| TC-23 | Exemptions do not fire | none fires | as expected | PASS | iterates the live hash |
| TC-24 | Comment/POD is not a call | does not fire | as expected | PASS | plus a `sub`/export negative |

**TC-12 is replaced, not skipped.** The plan's unstubbed C5 case cannot be
constructed: `find_children` builds each child through `resolve_num`, which
re-matches the basename with `([a-z]+)` at `TaskPath.pm:148` and returns `undef`,
so a malformed type never reaches the phase set. `t/subtask-gate.t` TC-18 now
asserts that boundary instead. The full account is in `f-implementation-exec.md`
Step 4; the invisibility of such a directory to the gate is recorded in
`BACKLOG.md`.

### The three vacuous-pass hazards, and what each counter actually did

The plan named these as the governing risk. All three earned their place:

1. **An inert stub.** The gate stub targets `*CWF::SubtaskGate::phase_set` — the
   importing package's glob — and carries a call counter the test asserts
   non-zero. Confirmed live: the pre-fix run died at `SubtaskGate.pm:204`
   ("Not an ARRAY reference"), so the branch was genuinely entered.
2. **A permissions test that cannot fail.** TC-2 **ran**; it did not take the
   skip. Verified by reading the verbose TAP rather than by the file being green.
3. **A validator rule that matches nothing.** The planted positive fired, and
   the comment-only and `sub`-definition negatives did not — so the match is
   call-shaped rather than a name grep. TC-23 iterates
   `%PHASE_SET_EXEMPT` rather than a hard-coded list, so it cannot drift from the
   exemptions it is asserting about.

**A fourth hazard, found here and not in the plan.** TC-19/TC-20 could not reach
their branch at all: `$TEMPLATES_DIR` is not settable (D4 refused it on security
grounds), every supported type has a template directory, and an unsupported type
resolves to the feature set. Writing them against the healthy path would have
produced two green tests that never entered the code they name. They are instead
driven by a load-time shim — `PERL5OPT=-I<dir> -MCWFTestShim::Undeterminable`,
installing its override from `INIT` so it lands after the helper's own `use lib`
has won @INC. TC-16 carries an explicit negative control proving the warning does
not simply fire on every run.

### Non-Functional
- **Security** — TC-6/TC-6b (no filesystem-derived text in the diagnostic, in
  either Carp mode), TC-13 (nothing unclamped in the gate's model-visible
  message), TC-19/TC-20 (`unlike($err, qr{/})` — the two new advisories carry no
  path and no `$!`). PASS.
- **Reliability** — TC-5, TC-8, TC-9: no uncaught exception on any of C1–C5, at
  the hinge or the seam. PASS.
- **Usability** — TC-13, TC-16, TC-19: "cannot assess" renders differently from
  "assessed and failed", and never as `0%`. PASS.
- **Performance** — none. NFR1 is deliberately empty; no benchmark applies.

## Test Failures

No failure survives. Two are recorded because they were the point of the phase
they occurred in:

**1. TC-6b failed on its first fix, and that failure is the finding.** The
security reviewer showed the "`$err` is safe verbatim" invariant holds only while
`$Carp::Verbose` is unset. The first remedy — `local $Carp::Verbose = 0`
immediately before the `carp` — still leaked, because the longmess is rendered by
the **croak**, one frame down in `template_phase_entries`, so `$err` was already
contaminated. Reproduction: set `$Carp::Verbose = 1` around a
`phase_set_from_dir($dir, 'Verbose_Type')` call and read the warning; before the
correction it named both the directory and the type. Fixed by scoping the `local`
around the whole `eval`.

**2. TC-16 failed twice on fixture construction, not on the code.**
`cwf-checkpoint-commit` exits at "git commit failed" when the status write
produces no diff against HEAD — an exit that occurs *before* the phase-set
branch, so an already-Finished fixture would have made the case pass over the
wrong code entirely. Fixed by committing the `a-` file non-terminal.

## Coverage Report

- **C1–C5: 100%.** Every member of the condition space is exercised at the hinge.
- **All twelve consumers**: each disposition asserted, none inferred from the
  suite being green. The three that reach a version backend directly are covered
  by `t/phase-set-consumers.t`, which did not exist before this phase.
- **Regression**: `t/workflowfiles-v21.t`'s pre-existing warning subtests pass
  **unchanged**, as FR7 requires; `t/security-review-changeset.t`'s 95 subtests
  likewise.

**The coverage figures above are asserted by inspection, not measured.** The
first version of this section declined `Devel::Cover` on the core-only rule; that
reasoning was wrong and best-practice review said so. The core-only rule governs
what *shipped* code may `use`, and `cover -test` adds no `use` line to anything —
so the rule does not reach the case. The honest statement is the one now made:
the branch-by-branch claim rests on reading the tests against the condition
space, and in a phase whose subject is tests that pass without entering their
branch, that is a weaker warrant than a measured one. The tool is not installed
here; installing it and re-running is a follow-up, not a claim to make now.

### Changeset review, and what it changed

Two reviewers, both `findings`, with heavy overlap — and every substantive
finding was about **the new test file**, not the code under test. That is the
right place for them: a fixture defect in a phase like this one produces exactly
the vacuous pass the phase exists to prevent.

Both reviewers independently found the same three:

- **Discarded `git init` / `git config` exit status.** A silently failed `git
  init` leaves the fixture a plain directory, and every later git call falls
  through to *upward repository discovery* — at which point TC-16's `git add -A`
  and `cwf-checkpoint-commit`'s pathspec-free commit act on whichever repository
  discovery lands on. Every other git-fixture test in `t/` checks this. Now
  `run_ok`, which dies naming the command; `run_cmd` additionally sets
  `GIT_CEILING_DIRECTORIES` in every child.
- **`PERL5OPT` replaced rather than appended**, dropping the suite's ambient
  `-CDSLA`. The diagnostic-hygiene assertions were therefore made only under a
  *different* Unicode I/O regime than production, and each shimmed case differed
  from its own negative control by two variables rather than one. Now appended,
  and the shim directory moved to `PERL5LIB` — `PERL5OPT` is whitespace-split, so
  a `TMPDIR` containing a space would have truncated the `-I`.
- **`slurp` returned `''` on a failed open**, which satisfies all six `unlike`
  assertions in the file. An unreadable capture would have reported as a clean
  diagnostic. Now dies.

Also fixed: `run_cmd` read a bare `$? >> 8`, so a child killed by a signal
reported success and `is($status, 0, ...)` passed on a crash — now
`POSIX::WIFEXITED`/`WEXITSTATUS`, with a negative status for a signal death; the
child's three failure paths collapsed to a shared `127` that also collides with a
real helper exit code — now distinct codes; three `open`s lacked the encoding
layer their five siblings carry, and five writes closed unchecked — the shim's
close is the one that matters, because a truncated shim still loads and its
`INIT` override silently does not exist.

**Two findings improved assertions rather than mechanics**, and both are the same
criticism this phase already made of itself:

- **TC-16's negative control asserted only an absence**, over a fixture the file
  itself documents as bailing early — so any early exit satisfied it, including
  the exact one the positive case had been corrected for. Both runs now use the
  same committed fixture, and the control additionally asserts what it positively
  *did*: it named `b-requirements-plan.md`, the successor computed from the phase
  set, which only happens past the branch under test.
- **TC-21 read `%PHASE_SET_EXEMPT` across a module boundary**, which makes that
  hash part of the interface and would keep passing after a rename that broke the
  exemption. Now asserted through `validate()`: the rule does not fire for
  `TemplateRefs.pm` on the real tree, with a non-vacuity guard that the file is
  inside a scan root — so an empty result cannot mean "never looked". The source
  grep stays, because "still calls it" is irreducibly a claim about that file's
  text.

**Category (e), recorded not fixed beyond a guard:** `make_shim` interpolates its
target into generated Perl. Every caller passes a compile-time literal, so
nothing can close the quote — a `\A[\w:]+\z` guard now keeps that true if the
callers ever become data-driven.

**Accepted and acted on in the record above:** the coverage claim's justification
was wrong (see Coverage Report). **Accepted with the correction stated here:**
best-practice is right that TC-19/TC-20/TC-21 have no recorded red, and that
phase ordering made writing them here unavoidable while recording a red did not.
What substitutes for it is stated rather than glossed — each has a paired
negative control running the same command *without* the shim, and those controls
assert the opposite outcome (`100%`, a populated structural map). A control that
would fail if the assertions did not discriminate is weaker evidence than an
observed red, and is named as such.

## Review: testing-exec

### Security Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-264/security-review-output-testing-exec.out`

### Best-Practice Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-264/best-practice-review-output-testing-exec.out`

Changeset context: **present**.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 264
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned

**"No test exists for this" and "this cannot be tested" look identical from the
plan.** TC-19 and TC-20 were written into `e-testing-plan.md` as ordinary cases
and were not written in f- at all. Only when they were attempted did the reason
surface: the branch is unreachable through the supported interface, because the
design deliberately closed the seam that would reach it. The plan could not have
known that; attempting the test is what produced the knowledge, and the shim is
the answer that keeps both the design decision and the coverage.

**A negative control is what separates a test from a green light.** TC-16 asserts
a warning fires. Without the paired assertion that it does *not* fire on the
healthy path, it would have passed just as well against a helper that warned
unconditionally — the same class of defect as the three hazards the plan already
named, arriving from a fourth direction.
