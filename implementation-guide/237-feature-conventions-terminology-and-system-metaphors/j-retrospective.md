# Conventions, terminology and system metaphors - Retrospective
**Task**: 237 (feature)

## Task Reference
- **Task ID**: internal-237
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/237-conventions-terminology-and-system-metaphors
- **Baseline Commit**: f607a103f0da2a5891e163122453229812567b1f
- **Template Version**: 2.2
- **Retrospective Date**: 2026-08-15

## Executive Summary
- **Duration**: 3 days (2026-08-13 → 2026-08-15). Estimated 2–3 days; within estimate.
- **Scope**: Delivered as planned, all four classes. One deliberate addition (D9, the
  deterministic glob pre-filter); no removals. The owner's boundary against absorbing
  Task 236's token-efficiency work held.
- **Outcome**: All five success criteria met. The set is derived at review time from the
  docs themselves, so there is no summary to drift; 41 files changed, +4,972/−79.

## Variance Analysis

### Time and Effort
| Phase | Estimate | Actual | Note |
|---|---|---|---|
| a Planning | — | 13 Aug | Single pass |
| b Requirements | — | 13 Aug | Single pass |
| c Design | ~1 day | 13–15 Aug, **4 commits** | Three post-completion revisions |
| d Implementation plan | — | 13–15 Aug, 4 commits | Followed each design revision |
| e Testing plan | — | 13–15 Aug, 4 commits | Followed each design revision |
| f Implementation exec | ~1 day | 15 Aug | Seven reviewers, seven real defects |
| g Testing exec | — | 15 Aug, 2 commits | Pass 1 automated; Pass 2 after restart |
| h–j | — | 15 Aug | |

Total is within the 2–3 day estimate, but the *distribution* is the finding. Design was
revised three times **after being marked Finished**, and each revision forced d and e to
be rewritten behind it — twelve commits across three phases where five were planned. The
revisions were each a genuine improvement:

- `918656f` — added D9, the deterministic glob pre-filter, so the false-positive risk is
  bounded by a glob intersection rather than by LLM judgement alone.
- `3277c87` — delegated D9's path listing and matching to git, as the sibling helper
  already does, rather than implementing glob semantics.
- `59e090c` — made the project docs root one configurable key defaulting to `docs`, so
  the project-owned half of FR5 is not inert in a consumer repo with a different layout.
- `f0ecaa8` — made storage uniform at one file per entry, because a single combined
  abstractions file would have forced all four abstractions to share one applicability
  condition.

Each was cheap on the day and would have been expensive after implementation. The cost
was paid in re-planning, not rework, which is the right place to pay it.

### Scope Changes
- **Addition — D9, the deterministic pre-filter.** Not in the original design. Added
  because criterion 2's value depends on the reviewer *not* becoming noisier, and prose
  `Applies-when` alone left that bound entirely to LLM judgement. It is the single
  largest addition and the one the testing plan named as deciding the feature.
- **Addition — `alignment.project-docs-path`.** One configurable key that moves all four
  project locations together. Added when it became clear a hard-coded `docs/` would make
  the project half of FR5 inert in any consumer with a different layout.
- **Removals**: none.
- **Deferred by the owner's boundary**: the Task 236 token-efficiency items. Recorded in
  the goal at planning time and honoured — no promotion/prefix work was absorbed.
- **Impact**: the additions grew the helper from a lister to a lister-plus-filter, which
  is where most of the security surface and most of the test cases went. Worth it: TC-16
  passed against the *unfiltered* 17-entry set, so the filter is a bound, not a crutch.

### Quality Metrics
- **Automated tests**: 81 files, 1,192 tests, all passing. `t/alignment-resolve.t` is new
  (21 subtests, TC-1–TC-12g), plus additions to `t/cwf-project-template.t` and
  `t/exec-changeset-reviewers.t`.
- **Behavioural tests**: TC-15–TC-18 all pass, run in a fresh session (Pass 2).
- **`cwf-manage validate`**: OK.
- **Defects found by review, not by tests**: **7**, all fixed in-task. The tests could not
  have found them — they are about what the design permits, not what the code does.
- **Performance**: the `.out` is 5,982 bytes against a 71,078-byte convention corpus
  (~8%). `e` predicted ≤4KB. **The stated number was missed** and is recorded as DV15
  rather than re-scoped after the fact. NFR1's intent — retrieval materially cheaper than
  reading the sources — holds.

