# Own the phase-set/task-directory contract - Testing Plan
**Task**: 265 (feature)

## Task Reference
- **Task ID**: internal-265
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/265-own-the-phase-set-task-directory-contract
- **Template Version**: 2.1
- **Review Anchor**: 4e5278ad805b85f65f2b7be654fba365b04bdfd5

## Goal
Define the test strategy for the phase-set/task-directory owner, the stem iterator, the
undeterminable completion answer and the off-set report — and, in particular, the tests
that must be **red before** the change, since three of the five behaviour changes are
otherwise indistinguishable from doing nothing.

## Test Strategy

### Test Levels
- **Unit**: `CWF::TaskLayout`, `phase_stem_of`, `phase_names_union` and the reshaped
  `CWF::TaskState` metrics, against temporary task trees. NFR3 requires every new surface
  be testable without a git repository or a real task tree — the suite's existing
  fixture-builder idiom.
- **Consumer/integration**: each migrated consumer keeps its own disposition. These are
  the tests that catch a consolidation quietly changing a caller's behaviour, which is
  the main hazard of tranche 1.
- **Whole-tree**: the off-set sweep and the pre-migration type scan, run over the real
  `implementation-guide/` — the only level at which "raises no false alarm" means
  anything.
- **Gate**: `prove -r t/` and `cwf-manage validate` before **each** of the three
  checkpoint commits, not only at the end.

### Three test classes this task lives or dies by

1. **Characterisation, written before tranche 2.** Lands in the two suites that already
   do this job — `t/task-state.t:103-190` and `t/phase-set-consumers.t` — extended only
   for the rows they do not cover. Pass before and after, **except** the five enumerated
   intentional changes.
2. **Red-at-baseline.** For each of the three behaviour changes that a green-at-both-ends
   test cannot distinguish from a no-op: C4's answer, the undeterminable completion
   answer, the off-set report. Authored against a scratch harness at Step 0, added to
   `t/` in the tranche that makes them pass, with the baseline failure recorded in
   `g-testing-exec.md`. **They are not committed red** — every commit must pass the suite.
3. **Regression tests for the rows that must NOT move.** D3 row 2 in particular: a fresh
   task still answers `0`/`10`. This is the commonest state in the tree and the one a
   fast implementation flips to `undef` by guarding on `@statuses` alone.

### Coverage Targets
No percentage target: this repo has no coverage tooling, and a number here would be a
figure nobody computes. The targets are enumerated instead:
- **Every row of D3's condition table** has a test, including the fourth zero-return at
  `.cwf/lib/CWF/TaskState.pm:116`.
- **Every row of `c-`'s condition space for `resolve`/`compare`** (C1–C5, the two new
  `compare` conditions, and the four entry classifications) has a test.
- **Every consumer** named in `d-`'s Files to Modify has at least one test asserting its
  *disposition* is unchanged where the plan says it is unchanged.
- **Every one of the five intentional behaviour changes** has a test that would fail if
  the change were reverted.

## Test Cases

### Functional — the owner and the iterator (tranche 1)
- **TC-1 — `resolve` on a well-formed v2.1 directory**
  - **Given**: a temp task dir `265-feature-x` holding `f-implementation-exec.md`
  - **When**: `resolve($dir)` and `resolve($dir, 'feature')`
  - **Then**: both return `determined => 1` with the ordered a–j feature set, `type` and
    `version` populated; the caller-supplied type is **not** re-sniffed.
- **TC-2 — `resolve` on an unparseable directory name, no type given**
  - **Given**: a temp dir named `not-a-task`
  - **Then**: `determined => 0`, `files => undef`; carp once; **never** the feature set.
- **TC-3 — the answer is context-identical**
  - **Given**: any `resolve` result
  - **When**: called in list context
  - **Then**: one hashref, never an empty list. This is the defect's own shape and the
    single most important assertion in the suite.
