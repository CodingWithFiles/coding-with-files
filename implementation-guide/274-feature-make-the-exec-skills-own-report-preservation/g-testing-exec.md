# Make the exec skills own report preservation - Testing Execution
**Task**: 274 (feature)

## Task Reference
- **Task ID**: internal-274
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/274-make-the-exec-skills-own-report-preservation
- **Template Version**: 2.2
- **Review Anchor**: d45b47bb56533e52eac50c4d937d0594e2662f63
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify the implementation.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status

## Test Results

`prove -r t/` — **109 files, 2099 tests, all passing.** `cwf-manage validate` — OK.

Three of `e-`'s eighteen cases had **no test** when this phase began: TC-2, TC-10
and TC-11 were planned and not written. They were written here rather than
recorded as covered, which is the difference between executing a test plan and
marking it off.

### Functional Tests

| Test ID | Test Case | Where | Status | Notes |
|---------|-----------|-------|--------|-------|
| TC-1 (AC1) | A preserved report is committed, header-marked, byte-identical | `t/review-report-preserve.t` | PASS | Asserts the body is the source bytes *at the end of the file*, so a re-encoding would move it |
| TC-2 (AC2) | Two rounds, two directories, the earlier untouched | `t/review-report-preserve.t` — *'two rounds leave two directories, and the earlier is untouched'* | PASS | **Written this phase.** Needs a second *round* (new marker epoch), not a second invocation. Amended after the review: it now establishes round 1's file before comparing against it, and asserts round 2 carries *its own* bytes |
| TC-3 (AC3, amended) | A previous round's surviving report is not copied | `t/review-report-preserve.t` | PASS | Run with an **expired** marker, which is the D2a case: this is where the age check would vanish if `run_epoch` were re-derived |
| TC-4 (AC4) | The run is required and cannot be faked | `t/review-report-preserve.t` | PASS | No marker, another task's marker, and a future-dated marker refused **under `ttl => 'exempt'`** |
| TC-5 (AC5) | Partial rounds behave | `t/review-report-preserve.t` | PASS | exit 3; the good lens kept and staged, the failed one leaves **no partial file** |
| TC-6 (AC7) | A symlinked source is refused at open | `t/review-report-preserve.t` | PASS | The link target exists, is readable, and is **outside** the scratch leaf — so an `lstat`-then-open implementation would pass and `O_NOFOLLOW` fails. Without that the test would not be testing NFR4 |
| TC-7 (AC8) | Bytes survive | `t/review-report-preserve.t` | PASS | Both a valid multi-byte report and an **invalid** UTF-8 sequence; the fixture is encoded to octets so the comparison is at the level the property is about |
| TC-8 (AC9) | One code path serves both families | `t/review-report-preserve.t` | PASS | Both allocate `<rev12>-<epoch>` under their own family directory |
| TC-9 (AC10) | The closure gate, cases (a)–(e) | `t/checkpoint-anchor.t` TC9b | PASS | Amends `TC9/TC10`, which is where the rule actually lives; `t/closure-gate.t` asserts nothing about corroboration. Case (b) is the one the model-omission finding turns on |
| TC-10 | A failed git call does not read as corroborated | `t/checkpoint-anchor.t` — subtest **TC9e** | PASS | **Written this phase, then rewritten after the review.** As first written it passed on git-failed, git-succeeded-empty and git-found-another-repo alike. It now sets `GIT_CEILING_DIRECTORIES` and asserts the failure path is live before asserting what the gate does with it. Named TC9e, not TC-10, because this file already has an unrelated `TC10` |
| TC-11 (AC6, first clause) | A permission error refuses immediately | `t/review-report-preserve.t` — *'a permission error refuses immediately, it does not try another name'* | PASS | **Written this phase.** Skipped under uid 0 with its reason, rather than passing for the wrong one; the permission restore is checked and runs even if the subtest dies |
| TC-12 | Same-run re-invocation | `t/review-report-preserve.t` | PASS | Same directory reused, only the missing lens written, existing lens `destination-exists`, **no sibling directory** |
| TC-13 | Argument validation | `t/review-report-preserve.t` | PASS | `../../etc/passwd` as an `--expect` entry is a usage error before any path is formed |
| TC-14 | Task resolution failure | `t/review-report-preserve.t` | PASS | Named `task-unresolved`, not an unnamed die |
| TC-15 | Staging is verified, not assumed | `t/review-report-preserve.t` | PASS | A `.gitignore`d destination — the case `git add` reports as success |
| TC-16 | `security-review-classify` byte-identical after the extraction | manual, phase f | PASS | See below |
| TC-17 | Marker grammar: `rev` round-trips, validated, optional to readers | `t/run-marker-contract.t` TC-274a | PASS | Plus TC-274b (the exemption is upper-bound only) and TC-274c (composer/recogniser agree) |
| TC-18 | The D9 exclusion default holds with no per-project config | `t/security-review-changeset.t` | PASS | Asserted with the config key **absent**, not merely with the template present |

