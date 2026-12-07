# Privacy reviewer and privgrep pre-commit hook - Plan
**Task**: 317 (feature)

## Task Reference
- **Tracker ID**: internal-317
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/317-privacy-reviewer-and-privgrep-pre-commit-hook
- **Baseline Commit**: c840401c4c2a1ebc85777b73d60f3944c3296ec7
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Keep the developer's private knowledge (home and scratch paths, private project names,
people, hosts, accounts) out of this repository and its history.

**Why (intent):** the purpose is privacy; redaction and path normalisation are means to
it. Task 316 normalised paths only in preserved review reports, which followed its
backlog entry's wording rather than its purpose: phase files still gain absolute paths
on every task (about 440 lines measured in 316), and `privgrep tree` now reports 6,359
findings in the tracked tree (5,388 home paths, 417 scratch paths, 416 flattened home
paths, 138 private terms), all in history that is published.
**Explicit request:** (owner, this session) "a privacy reviewer that 1) upon clear defined
privacy issues 1.1) redacts and/or 1.2) in the case of paths, normalises the path
deterministically, and 2) upon ambiguous privacy issues raises them with the user. we
also need to add privgrep as a pre-commit hook"; "the deterministic path normalisation
can be folded into that"; and for what is already committed: "have a look at the way
[a sibling repository] re-wrote its history, see if this is feasible. if so then we do a
history re-write on a clone of the repo and confirm that the sealed reports still
validate, and if that works then we can run that script to re-write history **after**
this task completes".
**Useful?** Yes. Without it every task publishes the owner's (or an adopter's) home,
username and scratch layout, and private names leak whenever an agent quotes them; the
alternative, instructions asking agents to write relative paths and avoid names, is
advisory and is skipped. The cost is a scan on every commit, a sixth kind of review
judgement, and a destructive history rewrite whose real run and publication stay with
the owner.
- "privacy reviewer ... redacts and/or ... normalises the path deterministically": the clear cases are fixed by code, so they cost no judgement and cannot be skipped.
- "upon ambiguous privacy issues raises them with the user": only the owner knows whether a name is private or public; asking is the only correct answer for those.
- "add privgrep as a pre-commit hook": the last point a leak can be stopped before it is in history; without it the reviewer only covers reviewed phases.
- "the deterministic path normalisation can be folded into that": one rule set for reports, phase files and the rewrite, so they cannot drift.
- "history re-write on a clone ... confirm that the sealed reports still validate": the only way to remove what is already committed; rehearsing on a clone keeps the real repository untouched until the owner runs it.
**Existing code touched:** `.cwf/lib/CWF/ReportPreserve.pm` (`private_locations`,
`normalise_paths`, reused); `cwf-checkpoint-commit` and the review-round producers (where
phase files are written and windows taken); the reviewer lens lists
(`CWF::Common` `@CHANGESET_REVIEWERS`, `CWF::TaskState` `@REVIEW_LENSES`) and the round
records and closure gates built on them, if the reviewer is a lens; `.githooks/`
(new hooks); `BACKLOG.md`, `CHANGELOG.md` and committed task files (clean-up);
`.cwf/security/script-hashes.json`; the review and tmp-paths docs.

**Scope decisions taken with the owner (this session):**
- One task, not subtasks; exec lands one commit per part.
- The hooks are for this repository only. CwF installs are not given a privgrep hook.
- The history rewrite is built and rehearsed on a clone in this task. Running it on the
  real repository, force-pushing, and re-creating tags and releases are the owner's
  actions after this task closes.
- Recorded commit SHAs (in file content and in run-key directory names) are remapped
  from old to new by the rewrite, so rewritten history is self-consistent.
- The rewrite may re-seal a sealed review report only when the old seal verifies intact
  and the new body is exactly the rewrite's deterministic transform of the old body; any
  other difference stops the run. A pre-existing tampering signal is surfaced, never
  re-sealed.

## Success Criteria
- [ ] A commit whose content, file names or message adds a private location or private term is refused before it lands, and a commit made when the scanner is missing or faults is refused, not passed.
- [ ] Phase files written through the workflow name no home directory, scratch parent or absolute repo path, and review rounds and phase closure still pass on a task whose files were normalised.
- [ ] In a review, a clear privacy finding is fixed without asking (a path normalised, a known private term replaced by its label), an ambiguous one is put to the owner and the phase waits for the answer, and a review with no scanner configured still runs on judgement.
- [ ] The tracked tree has no privacy finding that is not either fixed or recorded as accepted with a reason; no private term is accepted.
- [ ] A rewrite rehearsed on a clone leaves no private term or private location in any reachable commit, every recorded SHA and run key resolves, every sealed report verifies, and `cwf-manage validate`, every task's status and `prove -rQ t/` pass on the clone; the real repository is not written.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.4 h · b Requirements: 0.6 h · c Design: 1.2 h · d Implementation plan: 0.6 h
- e Testing plan: 0.4 h · f Implementation: 4 h · g Testing: 1.5 h · h Rollout: 0.2 h
- i Maintenance: 0.1 h · j Retrospective: 0.3 h · **Total**: 9.3 h
**Complexity**: High
**Dependencies**: privgrep on the owner's machine; a history-rewrite engine (open below).

