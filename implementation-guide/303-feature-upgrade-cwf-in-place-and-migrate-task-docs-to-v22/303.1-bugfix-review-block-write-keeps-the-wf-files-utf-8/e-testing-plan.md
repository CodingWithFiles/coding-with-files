# Review block write keeps the wf file's UTF-8 - Testing Plan
**Task**: 303.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.1-review-block-write-keeps-the-wf-files-utf-8
- **Template Version**: 2.2
- **Review Anchor**: 0127d3ca23b1af5eb71f6caf7785980d559c0c2b

## Goal
Verify AC1–AC10 end to end on 303.1's branch after 303.1.3. Each sub-subtask's own e-
plans the unit cases for its commits (d- Steps 1–3); this file names the cases 303.1's g-
runs, and which sub-subtask delivers each.

## Test Strategy
### Test Levels
- **Unit**: `t/io.t` for `CWF::IO`, one subtest per function and failure reason (303.1.2).
- **Integration**: the converted sites' own `t/*.t`, each extended in the commit that
  converts the site (d- rules), and a v2.2 review round driven through
  `review-report-preserve` into a scratch task tree.
- **System**: `prove -rQ t/` and `cwf-manage validate` under each FR5 environment.
- **Acceptance**: TC-1–TC-12 below, one or more per AC.

### Test Coverage Targets
- Every AC has at least one case below; every `CWF::IO` function has a success and a
  failure subtest.
- Every converted writer keeps one test per FR9 protection (AC8).
- Regression: the full suite stays green after every commit of 303.1.1–303.1.3.

## Test Cases
### Functional Test Cases
- **TC-1 (AC1, 303.1.1)**: review block keeps UTF-8
  - **Given**: a v2.2 phase file holding `—`, `–`, `§`; a findings report whose summary
    holds `—`
  - **When**: a plan round is preserved through `review-report-preserve`
  - **Then**: the file's existing bytes are unchanged and the `Summary:` line is the
    summary's UTF-8 bytes; the test fails on the pre-fix code
- **TC-2 (AC4b, security finding, 303.1.1)**: summary refused, block still written
  - **Given**: three lens reports: one with invalid UTF-8, one whose summary holds U+202E,
    one clean
  - **When**: the round is preserved
  - **Then**: the block is written; the first two keep `**State**` and `Report:` with no
    `Summary:`; the clean lens's summary is present; the invalid one classifies `error`
- **TC-3 (303.1.1)**: `review_block_set` refuses an empty phase file with `croak`
- **TC-4 (AC9, AC8, 303.1.1)**: repair verified
  - **Given**: 303, 303.1 and 303.1.1's phase files after the repair
  - **When**: grepped for the double-encoded forms of `—`, `–`, `§`; `validate` run
  - **Then**: no match; sealed records and disposition digests verify
- **TC-5 (AC2, 303.1.2)**: round trip
  - **Given**: a non-ASCII file, one with no final newline, one with a BOM
  - **When**: read with `read_text` and written with `write_text` (replace and
    `mode => 'preserve'`) and `append_text`, from a script and from a module
  - **Then**: byte-identical under `PERL5OPT=-CDSLA`, unset, and `LC_ALL=C`
- **TC-6 (AC3, 303.1.2)**: channels — non-ASCII on STDIN (hook payload), STDOUT/STDERR
  and `@ARGV` arrives and leaves as the same characters, under the three environments
- **TC-7 (AC4, AC4a, AC5b, 303.1.2)**: git
  - **Given**: a repo whose root, task path and one commit message are non-ASCII, one
    filename not valid UTF-8, one non-UTF-8 commit message
  - **When**: CwF helpers read git output; `security-review-changeset` runs over it
  - **Then**: characters read back unchanged and paths stay bytes; the non-UTF-8 message
    displays with substitution and is written to no file; the `.out` carries that diff
    byte-for-byte, or a record line names the path
- **TC-8 (AC5, AC5a, 303.1.2)**: refusal before write
  - **Given**: a phase file with an invalid sequence mid-file; an injected write failure
    on the second file of a review-round write and of `migrate-v2.1-to-v2.2 --write`
  - **When**: each run
  - **Then**: the invalid file is refused, named, before any write; a gate reading it
    reports an error; the failure run names the files written and not written
- **TC-9 (AC6, 303.1.2)**: each of the three gating hooks, fed invalid UTF-8 on STDIN,
  `@ARGV`, environment and files one at a time, still denies
- **TC-10 (AC8, 303.1.2)**: per-protection tests (symlink refusal, `fchmod` on the handle,
  exclusive create, lock) pass for every converted writer; `cwf-apply-artefacts`
  fail-closed callers die with the reason
- **TC-11 (AC7, 303.1.3)**: `io_boundary`/`no_shell_spawn` pass the tree and fail each
  seeded bypass named in AC7, plus a shell-form `system`/`exec`
- **TC-12 (AC10, 303.1.3)**: `perl.md` states the rule; a grep of shipped docs, skills
  and conventions finds no `PERL5OPT` rule; `check_perl5opt` and the settings-merge
  install are gone

### Non-Functional Test Cases
- **Performance (NFR1)**: `prove -rQ t/` wall time before 303.1.1 and after 303.1.3,
  recorded; a rise over 10% is investigated.
- **Security (NFR4)**: TC-2, TC-9, TC-11; `cwf-manage validate` OK with every changed
  hash refreshed in its own commit.
- **Usability (NFR2)**: TC-8 and TC-11 failure messages name the file, channel or line
  and what to do.
- **Reliability (NFR5)**: TC-8.

## Test Environment
### Setup Requirements
- Scratch task trees and git repos under `tempdir`; no test touches this repo's
  `implementation-guide/`, except TC-4, which reads it.
- FR5 environments: run the suite three times, `PERL5OPT=-CDSLA`, `PERL5OPT` unset,
  `LC_ALL=C`; supplied by the owner where the sandbox env blocks it.
- `pod_usage`: the oldest `Pod::Text` that can be run, version recorded.

### Automation
- `prove -rQ t/` (Test::More, core only); no CI, run locally per commit.

## Validation Criteria
- [ ] TC-1–TC-12 pass on 303.1's branch after 303.1.3
- [ ] `prove -rQ t/` passes under the three FR5 environments
- [ ] `cwf-manage validate` OK
- [ ] NFR1 timing recorded

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1–TC-12 pass; all three FR5 environments pass; NFR1 unmeasured (no baseline).

## Lessons Learned
The three FR5 suite runs took 21 minutes in sequence; see the backlog entry "Run the test
suite under several environments in parallel, one worktree each".
