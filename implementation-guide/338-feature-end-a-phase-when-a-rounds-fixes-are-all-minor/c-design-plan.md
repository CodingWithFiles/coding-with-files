# End a phase when a round's fixes are all minor - Design
**Task**: 338 (feature)

## Task Reference
- **Tracker ID**: internal-338
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/338-end-a-phase-when-a-rounds-fixes-are-all-minor
- **Template Version**: 2.2

## Goal
Decide where the rule lives, how a finding's weight is read, and what the author and the next reviewers are told.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `limit_decision` in `TaskState.pm`: changes. It gains the rule for a round below the limit, so each of its readers
  gets the same answer without a change of its own.
- `owner_question` in `TaskState.pm`: changes in two places. The line "fix round: re-run Step 8" must say to make the
  fixes first and why the phase stays open. Just before it, inside the same route, a missing flag gives the existing
  "record a flag" line (D3). Raised findings and unreadable records are still answered first.
- `Seal.pm` (`_closure`), `workflow-manager control`, the status walk and `cwf-manage validate`: stay. Each already
  handles the answer `agent-close`. The closing commit goes on to refuse changed work after that answer, which is what
  catches a fix made too early.
- `security-review-changeset`: changes in the legend its output opens with, which says what a `note agent-closed` line
  means, and in when it prints that a close cannot be worked out (D4).
- `cwf-record-finding-resolution`: changes in one test and in its help text. Its check of the author's weight becomes
  the shared reader below. It still warns and never refuses.
- `SecurityReview.pm` (not named in a-): gains the reader of a grade, on the walk of the `## Findings` list that
  `verdict_detail` already counts with (`_findings_numbers`).
- `ReportPreserve.pm` (not named in a-): gains the reader of the author's weight. `author_response_region`, which checks
  the reviewer's part against the round record, and `author_response_line` stay.
- `glossary.md`, `plan-review.md`, `checkpoint-commit.md`, `security-review.md`, `retrospective-extras.md`,
  `cwf-markdown-reader.md` (its table describes the walk), `cwf-agent-shared-rules.md` (it says what an unreadable count
  of findings causes), the four skills and the retrospective skill: change (D5).

### D1: The rule goes inside the limit decision
- **Decision**: `limit_decision` answers `agent-close` below the limit too, when the rule in b- holds. In every other
  case below the limit it answers `not-at-limit`, as now, and today's rules go on from there. When the latest round has
  findings and the rule does not hold, that answer also carries a one-line reason. It carries none when nothing was
  applied or raised and every reviewer with findings has a flag, as the phase then closes or not by today's rule alone.
  A record of flags that is lost or cannot be read therefore gives one. A reason names findings by label and never
  quotes a report.
- **How it decides**: for a round below the limit in `b-`, `c-`, `d-` or `f-`, it runs the checks it runs at the limit
  (a verdict from each lens, a readable count, no raised finding, every finding flagged). If those give `agent-close`, it
  asks three more things: was at least one finding applied, was none of them a security finding, and is each of them
  minor (D2)? The answer already holds the first two. Security findings with any other flag never reach it, as the
  checks at the limit send them to the owner.
- **One check at the limit is skipped below it**: that the round limit was at least 3 and did not change. It stops an
  agent closing a phase by lowering the limit. Below the limit there is nothing to gain by that.
- **Any failure below the limit is `not-at-limit`** with its reason, a file that cannot be read included. The result is
  another round.
- **Rejected**: a second decision beside this one. Five readers would each have to ask both, and could disagree.
- **Trade-offs**: Simple over exact naming. `limit_decision` and `not-at-limit` now also speak for rounds below the
  limit. Renaming them touches six files and changes nothing; their documentation says it instead.

### D2: Weights are read from the kept report when the decision is made
- **Decision**: nothing new is stored. For each applied finding the decision reads that lens's kept report:
  - The reviewer's part must match the digest in the round record, as it already must for the author's lines to be read.
    A report that fails this, or is not valid UTF-8, gives another round. A later edit of the reviewer's part therefore
    cannot lower a grade.
  - A grade is the word "Grade" at the start of a line of the finding, whatever list or emphasis marks are round it, or
    anywhere in a line when a colon and one of the four objectives follow it. Reviewers do write `- Grade:`,
    `**Grade:**` and a grade at the end of a paragraph. The finding runs from its numbered heading to the next one, by
    the walk that already counts the findings, which skips code blocks.
  - No grade: never written, which does not hold the phase open. One grade whose weight is `minor`: nor does this.
    Everything else does: `important`, a weight that is neither word, or two grades.
  - The author's weight holds the phase open when there is one readable Author Response line and its reason starts with
    `important`, in any letter case. Otherwise it does not count, as FR2 says; the flag helper warns about such a line.
  - A privacy report's grades are not read. The digest check and the author's weight still apply to it.