## What Went Well

**The consumer shipped with the artefact.** Risk 1 was "a fourth write-only store", and
the mitigation was to make criterion 2 a *detection outcome* rather than "the doc exists".
That mitigation did its job: TC-15 produced a citation of
`subagent-tool-selection.md` — a convention that was absent from `CLAUDE.md`, so
unreachable by the old grep-to-discover path, and one no keyword search of that 13-line
diff would have surfaced. That is the exact violation-by-omission class the goal named.

**The false-positive bound held on the harder configuration.** TC-16 was run against the
full unfiltered set — 17 chances to fire falsely rather than the 7 a filtered run gives —
and returned `no findings`. The reviewer walked the twelve non-matching entries with a
reason each, and grepped for *reuse* rather than for discovery. A verdict token alone
would have proved little; the reasoning is what shows the consumption rule landed.

**Deriving beat summarising.** Risk 5 was drift between an enumerable set and the corpus.
The answer — derive the set from `## Index Entry` blocks at review time — means there is
nothing to keep in step. `CLAUDE.md`'s hand-maintained convention list, which had already
fallen a file behind, was demoted to a pointer in the same change. The risk was removed
rather than mitigated.

**The 200-character field cap caught its own author.** The first real run reported
`defects: 8` because glob rationale had been written into `Applies-when` fields. A
constraint that fires on the person who wrote it is working.

**Fail-open-toward-inclusion was chosen deliberately and repeatedly.** A filter fault that
*shows* a spare entry is visible and self-correcting; one that *hides* an entry is silent
and permanent. That asymmetry decided the entry-ceiling fix (bound the optional filtering
stage, never the mandatory listing stage) and the "when unsure, omit `Applies-to`" advice.

## What Could Be Improved

**Design was marked Finished three times before it was.** The phase status said Finished
while three material design decisions were still outstanding. Nothing downstream was
damaged — d and e were rewritten each time, at real cost — but the status field was
inaccurate for two days. A phase that is still absorbing structural changes is In
Progress, whatever the file says.

**The title still under-reports the deliverables.** The branch and directory read
"conventions, terminology and system metaphors" and omit **abstractions**, because
`task-workflow create` caps descriptions at 50 characters and the four-way phrasing is 66.
This was surfaced to the owner at planning time as a decision and remains **unresolved** —
it is carried into this retrospective unanswered rather than quietly dropped.

**The decomposition recommendation was overridden without an explicit owner decision.**
Two of five signals triggered, which is the guide's threshold for strongly recommending
subtasks. `a` recorded the counter-argument honestly and said "owner decides before exec".
Exec proceeded undecomposed without that decision being taken. The outcome was fine, and
the counter-argument was sound — the parts were coupled through one unresolved interface —
but "the owner did not object" is not the same as "the owner decided".

**Seven defects reached review that a stricter reading of the requirements would have
caught earlier.** The most serious — files with no `## Index Entry` silently becoming
entries full of `unstated` fields — would have made degradation permanently true in every
consumer repo. It was found by a reviewer, not by a test, and not by me.

**Two pre-existing issues were found and not fixed.** The PostToolUse interceptor does not
redact reviewer results despite being registered, and its fixed per-reviewer output path
means concurrent same-reviewer runs overwrite each other. Correctly out of scope, correctly
recorded in `g` and `i` — but they were found by accident while doing something else,
which is not a reliable way to find them.

## Key Learnings

### Technical Insights
- **A derived set moves the maintenance burden; it does not remove it.** There is no list
  to update, but there is now a per-file obligation (`## Index Entry` on every new doc),
  and its failure mode is silent — the doc looks fine and is simply never consulted.
  Making that a counted `skipped` disposition, rather than letting an unindexed file
  become an entry of `unstated` fields, was the single most valuable fix of the task.
- **Confinement must extend to where the reading stops, not where the code stops.** The
  resolver confined the paths *it* read, but the reviewer then reads those targets, whose
  bodies can name any further path. NFR4's confinement stopped one hop short. Ask "who
  reads next?", not "what do I open?".
- **Bounding the mandatory stage and bounding the optional stage are different
  decisions.** The entry ceiling was bounding listing (mandatory — a hidden convention is
  the failure this design prevents) when it should have been bounding filtering (optional,
  and one git process per glob-bearing entry).
