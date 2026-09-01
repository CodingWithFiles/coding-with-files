# Stop an empty phase set reading as terminal - Design
**Task**: 264 (bugfix)

## Task Reference
- **Task ID**: internal-264
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/264-stop-an-empty-phase-set-reading-as-terminal
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for stopping an empty phase set reading as
terminal: one accessor that cannot hand a caller an ambiguous answer, eleven consumers
converted to it, and the old accessors deleted so no twelfth can reach the ambiguous one.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### D1 — The signal is the return value's shape, not a flag beside it (closes OD-1)
- **Decision**: the accessor returns **one hashref**:
  ```
  { determined => 1, files => [ 'a-task-plan.md', ... ] }   # usable
  { determined => 0, files => undef }                        # not usable
  ```
- **Rationale**: a hashref is a single scalar, so it is byte-identical in list and scalar
  context — `my $r = f(...)` and `my ($r) = f(...)` agree. That is AC7 satisfied by the
  shape rather than by discipline, and it matters here more than usual: the defect being
  fixed is precisely a list-returning helper whose failure was indistinguishable from a
  legitimate empty list. A companion predicate beside the existing list return was
  considered and rejected — it is the hand-rolled-guard shape this task exists to remove,
  and it leaves the ambiguous list reachable.
- **`files => undef`, not `[]`, on the undeterminable branch.** A caller that skips
  `determined` and derefs `files` gets an immediate, loud "Can't use an undefined value as
  an ARRAY reference" instead of silently resuming the original bug. This is deliberate and
  is the one place design accepts a fatal outcome: FR6 governs *correct* consumers on
  conditions C1–C4, and every converted consumer checks `determined` first. A crash in a
  consumer that ignored the contract is strictly better than a gate that opens, and it is
  the direction Task 263's lesson points — the blast radius there came from a throw on a
  *reachable data condition*, not from a programming error.
- **No reason field** (NFR2, closing OD-2). C1–C3 already `carp` distinctly at
  `WorkflowFiles.pm:217, :244, :250`; the operator has the cause on stderr. A taxonomy in
  the return value would be a second copy that eleven consumers must then ignore. C5 gets
  its own `carp` under D3, so the "cause is on stderr" premise holds for all five.
- **Bare `undef` was the cheaper option and still loses** (a-plan OD-1's first candidate).
  It satisfies AC7 identically — one scalar, same in both contexts — and gives the same loud
  deref failure. It is rejected because D2's belt rule needs a greppable token: `defined $set`
  is textually indistinguishable from the emptiness guard this task exists to abolish, so
  the check could not tell a converted consumer from an unconverted one. That argument is
  load-bearing for D2 and is recorded here rather than left implicit.
- **`determined => 1` never carries an empty `files`** (closes OD-5, which `b-` left open).
  This is the invariant that makes the fix load-bearing rather than the shape that carries
  it: a `determined => 1, files => []` would walk straight back into `_blocking_phases`
  returning no blocking phases — the original defect, reintroduced *through* the new
  contract. D2's structure enforces it rather than asserting it (see the `@names ?` hinge),
  and a test pins it. So the answer to "is a legitimately-empty phase set a real state?" is
  **no, by construction**: empty and undeterminable are the same value.

### D2 — A directory-taking hinge, one seam rename, and the old backends left alone
This decision was rewritten at plan review. The improvements reviewer argued for a thin
wrapper leaving the backends untouched; the security and robustness reviewers argued the
`determined` hinge must be reachable by a test and must sit below the three consumers that
call the backends directly. Those pull in opposite directions only if the hinge is placed in
a version backend. Placed one layer lower, all three are satisfied at once.

- **Decision — the hinge is `CWF::WorkflowFiles::phase_set_from_dir($templates_dir, $type)`**,
  a *directory-taking* function beside `template_phase_entries`, which it wraps. It owns the
  emptiness→undeterminable conversion, the D3 `eval`, and the D1 invariant:
  ```
  my @names = <eval-guarded template_phase_entries($templates_dir, $type)>;
  return @names ? { determined => 1, files => \@names }
                : { determined => 0, files => undef };
  ```
- **`V21::phase_set($type)`** is then the one-line binding `phase_set_from_dir($TEMPLATES_DIR, $type)`;
  **`V20::phase_set($type)`** is `{ determined => 1, files => get_workflow_files($type) }`.
- **`template_phase_entries`, `V21::get_workflow_files` and `V20::get_workflow_files` are NOT
  renamed and NOT reshaped.** The earlier draft renamed all three. The tree says that costs
  far more than the draft counted: those names appear at ~30 further sites across
  `t/workflowfiles-v21.t` (15), `t/workflowfiles-v20.t` (11), `t/subtask-gate.t:46`,
  `t/checkpoint-anchor.t:765`, `t/lib/CWFTest/Fixtures.pm:46` and
  `t/security-review-changeset.t`, none of which appeared in any constraint. Leaving them
  alone means the producer's existing tests keep their assertions (so FR7's conceded
  collateral disappears), the fixtures keep building task trees, and — the one that matters
  most — **`Validate::TemplateRefs:110-111` needs no edit at all.** Preserving the one
  consumer FR6 explicitly exempts by *not touching it* is stronger than preserving it by
  argument, and it drops the hash-recorded file count from eleven to nine.
