# Stop an empty phase set reading as terminal - Retrospective
**Task**: 264 (bugfix)

## Task Reference
- **Task ID**: internal-264
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/264-stop-an-empty-phase-set-reading-as-terminal
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-01
- **Review Anchor**: 2dc1ff4ed0236c35d8fecea4277c9aa191555b3d

## Executive Summary
- **Duration**: 1 day (estimated: 0.5–1 day, variance: 0% against the upper bound)
- **Scope**: Eight call sites were planned; twelve were converted. The count grew because
  the survey that produced "eight" counted call sites in the gate's own dependency chain
  and missed four in helpers that reach a version backend directly. No requirement was
  added or dropped.
- **Outcome**: The defect is fixed and the class it belongs to is closed. A phase set that
  cannot be determined is now a value (`{ determined => 0, files => undef }`) rather than
  an absence, `SubtaskGate` blocks on it instead of reading it as terminal, every consumer
  states its own disposition, and a `PerlConventions` rule makes obtaining the set without
  handling the case a validation failure rather than a silent omission. 25 non-workflow
  files changed (+1704/-185). `prove -r t/`: 95 files, 1685 tests, all pass.
  `cwf-manage validate`: OK.

## Variance Analysis
### Time and Effort
- **Estimated**: 0.5–1 day overall; the plan did not break the estimate down by phase.
- **Actual**: all nine commits fall on 2026-09-01, the task branching from Task 263's tip
  the previous evening. Planning through testing-plan: five commits. Implementation exec:
  one commit covering eight steps plus a five-reviewer MAP. Testing exec: one commit
  covering four new test cases plus a two-reviewer MAP.
- **Variance**: on the upper bound, and the distribution matched the estimate's own
  reasoning — "the change itself is small, but it alters a contract with eight call sites,
  one of which is a security-relevant gate." The hinge function is roughly fifteen lines.
  What consumed the day was the twelve conversions, the belt rule's exemption list, and
  two review rounds that each changed real things.

### Scope Changes
- **Additions**:
  - **Four further call sites** (twelve, not eight). `security-review-changeset` had five
    duplicated emptiness guards, collapsed to one file-local wrapper; two helpers reach a
    version backend directly and had never had a test at all.
  - **`t/phase-set-consumers.t`**, ~420 lines, not anticipated by `e-testing-plan.md` as a
    new file. Two of the consumers it covers were previously untested, so there was no
    existing file to extend.
  - **Two BACKLOG entries** recorded rather than absorbed: the malformed-subtask-type
    invisibility found while disproving FR9, and the `state_done` asymmetry three
    reviewers raised.
- **Removals**: none. One planned test (TC-18, the unstubbed C5 case) was **replaced**
  rather than dropped — it now asserts the real boundary. Nothing was deferred without
  being recorded.
- **Impact**: the additions cost hours, not days, and each removed a way the fix could
  have been incomplete. The scope grew in the direction the owner had already chosen when
  they rejected the one-site fix.

### Quality Metrics
- **Test Coverage**: C1–C5 all exercised at the hinge; all twelve consumers asserted.
  **Asserted by inspection, not measured** — `Devel::Cover` is not installed here, and the
  first justification given for skipping it (the core-only rule) was wrong and was
  corrected in `g-testing-exec.md` rather than left standing.
- **Defect Rate**: one defect fixed (the subject); one plan premise found false (FR9); one
  new defect found and recorded, not absorbed. Reviewers raised findings in both exec
  phases; every substantive testing-phase finding was against the new test file.
- **Performance**: not applicable — no performance requirement, and the hinge adds one
  hash construction per call on a path already doing a `readdir`.

## What Went Well
- **The hinge landed one layer below where any reviewer proposed it.** Putting
  `phase_set_from_dir` in `WorkflowFiles.pm` rather than at the `TaskState` seam satisfied
  the improvements, security and robustness lenses at once, and it is why the v2.0 backend
  could satisfy the same contract without ever producing the undeterminable value.
- **The contract was made hostile to misuse on purpose.** `files => undef` rather than
  `[]` means a consumer that ignores `determined` crashes loudly instead of iterating
  nothing — the exact failure mode this task exists to fix.
- **Reviewers changed the code in both phases, not just the record.** The gate was
  re-parsing a magic string for a fact the contract already carried; the validator was
  exempting itself over one pair of parentheses in a message string; two new diagnostics
  blamed the task directory when the fault is the type's template directory.
- **The security finding was real and its first fix was caught by a test.** `$Carp::Verbose`
  turns literal croak texts into argument-bearing stack dumps; clamping at the `carp` was
  still wrong because the contamination happens at the `croak` one frame down. TC-6b
  caught my own fix.
- **Running the case beat reading it, twice.** FR9's premise and the exemption list were
  both settled by execution after reasoning had produced the wrong answer in both
  directions.

## What Could Be Improved
- **FR9's false premise survived three plan phases and every reviewer.** The claim — that a
  `Bug_Fix`-typed child reaches the gate and dies — was argued from `parse_dirname`'s
  `(\w+)` against the producer's `[a-z]+`. Both patterns were read; the third one between
  them (`resolve_num` at `TaskPath.pm:148`) was not. Plan review reads what the plan cites.
- **The call-site survey undercounted by a third.** "Eight" came from following the gate's
  dependency chain; the four missed sites reach a version backend directly, which is
  exactly the shape the belt rule now guards. The rule that closes the gap for future
  consumers would have found the gap at planning time if it had been written first.
