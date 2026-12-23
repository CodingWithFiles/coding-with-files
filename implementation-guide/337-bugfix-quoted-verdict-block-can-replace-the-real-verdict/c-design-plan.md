# Quoted verdict block can replace the real verdict - Design
**Task**: 337 (bugfix)

## Task Reference
- **Tracker ID**: internal-337
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/337-quoted-verdict-block-can-replace-the-real-verdict
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for Quoted verdict block can replace the real verdict.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
<!-- See `design.md`, "Existing code". -->
- `.cwf/lib/CWF/SecurityReview.pm`: changes, and gets smaller. The reading function returns one block or a fault instead
  of a list, so the last-block switch and `verdict_summary` go. Efficient and Simple gain; nothing is lost that is used
- `security-review-classify`: stays, except its header and usage, which state the old rule in two versions. Its
  standard-input mode loses its last caller in CwF, but stays as the documented way to read one report by hand
- `.cwf/lib/CWF/ReviewCapture.pm`: changes. Its replacement test compares two classifications; it becomes one question
  asked of each side
- `.cwf/docs/skills/security-review.md`, `.cwf/docs/skills/cwf-agent-shared-rules.md`: change, to state the one rule
- Not named by a-:
  - `subagentstop-changeset-review-capture`: changes. It asks for a correction on any `error`
  - `classify_message` and `$CLASSIFIER`, which run the classifier as a subprocess: go. The capture gate and the stop
    hook are the only callers, and D2 and D3 ask questions it cannot answer: it gives `error` both for a reviewer's own
    `error` and for a fault. What is lost is its "could not be run" answer, which the hook treats as `error`. The hook
    already loads the same module, and its `eval` lets the stop through if that fails
  - `.cwf/lib/CWF/ReportPreserve.pm`: one header line changes. It says of every `error` that it holds no verdict
  - `.cwf/lib/CWF/Common.pm`: a comment that names `$CLASSIFIER` as a pattern loses that name
  - `plan-round-resolve`: a comment changes. It names the last-block rule, and says that a line which starts with a
    space cannot open a fence, which is false
  - `.cwf/docs/skills/plan-review.md`, `.cwf/docs/workflow/stop-hooks-framework.md`, `.cwf/docs/glossary.md`,
    `.cwf/docs/reference/cwf-markdown-reader.md`: change where they repeat a changed rule, line or name
  - `review-report-preserve`: stays. It gets the rule and the warning from `CWF::SecurityReview`
  - Test expectations that change: TC-C4, TC-C12b and TC-D4b in `t/security-review-classify.t`; the `State:` line in
    `t/review-report-preserve.t`. In `t/security-review-module.t` the `classify_message` cases, TC-M1 to TC-M5 and TC-H,
    go with it: `t/security-review-classify.t` has the same cases
  - One test would pass without checking anything: "no rewrite changes the verdict" in `t/report-preserve.t` has text after
    its block, so it would compare undef with undef. Its report gets a valid verdict, and the test asserts that it has one

### D1: one reading, which yields a verdict or a fault
- **Decision**: one function in `CWF::SecurityReview` counts the verdict fences over every line, before it looks at any
  block. Only for a count of one does it go on to the block: closed, one valid state, blank lines after. It returns the
  verdict, or a fault in words. The state, the finding count and the warning all come from that one answer.
- **Rationale**: counting first means no parser state exists in which a second fence is not seen. That is where round
  2 of b- found the quoted block still winning.
- **Trade-offs**: Correct over Efficient. An honest report with two fences costs a round, which has happened to no
  single reviewer's report so far. Telling the reviewer's block from a quoted one was the alternative: every mark that
  could tell them apart is one a quoted text can also carry.

### D2: the first message with a verdict fence is kept
- **Decision**: the capture gate replaces a stored report only when the stored one holds no verdict fence and the new
  message holds one. What either reads as is not asked. A stored report that is not valid UTF-8 holds none, as today.
- **Rationale**: it is FR1's sentence, and needs one yes-or-no question. The limit of two writes for each reviewer in a
  round still holds, since a report with a fence is never replaced.
- **Trade-offs**: Correct over Efficient. A single malformed block can no longer be corrected in the same round.
  All 70 preserved reports without a verdict have no fence, so this has cost nothing yet.

