# Route the tests' IO through CWF::IO - Plan
**Task**: 303.1.4 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.4-route-the-tests-io-through-cwfio
- **Baseline Commit**: ab493b080f87d193790947cfc9b5bd61075aebef
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Route the tests' IO through CWF::IO

**Why (intent):** 303.1 makes `CWF::IO` the one place where file and process text is
encoded and decoded, and 303.1.3 made `PerlConventions` enforce that. The enforcement
covers `.cwf/` only. The tests under `t/` still open files, spawn shells and encode text
themselves. A test that does its own encoding can mask the double-encoding bug class
303.1 fixes, and a rule that exempts a third of the repo's Perl is not a boundary.
303.1.3 deferred `t/` to this subtask: convert the tests, then add `t` to the walked
roots (the D11 coverage of 303.1's design, reordered; see 303.1.3
[b-requirements-plan.md](../303.1.3-chore-retire-the-perl5opt-rule-enforce-the-io-boundary/b-requirements-plan.md)
FR8).

**Explicit request:** "303.1.4, the `t/` changes", including "TC-16's
non-executable-installer case" (from 303.1.3's retrospective, Future Work), as a
`t/` test rather than the scratch probe 303.1.3 ran.

## Baseline (measured 2026-10-17 on `ab493b08`)
Walking `t/` with today's rules (scratch probe, `@IO_ROOTS` + `t`) reports 1048
violations in 169 files; `.cwf/` reports none:

| Rule | Violations |
|---|---|
| `io_boundary` | 720 |
| `init_script` | 169 (every test script) |
| `no_shell_spawn` | 158 |
| `unparsed` | 1 |

The heaviest files are `security-review-changeset.t` (106), `plan-round-resolve.t`
(32) and `cwf-claude-settings-merge.t` (29). `t/` also holds 40 fixture files, 7 under
`t/lib` and 2 under `t/data`; some fixtures are deliberate violations that seed
`validate-perl-conventions.t`. The suite has 3504 passing tests.

## Success Criteria
- [ ] `cwf-manage validate` walks `t/` and reports no violations, with every exemption
  named per site and justified.
- [ ] Every test that passed at baseline still passes, and no test file loses an
  assertion; the suite's test count is not lower than baseline.
- [ ] A test fails if a test script reads, writes or spawns outside `CWF::IO` (the guard
  reaches `t/`, shown by a seeded violation).
- [ ] A `t/` test shows that a non-executable installer gives a clear "could not be run"
  error rather than a silent pass (TC-16).
- [ ] `cwf-manage validate` stays within the time budget b- sets against today's median.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.4 h · c Design: n/a · d Implementation plan: 0.8 h
- e Testing plan: 0.3 h · f Implementation: 8 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.3 h · **Total**: 10.6 h
**Complexity**: Medium (mechanical but wide: ~1050 sites in 169 files)
**Dependencies**: 303.1.3's scanner and `CWF::IO` as merged at `ab493b08`

## Major Milestones
1. **Exemption policy settled**: which `t/` sites keep raw IO on purpose (fixtures,
   tests of `CWF::IO` itself, deliberate bad bytes), and how they are named.
2. **Tests converted**: every other site routes through `CWF::IO` (or a `t/lib` helper
   built on it); the suite stays green after each batch.
3. **Guard extended**: `t` is walked; validate is clean; TC-16 is a test.

## Risk Assessment
### High Priority Risks
- **A conversion hollows out a test**: a test that writes bad bytes, or spawns a shell
  on purpose, still passes after conversion but no longer tests what it did.
  - **Mitigation**: such sites are exempted, not converted; per-file test counts are
    compared before and after; f- reviewers are told what each exemption protects.
- **Scanner misreads on new syntax**: 303.1.3's reviews found a new misread every round.
  `t/` has more varied Perl (heredoc fixtures, `qx`, inline scripts) and 1 `unparsed`
  already.
  - **Mitigation**: `unparsed` fails closed; a scanner fix found here gets a seed in
    `validate-perl-conventions.t`.

### Medium Priority Risks
- **Review load**: test files are reviewed but discounted from the cap, so a 169-file
  changeset will not halt but will be a large read for each reviewer.
  - **Mitigation**: convert by pattern so the diff repeats; commit in batches.
- **Validate time**: 169 more files walked.
  - **Mitigation**: measure in g- against the baseline median; b- sets the budget.

## Dependencies
- `CWF::IO` (`read_text`, `write_text`, `capture_cmd`, `run_quiet`, `init_script`, …)
  and `CWFTest::Fixtures::run_cmd`, as they stand at `ab493b08`.
- 303.1 cannot close until this lands (its D11 coverage).

## Constraints
- Perl core modules and internal modules only (`docs/conventions/perl.md`).
- No test is disabled or weakened to pass the guard.
- `.cwf/` behaviour does not change except the walked roots and any scanner fix.

## Open Decisions
- Does `init_script` apply to test scripts, or is the rule scoped away from `t/`?
- Which `t/` paths are walked at all: `t/*.t` only, or also `t/lib`, `t/data`,
  `t/fixtures` and `t/test-output-format.pl`? Deliberately-bad fixtures cannot pass.
- How is a deliberate raw-IO site in a test exempted: the existing per-site table
  (`%IO_BYTES_EXEMPT`), a `t/`-specific table, or a different mechanism?
- Do test spawns route through `CWF::IO::capture_cmd`/`run_quiet` or through
  `CWFTest::Fixtures::run_cmd` (which itself must then pass the guard)?
- Is TC-16's test placed in an existing `cwf-manage` update test or a new file?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No: ~10.6 h.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one concern (test IO
  through `CWF::IO`) over three rules that share the sites.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [x] **Independence**: Can parts be worked on separately? Yes, per file; handled by
  batched commits, not subtasks.

One signal; no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 303.1.4
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five criteria met: `t/` is walked with no violations, the suite went from 3504 to
3524 tests, the seeded guard fails, TC-16 is a `t/` test, and validate is unchanged.
5.2 active hours against 10.6.

## Lessons Learned
The per-site estimate overstated f-: the cost was the helpers and the review rounds.
