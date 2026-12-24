# Owner verified tap gate - Testing Plan
**Task**: 339 (feature)

## Task Reference
- **Tracker ID**: internal-339
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/339-owner-verified-tap-gate
- **Template Version**: 2.2

## Goal
Show that a Yes runs the command shown, once, and that nothing else runs anything.

## Test Strategy
### Test Levels
- **Unit**: `check` and `verdict`, called directly (`t/owner-tap.t`)
- **Integration**: each hook run as a program with a JSON payload on its input, and waivers written in a scratch repository (`t/posttooluse-owner-tap.t`, `t/seal.t`, `t/trust-files.t`, `t/cwf-claude-settings-merge.t`)
- **Live**: what only Claude Code and the owner can show (TC-12 to TC-16). The step 2 trial in f- runs TC-12 first

### Test Coverage Targets
- Every refusal in the form and the list has a case that breaks that rule alone, starting from a question that passes
- Every row of the design's answer table has a case
- The whole suite stays green

## Test Cases
### The question (unit, `t/owner-tap.t`)
- **TC-1**: A good question
  - **Given**: a question ending in `CWF::Seal::waive_line`'s output without the `! `, and the example from `security-review.md`
  - **When**: `check` reads each
  - **Then**: each gives the command as a list whose words, joined by single spaces, are the text shown
- **TC-2**: An ordinary question
  - **Given**: questions with no `Command:` line and no waiver: one alone, several together, several answers allowed, over 700 characters
  - **When**: `check` reads each
  - **Then**: each gives nothing
- **TC-3**: Each broken rule of the form
  - **Given**: a good question, changed in one way: a second question; several answers allowed; choices `No`/`Yes`, `Yes`/`Maybe`, three choices, `yes`; an unknown field on the call's question or on a choice, `preview` included; 701 characters where 700 pass; text after the command; two `Command:` lines; the waiver named a second time in the text, the header, or a choice's description; `**Command:**` in bold; no `Command:` line; the two words split by a tab or a line break; a text that is a list; a question that is a string
  - **When**: `check` reads each
  - **Then**: each gives its reason, and no reason quotes the question
- **TC-4**: Hidden characters
  - **Given**: a good question with one of these in the text or a description: carriage return, tab, U+2028, U+202E, U+200B, U+FEFF
  - **When**: `check` reads each
  - **Then**: each is refused; accented letters, `£` and an ordinary line break pass
- **TC-5**: Each command off the list
  - **Given**: the `start` form; a second option; a trailing space; two spaces; `; ls`, `&& ls`, `| sh`, `$(ls)`; a sha of 39 or 41 characters or in capitals; a letter outside a to j; non-ASCII digits; an absolute path; another CwF script; `cwf-seal work`
  - **When**: `check` reads each
  - **Then**: each is refused
- **TC-6**: A filled-in answer
  - **Given**: an ordinary and a tap question, with `answers` absent, `{}`, holding an answer, and holding a list
  - **When**: the tool-check hook runs on the payload
  - **Then**: absent and `{}` pass; the other two are refused, for both questions. An immediate repeat is still refused, no settings file switches it off, and an error inside the plugin refuses

### The answer (integration, `t/posttooluse-owner-tap.t`)
Each runs in a scratch repository with a copy of `.cwf`, where the waiver has a range to accept.
- **TC-7**: Yes
  - **Given**: a good question answered `Yes`, with the hook started from another directory
  - **When**: the hook runs
  - **Then**: one waiver is written, its message has `Given by the owner's tap on a question.`, and the agent gets exit 0 and the output. A second run of the same payload writes nothing and reports the refusal
- **TC-8**: Answers that run nothing
  - **Given**: `No`; typed words; `yes`; ` Yes`; empty `answers`; `afkTimeoutMs`; an ordinary question answered `Yes`; another tool
  - **When**: the hook runs
  - **Then**: no waiver, no output
- **TC-9**: A Yes that runs nothing
  - **Given**: `Yes` with a note in `annotations`; with an unknown field in `tool_response`; with a second answer; with a key that is not the question; with a question that fails `check`
  - **When**: the hook runs
  - **Then**: no waiver, and the agent is told that nothing ran and why
- **TC-10**: The run fails
  - **Given**: a stale `--end`; a signer that never returns, with signing required; output over 4,000 characters; output with bad bytes and an escape sequence; an unloadable module; a failure forced after the run
  - **When**: the hook runs
  - **Then**: exit 0 each time. The stale and hanging cases write no waiver, finish within 5 seconds, and give the typed line and `workflow-manager control`. Long output keeps its end and marks the cut. Bad bytes are escaped. The last two print the fixed text, which claims neither outcome

### The guards (integration)
- **TC-11**: The agent's other routes, and the record
  - **Given**: Bash calls that name `posttooluse-owner-tap`, bare, by path and with quotes inside; a call that names `t/posttooluse-owner-tap.t`; a typed waiver; a review seal; `waive … start` with `CWF_OWNER_TAP=1`; the settings merge on a fresh and on an existing install
  - **When**: each runs
  - **Then**: the first three are denied and the test file is not; none of the three seals has the tap line, and all seals, the tapped one included, pass the existing checks; the merge registers both hooks with their matchers and writes no permission entry for the new one, while the other hooks keep theirs

### Live cases (g-, in a real session)
- **TC-12**: A filled-in answer, and a question over the length, are refused before the owner sees them, and the reason reaches the agent. The owner confirms that they saw neither
- **TC-13**: An ordinary question still reaches the owner, and the answer comes back
- **TC-14**: From a phone, the owner taps Yes on a real waiver this task needs. The waiver is written, nothing is typed, and there is no scrolling back (AC1). The owner says whether the question was enough to decide on
- **TC-15**: The owner answers one tap question `Yes` with a note, and one with typed words. Nothing runs either time. If the phone offers no notes, the note is given at the computer
- **TC-16**: The agent names the new hook in a Bash call with a made-up answer. The call is denied

TC-14 needs a range the owner is content to waive. If the task has none, they are asked how to run it, and it is not marked as passed without them.

### Non-Functional Test Cases
- **Performance**: the new hook takes under 100 ms on an ordinary question, best of five, as its sibling's test does
- **Security**: TC-3 to TC-6, TC-9, TC-11 and TC-16
- **Usability**: TC-14
- **Reliability**: TC-10; `t/hooks-broken-tree.t` covers both hooks

## Test Environment
### Setup Requirements
- Scratch repositories from `CWFTest::Fixtures`. No test touches this repository's history
- The hanging signer is a script that sleeps, set as `gpg.program` in the scratch repository
- The live cases need the settings merge run and a session that has loaded the hooks

### Automation
- `prove -rQ -j16 t/`, at the end of f- steps 1 and 4, and in g-

## Validation Criteria
- [x] TC-1 to TC-11 pass, and the whole suite is green
- [x] TC-12 to TC-16 pass in a live session, with the owner's word for TC-12 and TC-14. The owner accepted TC-9 in place of TC-15's note
- [x] `cwf-manage validate` is clean
- [x] Every hit of d- step 4's search is accounted for

## Decomposition Check
No signal, as in d-.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All cases pass but one half of TC-15, which could not be run live. See g-testing-exec.md.

## Lessons Learned
Check that the interface offers an action before planning a live case on it.