- **`git apply --numstat -z` sees what a `+++ b/` scan drops** — renames, deletions,
  binary files, and mode-only changes. Delegating glob matching to git as pathspec
  *arguments* also removed the injection and backtracking surface entirely, rather than
  defending it.
- **Adding a file to `script-hashes.json` is user-visible when that file already shipped
  unrecorded.** The changeset looks like pure addition; the upgrade experience is a new
  sha256 violation. Check `git ls-tree main` for newly-recorded paths before calling such
  a change invisible.

### Process Learnings
- **Estimation was accurate in total and wrong in shape.** 2–3 days estimated, 3 days
  taken — but the plan implied five planning commits and there were twelve. The estimate
  should have anticipated design churn on a task whose central mechanism was an open
  decision at planning time (the `a` file listed nine open decisions).
- **Session-cached agent definitions are a real scheduling constraint, and planning for
  them worked.** Risk 4's mitigation — require a fresh session for any live
  reviewer-behaviour check — meant Pass 1 recorded TC-15–TC-18 as NOT RUN rather than
  testing cached definitions and calling it a pass. Splitting `g` into two passes across a
  restart is a pattern worth reusing for any agent-definition change.
- **"NOT RUN" is a better record than "preconditions verified".** `g` Pass 1 said so
  explicitly: verifying a case's structural preconditions is not the same as a pass.
- **A missed target should be recorded as a missed target.** NFR1's 4KB became 5,982
  bytes. Recording DV15 costs one line; quietly re-scoping the number would have made
  every future NFR figure worth less.

### Risk Mitigation Strategies
- **Effective**: Risk 1 (write-only store) — shipping the consumer in the same task,
  and stating the criterion as a detection outcome. Risk 4 (session cache) — the fresh
  session requirement written into `e` before it could be rationalised away. Risk 5
  (drift) — removed by deriving rather than summarising.
- **Resolved by answering, not by isolating**: Risk 2 (update destroys user content) was
  settled by establishing what `cwf-manage update` does before designing the user-facing
  structure, exactly as `a` proposed.
- **Unexpected**: the fixture-construction hazards. An unguarded `perl -i -pe` with an
  empty match rewrote a 1,030-line fixture; a `cd` inside a probe persisted into later
  commands because the Bash working directory persists. Neither touched the deliverable,
  both cost time.

## Recommendations

### Process Improvements
- **Do not stamp a plan phase Finished while a structural decision is open.** Where a task
  opens with a long open-decisions list, expect revision and leave the phase In Progress
  until the mechanism is settled.
- **An owner decision recorded in `a` should block exec until it is answered.** Two were
  carried unanswered here (the title, the decomposition recommendation). Neither caused
  harm; the pattern will eventually.
- **Reuse the two-pass `g` split** for any change to `.claude/agents/*.md`, skills, or
  settings-registered hooks.

### Tool and Technique Recommendations
- **Build test fixtures as real tool output.** Both seeded changesets were real `git diff`
  output from a throwaway consumer repo, and the degraded set was produced by making a
  real convention unreadable rather than by hand-editing a header. A hand-written fixture
  tests the fixture-writer's mental model, not the system.
- **Test the harder configuration when it is available.** Running TC-16 unfiltered rather
  than filtered turned a weak pass into a meaningful one.

### Future Work
- Repoint `task-workflow.d/delete` at `CWF::Common::path_contained` — already backlogged
  in this task (chore, Low).
- Fix the PostToolUse interceptor's redaction failure **and** its fixed output path in one
  change. The second is currently latent *because* of the first; fixing only the redaction
  ships an activated path-collision bug that will look like it came from nowhere.
- Revisit the Task 236 token-efficiency items, now unblocked by this task per the owner's
  boundary.
- Owner decision still outstanding: the branch/directory title omitting "abstractions".

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None
**Completion Date**: 2026-08-15
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md` … `e-testing-plan.md` (phases a–e, all Finished)
- Execution: `f-implementation-exec.md` (7 reviewers, DV9–DV15),
  `g-testing-exec.md` (Pass 1 automated, Pass 2 behavioural)
- Rollout and maintenance: `h-rollout.md` (TC-20 upgrade note), `i-maintenance.md`
- Contract: `.cwf/docs/skills/alignment-review.md`
- Checkpoint commits: preserved on the checkpoints branch (see Step 10)
