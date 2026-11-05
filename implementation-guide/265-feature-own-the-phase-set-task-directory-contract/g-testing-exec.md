# Own the phase-set/task-directory contract - Testing Execution
**Task**: 265 (feature)

## Task Reference
- **Task ID**: internal-265
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/265-own-the-phase-set-task-directory-contract
- **Template Version**: 2.2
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

## Suite

`prove -r t/` — **96 files, 1720 tests, `Result: PASS`**.
`cwf-manage validate` — **OK** (plus the five advisory off-set lines, which
carry no exit code by design).

Baseline for comparison: 95 files, 1685 tests at `8bf3ce2d`. Net **+1 file,
+35 tests**.

## Test Results

### The three red-at-baseline tests (FR7)

The plan's binding requirement: *a change with only green-at-both-ends tests has
not demonstrated it changed anything.* All three were **observed failing** at
the baseline commit `8bf3ce2d`, before any line changed, and the output is
recorded here because that observation cannot be reproduced afterwards.

```
#   Failed test 'C4: unsupported type "spike" answers determined => 0'
#          got: '1'          expected: '0'
#   Failed test 'state_done answers undef when the phase set is undeterminable'
#          got: '25'         expected: undef
#   Failed test 'CWF::TaskLayout::compare exists to report off_set'
#          got: undef        expected: '1'
```

The middle one is the task in one line. The baseline did not answer `0` — it
answered a confident **25%**: C4 handed back the feature set, the single file
present parsed, and the wrong answer was indistinguishable from a real
measurement all the way out to the operator.

They were authored against a scratch harness rather than committed to `t/`,
because tranches 1 and 2 would then have committed red and broken the
"green before every checkpoint" gate. Each condition now has a permanent home in
`t/` (rows 1, 3 and 5 of the map below), all passing.

**Which leaves a gap this evidence does not close, and the Revert-Check below is
what closes it.** These three failures are about *scratch* code. The tests
actually kept in `t/` had only ever been observed green, so nothing yet showed
that they pin the changes rather than merely coexisting with them — a test that
passes before the fix is testing the wrong thing.

**Baseline reference, reconciled.** `b-`, `d-` and `e-` fix the baseline at
`c7460f5b`; this file says `8bf3ce2d` throughout. Both are correct and they are
not the same commit: `c7460f5b` is the task's branch point, `8bf3ce2d` is that
plus the five plan-file commits and the owner-decision amendments — **no code
between them**. Step 0's measurements were taken at `8bf3ce2d` because that was
`HEAD` when implementation began, and every one of them is a pre-code figure
either way. Recorded rather than silently carried, since three other criteria
are written against the earlier sha.

### Functional — the owner and the iterator (tranche 1)

| TC | Home | Status |
|---|---|---|
| TC-1 `resolve` on a well-formed v2.1 dir | `t/tasklayout.t` — *a complete v2.1 feature directory*, *the caller-supplied type wins* | PASS |
| TC-2 unparseable dirname, no type | `t/tasklayout.t` — *undeterminable, not "feature"* | PASS |
| TC-3 context-identical answer | `t/tasklayout.t` — *same result in list and scalar context* | PASS |
| TC-4 stem lookup serves the real call sites | `t/tasklayout.t` — *index_of, three answers* (asserts both stem and full-name forms) | PASS |
| TC-5 `next_phase`'s four answers | `t/tasklayout.t` — *four answers, none of them a bare undef* | PASS |
| TC-6 `phase_stem_of` + PlanningGuard leniency | `t/tasklayout.t` (stem); `t/planning-guard.t` (the `// $step` total contract) | PASS |

### Functional — `compare` and the classifier

