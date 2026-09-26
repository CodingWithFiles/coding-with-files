# Record clustering findings as backlog entries - Plan
**Task**: 259 (chore)

## Task Reference
- **Task ID**: internal-259
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/259-record-clustering-findings-as-backlog-entries
- **Baseline Commit**: 29157d92a2dbb48bd41c93019ce348689083052a
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Record every refactoring target Task 258's clustering identified as a backlog entry —
core and test alike — and update or refactor the existing entries the measurement
touches.

**Why (intent):** Task 258 was a discovery task. Its output is a report and two backlog
entries; everything else it measured lives only in
`implementation-guide/258-.../evidence/report.md`, which nothing routes a reader to. A
finding that is not in `BACKLOG.md` is not scheduled, not prioritised, and not visible to
`backlog-manager list` — so it evaporates. The clustering cost a full task to produce;
this task is what converts it from evidence into work the project can pick up. The
existing entries matter for the same reason in reverse: several of them state a scope the
measurement now shows is too narrow, and a reader who takes one at its word will fix a
fraction of the problem and close it.

**Explicit request:** "create a proper chore task to update the backlog with all the
identified items / refactoring (include both core and test items)". Constraints the user
attached to *how*: branch "from `main` not the current branch", and "don't delete the
current branch we can use that as a reference point" — `chore/backlog-258-clustering-followups`
is preserved as reference input, not as a branch to build on.

**Scope note surfaced to the owner, not resolved here.** An earlier ad-hoc pass on
`chore/backlog-258-clustering-followups` recorded the six core findings as new entries but
folded **all eight test-infrastructure clusters into updates on two pre-existing entries**
rather than creating entries for them. The user's request for this task names core and
test items as parallel deliverables, which reads as a correction of that choice. This plan
therefore treats "do the test findings become entries in their own right, or remain
rescopes of the two existing entries?" as an **open decision for the owner** (see Open
Decisions), not a settled question — the answer changes how many entries exist at the end,
and the previous pass got it wrong by deciding it silently.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] Every cluster Task 258's evidence identifies as a refactoring target — core and
      test — is either recorded in `BACKLOG.md` or has a recorded reason why it is not a
      defect, with no cluster left unaccounted for.
- [ ] A reader of `BACKLOG.md` alone, without opening Task 258's evidence, can tell for
      each recorded finding what duplicates what, how far it spreads, and what the fix is
      bounded by.
- [ ] Every pre-existing entry whose scope the measurement widens or whose relationship to
      another entry it changes says so in its own body, including which entries must not
      be retired against each other.
- [ ] The findings whose right answer is "leave it alone" are recorded with that verdict
      and its reasoning, so a later clustering run does not re-raise them as open.
- [ ] `BACKLOG.md` passes its own format contract check after every change, and the
      changes are committed.

## Original Estimate
**Effort**: 0.5 days
**Complexity**: Low
**Dependencies**: Task 258's committed evidence
(`implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/evidence/`),
which is on `main` as of the baseline commit. The scratch artefacts that evidence was
derived from (`labels.json`, `units.jsonl` under the task-258 scratch dir) are **not**
committed and are a reaper away from disappearing — see Risks.

## Major Milestones
1. **Inventory**: enumerate every cluster the evidence identifies, classify each as
   core / test / straddling / not-a-defect, and reconcile that list against what
   `BACKLOG.md` already covers. The output is a checklist that makes "all" auditable.
2. **Record**: write the entries the inventory says are missing.
3. **Reconcile**: update the pre-existing entries whose scope, priority or
   inter-entry relationships the measurement changes.

## Risk Assessment
### High Priority Risks
- **Risk 1**: The re-ranking that produced the core/test split was computed from scratch
  artefacts under `/tmp`, not from anything committed. If they are reaped, the inventory
  cannot be rebuilt and "all identified items" becomes unverifiable.
  - **Mitigation**: Build the inventory as a committed artefact of this task early, before
    anything else, so the claim of completeness rests on something in the repository. Do
    not plan on re-running the pipeline — it needs six live embedding endpoints.
- **Risk 2**: Recording a cluster as a defect when it is a boundary. The corpus contains
  deliberate template-generated repetition (the markdown skill-file sections), a
  deliberate verifier/producer split (`security-review-classify`, and the
  `Validate::Security` sha256 question), and single-file constant families that cluster
  only because they share a literal shape. Filing these as work to do is worse than not
  filing them: it puts a future maintainer up against a "fix" that damages the system.
  - **Mitigation**: Every entry states what bounds the fix, and a finding whose verdict is
    "correct as it stands" is recorded *with* that verdict rather than omitted — omission
    invites the next run to raise it again.

