# Stop an empty phase set reading as terminal - Testing Plan
**Task**: 264 (bugfix)

## Task Reference
- **Task ID**: internal-264
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/264-stop-an-empty-phase-set-reading-as-terminal
- **Template Version**: 2.1

## Goal
Define the test strategy for the `phase_set` contract. The governing risk is not that a test
fails — it is that a test **passes vacuously**. Three separate vacuous-pass hazards were
identified across plan review, and each has a named counter below.

## Test Strategy
### Test Levels
- **Unit** — `phase_set_from_dir` against a temporary templates tree. This is where the
  discrimination lives and where C1–C5 are directly reachable.
- **Integration** — `TaskState::phase_set` dispatch, and the C5 case running the real
  producer through the real seam into `_blocking_phases`.
- **Contract** — the shape properties: list/scalar identity, and `determined => 1` never
  carrying an empty `files`.
- **Regression** — the existing producer suite, unchanged, plus the eleven consumers'
  preserved dispositions.
- **Validator** — the belt rule's *rejection* path.

### The three vacuous-pass hazards, and the counter for each
1. **An inert stub.** `SubtaskGate.pm:8` aliases the imported symbol at compile time, so
   overriding `*CWF::TaskState::phase_set` does nothing. Counter: stub
   `*CWF::SubtaskGate::phase_set`, and give it a **call counter the test asserts non-zero**.
   Without that, an inert stub yields a real determined set, the gate passes, and the test
   reports green having never entered the branch.
2. **A permissions test that cannot fail.** C2 (unreadable directory) shares one `opendir`
   branch with C1, and a mode-0000 directory is still readable by `root`. Counter: an
   explicit **skip-with-reason** when the environment cannot produce the failure. A skip is
   an honest record; a silent pass is not.
3. **A validator rule that matches nothing.** A source-matching rule passes a clean tree
   whether or not it works. Counter: the **positive** case is planted, and the exemptions
   and the comment-only negative are asserted alongside it.

### Coverage targets
- **C1–C5: 100%.** Every condition in the space is exercised at the hinge.
- **All twelve consumers**: each disposition asserted, not inferred from the suite being
  green.
- **Regression**: `t/workflowfiles-v21.t`'s existing warning subtests pass **unchanged** in
  their warning assertions (their return-shape assertions are expected to change; FR7).

## Test Cases
### Functional — the contract (unit)
- **TC-1 (C1, missing directory)**
  - **Given**: a temp templates tree with no directory for the type
  - **When**: `phase_set_from_dir($tmp, 'feature')`
  - **Then**: `determined == 0`, `files` is `undef`, one `carp` emitted
- **TC-2 (C2, unreadable directory)**
  - **Given**: a temp type directory at mode 0000
  - **When**: same
  - **Then**: as TC-1 — **or** the test skips with a stated reason if the process can still
    read it (running as `root`). Never a silent pass.
- **TC-3 (C3, no phase entry)**
  - **Given**: a temp type directory holding only non-phase entries
  - **When**: same
  - **Then**: as TC-1
- **TC-4 (C4, unsupported but well-formed type)**
  - **Given**: the healthy tree and type `widget`
  - **When**: same
  - **Then**: `determined == 1`, `files` is the **feature** set, non-empty. Deliberate and
    fail-closed: the feature set is the largest, so an unrecognised type over-blocks.
- **TC-5 (C5, type rejected by the producer)**
  - **Given**: type `Bug-Fix` (fails `/\A[a-z]+\z/`)
  - **When**: same
  - **Then**: returns rather than dies; `determined == 0`; the caught error is carped
- **TC-6 (C5 diagnostic hygiene)**
  - **Given**: TC-5's call
  - **When**: the carp is captured
  - **Then**: it contains **neither the passed type nor the templates directory**, and the
    `[CWF]` prefix appears **once**. This is the assertion that keeps the "safe to emit
    verbatim" claim true after someone edits the producer.
- **TC-7 (C5 suppression)**
  - **Given**: repeated calls with the same bad type, then a different bad type
  - **When**: carps are counted
  - **Then**: one per distinct type — not one per call (floods model context), not one per
    process (one context-free line for N distinct failures)

### Functional — the shape (contract)
- **TC-8 (AC7, context identity)**
  - **Given**: any determined and any undeterminable call
  - **When**: called as `my $r = ...` and as `my ($r) = ...`
  - **Then**: identical results. This is the defect's own shape; it must not recur one layer
    up
- **TC-9 (the invariant)**
  - **Given**: every supported type on the real tree, and the C1–C3 temp cases
  - **When**: `determined == 1`
  - **Then**: `files` is a non-empty arrayref — no code path produces determined-but-empty
- **TC-10 (AC3, v2.0)**
  - **Given**: every supported type
  - **When**: `V20::phase_set($type)`
  - **Then**: always `determined == 1`. Asserted so a later edit introducing an empty return
    is caught rather than reaching consumers

### Functional — the defect (integration)
- **TC-11 (AC1, the gate blocks — stubbed)**
  - **Given**: a parent with a child, `*CWF::SubtaskGate::phase_set` stubbed to
    `determined => 0` with a call counter
  - **When**: the parent's closure gate is evaluated
  - **Then**: the parent is **blocked**; the counter is non-zero; the message names the child
    and says the phase set could not be determined
  - **Pre-fix observation**: dies dereferencing a hashref at `_blocking_phases:204`
- **TC-12 (AC1, the gate blocks — unstubbed, C5)**
  - **Given**: a child directory whose type fails `[a-z]+` (e.g. `12.1-Bug_Fix-thing`)
  - **When**: the parent's gate is evaluated through the **real** dispatch and **real**
    producer
  - **Then**: the parent is blocked. No stub, no seam, no fixture — this is what makes
    AC1's "exercised through the subtask gate" literally true
  - **Pre-fix observation**: dies from the producer's croak
