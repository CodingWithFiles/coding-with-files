# Quoted verdict block can replace the real verdict - Testing Plan
**Task**: 337 (bugfix)

## Task Reference
- **Tracker ID**: internal-337
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/337-quoted-verdict-block-can-replace-the-real-verdict
- **Template Version**: 2.2

## Goal
Define test strategy and validation approach for Quoted verdict block can replace the real verdict.

## Test Strategy
### Test Levels
- **Unit**: the reading function through `classify_text`, `verdict_detail`, `holds_verdict_fence` and `verdict_fault`
- **Integration**: the two capture hooks and `classify_dir`, run on real files with payloads like the harness's
- **Regression**: the full suite, and every report this repository has preserved

### Test Coverage Targets
- Every fault in c-'s table, and every report in AC1 and AC2, has a case
- One table of reports feeds the parser test, so a new kind of report is one row

## Test Cases
### Functional Test Cases
- **TC-1** (AC1): the defect
  - **Given**: a report with the reviewer's `findings` block and a quoted `no findings` block after it
  - **When**: it is classified from a file, by the code before and after the change
  - **Then**: `no findings` before, `error` after
- **TC-2** (AC2): reports with no verdict
  - **Given**: each report AC2 lists, with the reviewer's block `findings` and the quoted one `no findings`
  - **When**: `classify_text`, `verdict_detail` and `verdict_fault` read it
  - **Then**: `error`, undef, and the fault that fits: more than one, not closed, no single valid state, or text after it
- **TC-3** (AC3): every reader agrees
  - **Given**: the reports of TC-1 and TC-2
  - **When**: each is read on standard input, and as a plan report and a changeset report in a round's directory
  - **Then**: all three answers are the same
- **TC-4** (AC4): a stored report with a fence stays
  - **Given**: a stored report with two fences; another with a `findings` block and text after it
  - **When**: the reviewer's second message holds one `no findings` block
  - **Then**: the file is unchanged, the refusal is logged, and the stop hook asks for no correction
- **TC-5** (AC4): the one correction
  - **Given**: a stored report with no fence, for which the stop hook asked for a correction
  - **When**: the second message holds one valid block; in another run, two blocks, and then a third message holds one
  - **Then**: the second message is stored and read; in the other run the second stays and the result is `error`
- **TC-6** (AC4): what the stop hook asks after a write
  - **Given**: a first message with no fence; with one valid block, `state: error` included; with any other fault
  - **When**: the stop hook runs
  - **Then**: a correction request; a request for a short acknowledgement; nothing
- **TC-7** (AC5): showing a block safely
  - **Given**: a valid report with a second block shown with `> ` before each line, once before its prose and once after;
    the same block indented by four spaces
  - **When**: each is classified
  - **Then**: the reviewer's verdict for the first two; `error` for the indented one
- **TC-8** (AC6): the warning
  - **Given**: a round with a report for each fault, one whose reviewer wrote `state: error`, and one that is not UTF-8
  - **When**: `classify_dir` reads it, for a plan phase and for a changeset phase
  - **Then**: one warning for each fault, with the file, the cause and what clears it; none for `state: error`; no warning
    holds text from a report
- **TC-9** (AC6): a kept copy
  - **Given**: a preserved `findings` report whose Author Response holds a live block; one whose `state:` line was changed
    to `no findings`; a preserved `error` report
  - **When**: `classify_dir` reads the first two, and the third's header is read
  - **Then**: `error` with a tampering warning for both: the first gives the fault and names the author's response as a
    possible cause, the second says the block says another state and names no cause. The header says to take no
    verdict from the report
- **TC-10** (AC5): the documents
  - **Given**: `.cwf`, `.claude` and `docs`
  - **When**: they are searched for the old rule's words, and the found passages are read
  - **Then**: nothing contradicts FR1
- **TC-11** (AC7): a report with a verdict reads as before
  - **Given**: the present tests, and every preserved report in this repository
  - **When**: the suite runs, and each report is read by the old and the new code
  - **Then**: the expectations that change are those c- lists, or f- gives the reason for any other. The preserved reports
    that differ are the 15 in b- and the three merged by hand in Task 306. No closed phase reopens

### Non-Functional Test Cases
None: b- has no non-functional requirement. The security requirement is FR1, which TC-1 to TC-6 test.

## Test Environment
### Setup Requirements
- Throwaway repositories in a temporary directory, as the present hook tests build them. No network, no database
- For TC-11, the reading function from before the change, taken from git into the scratch directory

### Automation
- `prove -rQ -j16 t/`. TC-10 and the preserved-report part of TC-11 are run once in g- and are not kept as tests

## Validation Criteria
- [x] TC-1 fails on the code before the change and passes after it
- [x] TC-2 to TC-11 pass
- [x] The full suite and `cwf-manage validate` pass


## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All eleven test cases pass. See g-testing-exec.md.

## Lessons Learned
Where a wrong answer is possible, make it the clean one, so the test can fail.
