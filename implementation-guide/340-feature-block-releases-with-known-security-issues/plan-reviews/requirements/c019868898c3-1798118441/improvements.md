<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 340
     Window start: c019868898c3ed6208e8b49888a418572536a18c   Run key: c019868898c3-1798118441
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — important; retired issues are printed and ask nothing, by the owner's choice (owner, author's account). This reverses round 1's security-6 in part, which is why the owner was asked (Useful)
- improvements-2: applied — important; as security-2 (Correct)

## Improvements review: Task 340 requirements plan (round 2)

**Read in full:** the plan; the prior plan file `a-task-plan.md` (written); the changeset file; the previous round's improvements report. That report's marker names this lens.
**Not read:** the supplied history of `.cwf/docs/workflow/phases.md` (993 lines). The plan cites that file only for status values, so nothing here turns on it.
**Checked in the codebase:** `CWF::TaskState` (closure gate), `cwf-record-finding-resolution`, `CWF::IO`, `CWF::Common`, `CWF::GitHooks`, `cwf-claude-settings-merge` and `BACKLOG.md`.

**Last round:** all five findings are applied in the current text. The rewrite of FR7 that answered my second one now goes too far (finding 1).

**Premise:** it still holds, and most of the cost lines stand up:
- **FR3:** the claim that one deferred finding settles its whole report is true. `finding_resolution_refusal` judges each report as a whole unless the round holds a decline. A per-finding route already exists (`_declined_round_route`), so design should extend that one and not add another.
- **FR8:** `pre-push` is already a dispatched hook.
- **FR10:** `cwf-claude-settings-merge` already writes a CwF-owned deny list into every install, so this is one more entry and a test.
- **FR11:** `CWF::IO::display` already marks terminal escapes and reordering characters, and leaves ordinary non-ASCII text readable. It does not mark zero-width characters. If "hide" is meant to cover those, `$INVISIBLE_OR_UNASSIGNED` in `CWF::Common` already names the class. `CWF::Common::printable` is the wrong one to reuse, because it would also escape apostrophes and dashes in release-note text.

## Findings

1. **Fixing a security issue now triggers the release confirmation, and refuses an unattended release**

   Where: FR7 first bullet ("changed or removed … retired (shown with its task)"), FR6 and its sub-bullet, AC3.

   FR7 now lists every impact changed or removed, including issues retired as done and impacts that were raised. FR6 asks about everything listed and refuses when nobody is there. This has three effects:
   - A project that releases unattended is refused because it fixed a security issue.
   - The owner is asked at nearly every release that contains a security fix. Routine items then surround the few that matter, which weakens the confirmation FR7 exists to support.
   - It is wider than the owner was shown. The strike question described FR7 as "ratings lowered, and issues deleted without being done". The a- success criterion says "removed without being fixed". The plan's Decision line does not record the widening.

   Do: ask only about an impact lowered, taken off, or removed without being retired. Print retired issues with their task, but do not let them alone cause a question or a refusal. Leave raised impacts out, since FR4 or FR5 already shows the result. Whether an entry was retired can be read from its UID in the released version's changelog, which `backlog-manager` already indexes.

   What this loses: an issue falsely retired as done is printed but not confirmed. That loosens the control as now written, so put it to the owner. If the owner prefers to confirm retirements too, keep the text and record that choice.

   Grade: Useful, important

2. **A refused release tag can be mistaken for the last release, which hides earlier changes**

   Where: Terms ("The *last release* is the newest release the one being published descends from"), FR7, AC3 and AC4.

   A release is defined as a *published* tag, but no requirement or criterion tests that word. When the check refuses a push, the tag still exists in the owner's clone. The owner then commits a fix and tags the next version. If the check picks the newest local tag, it starts from the refused one. Everything lowered or deleted before that tag is then never listed for the release that does go out. This follows a normal refusal, so it is not a rare case. The obvious implementation (newest reachable local tag) has the fault.

   Do: add to FR7 that a tag never published is not a last release. Add an AC3 case: a release is refused, a later one is tagged, and changes from before the refused tag are still listed. Design then chooses how to know what is published. Asking the remote being pushed to is the direct way, at the cost of one network call on release pushes only.

   Grade: Correct, important

## Weighed and rejected

- **Dropping FR7's second bullet (current backlog against released version).** It is a second comparison beside the history reading, and is empty when the tagged commit is the current one. It is also what keeps a serious issue filed after the tagged commit from going unseen, now that only the released version's backlog refuses. Keep it.
- **Replacing the history reading with a comparison of the two end states.** It is cheaper, but misses an issue recorded and removed between two releases. The range is small: 10 commits touch `BACKLOG.md` since `v2.0.328`. The reading is worth its cost.
- **Moving FR9's rating pass to its own task.** The owner named it and confirmed all 377 entries. Without it the first releases pass with known issues.

```cwf-review
state: findings
findings: 2
security: 1,2
summary: The since-last-release list now includes issues properly fixed and retired, so fixing a security issue forces a confirmation and refuses unattended releases, wider than the owner was shown; and a release tag that was refused but still exists locally could be taken as the last release, hiding earlier lowered or deleted ratings
```