# Keep launch ledger readable on reviewer resume - Design
**Task**: 348 (bugfix)

## Task Reference
- **Tracker ID**: internal-348
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/348-keep-launch-ledger-readable-on-reviewer-resume
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for Keep launch ledger readable on reviewer resume.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- The ledger reader in `.cwf/lib/CWF/Common.pm`: changes — a repeated id is skipped instead of failing the file. One branch swaps its result, so nothing is added (Correct over nothing).
- `ledger_state` in `.cwf/lib/CWF/SecurityReview.pm`: changes — it passes on the reason it already receives and throws away today (Correct, for one more value to know: Simple, about 10× less).
- The comments and documents that define the run-attribution values: change — the reference table gains one row. The other lists point to it where they only repeat it.
- Their tests: change — the test that a repeated id is `malformed` is replaced by one that the first line stands. The cases that keep `malformed` for a bad line stay.
- `_compact_lines` in `.cwf/lib/CWF/ArtefactHelpers.pm` (not named in a-): changes — it decides by reviewer, not by line.
- The start hook, `belongs_to_run` and `_compact_ledger`: stay.

### D1: The first line for an id stands; later lines are read and ignored
- **Decision**: `read_ledger` keeps the first line for each id, in file order. A later line must still follow the format, and is otherwise skipped, whatever run it names.
- **Rationale**: the danger that made a repeated id fail the file is that an added line could move a reviewer. If the first line stands, an added line cannot, so the whole-file refusal protects nothing. One rule covers a resume in the same round, a resume in a later one, and a planted line.
- **Rejected**: accepting a repeat only when the run is the same (the backlog's suggestion), as a resume in a later round would still break the file. Having the start hook skip a known id, as that puts a read with its own failures in a hook that must never fail, and a file already holding a repeat stays broken.
- **Trade-offs**: a planted repeat is no longer a visible signal. It also no longer has any effect, and an ordinary resume writes the same line, so the signal could not tell the two apart. No log line is added for it.

### D2: Clearing old lines keeps or drops a reviewer whole
- **Decision**: in `_compact_lines`, every line of an id is kept while any line of that id is within retention, and all are dropped once none is. A line without an id (the capture record) is judged alone, as today. A line with no valid run id is dropped, as today.
- **Rationale**: judging each line alone would drop a launch line and keep the resume line, which then reads as the launch. Judging by reviewer makes D1's answer the same before and after clearing. It is one rule in the one function both files use, and holds on the oversize path too.
- **Rejected**: dropping the later lines along with the launch line. The reviewer would then have no record, and `belongs_to_run` lets a reviewer with no record join the newest run within the join limit. Also judging each line alone, as today: when the other review family opened the round, the resume run may still be current, and a report launched in an earlier run would be filed under it.

Decision (owner, verified: waiver seal 80ecfd93): keep the rule that clearing never changes a reviewer's run, at the cost of the code and of refusing a very late report — context for reviewers; does not settle a security or privacy finding.

- **Trade-offs**: a second pass over a file of at most a few hundred short lines, and a launch line is kept until retention has passed since the reviewer's last resume, however often it is resumed (Efficient, for Correct).
- **Consequence**: the launch run's archived marker is still swept at retention. A report from such a reviewer is then refused as `late-unplaceable` and logged, never filed under another run.

### D3: A failed read is `ledger-` and the reason it failed
- **Decision**: when the ledger cannot be read, `ledger_state` returns `ledger-` followed by the reason it was given: `ledger-absent`, `ledger-malformed`, `ledger-oversize` or `ledger-unreadable`. A failed path lookup gives its own reason the same way.
- **Rationale**: `run_attribution` already returns `marker-` and its reason. With one expression for every reason, `ledger-absent` can only mean that there is no file. `ledger-unavailable` keeps its meaning (the file reads, and holds nothing for this run), as its remedy differs.
- **Rejected**: `ledger-unusable (<reason>)`, which reads almost the same as `ledger-unavailable` and needs `absent` handled apart.
- **Security**: a reviewer's session reads this line, so only a fixed token is printed, never a path or any of the file.
- **Trade-offs**: three more values for readers to know, with one row and one remedy between them, against a wrong instruction (Correct, about 10× over Simple).

### D4: One reference table
- **Decision**: `.cwf/docs/skills/security-review.md` § "Run attribution" is where the values are defined, with one row and one remedy for `ledger-<malformed|oversize|unreadable>`:
  1. Look at the file with `ls -ld`, which shows its size and type without following a link or listing a directory's contents, and tell the owner. An agent does not read the content: any sandboxed command can write it, so it may be planted text. The owner may look inside for what damaged it.
  2. Open the next round, which clears or compacts it.
  3. If the round stops and names the file, or the next round still reports it, remove it by hand. Reviewers still running then lose their launch records.
- The two exec skills, `plan-review.md` and the classifier's comments name the new values and point to that section for the meanings, in place of their own copies of them. So do the glossary's launch-ledger entry and the comments on `ledger_state` and `classify_dir`; the first of those two keeps why the states are separate.
- The prose under the table is made to match it: it says "the last two", and names only the old values as those that do not refuse the round.
- The row for `ledger-unavailable` gains the ordinary cause: every reviewer in the round was resumed from an earlier one.
- The glossary's launch-ledger entry also states D2, in place of "dropped by their own recorded run epoch". So do the comments on `REVIEW_RETENTION` and `$RUN_LEDGER_BASENAME` in `Common.pm`, and on `_compact_ledger` and `_compact_lines`.
- The glossary's launch-ledger entry, the paragraph on id reuse beside the table, and the two comments in `Common.pm` that call a repeated id malformed state D1's rule. They separate a resume (same reviewer, same id) from an id given to another reviewer, which is still assumed not to happen.

## System Design
### Component Overview
- **`read_ledger`**: file to one entry per reviewer. Owns the format and D1.
- **`_compact_lines`**: drops what is past retention. Owns D2.
- **`ledger_state`**: one value per round. Owns D3.

### Data Flow
1. A reviewer starts or resumes → the start hook adds one line (unchanged).
2. Its report arrives → `belongs_to_run` looks its id up and gets the launch run → current, or late and held.
3. The round is classified → `ledger_state` gives the `run-attribution:` line.
4. The next round opens → `_compact_lines` drops reviewers with nothing within retention.

## Interface Design
### Data Models
The file's format does not change:
```
agent_id=<id> run=<epoch>-<pid>-<8 hex>
```
`run-attribution:` gives one of `ok`, `ledger-absent`, `ledger-unavailable`, `ledger-malformed`, `ledger-oversize`, `ledger-unreadable`, or `ledger-` and the reason of a failed path lookup.

## Constraints
- The constraints of the requirements plan hold as written. In particular the join limit, the hook's exit status and the printed verdicts do not change.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

No signal applies: no subtasks.

## Validation
- [x] Each acceptance criterion is met by a named decision: AC1–AC3 by D1, AC4 by D2, AC5 by D1's format check, AC6 by D3, AC7 and AC8 by D4

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed: the first line stands (D1), a reviewer's lines are cleared together (D2), each failed read has its own value (D3), and one table says what each value means (D4).

## Lessons Learned
Taking the first line needs no comparison of runs, so it is simpler than the fix the backlog entry proposed and covers more.