- **TC-13 (the message)**
  - **Given**: TC-11's blocked parent
  - **When**: `format_blocked` renders
  - **Then**: **no percentage** (the denominator is unknown; `state_done` folds terminal
    states to 100 and would read confidently wrong), and the fact appears **once** — not
    `phase set undeterminable — (phase set): undeterminable`
- **TC-14 (regression, the legacy carve-out)**
  - **Given**: a bugfix/chore/hotfix child with no `b-requirements-plan.md`
  - **When**: the gate is evaluated
  - **Then**: unchanged from today — the Task 260 carve-out still applies

### Functional — the other eleven consumers
- **TC-15**: `security-review-changeset` ×5 still widen the changeset
- **TC-16**: `cwf-checkpoint-commit` still records no anchor and still emits its
  "could not determine the phase set" warning — **which has no test today**; this adds one
- **TC-17**: `_get_all_statuses` returns `()`, `state_done` yields 0
- **TC-18**: `state_achievable` returns **`undef`**, not 0 — so an unassessable task no
  longer ranks identically to a finished one
- **TC-19**: `status-aggregator-v2.1` reports unassessable; the percentage is not a confident
  `0%`; exit status as specified in `d-`
- **TC-20**: `context-inheritance-v2.1` reports "parent could not be read", not an empty map
- **TC-21**: `TemplateRefs` unchanged — its own fail-closed `die` still fires

### Functional — the belt rule (validator)
- **TC-22 (positive)**: a planted file under a scan root calling `get_workflow_files`
  produces a violation
- **TC-23 (exemptions)**: `TaskState.pm`, `Validate/TemplateRefs.pm`, `WorkflowFiles/V20.pm`
  and `WorkflowFiles/V21.pm` do **not** — the last two define and export it, and firing on
  them would put a standing false positive on an integrity gate
- **TC-24 (negative)**: a file whose only occurrence is in a comment or POD does **not**
  match. This is the assertion that proves the rule is call-shaped rather than a name grep

### Non-Functional
- **Security**: TC-6 (no filesystem-derived text in the diagnostic), TC-13 (nothing
  unclamped in the gate's model-visible message), TC-19/TC-20 (the two new consumer messages
  carry no path and no `$!`), TC-23 (no standing false positive on an integrity gate).
- **Reliability**: TC-5 and TC-12 — no uncaught exception on any of C1–C5 at any consumer.
- **Usability**: TC-13 and TC-16 — "cannot assess" reads differently from "assessed and
  failed".
- **Performance**: none. NFR1 is deliberately empty; no benchmark applies.

## Test Environment
### Setup
- `prove -r t/`, bare — `PERL5OPT=-CDSLA` is already in the settings env
- Temp trees via the existing `CWFTest::Fixtures` helpers, which are **unchanged** by this
  task (the backends keep their names, so the fixture keeps compiling)
- `umask 0077` is the developer default; TC-2 must not assume `0022`
- No database, no network, no external service

### Automation
- The whole suite is `prove -r t/`; there is no separate CI to integrate
- `cwf-manage validate` is the second gate, and TC-22–24 are what stop the belt rule from
  passing it vacuously

## Validation Criteria
- [ ] TC-1 … TC-24 pass
- [ ] TC-11 and TC-12 were observed **failing** before their production change landed, with
      the failure recorded — not asserted to have failed
- [ ] TC-2 either ran or skipped with a stated reason; it never silently passed
- [ ] `prove -r t/` green; the existing warning subtests pass unchanged
- [ ] `cwf-manage validate` clean against the real tree, with no standing belt-rule violation
- [ ] Every sha256 for an edited recorded file refreshed in the same commit as its edit

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [ ] **Complexity**: 3+ concerns? No — 24 cases over one contract.
- [ ] **Risk**: Needs isolation? No.
- [ ] **Independence**: Separable? No.

**Zero signals triggered.** No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 264
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned case executed. TC-18 was rewritten to assert the real boundary once FR9's
premise was disproved. Four cases (TC-16, TC-19, TC-20, TC-21) had no test file to live in
and produced `t/phase-set-consumers.t`, ~420 lines — this plan did not anticipate a new
file, because it did not know that two of the consumers had never been tested at all.

TC-19 and TC-20 were planned as ordinary cases and turned out to be unreachable through
the supported interface: D4 closed the seam that would reach them. A load-time `INIT` shim
carried on `PERL5LIB` gets the coverage without reopening the seam.

Coverage: C1–C5 all exercised at the hinge, all twelve consumers asserted — **by
inspection, not measured**. The first version of the coverage section declined
`Devel::Cover` on the core-only rule; that reasoning was wrong and best-practice review
said so. The rule governs what shipped code may `use`; `cover -test` adds no `use` line.

## Lessons Learned
**The plan named three vacuous-pass hazards and a fourth arrived anyway.** An inert stub,
an unfailable permissions test and a validator rule matching nothing each got a specific
counter, and each counter earned its place — but the fourth was an *unreachable branch*,
which no enumeration of instances would have caught. Naming the class ("an assertion that
cannot distinguish 'did the right thing' from 'never ran'") generalises where the list
does not.

**"No test exists" and "this cannot be tested" are indistinguishable from a test plan.**
Only attempting TC-19 and TC-20 surfaced the difference, and the attempt is what produced
the shim.

**A negative control that asserts only an absence is not a control.** TC-16's was satisfied
by any early exit, including the exact one its positive case had already been corrected
for. A control must assert what the run positively *did*, not merely what it did not say.
