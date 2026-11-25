# Objectives and tradeoffs assessment model - Testing Plan
**Task**: 312 (feature)

## Task Reference
- **Tracker ID**: internal-312
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/312-objectives-and-tradeoffs-assessment-model
- **Template Version**: 2.2
- **Review Anchor**: c2da0a64ad97b0f6fcbcae6be431bb3044a11207

## Goal
Verify b- AC1–AC10, with AC4 as amended by c- DD5, against the change d- lands. Most
of the change is prose, so most checks are an inspection with a stated pass rule. The
automated part is the existing suite, with the splice test's pins updated (d- Step 1).

## Test Strategy
### Test Levels
- **Automated:** `prove -rQ t/` (whole suite), with
  `t/template-copier-standing-requirements.t` as the change's own test (splice of the new
  block, em-dash round-trip, `{{` survival) and `t/plan-mechanical-check.t` unchanged
  (comparison is content-blind; AC9).
- **Mechanical:** `cwf-manage validate`, `backlog-manager validate`, d- Step 5's rename
  sweep, a line count.
- **Inspection:** each prose AC below, with its pass rule.

### Coverage Targets
Every b- AC has one test case below; no new test file (b- NFR3).

## Test Cases
### Functional Test Cases
- **TC-1 (AC1, b- FR1): one definition, all seven points**
  - **Given** the edited `.cwf/docs/conventions/standing-requirements.md`
  - **When** it is read
  - **Then** the spliced block carries FR1 points 1–3, `## Applying the model` carries
    4–7, the sentence "There is no per-task and no per-project override" is gone, and no
    other live file restates the weighting (spot-check the DD6 files).
- **TC-2 (AC2, b- FR2): a new task gets the new block**
  - **Given** the splice test's fixture repo
  - **When** `prove t/template-copier-standing-requirements.t` runs
  - **Then** it passes, and its TC-A (byte comparison) shows the spliced section equals
    the convention's.
- **TC-3 (AC3, b- FR3): nothing live ranks the old way**
  - **When** d- Step 5's sweep runs over b- FR3's scope
  - **Then** the only hits are `t/plan-mechanical-check.t` lines 267–270 and 378.
- **TC-4 (AC4, b- FR4 as amended by c- DD5): the design-priority list is retired**
  - **Then** `.cwf/docs/workflow/phases/design.md` cites the standing requirements as the
    only ranking and keeps no priority list; its Purpose line names no "design
    priorities"; `.claude/skills/cwf-design-plan/SKILL.md` and
    `.cwf/templates/pool/c-design-plan.md.template` keep no priority list, no
    `## Design Priorities` section and no R1–R4 framing.
- **TC-5 (AC5, b- FR5): subtasks and backlog dispositions**
  - **Then** each of the five entries in d- Step 6 carries a line naming Task 312; after
    g-'s last step (c- DD7), 312.1–312.4 exist, each b- carries the new block, and each
    a- Goal states its deliverable and cites what it inherits.

### Non-Functional Test Cases
- **TC-6 (AC6, NFR2):** the spliced section, heading to EOF, is ≤ 22 lines; each
  objective has a one-word name token.
- **TC-7 (AC7, NFR3):** d- lists no new helper, file, flag or field (it says none).
- **TC-8 (AC8, NFR4, security):** `git diff` of the change shows no edit to the security
  lens agents, `.cwf/docs/skills/security-review.md` or FR4(a–e); the convention's
  `## Applying the model` carries FR1.6 (security cuts are owner-settled); every edited
  hashed file is re-recorded in `script-hashes.json`.
- **TC-9 (AC9, no compatibility path):** `git diff` shows no code line changed in
  `plan-mechanical-check` or `template-copier-v2.1` (one comment line only), and
  `t/plan-mechanical-check.t` passes unchanged.
- **TC-10 (AC10, NFR5):** `prove -rQ t/` passes; the splice test's `unlike` double-encoding
  check is still present and passing; `cwf-manage validate` and `backlog-manager
  validate` are clean.

## Test Environment
- Working tree on the task branch; `prove` bare (no inline `PERL5OPT`), in the
  background.
- Skills and agent docs are session-cached: TC-4's SKILL.md check is by reading the file,
  not by running `/cwf-design-plan` in this session.

## Validation Criteria
- [ ] TC-1–TC-10 pass
- [ ] 312.1–312.4 created as g-'s last step (c- DD7)

## Decomposition Check
0 of 5 signals.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
TC-1–TC-10 pass; re-run as g- Pass 2 after the subtasks closed.

## Lessons Learned
None.
