# Keep reviewers read-only after a manual install - Requirements
**Task**: 353 (bugfix)

## Task Reference
- **Tracker ID**: internal-353
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/353-keep-reviewers-read-only-after-a-manual-install
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Keep reviewers read-only after a manual install.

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
Correct over Simple, by about 3×: the limit applies without a file to look at, so a user has one more state to know about. Useful sets the scope: a limit that depends on how CwF was installed is not one a reviewer's safety can rest on. A user's own choice weighs more than CwF's shipped list, by about 10×: CwF shows and offers, and never changes a user's list unasked.

Owner's strikes: made; only the owner brings one back (see the last draft committed before this line). The owner struck nothing outright, but replaced FR2: "if there's a file there then tell the user what CwF would do and offer to merge the settings", now FR2 and FR6. Asked whether the install should go on writing the file, the owner chose "Stop writing it", now FR5. Asked what a list in the project's untracked file does when the user's file has none, the owner chose "Lay it on top", now in FR1.

## Definitions
- **The limit**: CwF's `agent-scope` tool-check. It refuses a Bash call by an agent whose type begins `cwf-` unless the call matches the permitted list. It judges no other agent.
- **The shipped list**: the permits in CwF's own code.
- **The user's file**: `~/.cwf/tool-check/agent-scope/settings.json`, for every project. The script install and `cwf-manage update` write a copy of the shipped list there once and never touch it again.
- **The project's untracked file**: `.cwf/tool-check/agent-scope/settings.local.json`. It is the user's too, for one project, and is laid over the user's file.
- **The project's tracked file**: `settings.json` in the same directory. It comes with a clone, so it may only narrow the list.
- **A list**: the `rules` key of a settings file, whatever is in it. A file may have none, for example one that only sets `activation`.

Three rules of earlier tasks are replaced, the first two by the owner's choice:
- Task 253's decision 1, that the list is "NOT embedded in code". Its reason, that users can change the list without editing code, still holds.
- Task 256's rule that the user's file is created once and never merged. Its reason, that a merge would bring back a permit that the user removed, is met in FR6: a merge runs only when the user runs it, and shows first what it would add.
- The "lockout guard" in the code, by the author's choice: a list with nothing enabled lets every call through. Its reason, that an empty list would shut the agents out, no longer needs it: the main agent is never judged, `off` is there, and the user would have to empty the list on purpose.

## Functional Requirements
### Core Features
- **FR1 — no user's file no longer means no limit** (named by the owner; security): the shipped list stands in for the list in the user's file whenever that file has none. That includes no file, no home directory, and a file that only sets `activation`. The project's untracked file is laid over it as it is over the user's list today: it may add, replace or disable single permits. `activation` in either file is followed, whether `enforce`, `observe` or `off`. The tracked file may narrow the list, not add to it or empty it.
  - *Dropped — purpose*: the fault itself. *Task*: everything
- **FR2 — a list in the user's file is used as it is** (named by the owner; security): it replaces the shipped list. A file that cannot be used still means that every judged call is refused.
  - A list with nothing enabled in it refuses every judged call. Today it lets every call through, so disabling the last permit would switch the limit off without a word. `off` becomes the only way to switch it off.
  - *Dropped — purpose*: a user could not narrow the limit. *Task*: little; most of it is today's behaviour
- **FR3 — the state can be seen**: the tool-check's own report (`--check`) shows that the shipped list is in force, and each permit in it. When nothing is enabled, it says that every judged call is refused, which files decide that, and how to get out of it. It does not call a disabled shipped permit useless.
  - *Dropped — purpose*: the report would say that no rules are in force while calls are refused, and would tell a user to delete the entry that FR6 asks for. *Task*: little; the report prints whatever list is in force
- **FR4 — the words match**: the documents and messages say when the limit is on, how to change the list, how to switch the limit off, and that deleting the user's file brings the shipped list back. They tell a user whose list was only in the project's untracked file that the shipped permits are now under it, and that a shorter list belongs in the user's file or needs the others disabled. Beside the advice to delete the file, and wherever an empty list is described, they say that this holds only in projects on this release or later: a project on an older CwF has no limit without the file, or with an empty list. This covers `tool-check-rules.md`, `INSTALL.md`, the glossary's "permit" entry, the `/cwf-init` and `/cwf-config` skills where they say that the tool-check ships with no rules, the installer's lines on the limit, the notice that is printed when the file is made, and the comments in the code that say there is no limit without a file or with an empty list.
  - *Dropped — purpose*: users would be told that no file means no limit, which would no longer be true. *Task*: small edits in several places