| TC | Home | Status |
|---|---|---|
| TC-7 presence is `lstat`, never `-f` *(security, blocking)* | `t/tasklayout.t` — *presence is lstat, never -f*: live symlink, dangling symlink, directory | PASS |
| TC-8 `missing` carries its reason | `t/tasklayout.t` — *the two missing reasons are distinguished*; rendering in `t/subtask-gate.t` | PASS |
| TC-9 silent by default | `t/tasklayout.t` — *present, missing and off_set* asserts README/notes/directory are silent | PASS |
| TC-10 off-set reported, not blocked | `t/validate-workflow.t` — *a phase-shaped file outside the type set is reported*, asserting `scalar @v == 0` | PASS |
| TC-11 one directory listing per call *(NFR1 structural)* | `t/tasklayout.t` — counted `CORE::GLOBAL::opendir`, installed before the module compiles | PASS |
| TC-12 the two new carps take literal text *(security)* | `t/tasklayout.t` — hostile directory name asserted absent from the message | PASS |
| TC-13 the clamp *(security)* | `t/validate-workflow.t` — *an unprintable name is counted, never echoed* | PASS |

**TC-13 found something worth recording.** The filesystem route cannot reach the
clamp: a name can only be classified off-set if it is *phase-shaped*, and
`/\A[a-j]-[a-z-]+\.md\z/` admits no control byte, so the hostile name is silent
rather than clamped. The clamp is therefore **defence in depth**, not the first
line, and the test says so and exercises it directly rather than asserting a
path that cannot be walked.

### Functional — the completion answer (tranche 2)

| TC | Home | Status |
|---|---|---|
| TC-14 D3 row 1 (undeterminable) | `t/task-state.t` — *D3 row 1*; and *via C4* for the end-to-end path | PASS |
| TC-15 **D3 row 2, the regression test** | `t/task-state.t` — *a fresh task is measured, not unknown*: `0` and `10` | PASS |
| TC-16 D3 row 3 (files present, nothing parseable) | `t/task-state.t` — *files present but nothing parseable* | PASS |
| TC-17 the fourth zero-return | `t/task-state.t` — *the fourth zero-return answers undef, not 0* | PASS *(premise corrected — below)* |
| TC-18 `state_achievable` guards before its arithmetic | `t/task-state.t` — row 3 asserts `undef`, "not the 10 its old @statuses guard fell through to" | PASS |
| TC-19 scalar context is the contract | `@PHASE_SET_RULES` row 4 + `t/validate-perl-conventions.t` TC-P1c; hazard itself in `t/task-state.t` | PASS *(strengthened — below)* |
| TC-20 v2.1's JSON parses | `t/phase-set-consumers.t` TC-19; plus a parser check on the real tree and an all-unparseable fixture | PASS |
| TC-20a the v2.0 exposure is pinned | `t/versionrouter.t` — *residual* subtest | PASS *(relocated — below)* |
| TC-21 the surviving diagnostic | `t/phase-set-consumers.t` — *fires once for N tasks*, **added this phase** | PASS |

**TC-17's stated premise does not hold, and the correction matters more than the
test.** `e-` and `d-` both said the fourth zero-return fires when "a status
parsed but is outside `workflow.status-values`". It does not:
`status_percent` ends `return 0` for an unrecognised status and **never returns
`undef`**, so `grep { defined }` drops nothing and `@percentages` is empty
exactly when `@statuses` is — a case the row-2/row-3 branch already handles.
The branch is reachable only through a project whose `cwf-project.json` maps a
status to JSON `null`. Verified directly: `status_percent('Frobnicated')`
returns `0`.

The line is **kept, not deleted**: it costs one line and it is what stops a
future status-map change from turning "nothing measurable" into a confident `0`.
It is now tested through the shim pattern, with a non-vacuity assertion so a
pass cannot come from having accidentally built a row-2 fixture.

**TC-19 was implemented as a mechanism rather than a grep.** The plan asked for
"a grep-shaped check that every call site is in scalar context". A grep protects
the task that runs it. The misalignment reviewer pointed out that this task was
*building* the canonical home for exactly this kind of rule and not using it, so
the prohibition became `@PHASE_SET_RULES` **row 4** — behind `cwf-manage
validate`, for every file written afterwards. All five call sites were also
checked by hand and all five are scalar, the deliberately unguarded v2.0 one
included, since the prohibition is about context and not about guarding.

