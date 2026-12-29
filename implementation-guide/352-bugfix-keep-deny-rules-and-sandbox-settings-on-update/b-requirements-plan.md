# Keep deny rules and sandbox settings on update - Requirements
**Task**: 352 (bugfix)

## Task Reference
- **Tracker ID**: internal-352
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/352-keep-deny-rules-and-sandbox-settings-on-update
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Keep deny rules and sandbox settings on update.

## Standing Requirements
<!-- These come first, in every task, and outrank this task's own requirements.
     Don't reword, reorder or delete them; your own go below, from FR1. A task
     may state different weighting factors, with a reason, in its own
     requirements; it does not edit this block.
     They belong to the project. To change them everywhere, edit
     .cwf/docs/conventions/standing-requirements.md, which also says how to
     apply them (existing code, goal ownership, security). Changing them here
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not steps to carry out. -->
Four objectives, in order. Each is roughly 3–30× less important than the one
before; the factors cannot be measured, so treat them as fudge factors and salt
to taste. A decision says which objectives it trades against which, and roughly
by how much.
**Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
**Correct** — Does it work and give the right result? Security is part of this.
**Simple** — Is it simple to understand, and simple to use?
**Efficient** — Least code, least maintenance, least run time.

**A solution no more complex than its problem.** State the problem, constraints included; a solution more complex than that is probably wrong. Precedent does not change this. We keep doing things the way we have (code, data and record shapes, conventions, and the methods we work by, CwF's own included) only while the evidence supports it. Evidence against includes code that exists only to manage a pattern's own side effects, repeated defects of one class, and cost that grows with each new instance. Consistency is a benefit weighed under Simple, never a substitute for judging the pattern.


## Trade-offs
Correct over Efficient, by about 3×: telling CwF's entries from the user's needs more code than clearing by shape, and clearing by shape loses the user's protections. Where nobody can say who wrote an entry, keeping it is preferred to removing it, by about 10×: a kept entry is seen and can be deleted, and a removed one leaves the user less protected than they think.

Owner's strikes: none

## Definitions
All of these are about `.claude/settings.json`, the file CwF's settings merge rewrites on every install, init and update.
- **The feature**: CwF's own sandbox feature, set by the `sandbox` block in `cwf-project.json`. It is off by default. The block is there in a new project too, so its presence does not show that the feature was ever on.
- **A set**: what the feature writes for one path `p` on its list: `p` in `sandbox.filesystem.denyRead`, and the deny rules `Read(p)` and `Read(p/**)`.
- **The two keys**: `sandbox.enabled` set to true and `sandbox.failIfUnavailable` set to true or false. The feature always writes both.

**Who wrote an entry** is judged from git, as the owner proposed. The commit that last changed `.claude/settings.json` holds that file and the `cwf-project.json` beside it. Together they show what CwF wrote: the feature was on in the one, and its entries are in the other. That is the **last record**.

| Last record | Judged CwF's | Judged the user's |
|---|---|---|
| the feature was on, and the committed settings hold both keys | the two keys, and the set of each path then listed whose whole set the committed settings hold | everything else |
| anything else: the feature off, no merge had run, no repository, or the file never committed or no longer in git | nothing | everything |

An entry that both the user and the feature wrote is judged CwF's (FR1). The user's own entries are also judged CwF's, and so can be removed, when they make up what CwF would have written (both keys, and a whole set for a listed path) and the settings file is committed while the committed `cwf-project.json` has the feature on. That happens when:
- the feature is turned on and committed, but no merge runs
- after a removal, the settings file is committed without `cwf-project.json`, and the entries are put back and committed too

Git cannot tell these from CwF's writing. The removal is printed, and the output asks for both files to be committed.

The other errors are towards keeping. CwF's entries stay when:
- **they were never committed**: the feature is turned on, merged, and turned off again before a commit, or a path is added and taken off again in the same way. Today's merge clears these, so this is a step back, accepted because the alternative is a record file
- the feature is turned off and that is committed together with another change to the settings file, before any merge
- the two files were committed apart, or a shallow clone's oldest commit is newer than the change

FR3's line for kept keys covers these when the feature is off. A path that stays behind while the feature is on is not printed.

The `Edit` and `Write` denies on CwF's trust files, transcripts, owner scripts and run records are CwF's too. They are written with the feature on or off, and this task does not change them.

## Functional Requirements
### Core Features
- **FR1 — the user's entries stay** (named by the owner): a merge leaves entries judged the user's as they were, in value and in order, with the feature off, with it on, and when it is turned on or off. A project where the feature was never on loses nothing, at any merge. Two limits:
  - while the feature is on, FR4 decides the two keys
  - an entry that the user had and the feature also wrote goes when the feature lets go of it, and is printed (FR3). The owner chose this over keeping it
  - *Dropped — purpose*: the fault itself. *Task*: everything
- **FR2 — CwF's entries still go**: when a path leaves CwF's list, or the feature is turned off, a merge removes the entries judged CwF's that are no longer wanted. This holds for a file that an earlier release wrote.
  - *Dropped — purpose*: a user who turns the feature off would still have it on, and Claude Code can refuse to start because of it. Today's behaviour gives this, so losing it is a new fault. *Task*: the hard half; without it the fix is to delete the clearing code
- **FR3 — nothing is lost or left unsaid** (security): a merge prints one line for each `Read(...)` rule or `sandbox` setting it removes or changes. With the feature off, it prints one line if both keys are in the file after the merge, since CwF may have written them. With it on, the existing `sandbox: on` line also says to commit both files.
  - After the removals, one line says how to keep such an entry as one's own: commit both files, then add it back to `.claude/settings.json`, where it now stays.
  - The line for kept keys says that they were kept, and that they, their `denyRead` list and their `Read(...)` rules can be deleted if they came from CwF's feature. It comes back at each merge while the keys are there, which is accepted because few users set `failIfUnavailable` themselves.
  - The lines go to standard output, which `/cwf-init` relays, in the form of the existing "removed stale CwF permission" lines, `--dry-run` included. Text from the file is escaped, so an entry can neither break its line nor forge another.
  - *Dropped — purpose*: a wrong judgement in either direction would be silent, which is how the present fault stayed unseen over many releases. *Task*: a few lines of output
- **FR4 — CwF's settings win while its feature is on**: `enabled` and `failIfUnavailable` follow `cwf-project.json`, as they do today, whatever the user's file held.
  - *Dropped — purpose*: a user who turned the feature on could be left without it by an old `false` in the file. *Task*: nothing; it is today's behaviour, stated because FR1 could be read against it
- **FR5 — the documents match**: `.cwf/docs/sandboxing.md` says which entries are CwF's, what happens to the rest, and what the printed lines mean. It says how CwF tells its own from the user's, and to commit both files after a merge that changes them; and that, if the feature was tried out and turned off without a commit, restoring the committed settings file and merging again clears it. It says that other `sandbox` keys are kept while the feature is on and can weaken it, naming `allowRead`. `INSTALL.md` says what an install or update does to the settings file, and its commit step for an update takes in `cwf-project.json`.
  - *Dropped — purpose*: `sandboxing.md` would go on telling users that CwF rewrites this part of the file, which would no longer be true. *Task*: two short edits

## Non-Functional Requirements
None beyond FR3. The merge is short-lived and runs a few times in a project's life.

## Constraints
- `settings.local.json` is the user's and is not written
- A settings file or `cwf-project.json` that is not valid JSON still stops the merge with an error, as now
- A `sandbox`, `filesystem` or `denyRead` value of the wrong type is left alone with the feature off, and the rest is still handled. With it on, the merge stops before writing anything, with an error that names the key
- A second merge with nothing changed in between leaves the file byte for byte the same

## Decomposition Check
No signal triggered: one function, its test and two documents.

## Acceptance Criteria
- [x] AC1 (FR1): with the feature never on, these survive `install.bash`, then the init commands, then `cwf-manage update`, with the settings file committed or not: `Read(./.env)`; a `sandbox` block with `enabled` alone; and the two keys with a whole set and a further key
- [x] AC2 (FR1): with the feature on, a user's own `Read(...)` rule, own whole set for a path CwF does not list, and another `sandbox` key survive; they still survive after the feature is turned off
- [x] AC3 (FR2): from a committed file that the feature wrote, taking a path off the list removes its set, and turning the feature off removes the sets and the two keys. Each is tried with the change to `cwf-project.json` committed before the merge and not, once with a file that release v1.1.257 wrote, once with an empty list, and once with a non-ASCII path
- [x] AC4 (FR1, FR3): a user's `Read(~/.ssh)` and `enabled: true` that the feature also wrote are removed when it is turned off, and each is named in the output. Once both files are committed, the same entries put back by hand survive the next merge, whether they have been committed or not
- [x] AC5 (FR1, FR3): both keys and the sets are kept, and the line for them is printed, with the feature turned off and: it was turned on and merged but not committed; no merge ran while it was on, the entries being the user's and the settings file not committed in that time; the settings file has been taken out of git; or git's location variables point at another repository whose record says on
- [x] AC6 (FR3): a run that removes or changes nothing, with both keys absent or the feature on, prints no new line, a user's own `Read(...)` rules and `sandbox` settings being present
- [x] AC7 (FR3): an entry with a newline and a control character in it prints as one escaped line; `--dry-run` prints the same lines as "would"
- [x] AC8 (FR4): a hand-set `failIfUnavailable: false` is replaced by the knob's value while the feature is on, and the change is printed
- [x] AC9: each wrongly typed value named under Constraints survives with the feature off and a last record that says on, and with the feature on gives the error and an unchanged file
- [x] AC10 (FR5): the two documents describe what the tests show

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
AC1 to AC10 are met; see `g-`.

## Lessons Learned
Check the premise of a question against the code before putting it to the owner.
