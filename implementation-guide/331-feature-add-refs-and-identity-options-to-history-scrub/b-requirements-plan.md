# add refs and identity options to history scrub - Requirements
**Task**: 331 (feature)

## Task Reference
- **Tracker ID**: internal-331
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/331-add-refs-and-identity-options-to-history-scrub
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for add refs and identity options to history scrub.

The goal, the owner's spec and the existing code touched are in [a-task-plan.md § Goal](a-task-plan.md#goal). The spec, in short: `--refs-from=FILE` limits a `rewrite` to the named refs, and `--identities` redacts listed terms in author, committer and tagger lines, with `verify` checking them.

Owner decisions taken at the start of this phase, from the a- Open Decisions (asked in a question dialog, 2026-12-21):
- `verify` checks identity lines only when the run used `--identities`, as the spec says.
- Neither option is owner-only: no agent deny is added for either.

Owner decisions taken at this phase's second review round (question dialog, 2026-12-21):
- Every `verify` fails when the run's report is missing, unreadable or malformed (FR9, which after the round limit also covers the map), plain runs included. A plain run's verdict therefore changes for a DEST whose report was lost, and only for that.
- The tool's existing failure to move a detached `HEAD` is fixed in this task (FR8).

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

## Trade-offs
<!-- See `requirements.md`, "Trade-off statement". -->
**Correct** over **Simple**, about 10×: each option widens what the tool must get right about a privacy guarantee, so every stop in the spec is kept even where it adds a check. **Simple** over **Useful** in one place: `--refs-from` takes a file only, not standard input as well, since the one known caller writes a file. A detached `HEAD` is handled by one rule (FR2) rather than an extra option. No task-specific weighting factors.

## Functional Requirements
### Core Features
- **FR1 — Ref selection.** `rewrite` accepts `--refs-from=FILE`: one full ref name per line. A full ref name begins `refs/` and is one git accepts as a ref name. The run then keeps only the named refs. With every other ref excluded:
  - a finding held only by an excluded ref is neither reported nor stops the run;
  - no object that only an excluded ref reached is in DEST at the end;
  - a hex run naming an object only an excluded ref reached is treated as unknown, as any unknown name is today.
- **FR2 — Selection stops.** With `--refs-from`, the run stops before anything is rewritten, and DEST is left to be discarded as for any stop today, if:
  - FILE cannot be read, or holds no ref name;
  - a line is not a full ref name (FR1);
  - a named ref does not exist in the clone (a symbolic ref in ORIGIN arrives in the clone as a plain ref, `clone --mirror` storing it so, and is selected like one: d- review probe);
  - `HEAD` names an existing branch that FILE does not list;
  - `HEAD` is detached and the commit it names is not reachable from a listed ref.

  An unborn `HEAD` (it names a branch that does not exist) is not a stop. Blank lines are not names, and a name listed twice is the same name. Each stop names its cause. A ref the run would not keep may hold a term in its name, so no stop prints a ref name: a missing, symbolic or malformed line is named by line number only, and the `HEAD` stop says only that `HEAD`'s branch is not in FILE.
- **FR3 — Identity redaction.** `rewrite` accepts `--identities`. In each commit's `author` and `committer` lines and each tag's `tagger` line, the identity (the name and address before the time) goes through the same term and location redaction as text, with the term's label as the replacement, less any `<` or `>`, which an identity cannot hold (c- D2). Object names in it are not remapped. The time and zone after it are kept byte for byte. Equal identity values give equal results. A commit or tag whose only change is its identity gets a new name, and the existing name remapping applies to it as to any rewritten object. Each object whose identity changed is listed in the report as `identity`, by its old object name.
- **FR4 — Identity stops.** With `--identities`, the run stops, without naming the value, if:
  - an identity the redaction changed is no longer of the form `name <address>`, with no line break and no other `<` or `>` (an unchanged identity is not checked: a malformed original is left to `git fsck`, as today);
  - an identity cannot be read as text, so the redaction cannot judge it.
- **FR5 — Verify checks identities after an identity run.** When the run used `--identities`, the report records that, and `verify` (as part of `rewrite`, or run alone later on that DEST) scans every distinct identity value in DEST's reachable commits and tags. It fails on a finding, or on an identity that cannot be read as text, naming the object but not the text. An empty report, or one with no identity record (a plain run, or a run from before this change), is a plain run. Without the option, `verify` does not read identity lines (owner decision).
- **FR6 — Unchanged without the options.** With neither option, `rewrite` writes the same objects (by id), report and map as before this change, and `verify` gives the same verdict, with two exceptions (owner decisions): FR9 applies to every `verify`, and FR8 changes the result for a repository whose `HEAD` is detached.
- **FR7 — No private value on the command line or in output.** Neither option takes private text: `--refs-from` takes a path, and `--identities` is a switch. Nothing printed or written by the tool holds a term, as today: output, report, map, messages and test failure output included.
- **FR8 — No old object stays reachable; a detached `HEAD` names a rewritten commit.** When ORIGIN's `HEAD` is detached, DEST's `HEAD` at the end of the run names the rewritten commit for the one it named, with or without the options. On a run without `--refs-from`, a detached `HEAD`'s commit is rewritten even when no ref reaches it (with `--refs-from`, FR2 stops that case). `verify` fails, naming the object, if any commit or tag reachable in DEST (from `HEAD` or any ref) is one the run's map lists as rewritten to a different id. An old tree or blob stays reachable only where the rewrite left it unchanged: trees and blobs are rewritten per path, so the map cannot answer for them, and one kept alive only by an old commit or tag is caught through that commit or tag (c- D3).
- **FR9 — Every `verify` needs a readable report and map.** `verify` (as part of `rewrite`, or run alone) fails, naming the cause, when the run's report or its map is missing, unreadable or malformed, so a lost file cannot turn FR5's or FR8's check off (owner decision). A malformed report holds a line not of the form `<kind>\t<value>`, or an identity record with a value `verify` does not know; a malformed map holds a line not of the form `<old> <new> <type>`. An empty report or map is not malformed.

