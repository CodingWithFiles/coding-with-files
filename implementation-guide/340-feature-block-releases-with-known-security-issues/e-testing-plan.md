# Block releases with known security issues - Testing Plan
**Task**: 340 (feature)

## Task Reference
- **Tracker ID**: internal-340
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/340-block-releases-with-known-security-issues
- **Template Version**: 2.2

## Goal
Show that each acceptance criterion of b- holds, and that every way for the check to fail refuses instead of passing.

## Test Strategy
### Test Levels
- **Unit**: the readers in `CWF::Backlog`, `display`, `parse_semver`, the deny rule, the route a round takes
- **Integration**: `backlog-manager` on real files; the closing gates on scratch repositories with seals; `cwf-release-check` on a
  clone with a local bare repository as its remote
- **System**: `git push` through the installed hook, dispatcher and check
- **Acceptance**: the owner's two steps, TC-19 and TC-20

### Test Coverage Targets
- Every acceptance criterion has a test case below, and every refusal in c- a test that reaches it
- Each new test that expects a refusal has a twin that passes with the one cause removed, so it cannot pass for another reason
- Existing tests: all pass. One whose expected verdict changes is named in f- with the decision that changes it

## Test Cases
### The record (`t/backlog-security-impact.t`)
- **TC-1** (AC1): what counts as an impact
  - **Given**: a backlog with no impact, one in another format, one with a fenced example, and one for each fault: a misplaced
    field, two on one entry, another spelling or key case, one to three leading blanks, bold instead of a heading, an unclosed
    fence, no UID
  - **When**: `security_issues` reads it
  - **Then**: the first three hold no issue; each fault answers "cannot be read", and `BACKLOG-012` names its line. `low`,
    `Critical` and an empty value read as High
- **TC-2**: every heading the parser reads as the field is an impact line. Built from generated spellings, so the two patterns
  cannot drift
- **TC-3** (AC3): `retire`
  - **Then**: `--fixed` and `--not-fixed` write D2's line directly under the UID. Refused, with both files unchanged: neither
    option, both, `--not-fixed` with no note, either on an entry with no impact, an entry with an impact and no UID
- **TC-4**: an interrupted `retire`
  - **Given**: the changelog written and the backlog not
  - **Then**: a re-run with no option finishes; one with another outcome is refused and names the recorded one, also after the
    entry has gone; a block with no line for a rated entry is refused and shows the line to add
- **TC-5**: `CHANGELOG-011` reports a malformed line, which reads as High and not fixed, and a misplaced one, which is not read.
  A fenced one is neither
- **TC-6**: `add` and `modify` write the field, `modify` repairs a bad value, and both refuse a value that is not one of the three

### The gates (`t/deferred-security-finding.t`, on fixtures from `t/seal-closure.t`)
- **TC-7** (AC5): closing a phase
  - **Given**: a sealed round with security findings
  - **Then**: each of these keeps it open: a deferral to an entry with no impact, with `--security` given before or after the
    flag (route `rate`); two findings with one deferred and one unanswered (route `flag`); a deferral for a report that cannot
    be counted. Rating the entry closes the first. `control` and the commit hook give the same command to run
- **TC-8**: the order owner, flag, rate, fix, for each pair of routes that can hold at once
- **TC-9** (AC5): finishing a task
  - **Given**: a deferral in round 1 of an early phase, and one in a subtask
  - **Then**: `j` and the squash are refused when the entry was deleted or lost its impact later; when the flag record, or its
    whole directory, was deleted; and when a record does not verify. They pass when the entry was retired, fixed or not. A
    waiver of `j` changes none of this
- **TC-10**: a record that only a merge brought in, and one under a path with a non-ASCII name, are both found
- **TC-11** (AC5): what was closed stays closed
  - **Given**: a phase and a squashed task that the old rule accepts and the new one does not
  - **Then**: the phase reads as closed and `control` moves on; the next task finds its start; `verify` passes for the other
    task. The commit hook still refuses the same state when it is being made