## Major Milestones
1. **Deterministic normalisation of phase files**: the 316 rule set applied wherever phase files are written, ordered so review rounds still verify.
2. **Clean tree and hooks**: existing findings fixed or accepted; pre-commit and commit-msg hooks refuse new ones.
3. **Privacy reviewer**: clear findings fixed by code, ambiguous ones raised with the owner.
4. **Rewrite rehearsed**: a script that rewrites a clone's history, remaps SHAs, re-seals under the guard, and passes every check on the clone.

## Risk Assessment
### High Priority Risks
- **A re-seal tool silences tampering.** Anything that recomputes a seal can hide an
  edit made after review.
  - **Mitigation**: the guard above (old seal verifies, new body equals the deterministic transform of the old, otherwise stop); tests with a tampered report that must stop the run.
- **SHA remapping is incomplete.** A recorded SHA the rewrite misses points at nothing
  in the rewritten history, and some checks probe recorded commits (`git cat-file -e`).
  - **Mitigation**: enumerate every place a SHA is recorded in c-; on the clone, check that every recorded SHA and run key resolves, and run validate, status and prove.
- **The hook refuses ordinary work.** `privgrep staged` scans each staged file whole, and
  `BACKLOG.md`, `CHANGELOG.md` and phase files are staged on most commits, so any old
  finding in them refuses every commit.
  - **Mitigation**: the clean-up lands before the hook is enabled; a test commit on the branch proves the hook passes clean content and refuses a planted leak.
- **Normalising phase files breaks review rounds.** A rewrite after a round changes
  reviewed content, and closure refuses a change after the round.
  - **Mitigation**: decide the ordering in c- (normalise before the round's window is taken, or the round treats a pure normalisation as no change) and test both a reviewed and an unreviewed phase.

### Medium Priority Risks
- **Private terms leak through the task's own files.** Plans, tests and the rewrite spec
  that quote a term commit it.
  - **Mitigation**: placeholders and labels only, from the first draft; terms are read at run time from the scanner's private term file; the hook guards this task's own commits once enabled.
- **A rehearsal touches the real repository.** A rewrite tool aimed at the wrong path is destructive.
  - **Mitigation**: the script refuses to rewrite in place; tests and the rehearsal run only on clones.
- **Over-broad review cost.** A sixth judgement every round adds turns and tokens.
  - **Mitigation**: the scanner does the deterministic part; c- weighs running per round against once per phase.

## Dependencies
- privgrep, its rule sets and its private term file, on the owner's machine (not shipped with CwF).
- The Task 316 rule set in `CWF::ReportPreserve`.
- A history-rewrite engine available locally (open below).

## Constraints
- Perl core modules only for CwF code; hash-tracked files get their hashes refreshed in the same commit.
- No private term is written into any tracked file, commit message or record; placeholders only.
- The real repository is never rewritten by this task; no force-push, tag or release is made by the model.
- Sealed bodies are never changed outside the rewrite's guarded re-seal.
- Exec lands one commit per part (the four milestones).

## Open Decisions
- Where the privacy reviewer runs: a sixth lens in plan and exec rounds, a check at checkpoint commit, or both?
- How "clear" and "ambiguous" are told apart: by scanner rule (a path rule and a listed term are clear, anything the model flags is ambiguous), or by another test?
- How an ambiguous finding's answer is recorded so it is not asked again: the scanner's exception file, a review record, or both?
- When phase files are normalised relative to a review round's window, and does the round record need to know?
- How CwF finds the user's scanner: a configured command in `.cwf/config.local.json` (the backlog entry's earlier answer), or another surface; and what a CwF install without one gets.
- Which existing findings are fixed and which are accepted, and is a baseline file acceptable in this public repository (it lists finding locations, not terms)?
- Which rewrite engine: filter-repo (Python, as the sibling repository used) or a fast-export/fast-import stream through Perl, and does either keep within the core-modules constraint for code that ships?
- Where the rewrite script lives: in this repository as a one-off maintainer tool, or outside it as the sibling's tool does?
- Are the backlog entries "Add a privacy reviewer that defers to a user's own privacy rules" and "Normalise absolute paths in phase files deterministically" retired by this task, and does "Inspect what a preserved review report quotes before it is committed" fold in or stay separate?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No (estimate 9.3 active hours).
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: normalisation, hooks and clean-up, reviewer, history rewrite.
- [x] **Risk**: Are there high-risk components that need isolation? Yes: the re-seal and the history rewrite.
- [x] **Independence**: Can parts be worked on separately? Yes.

Three signals trip. The owner chose one task with one exec commit per part (this
session); the rewrite's risk is isolated by running only on clones and leaving the real
run to the owner.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