- **`CWF::TaskState::expected_files` IS renamed to `phase_set`.** This is where the
  compile-time guard lives and where eight of the eleven consumers are: it is exported
  through `@EXPORT_OK`, so an unconverted importer fails at **compile time** ("not exported
  by"), not at run time and not silently.
- **Trade-off, stated**: the ambiguous list accessor survives on the two backends, so this
  gives up "there is no longer an ambiguous accessor to reach" for the three
  backend-direct consumers. They are covered by the belt below instead. That is a real
  weakening of the earlier draft's guarantee, accepted because the guarantee was partial
  anyway — the belt was always needed for the "converted but ignored the flag" case — and
  because the churn it was bought with is large and was undisclosed.
- **The rename audit follows `docs/conventions/design-alignment.md` §3**, not an ad-hoc
  sweep: `git ls-files | grep -v ^implementation-guide/ | xargs grep -l expected_files`,
  the hash refresh in the same commit, and an output-level check. Known non-code references
  the audit must catch: `.cwf/docs/abstractions/central-template-pool.md:74` and
  `.cwf/scripts/command-helpers/template-copier-v2.1:536`, both hash-recorded.
- **Belt — in `CWF::Validate::Consistency`, not `PerlConventions`.** `PerlConventions`
  declares its scope as the universal rules in `docs/conventions/perl.md` and
  `git-path-output.md`; a usage rule for one module's contract is a cross-file consistency
  check, which is what `Consistency.pm` exists for. Putting it in `PerlConventions` would
  make that module's stated scope false and leave a validator emitting a violation whose
  rule the repo does not document. The rule itself is also restated to the stronger form the
  improvements reviewer proposed: **a file outside `TaskState.pm` and `TemplateRefs.pm` that
  calls `get_workflow_files`** — a presence check on a fixed name, more reliable than
  "mentions `phase_set` and also mentions `determined`", which any mention anywhere in the
  file satisfies. It must match against stripped source (`PerlConventions::_check_file` shows
  both idioms at `:90` and `:98`), so a comment cannot satisfy it. The rule is documented in
  `central-template-pool.md`, which FR8 already opens.
- **Scan roots exclude `t/`** (`@SCAN_ROOTS` is `.cwf/scripts` and `.cwf/lib/CWF`). Stated
  rather than left to be discovered: the belt does not cover the test tree. It does not need
  to here, because the backends keep their old names and the fixtures keep compiling.

### D3 — One `eval`, at the hinge, for C5 (FR9)
- **Decision**: `phase_set_from_dir` wraps the `template_phase_entries` call in `eval`. A
  `croak` on a type failing `/\A[a-z]+\z/` becomes `{ determined => 0 }`, not a propagating
  exception.
- **Placement corrected at review.** The earlier draft put the `eval` in
  `TaskState::phase_set`, which covers only the eight consumers that go through the seam;
  `status-aggregator-v2.1`, `context-inheritance-v2.1` and `TemplateRefs` call the backends
  directly and sit *below* it. At the hinge it covers all eleven, and it is still exactly
  one `eval`.
- **The caught error is `carp`ed, not discarded.** Without this, C5 is the only condition
  with no cause on any channel — a gate that blocks silently, indistinguishable to an
  operator from the Task 260 legacy carve-out — and D1's "no reason field" rationale would
  no longer hold for it. Safe to emit verbatim: the croak texts at `WorkflowFiles.pm:198`
  and `:200` are fixed literals interpolating neither `$type` nor `$templates_dir`. **Do not
  "helpfully" append the offending type** — that reintroduces the unclamped-text problem the
  requirements phase closed. Same once-per-process keying as the existing warnings (FR7).
- **The catching form is specified, not left open**: `eval { ...; 1 } or do { my $err = $@; ... }`.
  Bare `eval {}; if ($@)` false-negatives on a falsy error and `$@` can be cleared by a
  destructor during unwind — i.e. it can read a failure as success, which is the exact class
  of bug this task exists to remove. The repo already records this form at
  `template-copier-v2.1:341` and `cwf-record-reviewers:48`.
- **Unrecognised exceptions**: the `eval` is scoped to the `template_phase_entries` call, but
  that call contains the directory walk, the sort and `duplicate_phase_letters`, so a genuine
  bug in the producer would be caught and rendered identical to the deliberate type
  rejection. The `carp` above is what keeps it visible; it names the caught text, so an
  unexpected exception reads as an unexpected exception rather than vanishing.
- **Not a widening of accepted input** (NFR4): the type is still rejected. Only the
  *disposition* changes, from "abort the caller" to "report undeterminable".

### D4 — Reaching the gate under test (closes the NFR3 and NFR5 walls)
- **The wall largely dissolves under D2.** Because the hinge takes a directory,
  C1/C2/C3 are reachable against a temporary templates tree exactly as
  `t/workflowfiles-v21.t` already reaches them — no production seam, no stub. This was the
  security reviewer's finding: under the earlier draft the hinge lived in `V21::phase_set`
  with its fixed `$TEMPLATES_DIR`, so the one line the fix consists of could never be
  executed under test.
- **C5 needs neither seam nor stub.** A malformed type is rejected at
  `WorkflowFiles.pm:200-201` *before* any path resolution, so a test calls the real
  `TaskState::phase_set($dir, 'Bug-Fix')` through the real dispatch and the real producer and
  feeds the real result to `_blocking_phases`. That makes AC1's "exercised through the
  subtask gate" literally true for at least one condition.
- **Option (a), a settable `$TEMPLATES_DIR`, remains refused.** `V21.pm:60-62` records its
  non-settability as deliberate and security-motivated, and a test-only override on a path
  that resolves templates is the kind that outlives its test.
- **For C1–C3 at the gate, a stub is still used — and it must target the *importing*
  package's glob.** `SubtaskGate.pm:8` imports `expected_files` (soon `phase_set`) at compile
  time, so `local *CWF::TaskState::phase_set = sub {...}` does **not** affect
  `_blocking_phases`; the test must override `*CWF::SubtaskGate::phase_set`. Get this wrong
  and the stub is inert, the real accessor returns a determined set, and the test passes
  having never entered the branch AC1 exists to prove. **The stub carries a call counter the
  test asserts non-zero**, so an inert stub fails rather than passes.
- **NFR5's C2 decision, made here rather than left to implementation**: a permissions test
  (mode-0000 directory) carrying an **explicit skip-with-reason** when the environment cannot
  produce the failure — which is the case for `root`, where a mode-0000 directory is still
  readable. Injection at the `opendir` would need a seam this design has just refused.
  Recorded because `b-` raised NFR3 and NFR5 by the same argument and the earlier draft
  decided only the first.

## System Design
### Component Overview
- **`CWF::WorkflowFiles::phase_set_from_dir($templates_dir, $type)`** — **new**, and the only
  place the discrimination happens. Directory-taking, so it is testable exactly as
  `template_phase_entries` is. Owns the D3 `eval`, the `carp`, and the D1 invariant.
- **`CWF::WorkflowFiles::V21::phase_set($type)`** — one line: binds `$TEMPLATES_DIR` to the
  above. `template_phase_entries`' existing `carp` behaviour and once-per-process keying are
  untouched (FR7).
- **`CWF::WorkflowFiles::V20::phase_set($type)`** — always `determined => 1`; the
  `|| $WORKFLOW_FILES{feature}` fallback means it cannot fail. Asserted by a test rather than
  left incidental (FR4/AC3).
- **`CWF::TaskState::phase_set($task_dir, $task_type)`** — the version seam, renamed from
  `expected_files`. Sniffs the format version exactly as today
  (`-f "$task_dir/f-implementation-exec.md"`) and dispatches. **It is not the only entry
  point**: three consumers legitimately call a backend directly (see below).
- **`CWF::SubtaskGate::_blocking_phases`** — gains the `determined` check as its first act.
- **`CWF::Validate::Consistency`** — gains the D2 belt rule.
- **Unchanged**: `template_phase_entries`, both `get_workflow_files`, `Validate::TemplateRefs`,
  `t/lib/CWFTest/Fixtures.pm`, and every existing producer test.

### Data Flow
1. Consumer → `TaskState::phase_set($dir, $type)`, **or** directly to `V21::phase_set($type)`
   for the two v2.1-only helpers
2. → `phase_set_from_dir($TEMPLATES_DIR, $type)` (v2.1) or the static map (v2.0)
3. One hashref returned; **every** consumer branches on `determined` before touching `files`

**Why the two helpers keep calling `V21` directly rather than being routed through the seam.**
`TaskState::phase_set` sniffs the version with `-f "$task_dir/f-implementation-exec.md"`, so a
v2.1 task directory that has not yet reached the f- phase resolves to the **v2.0** static set.
`status-aggregator-v2.1` and `context-inheritance-v2.1` are v2.1-only by name and by contract;
routing them through the seam would silently change which phase set they report for every
in-flight v2.1 task. That is a behaviour change disguised as a tidy-up, and it is refused.

## Interface Design
### The contract
```
phase_set(...) -> \%result          # one hashref, ALWAYS

  determined => 1  files => [ ordered a..j names, NEVER empty ]
                                     # includes the feature fallback set for an
                                     # unsupported but well-formed type (C4)
  determined => 0  files => undef    # C1 missing dir, C2 unreadable, C3 no phase
                                     # entry, C5 type rejected by the producer
```
Identical in list and scalar context. Never dies on C1–C5. Carries no reason — the cause is
on stderr via `carp`, for all five conditions.

**`determined => 1` with an empty `files` is not a representable state** (D1). The `@names ?`
hinge in `phase_set_from_dir` is what makes that structural rather than documented.

**The two branches are written once, here.** An earlier draft stated `{ determined => 0 }`
in one place and `files => undef` in another; behaviourally the same, but a contract stated
twice is a contract that will drift.

**Each `phase_set` carries a comment block at its definition** giving the two shapes, C1–C5,
and "never dies" — the house form (`WorkflowFiles.pm:190-193, :225-237`), not POD, which only
two files in `.cwf/scripts` use. The eleven call sites' maintainers are the recipients, and
the design doc is not on their path.

### Per-consumer disposition (FR3 — all eleven stated)
| Consumer | On `determined => 0` | Changed? |
|---|---|---|
| `SubtaskGate::_blocking_phases` | **block** — return one `[ '(phase set)', 'undeterminable' ]` pair | **yes — the defect** |
| `security-review-changeset` ×5 | return empty/undef; changeset widens | no |
| `cwf-checkpoint-commit:259` | no anchor, keep the existing warning | no |
| `TaskState::_get_all_statuses` | return `()`; `state_done` yields 0 | no |
| `status-aggregator-v2.1:94` | report the task as unassessable rather than skipping the `:119` loop in silence | **yes** |
| `context-inheritance-v2.1:183` | emit "parent could not be read", not an empty structural map | **yes** |
| `Validate::TemplateRefs:110-111` | **untouched** — keeps calling `get_workflow_files`, keeps its own fail-closed `die` | no (D2) |

The two "yes" rows other than the gate are the silent degraders the requirements phase found;
each is the same shape as the defect and each is named here rather than inherited (FR3, AC2).

`TemplateRefs` is the FR6 exception, and D2 discharges it by not touching the file at all.
The earlier draft would have routed it through the new contract and then relied on
`files => undef` to trigger its refusal — which would have produced `Can't use an undefined
value as an ARRAY reference` from inside a `for` loop, a message-free crash rather than the
deliberate, diagnosed refusal that is already there.

`t/lib/CWFTest/Fixtures.pm:46` is likewise untouched. Worth stating because under the earlier
draft it was a hazard rather than a non-event: it builds the task trees the gate tests run
against, so a fixture that tolerated `determined => 0` would produce an empty file set and
every dependent gate test would pass without a task tree — the design's own defect, one layer
out.

### The gate's refusal, and the two new consumer messages (FR2, AC8)
`_blocking_phases` returns the fixed literal pair above — no `$!`, no directory path, no
directory entry name — so `format_blocked`'s existing `_clamp_status` has nothing new to
defend against. The blocked-child record gains `determined => 0`, and `format_blocked`
renders `phase set undeterminable` **in place of** `$child->{percent}%`, because a
percentage over an unknown denominator is exactly the false confidence FR2 forbids (and
`state_done` folds terminal states to 100, so the number would read confidently wrong).

**The same constraint binds the two new consumer messages.** `status-aggregator-v2.1` and
`context-inheritance-v2.1` both write to stdout that is read into model context — producing
parent context for the LLM is the entire purpose of the latter. Their undeterminable messages
are fixed text plus identifiers already constrained by the
`/^([0-9.]+)-([a-z]+)-(.+)$/` basename match: **no `$!`, no template or task directory path,
no directory entry name.** Stated once here for all three sites rather than for the gate
alone, because the material an implementer would reach for when wording "parent could not be
read" is precisely the path that is in scope at that moment.

## Constraints
- Non-fatal on C1–C5 for every correct consumer; `TemplateRefs`' enforcement `die` is the
  named exception (FR6).
- Both format versions stay served; no task directory changes shape.
- Perl core only; `use utf8;` in every touched `.cwf` file.
- **Nine** hash-recorded files, not eleven: D2 leaves `Validate/TemplateRefs.pm` and
  `WorkflowFiles/V20.pm`'s existing accessor alone. The list is `WorkflowFiles.pm`,
  `WorkflowFiles/V21.pm`, `WorkflowFiles/V20.pm`, `TaskState.pm`, `SubtaskGate.pm`,
  `Validate/Consistency.pm`, `security-review-changeset`, `cwf-checkpoint-commit`,
  `status-aggregator-v2.1`, `context-inheritance-v2.1`, `template-copier-v2.1` (comment) and
  `.cwf/docs/abstractions/central-template-pool.md`. The sha256 refresh lands in the same
  commit as each edit, per `hash-updates.md`.
- **`central-template-pool.md` needs two edits, not one.** FR8/AC9 named only the "Where it
  leaks" entry at `:66-70`, whose rationale — "it must still return the full set, because an
  empty phase set reads as 'terminal' to `CWF::SubtaskGate`" — this change destroys. The
  bullet at `:74` also names `CWF::TaskState::expected_files` by its current name and goes
  stale from the D2 rename alone. Both, same commit. The file is also where D2's belt rule is
  documented, so all three land together.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No — one contract, eleven consumers of it.
- [ ] **Risk**: Needs isolation? No; the rename in D2 is what makes partial landing
      impossible, which is the opposite of isolating a part.
- [ ] **Independence**: Separable? No — D2 deliberately removes the ability to land the
      contract and its call sites separately.

**Zero signals triggered.** No decomposition.

## Validation
- [ ] D1's hashref is identical in list and scalar context (AC7)
- [ ] D1's invariant holds: no code path can return `determined => 1` with empty `files`
- [ ] The `expected_files` → `phase_set` rename audit is the `design-alignment.md` §3
      procedure, and catches `central-template-pool.md:74` and `template-copier-v2.1:536`
- [ ] D3's `eval` uses the `eval { ...; 1 } or do { my $err = $@; ... }` form, and `carp`s
      the caught error
- [ ] `phase_set_from_dir` is exercised directly against a temporary templates tree for
      C1, C2 and C3 — the hinge is executed, not inferred
- [ ] C5 is exercised end-to-end through the real dispatch into `_blocking_phases`, no stub
- [ ] The gate stub for C1–C3 overrides `*CWF::SubtaskGate::phase_set` (the importing
      package's glob) and carries a call counter the test asserts non-zero
- [ ] C2's permissions test carries an explicit skip-with-reason rather than passing
      vacuously as `root`
- [ ] All eleven dispositions above are implemented as stated (AC2)
- [ ] The belt rule lives in `Validate::Consistency`, matches stripped source, and its rule
      is documented in `central-template-pool.md`

## Plan Review — design

Plan revision reviewed: `734c810c8ec5a6d36d9044c22c5c1a947bddcf9e`
Run key: `734c810c8ec5`

**This review changed the design rather than annotating it.** Two reviewers pulled in
opposite directions — improvements wanted the backends left alone, security and robustness
wanted the hinge test-reachable and below the three backend-direct consumers. The
resolution (a directory-taking hinge in `CWF::WorkflowFiles`) is in neither report; it
satisfies all three and is recorded in D2.

### Security Review

**State**: findings

Summary: the empty-set-to-determined-0 conversion in V21::phase_set is untestable under D4 because $TEMPLATES_DIR is fixed, so the fix's fail-closed hinge gets no test; D3's eval discards $@ leaving C5 the only silent condition; and the FR4(c) model-context constraint is stated for the gate but not for the two new consumer messages that also reach model context

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/design/734c810c8ec5/security.md`

### Best-Practice Review

**State**: findings

Summary: D3's eval leaves C5 with no diagnostic on any channel and swallows producer bugs as if they were the intended croak; the catching form is unspecified though bare `if ($@)` false-negatives on falsy errors — the same read-failure-as-success class being fixed; D4's wiring gap is closable for C5 with no test seam at all

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/design/734c810c8ec5/best-practice.md`

### Improvements Review

**State**: findings

Summary: the discrimination can be added as a wrapper at the seam instead of reshaping both version backends, which would leave the producer, its tests, 30 test call sites and the deliberately fail-closed template validator untouched; the rename's cost across the test tree is not counted anywhere in the plan

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/design/734c810c8ec5/improvements.md`

### Robustness Review

**State**: findings

Summary: D3's single eval misses three of eleven consumers that call the version backends directly; test-support consumers (Fixtures.pm) are unenumerated and can make AC1 vacuous; D4's stub must target the importing package's glob; NFR5's C2 decision dropped without a reason; the contract omits the "determined => 1 implies non-empty files" invariant.

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/design/734c810c8ec5/robustness.md`

### Misalignment Review

**State**: findings

Summary: D2 places a CWF module-contract usage rule inside CWF::Validate::PerlConventions, whose documented scope is universal Perl conventions and whose rules all trace to a convention file, leaving the new rule undocumented and the module's stated scope false; and the rename's reference audit re-derives design-alignment.md §3 rather than invoking it, missing a fourth fully-qualified backend caller in the test fixtures, a second stale mention in the hash-recorded abstraction, and a comment in template-copier-v2.1

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/design/734c810c8ec5/misalignment.md`

Mechanical check: 0 findings.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 264
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The design was implemented as specified. `phase_set_from_dir` sits in
`CWF::WorkflowFiles` — one layer below where any reviewer had proposed it — and both
version backends plus the `TaskState` seam are thin wrappers over it, with the contract
stated once, in a comment block above the hinge, and pointed at from the three wrappers.
The v2.0 backend satisfies the contract without ever producing the undeterminable value,
and returns a copy of its table's arrayref rather than the arrayref itself.

D4 — refusing a settable `$TEMPLATES_DIR` on security grounds — held, and cost the testing
phase a load-time `INIT` shim to reach the undeterminable branch. That is the right trade
and the shim is documented as what it is.

The one design choice that proved most load-bearing was `files => undef` rather than `[]`:
a consumer that ignores `determined` crashes loudly instead of iterating nothing, which is
the failure mode the task exists to remove.

## Lessons Learned
**Placing the hinge one layer lower satisfied three lenses at once.** Improvements
(no duplication across backends), security (no new settable path), and robustness (the
v2.0 path cannot drift from the contract) all resolved at the same placement. Reviewers
had converged on the `TaskState` seam; going lower was cheaper than any of the proposals.

**A design decision that closes a seam pays for it in the testing phase, and should say
so.** D4's rationale was recorded; the fact that it makes an entire branch unreachable
through the supported interface was not, and only surfaced when the tests were attempted.
A design that deliberately removes a seam should name what will no longer be directly
testable through it.