### D3: a correction is asked for only when it could be kept
- **Decision**: after a write, the stop hook asks for a correction when the message holds no verdict fence, asks for the
  short acknowledgement when it has no fault, and otherwise lets the reviewer stop. A reviewer's own `state: error` is
  no fault, so it gets the acknowledgement; today it is asked for a correction, which the gate now would not keep.
- **Trade-offs**: Efficient, at no cost to Correct: the answer it no longer asks for would be refused.

### D4: the cause is told where the report is classified
- **Decision**: `classify_dir` warns on standard error for each report with a fault, naming the report, the fault and what
  clears it: a new round or, at the round limit, the owner's waiver. A reviewer's own `state: error` is not a fault, and gets no warning. The kept report's header
  says only what is true of every `error`: that it is not a completed review and no verdict may be taken from it. A kept
  copy that no longer reads `findings` keeps its present tampering warning, which now gives the fault as well, if there is one, and for more than one
  block says that a verdict block in the author's response can be the cause.
- **Rationale**: both helpers a round runs, for plan and for changeset reviews, get their states from `classify_dir`, so
  one warning reaches all four cases. The step is the same for every fault, because the round is recorded before the
  classify step is run.
- **Trade-offs**: Simple over a fuller header. Putting the fault in the header would need the fault passed through three
  functions, to repeat what the warning says.

### D5: a block is shown as a Markdown quotation
- **Decision**: the shared rules tell reviewers to describe a block in words, and where the text itself matters, to put
  `> ` before each of its lines; indenting it is not enough. They also say not to put the reviewer's own block inside
  another fence. The Author Response instructions in `plan-review.md` give authors the same form.
- **Rationale**: a line that starts with `>` has never had the form of an opener, so this needs no parser code, only a
  test. It is ordinary Markdown, and it shows the text as a quotation.
- **Trade-offs**: Simple. Making quoted blocks harmless in the text reviewers are given was the alternative: it needs a
  rewriting step for each input, changes the text under review, and misses files a reviewer opens itself.

## System Design
### Component Overview
- **`CWF::SecurityReview`**: owns the rule, and is the only code that finds a verdict fence
- **`CWF::ReviewCapture`**: asks it whether a message holds a fence, to decide what is kept
- **Stop hook**: asks it the same, to decide what to ask the reviewer
- **`security-review-classify`, `review-report-preserve`**: print the states and pass on the warnings

### Data Flow
1. A reviewer's message reaches the capture gate, from either hook → kept or refused by D2
2. A kept message that reads `findings` is also copied into the task directory, as today. The copy's header holds no
   fence, so the copy reads as the message does when it is written. The author's response goes into the same file later:
   a live block there makes the copy read `error` if the round is classified again, which is why D5 covers authors
3. `classify_dir` reads the copy, or the saved message → a state for each reviewer, and a warning for each fault
4. The round file records the states, and the finding count from the same reading

## Interface Design
All in `CWF::SecurityReview`, over a report's text:

| Function | Answer | Change |
|---|---|---|
| `classify_text($text)` | `no findings`, `findings` or `error` | loses its second argument |
| `verdict_detail($text)` | state, count and security numbers, or undef | same; undef now also for a fault |
| `holds_verdict_fence($text)` | true or false | new |
| `verdict_fault($text)` | undef, or why there is no verdict | new |
| `verdict_summary($text)` | – | removed |
| `classify_message($text)` | – | removed |

The faults: no verdict block; more than one, with the number; not closed; no single valid state; text after it.
A fault's words are fixed and hold nothing from the report but the number.

## Constraints
- The fence test stays independent of `CWF::MarkdownParser`, as it is now: a check at a trust boundary does not share code
  with what it checks
- What the hooks print to standard output does not change in form, as it is a decision channel
- A quoted opener with other text on its line, or with tildes, is not a verdict fence, now or before. It can neither
  give a verdict nor spoil one

## Decomposition Check
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no, one rule and the texts that state it
- [ ] **Risk**: no
- [ ] **Independence**: no

No signals, so no subtasks.

## Validation
- [ ] Every reader of a verdict is in the table above, or calls one that is
- [ ] AC1 to AC7 each have a decision that meets them: AC1 to AC3 by D1, AC4 by D2 and D3, AC5 by D5 and the document
      changes, AC6 by D4, AC7 by the preserved reports being read under both rules


## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed.

## Lessons Learned
One function that returns the verdict or the reason there is none keeps every reader in step.
