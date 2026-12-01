# Normalise paths when preserving review reports - Plan
**Task**: 316 (feature)

## Task Reference
- **Tracker ID**: internal-316
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/316-normalise-paths-when-preserving-review-reports
- **Baseline Commit**: 70fca5f0293a229ec88c4e04453b9b369ca813be
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Normalise paths when preserving review reports

**Why (intent):** a preserved review report is committed as the reviewer wrote it, and
reviewers write absolute paths: the user's home, the repo root, the scratch parent (whose
name encodes the username) and paths outside the repo. Each report therefore publishes
private paths into git history. They cannot be removed afterwards: the round record seals
the body by length and hash, so a later edit reads as tampering (Task 315 tried, and
had to revert). The only place a fix reaches every copy is before the seal is taken.
**Explicit request:** the backlog entry "Normalise absolute paths when preserving a review
report", which the owner approved in Task 315 ("ok then, let's do this"). It asks for:
the repo root rewritten to a relative path and the scratch parent to a placeholder; the
rest of the bytes untouched; a statement of what is rewritten; confirmation that the result
still reads as the reviewer wrote it; one closed rule list for plan and changeset reports,
tested like any helper; and a stated decision on the instances already in history before
code is written.
**Useful?** Yes. Without it, every task that keeps a review round publishes the
maintainer's (or an adopter's) home and username, and reviewers raise those paths as
findings on later tasks (`cwf-agent-shared-rules.md`: a home-directory path in project
content is itself a finding). The alternative, asking reviewers to write relative paths,
is advisory text an agent may skip; it does not reach the bytes. The cost is a small
rewrite step on an integrity path, which must not weaken the seal.
- "repo root to a relative path, scratch parent to a placeholder": the minimum that removes the username from reports kept in this repo.
- "rest of the bytes untouched", "state what it rewrites": keeps the report the reviewer's work; the cost is one stated, closed rule list.
- "same closed rule list for plan and changeset reports, tested": one rule set, so the two families cannot drift.
- "say which, for history, before writing code": a decision, not code; see Open Decisions.
**Existing code touched:** `.cwf/lib/CWF/ReportPreserve.pm` (`preserve_lens`, the one
writer of a kept report); `.cwf/scripts/command-helpers/review-report-preserve` (its
`source-diverged` check compares the kept body with the raw scratch report);
`.cwf/lib/CWF/ReviewCapture.pm` (the hand-back writer, which runs in the hook process);
their tests under `t/`; `.cwf/security/script-hashes.json`; the review-report docs that
describe preservation as verbatim.

## Success Criteria
- [ ] A report kept after this task names no home directory, no scratch parent and no absolute repo path, for the path forms the rule list names, in plan and changeset families alike.
- [ ] The round record still detects any later edit to a kept body: tampering after preservation is refused as before.
- [ ] The same report preserved by either writer (hand-back or the preserve helper) gives the same bytes, so neither refuses the other's copy.
- [ ] Apart from the rewritten paths, a kept report's bytes equal the reviewer's, and what is rewritten is stated in shipped docs.
- [ ] `prove -rQ t/` passes, with tests covering each rule and the interaction with the existing checks.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.5 h · c Design: 1 h · d Implementation plan: 0.5 h
- e Testing plan: 0.3 h · f Implementation: 2 h · g Testing: 1 h · h Rollout: 0.1 h
- i Maintenance: 0.1 h · j Retrospective: 0.3 h · **Total**: 6.1 h
**Complexity**: Medium
**Dependencies**: none outside the repo.

## Major Milestones
1. **Decisions settled**: history, rule list and provenance confirmed by the owner at plan review.
2. **Rewrite in place**: both writers produce normalised, sealed reports, and the existing checks accept them.
3. **Verified**: tests and a real review round on this task's own reports show no private path.

## Risk Assessment
### High Priority Risks
- **The two writers disagree.** The hand-back hook runs unsandboxed with a different
  `TMPDIR` from the Bash sandbox, so a rule built from the environment may produce
  different bytes from each, and the second write is refused `destination-exists`.
  - **Mitigation**: derive every rule from values both processes resolve the same way
    (the git root, the scratch parent CwF computes, the user's home), never from `TMPDIR`; test both writers on one report.
- **A check that compares against the raw report breaks.** `source-diverged` compares the
  kept body with the scratch report byte for byte.
  - **Mitigation**: list every reader that compares kept bytes with scratch bytes in c-, and give each the same normalisation.

### Medium Priority Risks
- **Over-rewriting changes meaning.** A rule that matches too widely could alter a path the
  reviewer meant, or text that is not a path.
  - **Mitigation**: a closed list of literal prefixes from known values, matched at path boundaries, with negative tests.
- **The "verbatim" contract is documented in several places.**
  - **Mitigation**: find every statement of it and update each one in the same change.

## Dependencies
- None external. Builds on the Task 302.x/305 round record and body bound.

## Constraints
- The seal (`body_bound`) and its checks are not weakened: the rewrite happens before the bound is taken, never after.
- Perl core modules only; hash-tracked files get their hash refreshed in the same commit.
- Existing kept reports are not edited (their bodies are sealed).

## Open Decisions
Proposed answers are given for the owner to confirm at plan review; none is settled yet.
- **History**: accept and leave the paths already committed (tasks 251–315), or rewrite
  history? Proposed: accept and leave. A history rewrite is a separate, much larger decision.
- **Rule list**: which values are rewritten, and to what? Proposed: repo root → relative
  path, scratch parent → a placeholder, the user's home → a placeholder (covering paths
  outside the repo, such as an analysis directory). Each is taken from a value known at
  run time, not a fixed pattern such as `/home/`, so it works on other systems. Should the
  sandbox temp root count as part of scratch?
- **Provenance**: should a kept report, or its round record, say that it was normalised
  (for example a rewrite count)? A round record change touches a parsed format.
- **Scope edges**: are phase-file review sections and `resolutions` files in scope? Proposed:
  no, they carry repo-relative pointers already; confirm in c-.
- **Reviewer instruction**: also ask reviewers to write repo-relative paths, as a second
  line? Proposed: no; it is advisory and the rewrite already covers it.
- **Inspecting content beyond paths** (quoted credentials, the entry's "larger half"):
  proposed out of scope, left in the backlog entry.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one rewrite, its two callers and one comparison.
- [x] **Risk**: Are there high-risk components that need isolation? It touches the integrity path, but the change is small and the risk is handled by tests, not by isolating it.
- [ ] **Independence**: Can parts be worked on separately? No.

One signal: no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