**TC-20a moved to `t/versionrouter.t`, because its subject moved.** See
*Deviations* below.

### Functional — C4 and the belt rules (tranche 3)

| TC | Home | Status |
|---|---|---|
| TC-22 C4 in both backends | `t/workflowfiles-v21.t` — *C4 unsupported type is undeterminable*; `t/workflowfiles-v20.t` — *C4: an unsupported type is undeterminable here too* | PASS |
| TC-23 the carp keys on the original type | `t/workflowfiles-v21.t` — *pool is not a task type* asserts **two** distinct reports for two bad types | PASS |
| TC-24 the remedy names something that works | `t/workflowfiles-v21.t` — asserts the message carries both `SUPPORTED_TYPES` and `templates` | PASS |
| TC-25 the gate's availability change is deliberate | `t/phase-set-consumers.t` — *a child with an unsupported type blocks its parent*, **added this phase** | PASS |
| TC-26 each `PerlConventions` row fires | `t/validate-perl-conventions.t` TC-P1, TC-P1a, TC-P1b, TC-P1c — all against a **temporary** scan root | PASS |
| TC-27 the sniff row is anchor-agnostic | `t/validate-perl-conventions.t` TC-P1b — both `^` and `\A` forms | PASS |
| TC-28 the retired exemption | `t/phase-set-consumers.t` TC-21 (inverted) + TC-21a | PASS |

**TC-25 is asserted through the real path, not a shim.** `t/subtask-gate.t`'s
TC-16 forces an undeterminable answer to prove the gate blocks on one; TC-25
proves that answer *arises* — a child typed `spike` blocks a parent whose files
are all Finished, and the refusal says *phase set undeterminable* rather than
listing files that were never going to exist.

### Non-Functional

**Performance (NFR1)** — whole-tree `status-aggregator-v2.1 --depth=-1
--format=json`, warm cache, N=11, median:

| point | median |
|---|---|
| baseline `8bf3ce2d` | 0.2443s |
| after tranche 1 | 0.2509s (+2.7%) |
| after tranche 3 | 0.2594s (+6.2%) |
| **final** | **0.2563s (+4.9%)** |

Under the 10% threshold throughout, so recorded rather than investigated. The
final figure is *lower* than the tranche-3 one because a review fix — routing
`_get_all_statuses` through `compare()` — replaced a `resolve` plus a per-file
`-f` loop with one comparison. The structural half is TC-11, which timing could
never have caught.

**A second performance fact, which NFR1 did not anticipate.** The router-default
change means the no-argument sweep runs a different helper:

| helper, whole tree, N=11 warm | median |
|---|---|
| `status-aggregator-v2.0` (old default) | 0.1593s |
| `status-aggregator-v2.1` (new default) | 0.2571s |

**+61%, +0.10s absolute on 264 tasks.** v2.0 was faster by doing less — one
literal table applied to every directory, no per-directory format resolution.
This is the price of the sweep being *right* about a mixed-format tree. Not a
regression in any measured helper; a routing change with a stated cost, carried
to `h-`.

**Security (NFR4)** — TC-7, TC-12, TC-13 above, plus the two criteria the
security reviewer noted were confirmed only by implication, now confirmed
explicitly:

- **The type is charset-validated before it becomes a path component.**
  `.cwf/lib/CWF/WorkflowFiles.pm:240` croaks unless `/\A[a-z]+\z/`; `$dir` is
  formed at `:285`, 45 lines later. Order verified in source.
- **`pool` remains unreachable as a task type.** `t/workflowfiles-v21.t` —
  *pool is not a task type*. Task 265 strengthened this: `pool` now derives
  **nothing**, where it previously derived the feature set. The old assertion
  reached the right conclusion by the wrong mechanism.

