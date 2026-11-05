<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 303
     Window start: 19aba90f7c2df8d628729d927a33e824f346e130   Run key: 19aba90f7c2d-1791924205
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

I reviewed the robustness of `b-requirements-plan.md` for Task 303, requirements round 2. I read the current plan, my round-1 report, the round-2 changeset, INSTALL.md § "Format v2.2: migrating task trees" and the v2.0/v2.1 phase lists in `.cwf/docs/workflow/workflow-steps.md`.

**Round-1 findings: all eight are fixed in the current file.**
- AC1 now has to pass on a fresh scratch repository running the final code.
- A run that needed a hand fix does not count.
- FR2 names the trees the scratch repository must hold.
- FR11 forbids editing a migrated record after its mechanical commit.
- FR8 now covers phase status.
- "Tree" is defined per task directory.
- AC4 now checks every changed line, not a sample.
- FR10 stops work at a failure.
- NFR5 now requires recovery by re-running.

**New findings:**

1. **FR9's list of allowed changes cannot hold a v2.0/v1.0 conversion, or FR7's record (FR6, FR7, FR9, AC4).** FR9 and AC4 accept only changed lines that are headers, review blocks, rounds or migration records.
   - Moving a v2.0 tree to v2.2 changes its phase files, not just lines. In v2.0 the testing plan is `f-testing-plan`, while v2.1 and later have `e-testing-plan` plus new f- and g- phases. So either FR6 ("no tree excluded") or FR9/AC4 has to give way.
   - FR7's "one stated place" for trees without a migration record also fails FR9 if that place is inside the tree.
   - The Constraints leave how v2.0/v1.0 trees are fixed until after 303.2. FR9 and AC4 are fixed now, so the clash would only show up in 303.3.
   - Fix: say which structural changes count as format changes for a tree with no migration record (renamed or added phase files), or say that the owner's per-class decision (FR6) also sets the FR9 check for that class. And state that FR7's record for trees without one sits outside the tree, or add it to FR9's list.

2. **FR2's expected outcome for the v1.0/v2.0 subtask is not stated (FR2, AC1).** FR2 requires one v2.1 tree with a v1.0 or v2.0 subtask, then says "every one of them is at v2.2".
   - With "tree" defined per directory, the subtask is a separate tree. INSTALL.md says such subtasks are "left as they are and listed".
   - Read one way, FR2 demands something the shipped instructions cannot do. Under FR1 ("only the shipped instructions") and AC1 ("no hand fix"), AC1 could then never pass.
   - Read the other way, the subtask's outcome goes unchecked.
   - Fix: state that the parent reaches v2.2 and the subtask is left unchanged and appears in the migration's listing. That is the shipped behaviour, and it is the edge case the fixture exists to test.

```cwf-review
state: findings
summary: the "only format lines change" rule and its acceptance check leave no room for converting v2.0/v1.0 trees (phase files are renamed or added) or for an in-tree change record, so either "no tree excluded" or the check must give way; the scratch fixture's old-format subtask has no stated expected outcome, so the upgrade acceptance either cannot pass or checks nothing
```