- **Coverage is claimed, not measured, in a phase whose subject is vacuous passes.** That
  is the weakest warrant in the record, and it is named as such rather than glossed.
- **TC-19/TC-20/TC-21 have no recorded red.** Phase ordering made writing them after the
  code unavoidable; recording a red did not. Paired negative controls substitute, and are
  weaker.
- **Test-file defects clustered.** Discarded `git init` status, `PERL5OPT` replaced rather
  than appended, `slurp` returning `''` on failure — all three make a fixture that is wrong
  in precisely the way the assertions cannot see.

## Key Learnings
### Technical Insights
- **An absence cannot carry a reason; a value can.** The whole defect is that "no blocking
  phases" and "no phase set" were the same observation. Every consumer that hand-rolled an
  emptiness guard had independently re-derived a distinction the producer never made.
- **`carp`/`croak` emit Carp's *rendering* of a message, not the message.** "We keep the
  texts literal" is a claim about the text and says nothing about `$Carp::Verbose`. Any
  invariant of the form "this diagnostic is safe verbatim" must be scoped around the frame
  that raises it, not the frame that reports it.
- **A load-time `INIT` shim reaches a seam a design deliberately closed.** D4 refused a
  settable `$TEMPLATES_DIR` on security grounds; `-M` plus `INIT` gets real coverage of the
  undeterminable branch without reopening it, because the helpers' own `use lib` unshifts
  ahead of `PERL5LIB` and shadowing would lose.
- **An exemption list is where a source-matching rule tells the truth.** Two of four
  planned exemptions were dead, and the one that looked load-bearing was self-inflicted by
  two characters in a message string.

### Process Learnings
- **A gap between two patterns is not automatically a live defect.** Establishing that A
  and B disagree does not establish that a value travels from A to B. Read the path.
- **Attempting a test is how "untested" and "untestable" separate.** TC-19 and TC-20 read
  as ordinary cases in the plan; only attempting them surfaced that the branch is
  unreachable through the supported interface.
- **A negative control is what separates a test from a green light** — and a control that
  asserts only an absence is not one. TC-16's control was satisfied by any early exit,
  including the exact one its positive case had already been corrected for.
- **Estimation was accurate because the estimate reasoned about the contract's reach**,
  not the diff's size. The 15-line hinge would have suggested an hour.

### Risk Mitigation Strategies
- The plan's three named vacuous-pass hazards (an inert stub, an unfailable permissions
  test, a validator rule matching nothing) each got a specific counter, and each counter
  earned its place. A **fourth** arrived from a direction the plan had not named — an
  unreachable branch — which is the argument for naming the *class* rather than
  enumerating instances.
- Recording findings to BACKLOG at the moment of discovery, rather than at phase end, is
  what kept two out-of-subject defects from being absorbed into a bugfix that did not own
  them.

## Recommendations
### Process Improvements
- **Plan review should execute the claim, not just read its citations.** Where a plan
  argues a defect is reachable, a five-line probe settles it. FR9 cost three phases of
  carried-forward error that one probe ended.
- **Write the omission guard before the survey, not after it.** The belt rule is a
  mechanical enumeration of exactly the call sites the manual survey was trying to produce.
- **When a phase's subject is "tests that pass without running", hold the phase's own test
  file to that standard first.** Both reviewers did precisely this, and it was the right
  place for every substantive finding.

### Tool and Technique Recommendations
- **Install `Devel::Cover` in the development environment.** It is a dev-time tool invoked
  as `cover -test`; the core-only rule governs what shipped code may `use` and does not
  reach it. This task could not measure the claim it made.
- **`POSIX::WIFEXITED`/`WEXITSTATUS` over `$? >> 8`** in every test helper that spawns —
  a bare shift reports a signal death as success.
- **Append to `PERL5OPT`, never assign it**, and put `-I` on `PERL5LIB` — `PERL5OPT` is
  whitespace-split, so a `TMPDIR` containing a space truncates the switch.

### Future Work
- **BACKLOG: malformed subtask type is invisible to the gate** (High, bugfix). A directory
  typed `Bug_Fix` is filtered by `resolve_num` above the gate, so it neither blocks nor is
  reported. This is FR9's real defect, one layer up from where the plan placed it.
- **BACKLOG: `state_done` asymmetry** (High, chore). It still answers a confident `0` for
  an undeterminable set, so `SubtaskGate` and the status aggregator each hand-roll a
  pre-check around it. Requirements pinned `state_done` at `0` for this task; it is the
  aggregation refactor's subject.
- Measure the coverage claim once `Devel::Cover` is available.

## Status
**Status**: Finished
**Next Action**: Task complete — awaiting owner's merge decision
**Blockers**: None identified
**Completion Date**: 2026-09-01
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md`, `b-requirements-plan.md`, `c-design-plan.md`,
  `d-implementation-plan.md`, `e-testing-plan.md` (plan reviews under `plan-reviews/`)
- Execution: `f-implementation-exec.md`, `g-testing-exec.md`
- Commits: `936d7622..2dc1ff4e` on `bugfix/264-stop-an-empty-phase-set-reading-as-terminal`
  (baseline `4cb9254c`, Task 263's tip); per-phase checkpoints preserved on
  `bugfix/264-stop-an-empty-phase-set-reading-as-terminal-checkpoints`
- Tests: `t/phase-set-consumers.t` (new); full suite 95 files / 1685 tests green