- **TC-4 — stem lookup serves the real call sites**
  - **Given**: a resolved feature layout
  - **When**: `index_of($layout, 'implementation-exec')`
  - **Then**: the f-index — keyed on the **stem**, which is what
    `security-review-changeset`'s three sites hold.
- **TC-5 — `next_phase`'s four answers are distinguishable**
  - **Given**: a resolved layout, and an undeterminable one
  - **When**: asked for the phase after `retrospective`, after `task-plan`, after a stem
    not in the set, and over the undeterminable layout
  - **Then**: `{last=>1}`, `{name,letter,stem}`, `{unknown=>1}`, `{undeterminable=>1}` —
    four distinct answers, **no bare `undef` from any function in the module**.
- **TC-6 — `phase_stem_of` and `PlanningGuard`'s leniency**
  - **Given**: `f-implementation-exec.md`, and a token with no `[a-j]-` prefix
  - **Then**: the stem, and `undef`; and `PlanningGuard::_strip_phase`'s replacement
    returns the token **unchanged** via `// $step`, because `_phase_token`/`is_exec_phase`
    depend on that total, lenient contract.

### Functional — `compare` and the classifier
- **TC-7 — presence is `lstat`, never `-f`** *(security, blocking)*
  - **Given**: a task dir where an expected phase name is (a) a symlink to a regular file
    **outside** the task directory, (b) a dangling symlink, (c) a directory
  - **Then**: all three are *expected-malformed*, **never present**; the symlink is not
    followed. Without this the subtask gate fails **open** — a symlinked `f-` file would
    satisfy a blocking-phase check.
- **TC-8 — `missing` carries its reason**
  - **Given**: one absent expected file and one malformed one
  - **Then**: both block, and the rendered operator message distinguishes them. A tool
    that says "missing" about a file the operator can see in `ls` is a tool they stop
    believing.
- **TC-9 — silent by default**
  - **Given**: a task dir holding `plan-reviews/`, `evidence/`, `verdict-census.tsv`,
    `recommendations.md`
  - **Then**: nothing is reported. Not one of them is a phase name; the classifier's
    default is the codebase's existing one.
- **TC-10 — off-set is reported, not blocked**
  - **Given**: a chore task dir holding a `c-design-plan.md`
  - **Then**: reported as off-set; **no** disposition anywhere becomes blocking.
- **TC-11 — one directory listing per call** *(NFR1 structural)*
  - **Given**: a counted `opendir`/`readdir` wrapper
  - **Then**: exactly one listing per `compare`. Timing will never catch a second one.
- **TC-12 — the two new carps take literal text** *(security)*
  - **Given**: a missing task directory, and an unreadable one, with a hostile name
  - **Then**: the message interpolates neither the directory name nor `$!`; both are the
    dedup key and the return value only.
- **TC-13 — the clamp** *(security)*
  - **Given**: an off-set entry whose name carries a newline or control byte
  - **Then**: the report emits **count and class only**; the name is never echoed into
    operator- or agent-read output.

### Functional — the completion answer (tranche 2)
- **TC-14 — D3 row 1**: undeterminable set → `state_done` `undef`, `state_achievable`
  `undef`, diagnostic once, keyed by type.
- **TC-15 — D3 row 2, THE REGRESSION TEST**: set determined, no expected file on disk →
  `state_done` **`0`**, `state_achievable` **`10`**. Must not move. Distinguished from
  row 3 by `files_seen`, not by `@statuses` being empty.
- **TC-16 — D3 row 3**: expected files present, every status unparseable → both `undef`.
  Reachable today only via a fixture; this is the row the current code cannot express.
- **TC-17 — the fourth zero-return**: statuses parse but none is in
  `workflow.status-values` → `undef`, folding into row 3.
- **TC-18 — `state_achievable` guards before its arithmetic**: with `state_done` `undef`,
  it returns `undef` — **not** `10` by falling through `$completion == 0`. The design's
  own table is unreachable without this.
