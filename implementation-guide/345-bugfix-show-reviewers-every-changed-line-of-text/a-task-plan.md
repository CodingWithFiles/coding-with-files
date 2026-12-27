# Show reviewers every changed line of text - Plan
**Task**: 345 (bugfix)

## Task Reference
- **Tracker ID**: internal-345
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/345-show-reviewers-every-changed-line-of-text
- **Baseline Commit**: 71f1e39e566386012abb560f86b887daea2a5eac
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Show reviewers every changed line of text

**Why (intent):** the exec reviewers judge the diff that `security-review-changeset` writes. A change that
is missing from it, or shown without its content, is one nobody reviewed, and the round still reads clean.
**Explicit request:** "For 345, I'd take the changeset bugfix we set aside: the two security-review-changeset
entries, on the clean filter and on attribute hardening." / "do this next"

**Useful?** Yes. The alternative is to retire both entries as fixed by Task 302.1. That would be wrong: most
of what they describe is closed, but the measurements below show two routes still open.
- "the clean filter": costs one more check in the helper. Without it a committed change can be missing from
  a round that is not under a seal.
- "attribute hardening": costs a change to how the body and the cap's line count are made. Without it one
  committed attribute line hides a file's content, and no configuration is needed.

**Existing code touched:** `.cwf/scripts/command-helpers/security-review-changeset` and its test; possibly
`plan-round-resolve`, `CWF::Validate::PerlConventions` (it matches the body's diff call), `security-review.md`
and `script-hashes.json`.

### Measured on 2026-12-26, git 2.43, in throwaway repositories
| Route | Today |
|---|---|
| Uncommitted edit, filter prints the committed content | refused, `clean-filter-configured` |
| Committed change, filter prints the old content, exec round under a seal | refused, `uncommitted` |
| Committed change, filter prints the old content, round not under a seal | **file missing, exit 0** |
| External diff or text conversion driver | did not run |
| `-diff` or `binary` attribute on a text file, any round | **"Binary files differ", counted as 0 lines** |

50 changed lines hidden by `-diff` passed a cap of 20.

## Success Criteria
- [x] Every changed line of a text file is in what the exec reviewers read, whatever attributes the
  repository or its git directory sets
- [x] Those lines count towards the cap as they would without the attributes
- [x] No round opens with a changed file missing because a configured filter hid it
- [x] A genuinely binary file does not flood the changeset with its bytes
- [x] Each route in the table has a test, and the test of each open route fails on the code before this task

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.15 h · b Requirements: 0.15 h · c Design: 0.25 h · d Implementation plan: 0.15 h
- e Testing plan: 0.05 h · f Implementation: 0.3 h · g Testing: 0.1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.15 h · **Total**: 1.3 h

Scaled from Task 343, a bugfix of the same shape.
**Complexity**: Medium
**Dependencies**: none outside the repository

## Major Milestones
1. **Routes reproduced**: each open route has a failing test
2. **Routes closed**: the same tests pass, and the existing ones still do
3. **Entries retired**: both backlog entries are closed, with anything left over stated

## Risk Assessment
### High Priority Risks
- **A route nobody listed stays open**: git decides that a file is binary from attributes, size and content.
  - **Mitigation**: design works from git's own rules for "binary", not from the two known attributes.

### Medium Priority Risks
- **Real binaries become noise or break the cap**: treating every file as text prints raw bytes.
  - **Mitigation**: its own success criterion, with a test.
- **The count and the body disagree**: they come from separate git calls, and measured, the flag that opens
  the body does not change the count.
  - **Mitigation**: design settles one source of truth for "is this file text".

## Dependencies
- Task 302.1's end tree and its refusal of configured filters, which this extends

## Constraints
- git versions: the helper runs wherever CwF is installed, so no option that only recent git has
- Core Perl only
- The helper is hash-tracked: its recorded hash changes in the same commit

## Open Decisions
- Is the attribute route in scope as described? The entries name driver attributes, not `-diff`. It is read
  here as part of "attribute hardening", and put to the owner with the requirements.
- `plan-round-resolve` records the same `-diff` hiding as an accepted limit for plan reviews, because "no
  flag closes" it. `--text` was measured to open the body. Fix it here, or keep the limit?
- How is a genuinely binary file told from one that is only marked binary?
- What should a round not under a seal do about a filter that hides a committed change: refuse, or review it?
- Where does the cap's line count come from, if git's own count follows the attributes?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no, about an hour
- [ ] **People**: no
- [ ] **Complexity**: no, one helper and one question: what counts as changed text
- [ ] **Risk**: no
- [ ] **Independence**: no, the body and the count must agree

No signal triggered: no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Both open routes are closed, and so are others that the design found: a size limit, a replacement object and line-ending or `ident` conversions.

## Lessons Learned
Measuring the two old entries first showed that most of what they describe was already closed.