### Medium Priority Risks
- **Risk 3**: Entry inflation. Splitting one defect across many entries makes the backlog
  read as more work than exists and invites two people to fix halves of one thing.
  Conversely, folding distinct defects together hides one behind the other — the
  status-aggregator dispatch entry carries a correctness bug that no amount of
  de-duplication fixes.
  - **Mitigation**: Decide grouping from the *fix* boundary, not from the cluster count:
    findings that one change resolves share an entry. Where two entries overlap but
    neither subsumes the other, say so explicitly in both.
- **Risk 4**: The evidence's own numbers are quoted into entries that outlive it. Line
  numbers drift as the code changes, and a stale `file:line` in a backlog entry sends a
  reader to the wrong sub.
  - **Mitigation**: Anchor on sub names, which are stable, and treat line numbers as
    supporting detail. Verify each cited symbol still exists at recording time rather than
    copying from the report.

## Dependencies
- Task 258's committed evidence directory (on `main` at the baseline commit).
- `chore/backlog-258-clustering-followups` — the preserved reference branch. It carries
  drafted entry bodies and four drafted updates. **Input to be re-verified, not a source
  of truth**: it was written outside the workflow and its test/core split is the thing
  this task exists to reconsider.
- `.cwf/scripts/command-helpers/backlog-manager` for reading and writing `BACKLOG.md`.

## Constraints
- `BACKLOG.md` and `CHANGELOG.md` are helper-owned: the heading-tree contract is enforced
  by `backlog-manager validate`, and direct edits bypass it.
- `backlog-manager modify` supports `--priority` only. Amending an existing entry's *body*
  has no helper path today — Task 258 hit this and recorded its corroborations in its
  report instead, which is one of the reasons this task is needed. The workaround chosen
  must not corrupt the format contract.
- No production code or test code changes in this task. It records work; it does not do
  it.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Do the eight test-infrastructure clusters become backlog entries in their own right, or
  remain rescopes of "Lift backlog-manager test scaffolding to `CWFTest::Fixtures`" and
  "Promote the temp-git-repo fixture builder into `CWFTest::Fixtures`"? The user's request
  names test items as a deliverable alongside core ones; the two existing entries already
  claim part of the ground. **Owner decision** — it determines the final entry count.
- Where do the clusters that straddle production and test go (`_slurp`: 2 lib + 7 test;
  `compute_file_sha256`: 3 production + 3 test)? One entry spanning both, or split at the
  production/test line so each half can be scheduled independently?
- How is an existing entry's body amended, given `modify --priority` is the only helper
  path — a guarded hand-edit re-validated afterwards, or is extending `backlog-manager`
  itself in scope for this task? (Extending it is arguably the real fix and is already
  hinted at by `usage_modify`'s "other fields can be edited manually until follow-up tasks
  add them".)
- Do any of the touched entries warrant a priority change now that their extent is
  measured, and if so on what basis — measured spread, or blast radius of the defect?
  Priority is the one field the helper *can* change, so this is cheap to act on and worth
  deciding deliberately rather than by default.
- Are the single-file `__ANON__` subtest clusters (`validate-config.t` 9 units,
  `security-review-changeset.t` 23 units, and the multi-file subtest-shape clusters) in
  scope as findings, or are they an artefact of treating an anonymous `subtest` block as a
  unit of extraction? They appear in the top 20 and are currently recorded nowhere.
- Does the reference branch get retired, folded, or left standing once this task lands?
  The user asked for it to be kept as a reference point; whether that means indefinitely
  is unstated.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

**Result: 0 of 5 signals triggered — no decomposition.** The work is one concern
(recording measured findings against one file), one person, well under a week, and carries
no risk needing isolation because nothing executable changes. The core/test split looks
like an independence signal but is not one: both halves are edits to the same file under
the same contract, and separating them would mean two tasks contending for `BACKLOG.md`.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met. `BACKLOG.md`: 232 → 241 active entries (10 added, 2
consolidated into a union survivor, 4 amended, 1 filed in phase g). 34 clusters
dispositioned with every row naming its labels in `evidence/inventory.md`. Delivered in
0.5 days against a 0.5-day estimate.

Both of the plan's open decisions that determined entry count were resolved by the owner
at `d-implementation-plan.md` § "Decisions taken": test findings became **one consolidated
entry** (not per-cluster, not rescopes), and straddling clusters got **one entry spanning
both sides**. Two open decisions remain genuinely open and are carried into the
retrospective: whether the reference branch is retired, and (new) whether C9 stands.

## Lessons Learned
The scope note this plan surfaced rather than resolved — "do test findings become entries
in their own right?" — was the right call. The previous ad-hoc pass decided it silently
and got it wrong, and the plan that names it as an owner decision is what made the
correction possible.

The estimate was accurate in total and wrong in shape: planning consumed more than half
the elapsed time and the exec phases were quick. That is the correct distribution for
this kind of task, but "Low complexity, 0.5 days" concealed it.

Risk 4 (stale `file:line`) materialised exactly as written and its mitigation caught all
twelve drifted line numbers. The risk that actually cost this task was not on the list:
that verification would confirm the wrong property. See `j-retrospective.md`.
