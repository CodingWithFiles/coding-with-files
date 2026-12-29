<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 352
     Window start: 1573ac5d0acd608ac4b55e9b7410be32937efb08   Run key: 1573ac5d0acd-1798565316
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — important; one signature, and the two rows merge

## What I checked

**Prior context.** I read `a-task-plan.md` in full. No earlier reviewed phase exists.

**Read in full:** the plan, the previous improvements report, the changeset and the backlog entry.

**Read in part:**
- `cwf-claude-settings-merge`: lines 730-1130, plus a grep of the rest.
- Its test: TC-4 to TC-7.
- `sandboxing.md` and its supplied history: by grep only.

**Last round's two findings.** Both are applied in the current file. The evidence rule is stated in a table, and the repeated line is accepted with two ways to end it.

**Problem in one sentence.** The merge must keep `Read(...)` denies and `sandbox` settings that CwF did not write, and still remove those it did, older installs included, with only the settings file as evidence.

**Moving parts:** the ownership table, removal of what is no longer wanted, printed lines, one wrong-type rule, and two document edits.

**Is there anything extra?** No.
- **Escaping:** the script already has a `display()` helper, used for `env.PERL5OPT`, so it needs no new part.
- **Printed lines:** they reuse the form of the existing `removed stale CwF permission` lines.
- **Record file:** the owner declined one. It would not help existing installs either.

**Smaller options I weighed, which lose:**
- **Delete the clearing code.** It fails FR2.
- **With the feature on, overwrite a wrongly typed value and print it, instead of stopping.** This saves one error path, but it discards the user's content. Stopping also matches how the script treats a malformed config block.

One row of the ownership table is wider than the evidence supports.

## Findings

1. **A complete set is judged CwF's even when the file shows that CwF's feature did not write it**

   Where: Definitions, first table row ("a complete set | CwF's"), and its effect on FR1, FR3 and AC1.

   What is wrong: the plan says the feature always writes both keys, and `reconcile_sandbox` confirms it. It writes `enabled` and `failIfUnavailable` together, before any path. A complete set in a file without both keys is therefore not the feature's unedited output. The table still judges that set CwF's.

   Example, with CwF's feature never turned on: a user has `sandbox: {enabled: true, filesystem: {denyRead: ["~/.ssh"]}}`, with `Read(~/.ssh)` and `Read(~/.ssh/**)` in the deny rules. The next update removes all three path entries and keeps `enabled`. That is the fault this task exists to fix, now with a printed line. The owner's "remove and say so" answer covers entries that the feature also wrote, which is not this case. AC1 does not catch it, because its blocks hold no complete set.

   What to do: make both keys a condition of the first row, so there is one signature. Both keys (`enabled` true) with at least one complete set means those sets and the two keys are CwF's. A complete set without both keys is the user's. The third row then says the same thing, so the two rows merge. Add a case to AC1: `enabled` alone plus a complete set survives with the feature off.

   Trade-off: if someone hand-edits CwF's block, by deleting `failIfUnavailable` or setting `enabled` to false, CwF's old sets stay when the feature is turned off or a path leaves the list. Those rules are visible and can be deleted, and the plan's own 10x preference is for keeping. Files that nobody edited still clean up fully, so FR2 and AC3 hold.

   Grade: Correct, important

```cwf-review
state: findings
findings: 1
summary: a path's deny-read entry plus its two Read rules is judged CwF's even when the file lacks the two sandbox keys CwF always writes with them, so a user who never turned the feature on still loses those rules at an update; requiring both keys fixes it and merges two table rows
```