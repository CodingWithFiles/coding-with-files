# Settle phase vs workflow step terminology - Testing Execution
**Task**: 306 (chore)

## Task Reference
- **Tracker ID**: internal-306
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/306-settle-phase-vs-workflow-step-terminology
- **Template Version**: 2.2
- **Review Anchor**: 39850beed21f0c15750954d7f401aa13881c994a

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

### Functional Tests
TC-1 – TC-12 are automated; `prove -rQ -j16 t/` passes at the final tree (175 files).

| Test ID | Where | Status |
|---|---|---|
| TC-1 derived stems, fail closed | `t/phase-stems.t` TC-1 | PASS |
| TC-2 pure pairing | `t/phase-stems.t` TC-2 | PASS |
| TC-3 `resolve_phase_selector` | `t/phase-stems.t` | PASS |
| TC-4 `resolve_renamed_flag` | `t/phase-stems.t` | PASS |
| TC-5 `security-review-changeset` | `t/phase-stems.t`, `t/security-review-changeset.t` | PASS |
| TC-6 resolvers | `t/phase-stems.t`, resolver tests | PASS |
| TC-7 classify | `t/phase-stems.t` TC-7 | PASS |
| TC-8 control | `t/phase-stems.t`, `t/workflow-manager-control.t`, `t/phase-set-consumers.t` | PASS |
| TC-9 `phase_config` | `t/round-limit.t` TC-9 | PASS |
| TC-10 output fields, hook | `t/taskcontextinference.t`, `t/planning-guard.t` | PASS |
| TC-11 links, validate | `t/validate-compat-links.t`, `t/install-bash-reinstall.t` TC-11 | PASS |
| TC-12 headings | `t/task-type-inference-rubric.t` | PASS |
| TC-13 repository checks | below | PASS after a fix and an owner-decided exception |

### TC-13 repository checks
Run over `git ls-files` outside `implementation-guide/`.

**FR11 census** (prose `wf[ -]steps?`, `workflow[ -]steps?`, `step[ -]files?`
word-bounded; identifiers `wf_step`, `workflow_step`, `wfstep`, `workflowstep`,
`current-step`, `wf-step` as substrings): 23 files.
- History files: `CHANGELOG.md` (90), `BACKLOG.md` (56, including the FR12 entry).
- FR10 convention text: `docs/conventions/design-alignment.md` (6, the §4 table).
- Glossary deprecated-synonym lines: `.cwf/docs/glossary.md` (4).
- Alias handling: `security-review-changeset`, `workflow-manager.d/control`,
  `task-context-inference`, `CWF/TaskContextInference.pm`, `CWF/Versioning.pm`,
  `CWF/Validate/Config.pm`, `CWF/Validate/Templates.pm` (the link check),
  `CWF/TaskState.pm` (POD naming the old key), and the docs that state the old
  names: `.cwf/docs/context/state-tracking.md` (the dual output fields and their
  examples), `.cwf/docs/workflow/versioning-standard.md`, `CWF-PROJECT-SPEC.md`.
- Alias tests: `t/round-limit.t`, `t/install-bash-reinstall.t`, `t/phase-stems.t`,
  `t/taskcontextinference.t`, `t/validate-compat-links.t`.
- Unclassified, fixed: four test descriptions still said "workflow step" or "step
  file" (`t/run-marker-contract.t` ×2, `t/review-report-preserve.t`,
  `t/task-state.t`); now "phase" / "phase file".

**FR4 caller grep**: the old `--phase` of the resolvers, classify and preserve
appears only in the design-alignment table. The other `--phase=<letter>` uses
(`workflow-manager gate`, `cwf-record-finding-resolution`) are other helpers'
flags, outside FR4's closed table. `--wf-step`, `--current-step` and
`wf_step_config` are covered by the census above.

**FR13 grep** (stem and group lists in `.cwf/lib`, `.cwf/scripts`):
- `CWF::WorkflowFiles` round table: the shared definition.
- `%RUN_MARKER` in `CWF/Common.pm`: the review-token vocabulary, the d- D2 exception.
- `%EXEC_PHASES` in `CWF/PlanningGuard.pm`: a one-stem policy, not a list.
- `%KNOWN_PHASES` in `CWF/PlanningGuard.pm`: a hand copy of the ten stems that
  keeps the write-guard's deny token a fixed set. Found unclassified; classified as
  a second exception by owner decision, after review (below). The derived set comes
  from template directories validate does not hash, and the token reaches the
  agent, so the words stay in the hash-checked module. It is now `our`, commented
  as a deliberate copy, and `t/planning-guard.t` TC-5 fails if it differs from
  `known_phase_stems`. FR13's AC holds with two named exceptions.

**FR1**: `## phase group` exists; the value domains are listed under
`## phase stem`; `## review token` added. **FR2/TC-12**: `## Phase Semantics`,
`## Always-Required Phases`, `## Ten Phases (v2.1)` exist. **FR9**: both old paths
are relative links to `phases` / `phases.md`. **FR10**: design-alignment §4 lists
every FR4 row. **FR12**: backlog entry `eDIblssUkJndpF7fG0MNFA` lists each row and
says the links stay.

### Non-Functional Tests
- Security (NFR4): the traversal and no-echo cases pass (TC-3, TC-5–TC-8, preserve's
  old `--phase`); TC-11's tamper cases fail validate; `cwf-manage validate` OK with
  every edited hashed file refreshed.
- Usability (NFR2): each warning is one stderr line naming the new flag; old-name
  runs exit as the new name does.
- Reliability (NFR5): old and new names compared on rc, stdout and stderr less the
  warning line.
- Performance (NFR1): none.

### Review of the g- delta (owner-requested, over-cap route)
g-'s changeset halted over the cap: the f- checkpoint copied f-'s Review Anchor
into g-, so the f- waiver did not narrow g-'s window (backlog entry "Over-cap
waiver does not advance the next phase inherited review anchor"). By owner
decision, g-'s two lenses reviewed only the changes since the f- checkpoint
(`changeset-reviews/testing-exec/delta-review-over-cap/`), then the owner waives.

The delta then derived `%KNOWN_PHASES` from `known_phase_stems`.
- security, findings (2, low): the deny token would name stems read from unhashed
  template directories; the template reads could print install paths outside the
  hook's warning suppression. Neither turns a deny into an allow. Resolved by owner
  decision: the derivation reverted to the hard-coded list plus a drift test,
  removing both.
- best-practice, findings (1, advisory): the module header called `decide` pure.
  Moot after the revert; the test-precision note is met by the `is_deeply` drift
  test.

## Test Failures
None in the suite. TC-13 found two unclassified sets: the test wording, fixed, and
`%KNOWN_PHASES`, now a recorded exception pinned by a drift test.

## Coverage Report
Every TC in e- maps to at least one assertion; no test disabled or skipped.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All tests pass; TC-13 classified with no unclassified hit remaining.

## Lessons Learned
A list that reaches the agent stays hard-coded in a hashed file, pinned by a drift test; see j-retrospective.md.

## Review: Owner Choice (Waived)

**State**: waived

Window re-spans f- (waived) via the inherited anchor; g- delta reviewed by both lenses, findings resolved by reverting to the hard-coded list plus a drift test (7 lines, unreviewed)

```text
window 39850beed21f0c15750954d7f401aa13881c994a phase g production 2810 cap 2000 files 153 end 0d4706735483fdd9614f87718d14a8b764bd43ed kind waived reason record-absent
digest 22e7387f45f4
```