- **TC-19 — scalar context is the contract**: a grep-shaped check that **every**
  `state_done`/`state_achievable` call site is in scalar context — the deliberately
  unguarded v2.0 one included, since the prohibition is about context, not about
  guarding — plus a test asserting the list-context prohibition is stated in
  `TaskState`'s contract block. `(undef)` is *true* in list context, which is the whole
  hazard.
- **TC-20 — `status-aggregator-v2.1`'s JSON parses** with an undeterminable task in the
  tree — asserted with a parser, not by eye.
- **TC-20a — the v2.0 exposure is pinned, not fixed** *(owner decision)*. v2.0 is
  deprecated and deliberately unguarded, so this test **characterises** the accepted
  defect rather than asserting correctness: `status-aggregator-v2.0` produces malformed
  JSON at `:368` when `state_done` answers `undef`. Written so that the exposure is a
  recorded, visible fact with a name — and so that whoever removes v2.0 has the case that
  proves the removal fixed something.

  **Polarity, corrected at exec review — the first draft of this sentence had it
  backwards.** The test asserts the *malformed* output, so it **passes today, while the
  defect is present**. Guarding v2.0 makes it **FAIL**. So: *if this test ever starts
  failing, check whether someone quietly guarded v2.0 rather than removing it.* The
  original wording ("if a future change makes this test pass…") told a maintainer to wait
  for a signal that had already fired and would never arrive. This is the only durable
  record of an accepted defect, so the instruction attached to it is load-bearing.

  **Trigger condition, corrected at exec review, then narrowed by the fix.** The first
  draft said "given a v2.0-format task directory with an undeterminable phase set". Both
  conjuncts were wrong: a no-argument `/cwf-status` routed to the v2.0 aggregator
  regardless of format, and `state_done` has three `undef` returns of which only one needs
  an undeterminable set. The owner's remedy — changing the router's no-task default to
  v2.1 — closed the default path, so the trigger is now an **explicitly named**
  v2.0-format task with an unsupported type, which makes the original wording true.

  **Where it landed**: `t/versionrouter.t` rather than a v2.0-aggregator test, because the
  subject turned out to be the routing. Two subtests — the default path emits valid JSON
  for an unsupported type (the regression), and the residual is characterised. Both go
  through `workflow-manager status`, the real routed entry point, since asserting
  `detect_version`'s return value alone would keep passing if the routing were rewired
  around it.

  Mark it clearly as characterising a known defect. **Prior art for recorded, deliberate
  divergence** in this repo is the hard-coded list with a per-entry reason comment
  (`@GRANDFATHERED`, `%PHASE_SET_EXEMPT`, `%PHASE_SET_OWNER` in `PerlConventions.pm`),
  whose virtue is that adding one is a source edit visible in review. A characterisation
  test is used here instead because the divergence is a *behaviour* rather than a file
  exemption, and a list cannot assert what the behaviour actually is; the test names that
  choice so it does not read as a second unexplained pattern.
- **TC-21 — the surviving diagnostic**: deleting v2.1's `list_v21` pre-check must not
  delete its type-keyed warning; the warning still fires, still names the **type** and not
  the task directory, and still fires **once** for N tasks of that type.

### Functional — C4 and the belt rules (tranche 3)
- **TC-22 — C4 in both backends**: an unsupported-but-well-formed type answers
  `determined => 0` under **v2.1 and v2.0**. Divergence here would contradict NFR5.
- **TC-23 — the C4 carp keys on the original type**: two different unsupported types both
  produce a diagnostic. Keying after the `feature` rewrite silences the second.
- **TC-24 — the C4 remedy string names something that works**: assert the text does not
  tell the operator to edit `cwf-project.json`'s `supported-task-types` —
  `@SUPPORTED_TYPES` is a hardcoded literal at `.cwf/lib/CWF/WorkflowFiles.pm:71` and that
  advice is inert.
- **TC-25 — the subtask gate's availability change is deliberate**: a child with an
  unsupported type blocks the parent, and the message says *phase set undeterminable*.
  Fail-closed, and it must be a stated outcome rather than a surprise.