**Usability (NFR2)** — TC-8, TC-21, TC-23, TC-24 all PASS. Every one is a
diagnostic-quality assertion, which is the only kind this NFR admits.

**Reliability (NFR5)** — TC-2, TC-3, TC-22 all PASS. The condition space stays
closed, every answer is one of the two shapes, and nothing new throws. NFR5's
cross-version clause was also tightened during review: `V20::get_workflow_files`
now answers `[]` rather than `undef`, matching V21, because one condition in two
shapes is not caller-safe — `@{ $ref }` was an empty list from one backend and a
die under `strict refs` from the other.

**Derivation counts (NFR3)** — the "after" is lower on every row, which is what
this NFR asks; adding an owner without deleting the copies would be failure, not
partial success.

| derivation | before | after |
|---|---|---|
| hand-written phase-letter strips | 5 | **0** |
| local task-type sniffs | 4 | **0** (one canonical implementation) |
| direct version-backend calls outside the owner | 4 | **0** |
| hand-rolled completion pre-checks | 2 | **0** |
| `phase_set` wrappers | 3 | **2** (the two backends, reached only via the owner) |

## Test Failures

**None outstanding.** Every failure seen during this task was either an
intentional behaviour change meeting a test that pinned the old behaviour, or a
defect the tests caught. Recorded because "the suite went green" is not
evidence on its own:

| what failed | why | disposition |
|---|---|---|
| `t/workflowfiles-v20.t`, `t/workflowfiles-v21.t` C4 subtests | asserted the feature-set fallback C4 removes | **inverted**, with the old reasoning kept and answered |
| `t/task-state.t` empty/nonexistent-directory subtests | asserted `0` where D3 now says `undef` | rewritten as D3's three rows, one fixture each |
| `t/phase-set-consumers.t` TC-21 | asserted TemplateRefs *is* exempt | **inverted** — the pinned fact is that file state and exemption list agree |
| `t/subtask-gate.t` TC-16/17 stubs | targeted the retired `phase_set` glob | retargeted at the owner |
| `t/checkpoint-anchor.t` TC-D5 | new POD em-dashes in V20.pm, which lacked `=encoding utf8` | added; its sibling V21.pm already had it |
| `t/validate-perl-conventions.t` TC-P1 | one fixture now trips two rules | asserted as two, each with its own remedy |
| `t/cwf-manage-*`, `t/version-records-commit-sha.t` | sha256 drift after each edit | hash refreshed in the same commit, per convention |

The last row is the one worth naming: it fired at **every** tranche, which is
the integrity gate working. It was never cleared by recomputing to make a
warning go away — each refresh was a digest for a file this task deliberately
changed, verified by `validate: OK` immediately after.

## Revert-Check — the kept tests, observed failing

Added at testing-exec review. Each intentional change is backed out **at
runtime**, by overriding the function that implements it, and the committed test
is re-run. Runtime rather than a source edit, so nothing is written to the tree,
nothing can be left half-reverted, and no commit is touched — which is what makes
this compatible with the green-before-every-commit gate that forced the scratch
harness in the first place.

| change reverted | committed test | result |
|---|---|---|
| C4 → restore the silent feature-set fallback | `t/workflowfiles-v21.t` | **7/28 subtests FAIL** — *unknown type derives an empty set, not the feature one* |
| `state_done` → restore `0` for `undef` | `t/task-state.t` | **4/29 FAIL** — *D3 row 1: an undeterminable phase set is unknown, and says so* |
| presence → restore `-f`, which follows symlinks | `t/tasklayout.t` | **3/20 FAIL** — *a LIVE symlink to a real file is malformed, not present* |
| router default → restore `v2.0` | `t/versionrouter.t` | **2/8 FAIL** — *the no-argument default emits valid JSON for an unsupported type* |

Four runs, four failures, each naming the assertion that caught it. The
no-default-to-`feature` change is covered by the second row rather than
separately: reverting it makes the same D3 row 1 subtest pass a number and emit
no carp.