**Added beyond the plan**, because the changeset review found the gaps they cover:

| Test ID | Test Case | Where | Status |
|---------|-----------|-------|--------|
| TC9c | A post-cutover pointer must name a preserved report **of this task** | `t/checkpoint-anchor.t` | PASS |
| TC9d | The cutover is overridable per project | `t/checkpoint-anchor.t` | PASS |
| TC-274-phase | `--phase` is cross-checked against the marker | `t/review-report-preserve.t` | PASS |

### TC-16, the one manual case

The extraction's gate is a byte-identical baseline, and the baseline is
**unrecoverable once the code has moved** — which is why the plan made capturing
it Step 2's first bullet rather than a verification afterwards.

Executed in phase f, before any edit: a fixture covering every line shape the
discovery block can emit (a `findings` report, a `no findings` report, an
ambiguous two-block report, a dangling symlink, a name that is not a report, and
an expected reviewer with no file at all), with stdout and stderr saved. After the
move, `diff -u` on both streams: **identical**, including line order and `warn`
text. `t/security-review-classify.t` and `t/plan-round-resolve.t` are **unedited**,
which was the plan's stated evidence that the factoring changed structure and not
behaviour.

It cannot be automated in the suite, because the thing it compares against no
longer exists. Recorded here as executed once, with its evidence, rather than
listed as covered.

### Non-Functional Tests

- **Security (NFR4)** — TC-4, TC-6, TC-13, TC-14, plus TC9c. Provenance, containment,
  no-follow, closed vocabulary. Containment is asserted on both sides of the
  `mkdir`: `path_contained` treats an unresolvable path as not contained, so the
  pre-`mkdir` check is applied to the deepest ancestor that already exists.
- **Reliability** — TC-5, TC-10 (TC9e), TC-12, TC-15. Partial failure, fail-closed,
  idempotent re-entry, no silent success. TC9e's rewrite also corrected the gate it
  tests: `_tracked_set`'s `defined` guard was dead code, because `capture_git` in
  scalar context never returns undef.
- **Integrity** — TC-7, TC-11, AC11. `cwf-manage validate` clean with every new and
  edited recorded file registered in the same commit.
- **Performance** — not applicable, and none is claimed. Five reports of 7–12 KB,
  once per phase.
- **Usability** — `--help` renders from the header comment and lists the eleven
  causes; TC-13 asserts the usage-error path reaches it.

### The test database question

**No test database or production data is involved.** Every test writes inside its
own `File::Temp` tree with its own `git init`, and the scratch namespace is derived
from the temp repo's path, so a fixture cannot reach the live one. That mattered
concretely here: Task 272 destroyed five real reviewer reports with a test that
invoked a run-boundary helper for real, and `t/artefacthelpers.t` carries that
warning at the top of the block this task extended.

`cwf-manage validate` is the stated exception — it resolves the git root itself and
cannot be pointed at a temp directory — so AC11 is verified against the real repo
and nothing else is.

## Test Failures

None outstanding.

Six test files failed on the first full run of phase f. Every one was
hash-manifest fallout from editing recorded files, not a defect in the code under
test, and all six passed once the manifest was refreshed in the same commit. Two
genuine defects were found *by* the tests while writing them, and both are recorded
in `f-`: the built-in exclusion array declared below its call site (a file-scope
`my` initialises when execution reaches it, so it was empty at the only call that
mattered), and a `# excluded 0 files` disclosure that `t/security-review-changeset.t`
TC20 already forbade.

## Coverage Report

- **Every named refusal cause is reachable by a test**, which was `e-`'s coverage
  target. `marker-unusable`, `task-mismatch`, `no-rev`, `task-unresolved`,
  `allocation-failed`, `source-unreadable`, `destination-exists`, `size-mismatch`
  and `not-staged` each have one. Two are annotated instead:
  - **`source-missing`** is nearly unreachable by construction — `--expect` is
    validated against the closed reviewer roster at parse, so
    `review_report_path` cannot fail for a name that got that far. The design
    already recorded this class.
  - **`write-failed`** would need an unwritable run directory *after* a successful
    `mkdir`, which TC-11 covers one step earlier.
- **Critical paths, 100%**: the copy sequence (open → fstat → read → compose →
  write → verify → stage → verify staged), the age demotion, and the closure
  gate's vintage branch.
- **Regression**: `t/security-review-classify.t` and `t/plan-round-resolve.t`
  **unedited** and passing — the plan's stated evidence for Steps 1 and 2.

## Validation Criteria

- [x] TC-1 – TC-18 passing
- [x] `prove -r t/` green, with `t/security-review-classify.t` and
      `t/plan-round-resolve.t` unedited