### User Stories
- **As the** owner of a repository with private branches **I want** to scrub only the refs I publish **so that** the rest neither stops the run nor leaves the machine.
- **As the** owner **I want** my private address out of the published history's identity lines **so that** the scrub covers every commit, not only its messages and files.

## Non-Functional Requirements
### Performance (NFR1)
- With `--identities`, scanner runs grow with the number of distinct identity values, not with the number of commits.
- Without either option, run time is unchanged (no extra git or scanner process per object).

### Usability (NFR2)
- The usage line and the header comment name both options.
- The options follow the tool's existing spelling (`--` only, `=` for a value).

### Maintainability (NFR3)
- One implementation of each behaviour: the options add no second copy of an existing redaction, scan, report or clone path.

### Security (NFR4)
- Neither option is owner-only (owner decision); no deny rule changes.

### Reliability (NFR5)
- ORIGIN is never changed. Every stop leaves DEST to be discarded, as today, and no partial rewrite reports success.
- `verify`'s existing checks (no unreachable object, `git fsck --full`) still run after a selection and after an identity run.

## Constraints
- SHA-1 repositories only, as today. DEST must not exist.
- The term list stays in the scanner's configuration; the tool never reads it.
- The history scan (`cwf-privgrep history`) is not changed: it still does not read identity lines. FR5 adds the identity check in this tool only, so a plain `verify` reads no identity line.
- The helper is hash-tracked: `.cwf/security/script-hashes.json` is refreshed with it.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: two options in one tool.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [x] **Independence**: Can parts be worked on separately? Yes.

One signal; one task, as a- decided.

## Acceptance Criteria
The spec's seven tests are AC1, AC2, AC3, AC4, AC5, AC6 and AC7, in its order. All are in `t/history-scrub.t`.
- [ ] AC1 (FR1): a fixture with a ref left out of FILE. That ref is gone from DEST with every object only it reached, and a finding only it held is not reported. The run succeeds and `verify` passes.
- [ ] AC2 (FR2): each stop in FR2 stops the run with its cause, and nothing is rewritten: an unreadable FILE, an empty one, a line that is not a full ref name, a missing ref, `HEAD`'s branch left out (that branch's name holding a fixture term), and a detached `HEAD` whose commit no listed ref reaches. These do not stop: a listed ref that is symbolic in ORIGIN (it is a plain ref in the clone), a detached `HEAD` whose commit a listed ref reaches, an unborn `HEAD`, a blank line, and a name listed twice.
- [ ] AC3 (FR3): a term in an author, a committer and a tagger line is replaced by its label; time and zone are byte for byte the same; each changed object is listed `identity`.
- [ ] AC4 (FR3): a document quoting a commit changed only by its identity names the new commit.
- [ ] AC5 (FR4): a label that makes a malformed identity stops the run, and so does an identity that is not valid text; neither message holds the term.
- [ ] AC6 (FR5, FR9): after an identity run, a term left in an identity line makes `verify` fail, both inside `rewrite` and when `verify` runs alone. An identity run's DEST with its report removed, made unreadable, or given a malformed line makes `verify` fail; so does a plain-run DEST with its report removed, and a DEST with its map removed or given a malformed line. A plain run's empty report passes. After a plain run, the same history's `verify` verdict is otherwise as today.
- [ ] AC7 (FR6): a no-option run of the fixed-date fixture gives the object ids, report and map recorded from a run of the Baseline Commit's code. The test asserts the recorded values; it does not run the old script.
- [ ] AC8 (FR7): no test's output, report or map holds a fixture term.
- [ ] AC9: `prove -rQ t/` passes and `cwf-manage validate` is OK.
- [ ] AC10 (FR8): an ORIGIN with a detached `HEAD`, rewritten with and without `--refs-from`: DEST's `HEAD` is the rewritten commit, and the old commit id does not resolve in DEST. The same for a detached `HEAD` whose commit no ref reaches, run without options. A DEST whose `HEAD`, or one of whose refs, is set back to an old, rewritten commit or tag fails `verify`.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
FR1 to FR9 are in the tool. `verify` is stricter than FR6 says in one more way: a term in a ref name or an object header fails it on every run.

## Lessons Learned
The requirements covered what the new options must check, not what `verify` already failed to read.
