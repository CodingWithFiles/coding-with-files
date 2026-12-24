# Keep credentials out of preserved review reports - Plan
**Task**: 341 (bugfix)

## Task Reference
- **Tracker ID**: internal-341
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/341-keep-credentials-out-of-preserved-review-reports
- **Baseline Commit**: f6e479b1252e9734d760d7d6d3d752d9347a1ec9
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Keep credentials out of preserved review reports: decide what must inspect a report
before it is sealed, and ship it.

**Why (intent):** A reviewer reads widely and takes in an untrusted plan or changeset. What
it quotes is committed as written, and in a public repository published, which cannot be
undone. The backlog entry is rated Medium for security, so it blocks a release until it is
fixed or re-rated.

**Explicit request:**
- "Inspect what a preserved review report quotes before it is committed" (the backlog entry)
- "Decide and fix" (the owner's scope answer, 2026-12-24)
- "should we use gitleaks (or similar)?"

**Useful?** The alternative is to re-rate the entry and rely on reviewers never quoting a
credential. No leak has been found so far, so the gain is protection against a rare event
that cannot be undone; the cost is false refusals, each of which can lose a review round.
- "Inspect what a preserved review report quotes before it is committed": most of the
  machinery exists (see Current state), so the cost is what it matches, not a new step.
- "Decide and fix": deciding only would leave the release blocked and need a second task.
- "should we use gitleaks (or similar)?": answered by comparison in design. As a dependency
  it costs every install a separate binary; as a check on our own work it costs one run.

**Existing code touched:** expected `.cwf/privgrep/rules/`, `cwf-privgrep`, `CWF::Privacy`,
their tests, and `security-review.md` § Privacy. `CWF::ReportPreserve` and
`review-report-preserve` only if design changes when a report is inspected.

### Current state (read from the code, 2026-12-24)
- `preserve_lens` replaces private locations and listed terms in a report before writing it
  (`CWF::Privacy::fix_clear`). Any other scanner match is left in the body.
- `CWF::Seal::seal_review` runs `cwf-privacy-check` on the staged round. A new report is
  scanned in full, and a finding refuses the seal; the owner then discards the round and it
  is redone. The exemption for intact reports covers only ones already committed.
- The shipped rules match private terms, home paths and the agent scratch path. **None
  matches a credential.**
- With no scanner configured, only private locations are replaced and nothing is scanned.

### Measured (gitleaks 8.30.1, default rules, output redacted, 2026-12-24)
- Task files in the tree: 2024 matches, all from `generic-api-key`. Checked line by line,
  every one is a CwF review run key: all false.
- All history: 5073 matches, all from `generic-api-key`. No provider-specific rule matched.

## Success Criteria
- [x] A review report quoting a credential of a covered kind never reaches a commit
      through the review workflow, and nothing CwF prints or stores while stopping it
      repeats the credential.
- [x] The reports already in this repository raise no false finding, or each one raised is
      explained and settled.
- [x] When a report is stopped, the message says what to do next without showing the value.
- [x] The docs state which kinds of credential are covered, which are not, and what
      happens on an install with no scanner configured.
- [x] The gitleaks question has a recorded answer with its evidence, and the backlog entry
      is retired.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.25 h · b Requirements: 0.5 h · c Design: 0.5 h · d Implementation plan: 0.5 h
- e Testing plan: 0.25 h · f Implementation: 1 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 4 h
**Complexity**: Medium
**Dependencies**: the privacy scanner and its contract (Task 317)

## Major Milestones
1. **Decided**: covered kinds, what happens on a match, and the gitleaks answer are settled
2. **Shipped**: a report quoting a covered credential is stopped or cleaned before its seal
3. **Checked**: existing reports and history compared against an independent scanner

## Risk Assessment
### High Priority Risks
- **False matches stop review rounds**: hashes, run keys and digests fill these reports, and
  a refusal at the seal can cost the whole round.
  - **Mitigation**: measure against every existing report; prefer formats with a fixed,
    distinctive shape over entropy or generic `key:` matching.
- **The control leaks what it catches**: an error, log or acceptance entry could repeat it.
  - **Mitigation**: a criterion of its own, tested on every output route.

### Medium Priority Risks
- **False confidence**: a credential with no fixed shape (a password) will not be matched.
  - **Mitigation**: document the limit; do not claim that reports are free of secrets.
- **Test fixtures trip scanners**: this one, or a host's push protection.
  - **Mitigation**: build the sample values at run time; commit no literal one.
- **Wider effect than reports**: scanner rules also apply to commits, messages and history.
  - **Mitigation**: decide the reach explicitly in requirements.

## Dependencies
- The scanner contract test, `t/privacy-scanner-contract.t`
- gitleaks on the maintainer's machine, for comparison only

## Constraints
- Perl core modules only in what ships
- A sealed report body cannot change afterwards, so inspection comes before the body bound
- Core rules are hash-tracked: a change updates its recorded hash in the same commit
- A rule or pattern copied from another project carries that project's licence terms

## Open Decisions
- Which kinds of credential are covered, and by what test does a kind qualify?
- On a match, is the value replaced in the report, or is the round refused?
- Do the rules cover only reports, or everything the scanner reads (commits, messages,
  phase files, history)?
- Should an install with no scanner configured still have its reports inspected?
- Can the owner accept a match as generic, as with other ambiguous findings, or never?
- gitleaks or similar: a dependency, an optional external scanner, a source of patterns, or
  only a comparison? The planning lean is comparison only.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one control, its reach, its docs
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

No signal triggered; no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All five success criteria are met. An independent scan of the branch found no credential: its 18 matches are all review run keys.

## Lessons Learned
Measuring the existing reports first showed that generic matching would misfire thousands of times, which settled the approach early.