- **FR5 — the install stops writing the file** (the owner's choice): neither the script install nor `cwf-manage update` creates the user's file. One that is there stays. The installer's "not set up on this host" lines go with the write, since they have nothing left to report. A user who wants a list of their own makes the file with the command that exists today.
  - *Dropped — purpose*: each new install would again be left with a copy that goes out of date. *Task*: less code in the installer
- **FR6 — CwF shows what it would change in the user's file, and offers to merge** (named by the owner; security): when the user's file has a list that lacks a shipped permit, or has one with a different pattern, the user is told which, how to have the shipped ones merged in, and how to decline.
  - The user is told at each script install, `cwf-manage update` and `/cwf-init`, until nothing differs. This replaces the drift report that the install prints today, which names the same permits but leaves the user to edit the file. When nothing differs, nothing is said.
  - Only the pattern counts, since it alone decides what may run. A difference in the guidance text is neither named nor merged. A shipped permit counts as missing if the check would not load the file's entry for it, for example because it has no guidance text.
  - A merge adds the missing permits and replaces the ones that differ. It leaves alone the user's own permits, a shipped permit that is in the file as disabled, `activation`, and every other key.
  - To decline for good, the user puts the shipped permit in the file as disabled, with their own version, if they want one, under another name. It is then settled.
  - The shipped list belongs to the project's copy of CwF, and the user's file to all projects, so a project on an older CwF can offer an older pattern. The message names the CwF version that makes the offer, does not call it an update, and does not say why the file differs.
  - Only the user runs a merge. An agent's Bash call that names it is refused, as for CwF's other owner-only commands, and `/cwf-init` shows the offer and does not take it up.
  - A merge refuses wherever making the file does today: under `sudo`, or when the home directory or a directory on the way is unsafe. It writes the whole new file or nothing, readable by the user alone, and writes nothing if the file changed since it was read. With no file, or one without a list, it writes nothing, says that the shipped list is in force, and exits zero. A file that cannot be used, or whose `rules` is not a list, is reported, not merged.
  - Under `sudo`, an install or update skips the comparison with one line that says so, since the file it would read is another account's, and completes.
  - What is printed names only CwF's own permits. The user's own are never shown, since the output can reach an agent.
  - *Dropped — purpose*: a user who has the file would be told of a difference, as now, and would have to edit JSON by hand to take it. *Task*: about a third of the work

## Non-Functional Requirements
None. The check reads the same files as before, and the comparison runs only at install, update and init.

## Constraints
- The permits in the shipped list do not change here. No pattern has changed so far. One permit, `mdr-frontmatter`, was added in Task 256, after the command that makes the file, so a file made before that lacks it without an edit by its user
- A permit that a later release drops from the shipped list cannot be told from one of the user's own, so a merge leaves it in the file. None has been dropped so far
- The main agent, and agents that are not CwF's, are not judged
- The limit works only where Claude Code has CwF's hooks registered, as now. A manual install gets them from `/cwf-init`, and a clone has them if the project committed `.claude/settings.json`

## Backlog
This task closes "A seed-rule change never reaches an already-seeded operator, and nothing detects it" (FR5, FR6) and "Installer's seeder-absent path logs NOTE where the refusal path logs WARNING" (FR5 removes both paths).

It leaves open "agent-scope drift report never reports activation, so a disarmed host looks clean forever": the report it describes is replaced, but nothing yet tells a user unasked that the limit is off. The entry gets a note.

## Decomposition Check
No signal triggered: one check, its report, one command and their documents.

## Acceptance Criteria
- [x] AC1 (FR1): after each manual install method and `/cwf-init`'s settings step, with a home directory that holds no CwF files, a `cwf-` agent's Bash call outside the shipped list is refused and one on it is not
- [x] AC2 (FR1): the same in a fresh clone, and with `HOME` unset
- [x] AC3 (FR1): with no list in either file, `off` lets every call through, `observe` lets it through and records what it would have refused, set in either file; and the tracked file narrows the shipped list and can neither add to it nor empty it
- [x] AC4 (FR1, FR2): a list in the user's file admits its own permits and none of the shipped ones. The project's untracked file adds one permit, replaces one and disables one, over the user's list and, with no user's list, over the shipped one, and the other permits stay
- [x] AC5 (FR2): an empty list and one with every permit disabled refuse every judged call, and an unusable file does too
- [x] AC6: the main agent and an agent that is not CwF's get no answer from the limit, with and without a file
- [x] AC7 (FR3): the report names the shipped list and prints its permits when it is in force, says that every judged call is refused when nothing is enabled, and has no "stale" line for a disabled shipped permit
- [x] AC8 (FR4): the documents and messages describe what the tests show
- [x] AC9 (FR6): for a file that lacks one shipped permit, has another with a different pattern, a third with different guidance only, a fourth disabled, a fifth without guidance text, and one of the user's own: an install and an update name the first two and the fifth and nothing else, with the CwF version, the merge command and how to decline, and leave the file as it was. After the merge those three are as shipped, the rest of the file is unchanged, and only the user can read or write it. The next install says nothing, and a second merge changes no byte. A merge with no file, or with one that has no list, writes nothing and exits zero
- [x] AC10 (FR6): a missing permit put in as disabled, and a changed one kept under another name beside its disabled shipped name, are no longer named and are not merged; the renamed one admits its calls and the disabled ones do not
- [x] AC11 (FR5): a script install and an update on a home directory with no CwF files write nothing there for the limit
- [x] AC12 (FR6): a merge under `sudo`, with an unsafe home directory or an unsafe directory on the way, with an unusable file or one whose `rules` is not a list, with a file that changed since it was read, or with a result over the size limit exits non-zero, says why and leaves the file byte for byte as it was
- [x] AC13 (FR6): an install, an update and `/cwf-init` each report an unusable user's file, say that reviewers' calls are refused until it is repaired, and complete; under `sudo` an install and an update say that they skipped the comparison, and complete
- [x] AC14 (FR6): an agent's Bash call that names the merge is refused, and `/cwf-init`'s text tells the agent to show the offer and not run it

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The acceptance criteria are met; see `g-`.

## Lessons Learned
The owner's own words for a requirement were shorter than the draft, and covered more.