- [x] Every named refusal cause either exercised or annotated with why it is not
- [x] `cwf-manage validate` clean (AC11)
- [x] This task's own `f-` and `g-` phases carry no `deferred` lens state (AC12) —
      the `f-` cap breach was reviewed by launching the five reviewers manually on
      the full changeset, per the owner's directive; `g-`'s changeset is 127 lines
      and under the cap because the anchor advanced
- [x] The two overtaken acceptance criteria are recorded as amended, not dropped

## Changeset Review

Two reviewers by design — `%PHASE_LENS_OVERRIDE` makes this phase's denominator
two, and the three absent lens sections are correct rather than missing.

`changeset-context: present`, `run-attribution: ok`. The changeset was **127 lines
across 3 files**, not the whole task, because the `f-` checkpoint advanced the
anchor to `d45b47b` — the mechanism the corroboration gate exists to protect,
working.

Both reviewers found defects **in the tests written earlier this same phase**, and
both were the same class: an assertion that passes whether or not the thing it
names happened. All applied.

## Review: testing-exec

### Security Review

**State**: findings

Summary: a new fail-closed test for the preserved-report tracked-ness gate goes green on any empty result, and the gate discards git's exit status, so a partial git failure would be read as authoritative

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/changeset-reviews/testing-exec/d45b47bb5653-1788862135/security.md`

### Best-Practice Review

**State**: findings

Summary: two new assertions compare undef with undef when the round-1 file is absent, so they pass whether or not it was written; a new test-case id differs from an existing unrelated one by a single hyphen; and a permission restore is the one unchecked call among checked siblings

Report: `implementation-guide/274-feature-make-the-exec-skills-own-report-preservation/changeset-reviews/testing-exec/d45b47bb5653-1788862135/best-practice.md`

## What the review changed

**The fail-closed guard in `_tracked_set` was dead code, and the test for it could
not observe the branch it named.** `capture_git` in scalar context returns `''` on
fork failure and `''` on success-with-no-output alike — it never returns `undef` —
so `return {} unless defined $out` never fired. Fail-closed was obtained
incidentally, by `split /\0/` on an empty string, and the child's exit status was
discarded, so the sub could not tell "git ran, nothing tracked" from "git could not
run". Harmless while every realistic `git ls-files` failure emits nothing before
exiting non-zero; not harmless the moment one emits partial output, because a
partial read would then be authoritative about tracked-ness — the one direction
that *opens* a preserved-evidence gate. Now a list-context call with the status
checked.

The test had the matching defect: it went green on git-failed,
git-succeeded-with-no-output, and git-found-an-enclosing-repo alike, and would have
passed without exercising a failure at all if `$TMPDIR` ever sat inside a work
tree. It now sets `GIT_CEILING_DIRECTORIES` and **asserts the failure path is
live** before asserting what the gate does with it.

**Two assertions compared `undef` with `undef`.** In the new two-rounds subtest,
`slurp_raw` returns `undef` on a failed open and `(stat)[9]` yields `undef` on a
missing file, so "round 1's bytes are unchanged" passed whether or not round 1 ever
wrote there. The file's existence is now established first, and the subtest also
asserts the second directory carries *this* round's bytes rather than only that it
exists.

**Also applied:** the new subtest identifier `TC-10` differed from this file's
existing, unrelated `TC10` by a single hyphen while sitting between it and `TC10b`
— renamed `TC9e`, which is the family it belongs to; the two new
`review-report-preserve.t` subtests are back on that file's descriptive-sentence
naming, and a prose reference to a non-existent "TC-12" now names the subtest it
means; the `chmod` restore is checked and runs even if the subtest dies, so a
failure cannot survive into `File::Temp`'s cleanup as an unexplained `rmtree` error
at END time; and the hand-rolled second copy of the run-marker format is gone —
`write_marker` is now the one spelling, shared by the fixture builder and the
subtest that advances the round.

## Pass 2 addendum

`f-` ran a second pass after this phase closed, fixing two findings this task had
raised and deferred. That pass added tests, so the counts above are superseded:

- `prove -r t/` — **109 files, 2104 tests** (was 2099), all passing.
  `cwf-manage validate` — OK.
- New in `t/review-report-preserve.t`: a failed `git add` is `stage-failed` not
  `not-staged`; a re-run after a staging failure re-stages the same report; a
  re-run **after the checkpoint commit** still reports preserved (the case that
  proved `git status --porcelain` is the wrong index oracle); a different
  occupant at the destination is still refused.
- New in `t/security-review-changeset.t`: the built-in exclusion follows a
  configured `directory-structure.base-path`.
- Two causes, `stage-unverified` and `not-staged`, are **annotated as untested**
  in the test file with the levers I tried and why none works. That keeps this
  phase's coverage rule — every named cause exercised **or** annotated — true.

The code those tests cover was reviewed in `f-`'s pass-2 round, whose changeset
is anchored before this phase and therefore includes every test file edited here.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