- **TC-12**: the recorder refuses early for the same two causes, and accepts the flag once the entry is rated

### The check (`t/cwf-release-check.t`)
- **TC-13** (AC1): refusals and passes by the released backlog: medium, high, an unknown value, unreadable, a backlog blob
  deleted from the object store; then none, another format, and no file
- **TC-14** (AC3): one case for each thing listed: lowered, taken off, deleted, retired as not fixed, whole backlog lost, recorded
  and removed between releases, recorded and removed on a side branch that was merged, only in the current backlog, rated
  differently there, an unreadable old version, an unreadable current one, an unreadable changelog. Retired as fixed is printed
  and asks nothing, also when recorded and retired in one commit. An issue found in two ways is one line
- **TC-15** (AC4): which release is the last one: none on the remote; none an ancestor; a refused tag left in the clone; a moved tag;
  `v1.10.0` above `v1.9.0`; a shallow clone; an unreachable remote
- **TC-16** (AC2, AC6): the answer
  - **Given**: a terminal from `script`; skipped, and said so, where that cannot be had
  - **Then**: `yes` passes, `no` and an empty line refuse, two releases ask once, and output sent to a file does not hide the
    text. With no terminal the text is on stderr and the push refused. Nothing to list asks nothing
- **TC-17** (AC8): a title and a tag name with an escape sequence, a zero-width character and a direction mark show marks. A name
  with shell characters runs nothing. A remote URL with a password appears in no output, also when the push names the URL and
  when `ls-remote` fails
- **TC-18** (AC6): through `git push`, with the real hook
  - **Then**: a branch, another kind of tag and a deleted release tag pass, with the check not reaching `ls-remote`; a branch
    pushed with a refused release is refused too; two releases are both checked; a project's own part still runs; by hand gives
    the same answer. Wrong arguments exit 2, and a value starting with `-` is one

### The rest
- **AC7** (`t/trust-files.t`): denied with the flag before or after the remote and tag, after `sleep 1 &&`, with options before
  `push`, in quotes, over a continued line, and shortened to `--no-veri`. Allowed: a plain push, `git commit --no-verify`, and the
  flag in the next command. A 100 kB command that nearly matches is judged in under a second. `t/cwf-manage-update-end-to-end.t`
  covers the updated install
- **Installer** (`t/cwf-apply-artefacts-hooks.t`): a fresh and an updated install both get the `pre-push` hook and its part
- **Shared text and versions**: `t/io.t` (the wider set, and that ordinary accented text stays readable), `t/common.t` and
  `t/validate-config.t` (a trailing newline and non-ASCII digits are refused)
- **AC9**: read in g- against the list in b-; the glossary's links are checked by the existing docs tests

### Acceptance Test Cases
- **TC-19** (AC10): the script reports the same number of UIDs in `security-ratings.md` and `BACKLOG.md`, and the same set. The
  owner has confirmed the security issues and levels
- **TC-20** (AC11): the owner pushes a real release tag to a scratch remote, sees the question and answers it. The agent prepares
  the scratch clone and remote outside this repository, and gives the owner a short command. Nothing is tagged or pushed here

### Non-Functional Test Cases
None beyond the above: b- sets none.

## Test Environment
### Setup Requirements
- Scratch repositories made by `CWFTest::Fixtures`, isolated from the user's git settings, with local bare remotes. No network
- Core Perl modules and git

### Automation
- `prove -rQ -j16 t/`, in the background. New files are split by subject so that they run side by side

## Validation Criteria
- [ ] All test cases passing
- [ ] `cwf-manage validate` clean
- [ ] TC-19 and TC-20 done by the owner before g- closes

## Decomposition Check
As in c-: one signal, no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every case passes; see g-. TC-1 expected a field with leading blanks to be unreadable, and it reads as the field.

## Lessons Learned
None beyond j-.