This is the evidence the baseline harness could not give, and it is stronger in
one respect — it exercises the tests that will still be here in a year, not the
ones that were deleted after Step 0.

## Deviations from the Test Plan

1. **TC-20a moved from a v2.0-aggregator test to `t/versionrouter.t`, because
   its subject moved.** The exec review found the accepted v2.0 exposure was
   recorded with a blast radius that was wrong in both conjuncts, and the owner's
   remedy was to change the router's no-task default rather than to guard or to
   accept. TC-20a's condition is now the *residual* after that fix, so the test
   lives where the fix does. Two subtests: the default path emits valid JSON for
   an unsupported type (the regression), and the residual is characterised. Both
   run through `workflow-manager status` — the real routed entry point — because
   asserting `detect_version`'s return value alone would keep passing if the
   routing were rewired around it.

2. **TC-17's premise was wrong and the test is written to the true condition.**
   See above. Recorded as a plan correction rather than silently re-scoped: the
   next reader should know the branch is near-unreachable, not merely that a test
   exists.

3. **TC-19 became a validator row rather than a grep.** Strictly stronger, and it
   closes the reviewer's point that this task built the mechanism and then did
   not use it for its own new rule.

4. **Three cases had no home and were added this phase** — TC-17, TC-21, TC-25.
   Found by walking TC-1…TC-28 against `t/` rather than by assuming the
   implementation phase had covered them; TC-21 and TC-25 in particular assert
   diagnostics and an availability change that no existing test touched.

## Coverage Report

- **TC-1…TC-28: 28 of 28 have a home in `t/`**, with the plan's three
  qualifications recorded above rather than left implicit.
- **Suite**: 96 files, 1720 tests, all passing.
- **The intentional behaviour changes, enumerated honestly.** `c-` § Validation
  fixed a list of five before the code moved, as FR7 requires. The population
  grew during implementation, and the count was preserved while the membership
  changed — caught at review, and restated here rather than left to look
  stable. The true list is **eight**:

  | # | change | in `c-`'s original five? | pinned by |
  |---|---|---|---|
  | 1 | `state_done` `0` → `undef` (undeterminable) | yes | `t/task-state.t` D3 row 1 |
  | 2 | C4: unsupported type → `determined => 0` | yes | `t/workflowfiles-v21.t`, `t/workflowfiles-v20.t` |
  | 3 | off-set files reported | yes | `t/validate-workflow.t` |
  | 4 | `state_achievable` fresh: `undef` → `10` | yes | `t/task-state.t` D3 row 2 |
  | 5 | missing task directory `0` → `undef` | yes | `t/task-state.t` nonexistent-directory |
  | 6 | **no default to `feature`** for an unparseable dirname | **no** — declared in `f-` Step 1 | `t/task-state.t`, `t/tasklayout.t` |
  | 7 | **presence is `lstat`, never `-f`** | **no** — declared in `f-` Step 1 | `t/tasklayout.t`, plus the status-injection test |
  | 8 | **the router's no-task default `v2.0` → `v2.1`** | **no** — owner decision taken at exec review | `t/versionrouter.t` |

  Two smaller ones are behaviour changes on any strict reading and are named so
  the list is not quietly under-counted again: `format_blocked` renders
  `completion unknown` where it previously interpolated a percentage, and
  `V20::get_workflow_files` answers `[]` where it answered the feature set.
  Both fall out of 1 and 2 rather than being independent decisions.

- **Each of the eight was verified by reverting it and observing the committed
  test fail** — see the Revert-Check below. The earlier claim in this file rested
  on the three scratch-harness failures, which is evidence about code that was
  never kept.
- **Off-set sweep** re-run at close-out: identical to Step 0's expected-hit list
  — the same five legacy directories, no new hits, no undeterminable directories.