- **TC-26 — each `PerlConventions` row fires**: against a **temporary** scan root
  (`validate($root)` takes the root as an argument), never a defective file in the live
  tree — which would leave `cwf-manage validate` permanently red.
- **TC-27 — the sniff row is anchor-agnostic**: a `\A`-anchored copy of the type sniff is
  caught, not only the `^` form the three existing copies use.
- **TC-28 — the retired exemption**: `%PHASE_SET_EXEMPT` no longer lists
  `TemplateRefs.pm`, and `cwf-manage validate` is clean — an exemption protecting nothing
  is a claim about the code that has quietly stopped being true.

### Non-Functional
- **Performance (NFR1)**: whole-tree `cwf-status`, warm cache, **N=11 runs, median**, at
  `c7460f5b` and again after. >10% median increase is investigated, not waved through. A
  single wall-clock pair cannot settle this over a 265-directory sweep — page-cache state
  moves it more than the change does. The structural half is TC-11.
- **Security (NFR4)**: TC-7, TC-12, TC-13. Plus: the type is validated `/\A[a-z]+\z/`
  before it becomes a path component, and `pool` remains unreachable as a type.
- **Usability (NFR2)**: TC-8, TC-21, TC-23, TC-24 — every one is a diagnostic-quality
  test, which is the only kind this NFR admits.
- **Reliability (NFR5)**: TC-2, TC-3, TC-22 — the condition space stays closed, every
  answer is one of the two shapes, and nothing new throws.

## Test Environment

### Setup Requirements
- Temporary task trees built by the suite's existing fixture idiom — no git repository and
  no real task tree for any unit-level case (NFR3).
- `t/phase-set-consumers.t`'s **load-time shim** is the established pattern for exercising
  a branch unreachable in the live tree; TC-16 and TC-17 need it.
- `cwf-manage validate` uses `find_git_root()` internally and **cannot be pointed at a
  temp directory** — any end-to-end validate case writes to the real repo config and
  restores after.
- TC-7 needs a symlink target **outside** the task directory; the scratch dir is the
  place for it, not a second temp tree inside `implementation-guide/`.

### Automation
- `prove -r t/` bare — `PERL5OPT=-CDSLA` is already in the environment; an inline
  assignment triggers a blocking permission check.
- No CI: the gate is the pre-commit run before each of the three checkpoint commits.
- Core Perl modules only, in tests as in production.

## Validation Criteria
- [ ] `prove -r t/` green before **each** of the three checkpoint commits, not only at the
      end — a tranche that commits red has broken the gate whatever the end state.
- [ ] `cwf-manage validate` clean at each commit, with `script-hashes.json` refreshed **in
      the same commit** as the file it covers.
- [ ] Every one of TC-1…TC-28 has a home in `t/`, or a recorded reason it does not.
- [ ] The three red-at-baseline tests were **observed failing** at `c7460f5b`, with the
      output recorded in `g-testing-exec.md`. A change with only green-at-both-ends tests
      has not demonstrated it changed anything.
- [ ] The five intentional behaviour changes each have a test that fails if reverted; the
      characterisation set passes otherwise.
- [ ] Whole-tree off-set sweep matches Step 0's expected-hit list exactly.
- [ ] `cwf-status` median recorded before and after; any >10% increase investigated.
- [ ] Derivation counts recorded before and after, and the after is lower (NFR3 —
      adding an owner without deleting the copies is failure, not partial success).

## Decomposition Check
- [ ] **Time**: the test work tracks the three tranches; no separate signal.
- [ ] **People**: No.
- [x] **Complexity**: 29 cases across three tranches — but they decompose along the same
      seam as the implementation, so this adds no new signal.
- [ ] **Risk**: the risky cases (TC-7, TC-15, TC-20a) are named and isolated.
- [ ] **Independence**: follows the tranches.

**OWNER DECISION: no decomposition — all in 265**, three commits along the tranche seam.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 265
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