- **Checked in the implementation**: every applied finding in the kept reports is read, and each one with no grade is
  looked at. A grade in a form the reader misses is either added to the rule or named here as an accepted miss.
- **Rejected**: storing both weights in the round and flag records. It would extend the grammar of two sealed records,
  and the reports are committed beside them anyway. It would save one file read per applied lens.
- **Trade-offs**: Simple over Efficient, by a little run time.

### D3: What the author is told
- **Decision**: the order in every phase is flag every finding, run `control`, do what it says. Its two answers for a
  round with fixes are the existing "agent close: … commit the phase, then apply the fixes" and "apply the fixes, then
  re-run Step 8 (fix round)". The second ends with the reason from D1, such as "robustness-2 is important".
- **A finding with no flag comes first**: today a reviewer's report counts as flagged once one of its findings is. When
  the reason is a missing flag, `control` therefore gives the existing "record a flag for each finding", and not the fix
  round, or the forgotten flag would cost a round.
- `control` does not look for a fix made too early, as at the limit. The closing commit refuses it and names another
  round.

### D4: What the next reviewers are told
- **Decision**: the `note agent-closed <phase> <run-dir> <labels>` line appears for these closes with no change, as it
  comes from the same decision. The legend above it, which every reviewer sees, gains one line: that phase's applied
  findings are in `<run-dir>`, and no round has checked their fixes.
- **When a record changes after the close**, by damage, a late security mark or a raised flag, the rule may no longer
  hold. For a finished phase whose decision carries a reason, the existing `note agent-closed undetermined <phase>` is
  printed. It tells the reviewers to treat every fix in that phase as unreviewed. No changeset shows such an edit, as
  the review directories are left out of them.
- The phase then also reads as not closed, so `control` asks for it to be settled again. The same happens today when a
  finding is raised after a close at the limit.

### D5: Where the rule is written down
- **Decision**: the glossary's "agent close" entry holds the rule: when a phase may close this way at the limit, and when
  below it. "Weighing a finding" holds what the author does: the same flag for the same defect, whose weight counts, and
  another round for an important or security issue the author found. Every other document, and the glossary's own "flag"
  and "settled finding" entries, say what to do in a line and link there.
- In the four skills, the paragraph "At the round limit" goes. Its link on how to put a choice to the owner moves into
  the step that flags findings, so there is one order and not two. "Weighing a finding" already covers `--security`. The
  lines elsewhere in them that say to fix straight after a round, or that the next round reviews every fix, change too.
- The retrospective skill reports agent closes "at the round limit"; those four words go. The flag helper's header and
  help text, which repeat the old rule, point to the glossary entry. So does the comment above `verdict_detail`, which
  says an unreadable count matters only at the limit.
- `cwf-testing-exec` stays as it is. So does `wf-phase.md`, which is already true of both kinds of close.
- **Trade-offs**: Simple; the skills get shorter.

## System Design
### Component Overview
- **`limit_decision`** (`TaskState.pm`): whether the author may close this phase on its latest round, at the limit or
  below it
- **`grade_holds_open`** (new, `SecurityReview.pm`): why one finding's grade holds the phase open, if it does
- **`judged_weight`** (new, `ReportPreserve.pm`): the weight the author's reason starts with

### Data Flow
1. The author flags every finding of the round and runs `control`
2. `control` asks `limit_decision`, which reads the round record, the flags and, below the limit, the reports of lenses
   with an applied finding
3. The rule holds: `control` says to commit and then fix. `cwf-checkpoint-commit` asks the same decision and closes the
   phase; the author makes the fixes
4. The rule does not hold: `control` says to fix and then run another round
5. The next reviewed phase's changeset holds the fixes and the note

## Interface Design
- `limit_decision(...)`: same arguments. `agent-close` now also below the limit; `not-at-limit` may carry `{why}`, and
  `{labels}` when the reason is a missing flag
- `grade_holds_open($body, $n)` → undef, or fixed words: `is important` or `has a grade that cannot be read`
- `judged_weight($reason)` → `'important'`, `'minor'` or undef
- `control`'s fix-round line: `apply the fixes, then re-run Step 8 (fix round): <why>`

## Constraints
- The status walk runs this decision with no git process. The new part reads files only
- `cwf-manage validate` looks for a wrongly closed phase only at the round limit, as today. Below it, validate accepts
  what the closing commit accepted
- Phases already closed keep their reading. A phase whose latest round has applied findings below the limit could not
  close before without a waiver, and a waiver restarts the count, so the new rule finds no round there. The
  implementation checks this against every task in the repository

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no, one decision and its text
- [ ] **Risk**: no
- [ ] **Independence**: no

No signals, so no subtasks.

## Validation
- [ ] Design review completed
- [ ] Every reader of the decision checked against D1

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed: the limit's own decision, with one check before it and one after.

## Lessons Learned
List what a gate may load, as well as what it reads.