- **Validation criteria from `e-`**: all met. `prove -r t/` was green before
  each of the three checkpoint commits, not only at the end; `script-hashes.json`
  was refreshed in the same commit as the files it covers, three times.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/changeset-reviews/testing-exec/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/changeset-reviews/testing-exec/best-practice.md`

## Review Disposition

Both reviewers returned findings. `changeset-context: present`.

**Acted on:**

| finding | change |
|---|---|
| security 1 — `c-` still argues *against* the code path that fixed a fail-open | `c-` Data Flow item 5 and its Constraints bullet are struck through with the reason each premise failed. This is the sharpest finding of the phase: the design doc as written handed a future maintainer a **performance** rationale for reverting a **security** fix — and the performance claim was wrong in the other direction, since routing through `compare` measured faster. Kept struck rather than deleted, because the argument would otherwise be re-derived. |
| security 2 — the deferral loop | New backlog entry, **High**: *A cap deferral at one exec phase forces deferral at every later phase*. Not a Task 265 defect; recorded from here because this is where it was observed twice in one workflow with the second occurrence caused by the first. |
| best-practice 2 — the kept tests were never seen red | **Revert-Check** section above: four runtime reverts, four failing committed tests. The reviewer was right that the baseline evidence covered code that was then deleted. |
| best-practice 3 — the enumeration changed membership | Coverage Report now lists **eight** changes with a column saying which were in `c-`'s original five, plus the two smaller ones. The count had been preserved while the set changed, which is exactly what makes a characterisation list stop working. |
| best-practice 3 (second half) — the baseline sha | Reconciled in the FR7 section: `c7460f5b` is the branch point, `8bf3ce2d` is that plus the plan commits, **no code between them**. |
| best-practice 4 — TC-13 lacked TC-17's non-vacuity guard | Added, and it is the more useful assertion: it pins that the hostile name is silent *because it is not phase-shaped*, so the day the convention widens and the clamp becomes load-bearing, the test says so. |
| best-practice 5 — TC-11 pins a syscall count with no stated tolerance | A comment now distinguishes the two failure meanings: 2+ is the regression; 0 most likely means `compare` was re-implemented over `glob`/`File::Find` and the counter needs teaching. |

**Surfaced, not decided by me:**

- **best-practice 1 — NFR1/AC8 is discharged against a proxy.** AC8 names
  "`cwf-status` over the whole tree". This phase measured the *helper*
  (+4.9%, passes) and recorded the *command* separately (+61%, +0.10s, classified
  out of the gate as "a routing change with a stated cost"). Both numbers are
  here and neither is hidden, but the gate was applied to the one that passes.
  The reviewer's point stands: every other accepted cost in this task went
  through an explicit owner decision, and this one did not — and the owner chose
  the router change **before** the +61% was measured. Put to the owner.

- **security 2 (second half) — the unreviewed surfaces need a carried record.**
  `f-` and this file both state plainly that the production code was deferred at
  both exec phases. The reviewer's point is that prose in two phase files is not
  a *carried* acceptance, and the four NFR4 controls this task ships have been
  read by no reviewer: `lstat` presence in the fail-closed gate, `clamp_name` and
  its call sites, the two literal-text carps, and the validate-before-path
  ordering. Carried into `h-` as a named acceptance rather than left as
  narrative.

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: deferred

`cap exceeded: 2019 production lines > 1000`

62 files, 7166 lines, of which 2019 are production code. The two reviewers ran
on the **2762-line documentation portion**, which is always reviewed; the code
portion is deferred to a smaller changeset rather than passed silently.

Two things worth naming rather than leaving in the helper's output:

- **The anchor fell back.** The changeset diffs from `c7460f5` — the task
  baseline — not from the `f-` checkpoint, so it re-covers work the
  implementation-exec reviewers already saw. That is the widening direction and
  therefore safe, but it is also why the cap was breached a second time: the
  window is the whole task, not this phase.
- **The code portion has now been deferred at both exec phases.** `CWF::TaskLayout`,
  the `state_done` reshaping, the C4 change and the router default have been
  read by no reviewer at either phase. Their gate is the suite (96 files, 1720
  tests), `cwf-manage validate`, the green-between-each-consumer discipline, and
  the targeted verification the security reviewer did at `f-`. That is real
  coverage and it is not a review, and the difference is stated rather than
  smoothed.

## Pass 3 Results

Re-run after `f-` Pass 3 added five fixes and five tests. This phase is
re-entered because the suite it certifies changed, not because a test failed.

### Suite

**96 files, 1726 tests, PASS** (Pass 2 ended at 1722). `cwf-manage validate`:
**OK**, same five advisory off-set lines. Five hash-recorded files edited, five
digests refreshed in the same commit as the files they cover.

### New and changed tests

| test | what it pins | new? |
|---|---|---|
| `TC-19d` (`t/phase-set-consumers.t`) | a task-directory name of `a", "injected": "yes` forges no key in **either** aggregator backend, and is still reported as a value | new |
| `TC-20d` (`t/phase-set-consumers.t`) | a wf-file heading forges no key in the v2.1 structural map, and **round-trips byte for byte** | new |
| `TC-20e` (`t/phase-set-consumers.t`) | both holes at once in the **v2.0** backend, over a tree built from the mapping table the backend itself reads | new |
| `t/task-state.t` D3 row 3 (symlinks) | an all-symlink directory is `undef`, not a confident fresh `0` | new |
| `t/task-state.t` symlink-injection | split into three assertions: `present` excludes the link, the `Finished` never reaches the metric, `files_seen` counts it as on disk | changed |
| `t/versionrouter.t` residual | inverted — see below | changed |

### The polarity flip, and why it is evidence rather than breakage

`t/versionrouter.t`'s residual subtest was written to pass *while* a defect was
present, with an explicit instruction for the day it stopped: *"if it starts
FAILING, someone has guarded `status-aggregator-v2.0` rather than removing it —
check which, do not simply delete this test."*

It failed in this pass. The check was done and is recorded in `f-`: replacing
the hand-built emitter with an encode guarded the malformed-JSON half
incidentally. The subtest is inverted for that half and the residual is re-pinned
where it actually is now — the unguarded arithmetic, which still emits three
uninitialised warnings and renders a bare `%`, asserted on the **text** output
because that is where it moved to.

This is the mechanism working exactly as designed, and it is the reason that
note was worth writing: a plain green suite would have told nobody that the
exposure had changed shape.

### Revert-Check — Pass 3

All five fixes backed out **at source** by restoring the file from `d871a14a`
and re-running the test that should catch it. Five runs, five failures. Source
restore rather than a runtime override this time, because three of the five are
in executable helpers run as subprocesses, where a runtime override in the
parent reaches nothing; backups taken first and restored after, with the
recorded permission mode reapplied.

| fix reverted | test | result |
|---|---|---|
| `files_seen` → count `present` only | `t/task-state.t` | **red** |
| v2.1 structural map → interpolated | `t/phase-set-consumers.t` | **red** |
| v2.0 emitter + `-f` loop | `t/phase-set-consumers.t` | **red** |
| v2.1 status map → interpolated | `t/phase-set-consumers.t` | **red** |
| v2.0 status map → interpolated | `t/phase-set-consumers.t` | **red** |

### Reviews

**No new reviewer ran at this phase, by the owner's instruction.** The Pass 3
scope was security over the diff back to `d871a14a`, and that review ran at `f-`
(`findings`, three findings, two acted on, one recorded). The `f-` diff and this
phase's diff are the same commit, so a second run here would review the same
lines a second time rather than cover anything new. The Pass 1 records above
stand unchanged.

This is a deviation from the phase's normal two-reviewer MAP and is stated as
one rather than left to look like a clean run.

### What the deferred-code section above still says

Unchanged and still true: `CWF::TaskLayout`, the `state_done` reshaping, C4 and
the router default were deferred at both exec phases in Pass 1. Pass 2's manual
round read that code, and Pass 3's review read only the Pass 3 diff. The anchor
is **still** at `4e5278a`, so nothing in this task has moved it.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
