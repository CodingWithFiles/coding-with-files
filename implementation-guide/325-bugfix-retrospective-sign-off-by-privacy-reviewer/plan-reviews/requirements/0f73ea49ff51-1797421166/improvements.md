<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 325
     Window start: 0f73ea49ff5187f6d96e30047a6b5dd18ebfa6f7   Run key: 0f73ea49ff51-1797421166
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; NFR1, NFR2 and NFR5 deleted; NFR2's observable moved into the reuse constraint (Simple)
- improvements-2: applied — minor; the empty-window clause and fixture dropped (Simple)
- step-back: no — the premise held in both rounds; round 2 narrowed wording and added bypass fixtures, no change of approach; reversal: robustness-3 of round 1 (empty-window clause dropped), best-practice-4 of round 1 (NFR1 deleted, not measured)
- improvements-3: applied — minor; FR5 stated as an outcome; the step order is a c- decision (Simple)

Improvements review of `./implementation-guide/325-bugfix-retrospective-sign-off-by-privacy-reviewer/b-requirements-plan.md` (requirements), Task 325, round 2.

## Inputs

- **Plan and prior plan:** I read the plan and `a-task-plan.md` (written) in full.
- **Previous round:** I read the previous improvements report. Its marker names the improvements lens. Both of its findings have been applied in the current file: the shared-rule restatements are now merged into FR4, and NFR1 has been restated.
- **Changeset:** I read it whole. It covers one path, the plan file itself, so there was no other path to apply the code rubric to.
- **Source history:**
  - `cwf-project.json`: read whole. Each recent task changes only `versioning.last_released`, which supports FR3's "version field alone" scope.
  - `phases.md`: not read. It is the status-values doc, and none of my findings depend on it.
  - Citations #2–#4 arrived as "refused: path shape". Three of the five citations did not reach me as history. Nothing I assessed needed them.
- **Codebase checked:** `retrospective-extras.md`, the Retrospective Checkpoint Commit section and Steps 8–10, and the empty-changeset contract in `security-review.md`.

## Premise

The premise holds. Using an existing reviewed-phase round with one lens is the smallest option that reads j-'s prose and signs off j-'s bookkeeping. Excluding the bookkeeping paths from the squash range would be smaller, but it leaves the prose unreviewed (a- already rejected it). FR3's version-field restriction adds a small content check, and it is worth it: without it a privacy-only seal could sign off a config change, which is `Correct` (security) and outranks `Efficient`.

## Findings

1. **NFR1, NFR2 and NFR5 repeat FR4.**
   - **Where:** NFR1 ("same helpers as a single-lens g- round"), NFR2 ("no command, refusal or route that a g- round does not have") and NFR5 ("Covered by FR4 (d)").
   - **What's wrong:** FR4 already says j-'s rounds, routes, limit and failure handling are the shared ones, unchanged. These three NFRs restate that property, and NFR5 is only a pointer. Nothing would test them separately from FR4.
   - **What to do:** delete NFR1, NFR2 and NFR5. Keep NFR3 and NFR4, which carry content found nowhere else. The cost of one more reviewer run is already stated in Trade-offs.
   - **What it loses:** nothing that can be checked.

   Grade: Simple, minor

2. **FR2's "an empty window needs no round" tests a case that j- cannot reach, for behaviour that already exists.**
   - **Where:** FR2, last sentence, and its third acceptance fixture.
   - **What's wrong:** every j- writes its own phase file, a CHANGELOG entry (`backlog-manager changelog`) and the version bump (`cwf-version-bump`). All of these are bookkeeping paths inside the window, so a real j- window is never empty.
   - **Existing behaviour:** the changeset helper already treats an empty changeset as `no findings: empty changeset` (`.cwf/docs/skills/security-review.md`, empty-changeset contract). That falls under FR4's "shared round rules, unchanged".
   - **What to do:** drop the clause and its fixture, or turn the clause into a pointer under FR4 with no fixture of its own.
   - **What it loses:** one fixture that tests helper behaviour already covered by existing tests.

   Grade: Simple, minor

3. **FR5's Status-line carve-out writes an ordering choice into the requirements.**
   - **Where:** FR5, "other than j-'s own Status line", and the acceptance "setting j-'s Status to Finished does not [refuse]".
   - **Current order** (`.cwf/docs/skills/retrospective-extras.md`):
     - the retrospective checkpoint commit stamps j- `Finished`;
     - then Step 8 writes CHANGELOG/BACKLOG;
     - then Step 9 bumps the version;
     - then Step 10 squashes.
   - **The simpler alternative:** a round placed between Steps 9 and 10 sees a j- that is already `Finished`, so nothing changes after the seal and the carve-out never fires. Without the carve-out, the squash check needs no line-level exception inside a phase file.
   - **Trade-off:** that order stamps j- `Finished` before its review passes, which goes against the project's practice of never marking a phase Finished over an open check. That practice is a `Correct` argument, and it may justify the carve-out.
   - **What to do:** state FR5 as the outcome: "no bookkeeping change after j-'s seal reaches the squash unreviewed". Add c- Open Decision: does the round run before or after the j- stamp? Only one of the two orders needs the carve-out.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 3
summary: premise and reuse sound; three non-functional requirements restate the shared round rules, the empty-window clause tests a case the retrospective cannot reach, and the status-line exception presupposes a step order design should choose
```