# Retire the PERL5OPT rule, enforce the IO boundary - Plan
**Task**: 303.1.3 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.3-retire-the-perl5opt-rule-enforce-the-io-boundary
- **Baseline Commit**: 3f12b9972be2c83ec584a2965496a3f841355a17
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Retire the PERL5OPT rule, enforce the IO boundary.

**Why (intent):** 303.1.2 moved every read, write and spawn onto `CWF::IO`, so encoding
is decided once. Two things still undercut that: the old rule (`PERL5OPT=-CDSLA`) is
still documented, installed and checked, telling users and maintainers to rely on what
no longer matters; and nothing stops a new site bypassing `CWF::IO` or reopening a shell
path. This subtask states the new rule once, removes the old one, and makes `cwf-manage
validate` enforce the boundary.
**Explicit request:** "create the 303.1.3 task"; the scope is 303.1 d- Step 3: "Docs
(§10, D13, A6); `perl.md` states the rule once. Delete the now-uncalled `check_perl5opt`
(sub, export, POD, `t/common.t`'s subtests) and the settings-merge `env.PERL5OPT`
install. `io_boundary` and `no_shell_spawn` rows with `%IO_BYTES_EXEMPT` (§1 exempt
rows), ROW 7 retired in the same commit; seeded-bypass tests (AC7, A1, A4). Owner: the
`cwf-init` skill edit (given as a short command line)." The owner's wording for
`perl.md`: "internal libraries / modules are allowed, perl core modules are allowed,
cpan / external modules are not". `no_shell_spawn` stays in this subtask (owner).

## Success Criteria
- [ ] `perl.md` states the I/O rule once, with the owner's module rule; no shipped doc,
      skill or convention keeps the `PERL5OPT` rule, or each keeps a stated reason
      (303.1 AC10)
- [ ] Nothing in CwF checks, installs or recommends `PERL5OPT`; an existing
      `env.PERL5OPT` in a user's settings is left alone and harmless
- [ ] `cwf-manage validate` passes the tree and fails each seeded bypass of the I/O
      boundary listed in 303.1 AC7, and each seeded shell-interpreting spawn (A1), naming
      the file and line
- [ ] `prove -rQ t/` and `cwf-manage validate` pass on 303.1's branch afterwards

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.2 h · c Design: n/a · d Implementation plan: 0.5 h
- e Testing plan: 0.2 h · f Implementation: 3 h · g Testing: 0.3 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.2 h · **Total**: 4.5 h
**Complexity**: Medium (two validator rules with an exemption set; docs across ~10 files)
**Dependencies**: 303.1 c- (D11, D13, A1, A4, A6), `site-inventory.md` §1/§10; 303.1.2
merged into 303.1 (done)

## Major Milestones
1. **Old rule gone**: docs, `check_perl5opt`, the settings-merge install
2. **Boundary enforced**: `io_boundary` and `no_shell_spawn`, ROW 7 retired, seeded tests
3. **Owner step**: the `cwf-init` skill edit

## Risk Assessment
### High Priority Risks
- **The exemption set grows to admit what the rule should catch**: an over-broad entry
  makes the check pass while a bypass ships.
  - **Mitigation**: entries keyed on file and call text, each with a reason (the
    `%GIT_Z_CALL_EXEMPT` shape); seeded bypasses in an exempt file still fail.

### Medium Priority Risks
- **Regex false positives** (a primitive's name in a string or comment) make validate
  red on a correct tree.
  - **Mitigation**: run the rule over the tree before committing it; reuse the existing
    rules' comment/POD stripping.
- **The f- changeset is over the review cap**.
  - **Mitigation**: small by design (docs, one module, tests); split d- steps into
    commits if it nears the cap.
- **The `cwf-init` skill is not writable by the agent**.
  - **Mitigation**: the owner applies it from a short command line (303.1 A10).

## Dependencies
- 303.1 c- D11, D13, A1, A4, A6 and `site-inventory.md` (§1 exempt rows, §10 docs)

## Constraints
- Core Perl only; every commit green; hashed files refreshed in the commit that changes
  them.
- Out of scope: removing an existing `env.PERL5OPT` on upgrade (parent 303's decision,
  D13); the AskUserQuestion rule (303.2).

## Open Decisions
None open — the rules, exemption shape and doc list are settled in 303.1 c- (D11, D13)
and d- Step 3; the module-rule wording is the owner's.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No: ~4.5 h
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: retire one rule, add
      its replacement's check
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? Docs could, but are small

No signals; no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered as planned; see j-retrospective.md.

## Lessons Learned
See j-retrospective.md § Key Learnings.
