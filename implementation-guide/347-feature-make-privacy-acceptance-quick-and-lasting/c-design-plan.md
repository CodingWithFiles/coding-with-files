# Make privacy acceptance quick and lasting - Design
**Task**: 347 (feature)

## Task Reference
- **Tracker ID**: internal-347
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/347-make-privacy-acceptance-quick-and-lasting
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for Make privacy acceptance quick and lasting.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
<!-- See `design.md`, "Existing code". -->
- `cwf-privacy-accept`: changes — the `--id/--glob/--reason/--all-paths` form goes. With no option the
  command goes through the findings of the last ask; `--tap` is the same for an answered question. The
  baseline form stays, and shares everything after the scan. Revoke stays
- `cwf-privgrep` (glob matching): stays — changing how `*` is read would widen recorded entries (FR7).
  Around it the scanner changes: it reads one new scope, for one message; it gains a read-only command,
  `places`; its own `baseline` command, which writes the record before the owner has confirmed, goes; and
  its three `fix` texts that say "accept it" say only how to fix, as the ask now words the choices
- `CWF::Privacy` (the privacy step's ask lines and recorded acceptances): changes — it words the choices,
  writes and reads the note of the last ask, and only ever adds to the record
- the two privacy reviewer agents: change — one sentence each (FR5)
- the docs and skills that relay the ask: change — they put the question of D4 and give the three cases for
  a message. The glossary's "acceptance record" entry and the headers of the two scripts, which describe a
  scope as a path glob the owner judged generic, change with them
- their tests: change — those of the removed forms are rewritten
- `cwf-privacy-check` and `cwf-history-scrub` (found here, not named by a-): change — the text of their
  asks; each also leaves the note of D3
- the tap gate, `CWF::ToolCheck::Plugin::OwnerTap` and its hook (found here): changes — it takes a second
  kind of question, D4; `TrustFiles` denies the agent `cwf-privacy-accept`
- `CWF::Seal` (found here): changes — the review check and the squash check pass over added acceptances, D9

### D1: Two choices, three scopes in the record
- **Decision**: always fine is recorded as `**`. Just this once is recorded as the file's own path, or, for
  a message, as `:message:<hash>`. The owner never types a scope.
- **Rationale**: `**` already matches every path and the scanner's name for any message, `:message`, in
  this version and in older installs. The fault was `*` being accepted as "every path". A commit that does
  not exist yet has no id, so the message's own hash names it.
- **Trade-offs**: `Useful` over `Simple`, by one new scope: without it an owner can accept a finding in
  every message or in none. An older install reads it as a path that matches nothing, so the finding is
  raised there, never hidden. The loss is a new middle scope, such as one directory; those already recorded
  and vouched for go on working.

### D2: The hash of a message
- **Decision**: the first 16 hex digits of a keyed hash of what `git stripspace --strip-comments` makes of
  the message, once it is cut at the scissors line. The key is the scanner's own, as for a finding's id,
  with a prefix that keeps the two kinds apart.
- **Rationale**: git cleans a message between the check and the commit, and the hooks see it at different
  stages; its own clean-up gives the same text at each. `CWF::Seal` already does this in the same hook. The
  hash is keyed because that of a short message could otherwise be guessed at after a scrub.
- **Rejected**: a clean-up rule of CwF's own. An earlier version of this plan had one, and it missed that
  git joins blank lines.
- **Trade-offs**: `Correct` against `Efficient`: one git process for each message that holds an acceptable
  finding, and none for the rest of history. Two messages that differ only in a comment line count as one;
  the waiver covers one finding's id, so nothing else in such a line is hidden.

### D3: Every ask leaves a note of its findings
- **Decision**: the privacy step, the commit check and the history rewrite each write what they ask about to
  one fixed file in the repository's git directory for that work tree: for each finding its id, rule, kind,
  places, and the scope for just this once. The history rewrite writes it in the original repository, where
  its findings are answered. That is the one thing it writes there, and its promise to write nothing there
  is reworded to say so. The next ask replaces it. Acceptances are given only for
  findings in the note.
- **Rationale**: an answer then needs only an id and a choice, so nothing long is pasted. For a message not
  yet committed it is also the only source, as CwF's own commit helpers have deleted the message by then.
- **Rejected**: a copy of the message (the owner saw no use for one, and it could hold private text); a file
  of answers written by the agent, which an earlier version of this plan had, and which the note replaces.
- **Failure**: the ask stops the step as it does today whether or not the note is written. The old note is
  removed first, so a failed write leaves none, and the ask then says why, in place of the question. An
  absent or malformed note refuses with "run the stopped step again, then answer". So does an answer to an
  earlier ask: the question ends with a digest of everything noted for its finding, places not shown
  included.
- **Reading it**: each value must have the exact form of its field, and the rule must be one the scanner
  lists. A session that writes the note can then choose between true wordings but not add one of its own.
- **Trade-offs**: `Simple` over `Correct`, within a bound: a session could write that file. For a place that
  the scanner can read, the rule, kind and scope are taken from a new scan (D5) and must agree with the
  note. For a message not yet committed the note is all there is, so the question and the list say: "The
  rule and id are as noted when the commit was refused. CwF cannot check them again, as the message is not
  kept." That is worked out from the place, not read from the note, and it comes before the choices, because
  always fine would then rest on the note too.

### D4: The owner's answer to the question is the acceptance
- **Decision**: the tap gate, which runs a waiver on the owner's Yes, takes a second kind of question. Each
  finding is one question with the choices `Always fine`, `Just this once` and `No`; a dialog holds up to
  four. When the owner submits it, the hook gives the answers to `cwf-privacy-accept --tap`, which records
  them.
- **Rationale**: the owner's direct answer is the decision, and asking for it again in a terminal adds
  nothing. The gate already does the hard part: it refuses a question sent with its answer filled in, and it
  runs outside the sandbox, where the ledger can be written.
- **Rejected**: a method of its own, which would be a second copy of that part. An ordinary question
  followed by a pasted command, which asks twice.
- **Trade-offs**: `Useful` and `Simple` over `Correct`, within a bound. What is lost is the typed phrase. In
  its place: the agent is denied the command, as it is `cwf-seal waive`, though a script can still get round
  that rule, as it can today; in a trusted setup the sandbox
  keeps it from the ledger; and the part of the question that matters is CwF's own text, compared word for
  word before anything is recorded. The agent's explanation above that part can still mislead, as it can for
  a waiver.

### D5: The scanner says what is at a place
- **Decision**: a new scanner command, `places`, scans the named places with no acceptance record applied.
  The accept command runs it on the places in the note.
- **Rationale**: with the record ignored, an entry that is already there cannot hide its own finding
  (FR2, FR7). A scan of the whole tree takes about a minute here, too long for a hook with a limit of a few
  seconds, and a list of every path in history a third of a second; so only the content of the named places
  is read.
- **Trade-offs**: `Correct` over `Simple`, by a new command, against the `baseline` command that goes.

### D6: One function words the choices
- **Decision**: `CWF::Privacy` turns a noted finding into its text: the ask, the question's fixed part, the
  comparison after the answer and the terminal's list all use it. The clean-up of the tree has no ask.
- **Trade-offs**: `Simple`: one function, against copies that would drift.

### D7: A flagged message can be reworded or waived
- **Decision**: the ask for a message says first how to reword it, then gives both choices. The three cases
  (no commit yet, the last commit, further back or pushed) go in the section of `checkpoint-commit.md`
  that the skills already point to.
- **In a history rewrite** just this once holds only if the rewrite leaves that message as it is. If it
  changes it, a commit id in it for example, the rewrite's own check fails, after the whole run and on every
  later run. The rewrite's ask and that failure both say so, and that always fine or a reworded message is
  the way through.
- **Rejected**: carrying the waiver to the changed message. The rewrite would then record an acceptance that
  the owner did not confirm.
- **Trade-offs**: `Useful` over `Simple`: rewording is the usual step and the owner decides whether it is
  enough. No code tells the cases apart, because the check cannot see how far back a finding is.

### D8: An entry that the ledger does not hold
- **Decision**: two cases, as the code already has them.
  - The ledger is not trusted (the sandbox is off, or the file denies are missing): the ask gives the
    remedy for that, as today, and never says to remove a line. The accept command refuses for the same
    reason before anything is confirmed, so an owner is not sent round in a circle.
  - The ledger is trusted and lacks the entry: the owner removes the line and stages the file, or, for the
    history rewrite, commits it. If its finding is then raised, the owner answers that.
- **Rejected**: an answer that confirms the entry as it stands. It needs a search over the entry's scope,
  and it could vouch for a wide entry that a session had written.
- **Trade-offs**: `Correct` and `Simple` over `Efficient`: the stopped step runs once more. After a lost
  ledger, always-fine answers and those for messages are given again as their findings are raised; the
  baseline form restores only entries for one file, once the lines the ledger lacks are out of the record, as
  an entry there hides its finding. The ledger's repair message says so.

### D9: An added acceptance is not unreviewed work
- **Decision** (the owner's): the closure gate, the squash's comparison of trees and the check of what a
  retrospective seal may sign off pass over a change to the acceptance record that only adds entries the
  owner made. All three ask one function. Any other change to it counts as before: a line removed or
  altered, or an added line that is not itself an entry, such as a comment. A repository's first entry
  counts as an addition to an empty record.
- **Rationale**: an answer stages the record. In `f-`, `g-`, `j-` and at the squash that would make the retried
  commit differ from what was reviewed, so the commit just waived would be refused by another check.
- **Where the control is**: closure and the squash ask the owner's ledger for the whole line, its reason
  included, because no reviewer reads it. That is stricter than the commit check, which lets an owner edit a
  reason. A line it does not hold, or a ledger that is not trusted or cannot be read, makes the change
  unreviewed work. So an entry committed with the hooks switched off is still held.
- **By the form of the entry alone**: a closure made earlier, as it may be judged on a machine without that
  ledger, and a retrospective seal, so that a committed seal reads the same everywhere. The retrospective's
  own closure asks the ledger for every line added since the last seal before the retrospective's.
- **Trade-offs**: `Useful` over `Correct`, slightly: no reviewer looks at an added entry. The owner has,
  which is the stronger check.

### Technology Stack
- Core Perl, as the files changed; no new dependency.

## System Design
### Component Overview
- **`cwf-privgrep`**: finds, hashes and matches. It no longer writes the record.
- **`cwf-privacy-accept`**: verifies the privacy code and the scanner, gets findings (from the note and
  `places`, or, for the baseline form, from the ordinary tree scan), takes the choices, then refuses or
  records, by one path for every form.
- **`cwf-privacy-check`, the privacy step, `cwf-history-scrub`**: stop as today, print the choices, and
  leave the note.
- **`CWF::Privacy`**: the wording, the note, and recording. `record_acceptance` only ever adds: to the ledger
  and then to the record, each distinct line that is not already there, byte for byte. Every acceptance is then
  an addition, as D9 needs, and what is recorded is always the reason the owner saw. The ledger comes first,
  where it came last before: a write cut short then leaves nothing in the record to hide the finding or to
  hold up a review, and answering again completes it, whatever reason is given. The `record` option goes.
- **The tap gate**: before the owner sees the question, checks its form, and its fixed part against the note,
  so a miscopied one costs the owner nothing. After, passes on the answers. It judges no finding.
- **Reviewer texts**: `cwf-agent-shared-rules.md` holds the placeholder form, and the exception that a
  privacy report's summary names the kind of knowledge and not the fact. Each privacy agent says neither
  to quote nor to restate. The Author Response section of `plan-review.md` says the same for a response.

### Data Flow
Waiving one commit message:
1. The commit is refused. The ask shows the finding, suggests rewording, and prints the question's fixed
   part. The note is written.
2. The agent puts the question. The owner taps `Just this once`.
3. The hook runs the accept command, which compares the fixed part with the note, records
   `:message:<hash>` for that id, and stages the record. The agent is told what was recorded.
4. The same commit is run again. The hash matches, and it goes through. The entry is committed with it.

A finding in a file goes the same way, with a scan of the file at step 3. In a terminal, the owner runs
`cwf-privacy-accept`, which asks for each noted finding's choice and reason, shows the list, and takes one
typed confirmation.

## Interface Design
### The question
At most four questions in the call, all of this kind, one for each id:
- text: the agent's explanation, then a line `Reason: <text>`, which is what will be recorded, then the fixed
  part exactly as the ask printed it: the id, the rule, the places (the first three, and a count of the
  rest), the sentences of D3 where they apply, what each choice covers, and the digest. It runs to the end
  of the text;
- choices: exactly `Always fine`, `Just this once` and `No`; without the second where the ask does not offer
  it. A choice's description is empty or CwF's own words for that choice, and the header is `Privacy`, so
  nothing the agent wrote is on what the owner taps;
- a question is of this kind if it holds `Privacy finding` directly followed by an id, or offers either of the first two
  choices. If it then breaks a rule it is refused before the owner sees it, so an answer is not lost to a slip
  in the form. An ordinary question about a reviewer's privacy finding is not of this kind. The answers must
  match the questions one to one;
- the other rules of the present form: one answer, plain fields only, no invisible characters. Its limit of
  700 characters applies here to what the agent writes, for each question. The fixed part is not counted:
  some 4,000 paths in this repository are longer than 140 characters, and the longest is 282.

`No` records nothing for that finding: it is to be fixed. If any answer is in the owner's own words, or
carries a note, nothing is recorded for any, and the agent reads it as the owner's message.
`Just this once` for an id with several places covers each of the places noted, by one entry each.

### The place
The text the scanner prints for a finding, given to a caller in a new JSON field, `place`:
- a file's path, from the top of the repository, with any private term masked as it is printed today;
- `message <hash>` for a message not yet committed;
- in history, `<path> (<blob>)`, `<ref>:<path> (<blob>)` or `<ref> (<blob>)` for content, and
  `commit <id> message` or `tag <id> message`.

A second new field, `once`, holds the scope that accepts the finding just this once: the path, or
`:message:<hash>`. It is null where no scope can: a blob that a ref names directly, or a file whose name
holds a wildcard or a private term, begins with `:message`, or is not plain text that prints as it is and
that the record can hold. The baseline form uses the same field.

### `cwf-privgrep places`
- Input: the places, NUL-separated. Output and exit codes are those of the other scans.
- A place is compared with every name the scanner could print for an entry, never parsed or opened as
  given. Files come first, tracked and untracked but not ignored, in the index and in the working copy; a
  submodule is a name with no content, as in the other scans. A working copy that cannot be read is a
  warning. History's list, the one the history scan makes, is made only when a place is not among them.
- The contract version goes from 2.0.0 to 3.0.0: two new fields, one command more and one fewer. The
  existing version check refuses an older external scanner before it scans anything. That stops such an
  owner's commits until the scanner is updated, against asks they could not answer. A finding without
  either field is a broken scanner, as one without an id is.

### What refuses an answer
With nothing recorded for any finding, and naming each failing one by its id:
- an id that is not in the note, or that the scanner no longer finds in its places;
- a fixed part that differs from CwF's own text for that finding;
- a finding whose kind is `clear`: it is to be fixed;
- just this once where one of the finding's places has a null `once`;
- a reason that is empty or holds an invisible character;
- a ledger that is not trusted or cannot be read, or a record that does not parse.

### What the owner is told after
What was recorded, and how to go on. The record is staged, so the refused step is run again as it was; a
review round in `f-` or `g-` needs it committed first, with `cwf-seal work`. In the terminal form also: a
commit limited to named paths must name the acceptance record too, as git otherwise leaves it out and the
check does not see it. The agent may not name that file, so it is told to commit without naming paths.
When the hook fails or runs out of time, the owner's route is the terminal form, `cwf-privacy-accept` with no
option. A write that was cut short takes no effect, and answering again completes it.

The terminal form offers `No` as well. An answer may be given again; it adds nothing unless the reason differs.
Just this once for an id that is already always fine is recorded, and the result says that the wider entry
still stands and how to end it: `--revoke`, remove its line and stage the file, then answer again, as the
revoke drops both.

## Constraints
- Nothing the agent writes is believed except the reason, which the owner sees as it will be recorded.
- The scan takes no lock. The id is tied to the text, so an entry cannot come to cover other text.
- An acceptance made for a file's content only in history covers every version of that path.
- Every changed script, module and agent file has its recorded hash refreshed in the same commit.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: how the owner answers, and what a report says
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [x] **Independence**: Can parts be worked on separately? The reviewer texts can, but they are small

One signal: no decomposition.

## Validation
- [x] Checked against the owner's words: "everywhere" means every path (D1); several findings, one
  confirmation, each listed first (D4); "always fine" apart from "just this once", for a file and for one
  message (D1, D4, D7); reviewers describe and do not quote (the reviewer texts); the answer itself is the
  acceptance (D4); an accepted line is not unreviewed work (D9)
- [x] Every requirement has a home: FR1 D1; FR2 D3, D4 and D5; FR3 D4 and D6; FR4 D2, D3, D7 and D9; FR5 and
  FR6 the reviewer texts; FR7 D4, D5, D8, D9 and "What refuses an answer"
- [x] `**` read in the scanner's matching code: it matches every path and `:message`
- [x] Timed here: a tree scan 59 s, history's list of paths 0.3 s
- [x] Timed here: verifying the privacy code 0.3 s and a scan of four files 0.1 s, against the hook's limit
  of 4 s
- [x] Design review completed; D3, D4 and D9, written after its last round, were reviewed with `d-`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed. Review tightened one point: the comparison of a past squash asks the ledger too.

## Lessons Learned
The owner chose to extend the existing tap gate over adding a second kind of answer, which kept one set of rules.
