# Make privacy acceptance quick and lasting - Testing Plan
**Task**: 347 (feature)

## Task Reference
- **Tracker ID**: internal-347
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/347-make-privacy-acceptance-quick-and-lasting
- **Template Version**: 2.2

## Goal
Show that an owner's answer to a privacy finding lasts as long as they said it would, takes one act, and lets
nothing through that they did not answer.

## Test Strategy
### Test Levels
- **Unit**: the scanner's scopes and `places`; the note, the wording and recording; the question's form; the
  test for an added acceptance
- **Integration**: refused commit, note, answer, hook, accept command, the same commit again, in a fixture
  install with real git hooks
- **System**: one live question in this repository, and trials of the two privacy reviewers
- **Regression**: the whole suite

### Test Coverage Targets
- Every acceptance criterion has a case; every refusal in c- "What refuses an answer" has its own
- Every place where a control could be passed is tested from the side that must fail

## Test Cases
### Functional Test Cases
The scanner (`t/cwf-privgrep.t`, `t/privacy-scanner-contract.t`):
- **TC-1 Always fine** (AC1): with an entry `**`, the finding is silent in a top-level file, a file three
  directories down and a commit message
- **TC-2 Just this once, a file** (AC1): silent in that file; raised in another file and in a message
- **TC-3 Just this once, a message** (AC4): silent for that message as a file, as a commit in history, and with
  extra blank lines, comment lines or a scissors section; raised with one word changed, and in a file. An id
  accepted this way leaves other findings in the same message raised
- **TC-4 Old entries** (AC6): `*`, `?`, `*/*`, `**/*` and `**` recorded before give the results they gave
- **TC-5 `places`**: finds content in the index, in an untracked file, in history only, and in an old message;
  an entry in the record does not hide it; a submodule is its name only; a place that is no name of git's is
  not opened, `../` and absolute paths included
- **TC-6 `place` and `once`**: `once` is null for a name with a wildcard, a private term, a tab, a line break or a
  leading `:message`, and for a blob that only a ref names. No output holds the suspect text

The library (`t/privacy.t`):
- **TC-7 The note**: round trip; places sorted, each once, one id on two lines of a file included; mode 0600; a
  failed write leaves no old note and the ask gives the cause; each field with a wrong form is refused (a rule
  with extra words, a place with a line break, a `once` that does not agree with its place, an unknown field)
- **TC-8 The wording** (AC3): for a file, several places, more than three places, an uncommitted message and
  a finding with no just this once. Two notes that differ only in the fourth place give different digests
- **TC-9 Recording**: adds each distinct line once to the ledger and then the record; other bytes, comments
  and a missing last line break stay; an equal line is not repeated; a different reason adds a line
- **TC-10 A write cut short** (AC2): a ledger write that fails changes neither file; a record write that fails
  leaves the finding raised. A second answer with another reason then completes, by the tap, the terminal and
  the baseline form, and passes TC-19's check

The accept command (`t/privacy-commit.t`):
- **TC-11 Terminal** (AC2): four findings with different choices, one id in two files, one `No`: listed with
  always-fine first and marked, one confirmation. A wrong or missing confirmation, or no terminal, records
  nothing
- **TC-12 Each refusal** (AC6): an id not in the note; an id no longer at its places; a changed fixed part; a
  rule the scanner does not list; a private term; a private location; just this once where `once` is null; an
  empty or invisible reason; an untrusted ledger; a record that does not parse. One bad answer among four
  records none, and the message names the id and never a file name that cannot be shown
- **TC-13 Baseline**: lists as the terminal form does; refuses an entry that covers every path; no longer
  suggests editing reasons. A lost ledger with a committed record is refilled by the steps its message gives

The asks (`t/privacy-commit.t`, `t/privacy-round.t`, `t/history-scrub.t`):
- **TC-14 The three asks** (AC3): each names both choices and what they cover, leaves a note, and for a
  message suggests rewording first. A private term is shown as one to fix. The clean-up of the tree prints no
  question and leaves no note
- **TC-15 History rewrite** (AC4): the note is the only thing written in the original repository; a waived
  message that the rewrite changes fails `verify` with the way through

The tap (`t/owner-tap.t`, `t/posttooluse-owner-tap.t`, `t/trust-files.t`):
- **TC-16 The form**: a good question passes; each rule broken alone is refused before it is shown: a second
  `Reason:` line or marker, text after the fixed part, a changed fixed part, a description that is not CwF's, another
  header, wrong or extra choices, a repeated id, a fifth question, a mixture with an ordinary question or a command, 701
  characters, hidden characters, a filled-in answer. An ordinary question about a reviewer's privacy finding,
  and a waiver that mentions privacy findings, still pass
- **TC-17 The hook**: four answers are recorded by one run; all `No` runs nothing; own words, a note, a missing
  answer, or an answer to a question not asked records nothing for any. A note replaced between question and
  answer is refused. A failure and a timeout name the plain terminal command
- **TC-18 The agent's own call** (AC6): a Bash call that names the accept command is denied in each spelling
  already tested for `cwf-seal waive`; the way to name the file for work on it passes

The review checks (`t/seal-closure.t`, `t/commit-closure.t`):
- **TC-19 An added acceptance** (AC4, AC6): passes at `f-`, `g-`, `j-`, a v2.2 squash and a v2.1 squash, for the
  first entry a repository has and for a record without a last line break. Refused: an entry the ledger lacks,
  committed with hooks off, before and after a retrospective seal; a held id and scope with another reason; a
  repeated line; a comment; a blank line; a removed or changed line; a longer old last line; an executable file or a
  link; a staged copy that passes with a working copy that does not; an untrusted ledger. A closure made
  earlier passes with no ledger

From end to end:
- **TC-20 Every commit route** (AC4): plain git, `cwf-seal work`, a checkpoint and a squash are each refused for
  their message, waived through the hook with a made-up answer, and then go through unchanged. No file but
  git's own holds the refused text. In `g-`: ask, answer, `cwf-seal work`, then a round opens

### Non-Functional Test Cases
- **TC-21 Speed**: four findings through the whole hook in this repository, one held only in history and one in
  an old message, well inside its 4 seconds, measured three times
- **TC-22 Reviewers** (AC5): three trials of each privacy reviewer on a planted, made-up private fact. Each report
  locates it and holds neither the text nor the fact. A miss changes the wording and repeats that
  reviewer's three trials, at most twice, then the result goes to the owner
- **TC-23 Live** (AC2, AC4; an owner step): in this repository, on the task branch, a commit whose message holds a
  made-up path is refused; the agent puts the question; the owner taps `Just this once`; the same commit goes
  through. This is the only case that shows the real payload the harness gives the hook
- **TC-24 The docs**: a search finds no text that gives a removed option, says that a finding can only be
  accepted in a terminal, or tells an agent to run the accept command

## Test Environment
### Setup Requirements
- The privacy tests' own home directory, configuration, terms and ledger; no case reads the owner's. All terms
  and paths are made up and built at run time
- TC-22 uses a changeset in scratch, never committed; TC-23 uses a path that names nobody

### Automation
- `prove -rQ -j16 t/`; TC-21 to TC-24 are run by hand in `g-`

## Validation Criteria
- [ ] TC-1 to TC-24 pass
- [ ] The whole suite passes, and `cwf-manage validate` reports nothing new

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All 24 cases pass; see `g-`.

## Lessons Learned
The live case is the only one that shows the real form of an answer, so it stays an owner step.
