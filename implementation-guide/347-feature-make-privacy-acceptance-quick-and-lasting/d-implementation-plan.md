# Make privacy acceptance quick and lasting - Implementation Plan
**Task**: 347 (feature)

## Task Reference
- **Tracker ID**: internal-347
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/347-make-privacy-acceptance-quick-and-lasting
- **Template Version**: 2.2

## Goal
Implement Make privacy acceptance quick and lasting following the approved design and requirements.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends `Efficient` (a new scanner command, a note, a second kind of owner question) and
  a little `Correct` (the owner's own acceptances pass the review checks unread, by their decision); buys
  `Useful` (an answer lasts, one act answers several findings, one message can be waived) and `Simple` for
  the owner (nothing is pasted)
- **Expected size**: 1000
- **Existing code (from a-)**: see c-

## Planned Subtasks
none

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/cwf-privgrep` - the scope for one message, the `place` and `once` fields, the
  `places` command, contract 3.0.0; `baseline` and its collecting branch go; the three `fix` texts no longer
  say to accept
- `.cwf/lib/CWF/Privacy.pm` - contract major 3, the two fields and their checks, the `places` mode, the note,
  the wording, `record_acceptance`, the ledger's repair message, the privacy step's lines
- `.cwf/scripts/command-helpers/cwf-privacy-accept` - the note's form, `--tap`, the baseline form over the
  tree scan
- `.cwf/scripts/command-helpers/cwf-privacy-check` - the ask and the note
- `.cwf/scripts/command-helpers/security-review-changeset` - the ask and the note at exit 5
- `.cwf/scripts/command-helpers/cwf-history-scrub` - the ask, the note in the original repository, what
  `verify` says of a waived message that was changed
- `.cwf/lib/CWF/ToolCheck/Plugin/OwnerTap.pm` - the second kind of question
- `.cwf/scripts/hooks/posttooluse-owner-tap` - passes the answers to the accept command
- `.cwf/lib/CWF/ToolCheck/Plugin/TrustFiles.pm` - denies the agent the accept command; its present text no
  longer says that the owner answers only in a terminal
- `.cwf/lib/CWF/Seal.pm` - one test for added acceptances, used by its checks

### Supporting Changes
- `.claude/agents/cwf-privacy-reviewer-changeset.md`, `.claude/agents/cwf-plan-reviewer-privacy.md` - describe,
  neither quote nor restate
- `.cwf/docs/skills/cwf-agent-shared-rules.md` - the placeholder form; the exception to the summary rule
- `.cwf/docs/skills/plan-review.md` - the same rule for an Author Response; the ask at exit 5
- `.cwf/docs/skills/checkpoint-commit.md` - the question to put, and the three cases for a message; what the
  closure gate passes over
- `.cwf/docs/skills/security-review.md` - the second kind of tap question, its limits, and the new rule in the
  list of `TrustFiles` rules
- `.claude/skills/cwf-implementation-exec/SKILL.md`, `.claude/skills/cwf-testing-exec/SKILL.md` - the relay at
  exit 5 points to `checkpoint-commit.md` in place of the pasted command, and commits the answer with
  `cwf-seal work` before the round is run again
- `.cwf/docs/glossary.md` - "acceptance record", "acceptance ledger", "owner route" and "seal"
- `.cwf/docs/tool-check-rules.md` - the `owner-tap` row; `INSTALL.md` - how a finding is accepted
- `.cwf/scripts/command-helpers/cwf-claude-settings-merge` - a comment that names the scanner's `baseline`
- `.cwf/security/script-hashes.json` - each changed file's hash, in the commit that changes it
- `t/cwf-privgrep.t`, `t/privacy-scanner-contract.t`, `t/privacy.t`, `t/privacy-commit.t`, `t/privacy-round.t`,
  `t/owner-tap.t`, `t/posttooluse-owner-tap.t`, `t/trust-files.t`, `t/history-scrub.t`, `t/seal-closure.t`,
  `t/artefacthelpers.t` - see e-

- **Deletes**: print_baseline_output, all_paths

## Implementation Steps
Each step ends with its tests passing and its hashes refreshed, and is one commit. New parts are added before
old ones are removed, because this repository's own commit check runs the code being changed.

### Step 1: The scanner, additions only (contract 2.1.0)
- [ ] Give the three calls that scan a message one function. It scans under `:message`, as now, and works out
  the message's hash only when a match is found: `git stripspace --strip-comments` over the text after the
  scissors cut, then the first 16 hex digits of an HMAC whose input starts `message\0`
- [ ] `read_allow`: `:message:<16 hex>` is compared with that hash alone. Every other scope is read as now
- [ ] Each JSON finding gains `place` and `once`. `once` is null for the cases in c- "The place"; for a file it
  is the path only when the record's own reader gives that path back and nothing else
- [ ] `places`: names on standard input, NUL-separated; list the index, then the working tree's tracked and
  untracked files, and history only for a name not met. Compare names, then scan through `scan_blobs`,
  `scan_file` and the message function, with an empty acceptance list
- [ ] Time `places` on four findings, one held only in history and one in an old message, and add 0.3 s for
  verifying the code. The hook's limit is 4 seconds. If they do not fit, stop and ask the owner, as four in one
  dialog is their requirement

### Step 2: `CWF::Privacy`, additions only
- [ ] `scan`: the `places` mode, and the two fields handed on
- [ ] The note: one JSON file at `git rev-parse --path-format=absolute --git-path`, written with `write_bytes`
  at mode 0600 after the old one is removed. Findings are grouped by id, and places sorted, each once. The reader checks
  every value: ids, hashes and commit ids as hex of their length, the kind as one of the two words, a rule as
  a rule name, a place and its `once` as forms that agree. An unknown field refuses
- [ ] The wording: from one noted finding, the fixed part (below) and whether just this once is offered
- [ ] One function for an ask: takes the findings, writes the note, and returns the lines to print. A failed
  write returns the cause in place of the question text
- [ ] `record_acceptance`: adds, to the ledger and then to the record, each distinct line that file does not
  hold, byte for byte, and stages the record; no line is moved or removed
- [ ] The two unvouched messages (c- D8) and the ledger's repair message

### Step 3: The accept command, the asks and the removals (contract 3.0.0)
One commit, because the asks write the note that the accept command reads.
- [ ] One path for all forms: verify the privacy code and the scanner; refuse an untrusted or unreadable
  ledger and a record that does not parse; get the findings; take the answers; check them (c- "What refuses
  an answer"); record
- [ ] For the note's findings: each rule must be one the scanner's `rules` lists. After just this once for an id
  that the record also holds with `**`, the result says that the wider entry stands and gives the steps that
  end it
- [ ] No option: scan the note's places, ask at the terminal for each choice (`No` included) and reason, show
  the list with always-fine entries first and marked, then one typed confirmation of the count
- [ ] `--tap`: the answers as JSON on standard input; each fixed part must equal the wording for that id
- [ ] `--baseline`: the entries are the acceptable findings of the tree scan that have a `once` and are not
  held. What cannot be accepted is summarised as now. The advice to edit the reasons before committing goes, as
  the review checks would hold an edited line; the comment in `CWF::Privacy` says which checks allow one
- [ ] `cwf-privacy-check`, `security-review-changeset` (exit 5) and `cwf-history-scrub` print the ask, which
  names the terminal form until step 4 adds the tap
- [ ] For a message: how to reword it comes first. For a preserved report: just this once will not cover the
  next round's
- [ ] `cwf-history-scrub`: the sentence about a message the rewrite changes, in the ask and in `verify`; its
  header says that it writes the note, and nothing else, in the original repository
- [ ] The clean-up of the tree prints no question and writes no note
- [ ] Remove the forms `--id`, `--glob`, `--reason` and `--all-paths`, the scanner's `baseline` and its
  collecting branch, the `record` option, and the words "accept it" in the three `fix` texts
- [ ] Set the version to 3.0.0 and `$CONTRACT_MAJOR` to 3. From then on a finding without `place`, without a
  `once` key, or with a `once` that is neither its own path nor `:message:<16 hex>`, or that holds a
  wildcard, is a broken scanner

### Step 4: The tap
- [ ] `OwnerTap::check`: a question is of the second kind if any of its strings holds `Privacy finding ` directly
  followed by 16 hex digits, or a choice is `Always fine` or `Just this once`. All questions in the call must
  then be, and none may name a command. For each:
  - the text is the explanation, one `Reason:` line, then the fixed part from its one `Privacy finding` line
    to the end; neither marker stands anywhere else
  - the choices are exactly those offered; each description is empty or CwF's own words; the header is
    `Privacy`; one answer; plain fields; the characters allowed now; 700 characters without the fixed part
  - no id stands twice in the call
- [ ] Before the question is shown, the plugin compares each fixed part with the note's wording, and loads
  `CWF::Privacy` only for this kind. A refusal names the terminal form
- [ ] The hook: the answers must be one for each question asked, with no other field. Any answer that is not
  one of the choices, or any note, runs nothing. Otherwise it runs the accept command with the answers,
  leaving out each `No`; all `No` runs nothing
- [ ] This kind has its own texts for success, failure and timeout (c- "What the owner is told after")
- [ ] `TrustFiles`: deny a Bash call that names the accept command, with the route, and the way to name the
  file for work on it, in its text. The hook and the owner's own terminal are not affected. The rule joins the
  lists in the module's header and in `security-review.md`
- [ ] The ask prints the question; time the same four findings through the whole hook

### Step 5: The review checks
- [ ] `CWF::Seal`: a function that says whether the acceptance record differs between two states only by the
  owner's added entries:
  - the old bytes, none when there was no file, are the start of the new, and the new is a plain file. Where
    the old bytes lack a last line break, one comes first
  - every added line is itself an entry, by the pattern `acceptance_lines` uses; no comment, no blank line, no
    line twice
  - where the caller asks for it, the owner's ledger, trusted and readable, holds each whole line: an option of
    `acceptance_vouch`, which goes on comparing id and scope for the commit check
- [ ] For work not yet committed both the index and the working copy must pass
- [ ] Use it, with the ledger unless `past => 1`, in `_closure`, `verify_squash` (when the trees differ, the
  record must be the only path that does) and `_before_v22`. Use it without the ledger in
  `bookkeeping_offenders`
- [ ] `_closure`, for `j` and the squash and unless `past => 1`: the ledger must hold every line added since the
  last seal before the retrospective's own. The refusal names the entry by its id
- [ ] `checkpoint-commit.md` and the glossary's "seal" say what is passed over, in the same commit

### Step 6: Reviewer texts and docs
- [ ] The agents, shared rules, skills and docs listed above; the headers of the changed scripts
- [ ] Search the repository for the removed options, `cwf-privacy-accept`, "own terminal" and "accept it"

### Step 7: Validation
- [ ] The whole suite, `cwf-manage validate`, and a real refused commit in a scratch repository, waived by the
  hook with a made-up answer payload

## Code Changes
The fixed part of a question, which the wording function gives and the accept command compares. For one
message not yet committed:
```
Privacy finding 0123456789abcdef: core/home-path
Where: message fedcba9876543210
The rule and id are as noted when the commit was refused. CwF cannot check them again, as the message is not kept.
Always fine: never raised again, in any file or commit message.
Just this once: only this commit message. It is asked again if the message is changed.
Ask: 89abcdef01234567
```
For a file, `Just this once: only this file.`; for several places, `only these <n> places.`; where it is not
offered, `Just this once is not offered: <why>.` The last line is the digest of the whole noted finding.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
Everything c- names is done in this task. Not in it, each with its backlog entry: the other owner-only
commands behind the tap gate, the shared project key, a scrub that goes back a set number of commits, and an
owner's answer to a raised review finding.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The seven steps were followed in order. `f-` lists the three deviations. The change took 1625 production
edit-lines against 1000 expected.

## Lessons Learned
The estimate left out the review checks that read the record in several places.
