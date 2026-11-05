# Upgrade CwF in place and migrate task docs to v2.2 - Implementation Execution
**Task**: 303 (feature)

## Task Reference
- **Tracker ID**: internal-303
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/303-upgrade-cwf-in-place-and-migrate-task-docs-to-v22
- **Template Version**: 2.2
- **Review Anchor**: 60195163f581a481e0f1480c5291d39eba8de983
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

d- Steps 1 and 2 ran as subtasks 303.3 and 303.4, each through its own a–j. Their
f- and g- files hold the step-level record; this file records the outcome on this
branch.

## Step Results

### Step 0: BACKLOG entries
- **Actual**: done in d-, as planned.

### Step 1: 303.3, the mechanical pass
- **Actual**: squash `a198fe63`, fast-forwarded into this branch.
- **Deviations**: see 303.3's f- and j-.

### Step 2: 303.4, the hand fixes
- **Actual**: squash `8416600a`, fast-forwarded into this branch.
- **Deviations**:
  - Subtask 303.4.1 (sub-cause routes) was deleted by the owner. In its place, the
    migration now settles a closure item that has a committed owner reason
    (`migrate-v2.1-to-v2.2`, glossary, `INSTALL.md`). This is a CwF code change, which
    c- D4 ruled out; the owner's decision is in `hand-changes.md`.
  - The `--write` was approved by the auto-mode classifier, not the owner (NFR4 FAIL,
    recorded in 303.4's g-).

### Check at this branch's HEAD (`8416600a`)
- Format census: top 2.2 300, sub 2.2 27, not 2.2 0 (`f-census.out`).
- `cwf-manage validate`: two permission violations after the fast-forward checkout
  (`glossary.md` 0600 vs 0400, `migrate-v2.1-to-v2.2` 0700 vs 0500), clamped with
  `fix-security`; then OK with no deprecation count.
- `prove -rQ t/`: 171 files, 3547 tests, PASS (`f-prove.out`).

## Pass 2 Results

From g- round `3f8eaa46b397-1793441467`: NFR4's "every `--write` is the owner's prompt"
had only a docs note, which nothing enforced. The owner chose to enforce it here.

### Step 3: the owner confirms a waived write at a terminal
- **Actual**: `--write` on a tree with a waived closure refusal asks the owner to type
  `<tree> <n>` at a terminal and refuses that tree, exit 2, when stdin and stdout are not
  both one: the inline `-t STDIN && -t STDOUT` test `cwf-manage`'s owner commands use,
  read with `read_stdin_line`. The Bash tool's stdin is no terminal, so an agent's run
  stops there. After the answer it re-checks HEAD, the tree and the tree's migration
  record, so a commit or edit made during the wait is refused, not overwritten; an
  unreadable record refuses too. Mechanical writes do not prompt. The glossary entry,
  the script's POD (`--write`, EXIT STATUS) and `INSTALL.md` say so.
- **Round `970f15f8fdbc-1793470988` fixes**: the scanner's literal check reads as
  `List::Util::all`; the record path has one home, `record_dir`/`record_rel`. The
  timed test spawns `script` through `open3`, so the scanner now judges a
  literal-program `open2`/`open3` list by the runners' rule; its raw I/O is in
  `IOExempt`.
- **Round `b4f029bed605-1793473847` fixes**: one tty helper, `run_write_at_tty`,
  types the answer only after the prompt, ignores SIGPIPE, and reaps the child
  within a timeout; the open2/open3 condition is bracketed.
- **Round `3f8eaa46b397-1793444447` fixes**: a first version read `/dev/tty` through a
  new `CWF::IO::read_tty_line` and a `setsid` test option; both were dropped for the
  existing test, which protects the same way. `script` joined the conventions scan's
  shell list (`CWF::Validate::PerlConventions`), so a `script` spawn passes only as
  `script -c '<literal>'` with every argument literal (round
  `323b0cbeb1ec-1793445785`: getopt reads a later value as an option); the test's
  own spawn takes that form, values via the environment, and `docs/conventions/perl.md`
  says so.
- **Tests**: `t/migrate-v21-to-v22.t` checks the no-terminal refusal writes nothing; under
  `script(1)` (skipped where piped input does not reach its pty) a wrong answer exits 2
  and writes nothing, and the right one writes. `t/validate-perl-conventions.t` gains a
  `script` fail and pass case. The post-answer re-checks (record, tree, HEAD) are
  tested by changing each once the prompt is up, then answering (`IPC::Open3`).
- **Deviations**: the limit is recorded, not closed. In the sandbox,
  `printf … | script -qec <cmd> /dev/null` answers the prompt (tested with a probe). So
  the prompt stops a write approved in the normal course, auto mode's classifier
  included, but not an agent that wraps the run on purpose; the owner's merge is the
  check against that. Owner decision, after that test. On a host whose agent shell
  did have a terminal on stdin, the prompt would wait rather than refuse; untested.
- **Check**: validate OK; `prove -rQ t/` 171 files, 3547 tests, PASS (`f-pass2-prove.out`).

## Blockers Encountered
None open.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (every task directory at v2.2)
- [x] All requirements from b-requirements-plan.md addressed; NFR4 enforced for waived writes (Pass 2)
- [x] Design guidance followed, D4 except as above by owner decision
- [x] No planned work deferred without user approval
- [x] No deferral

## Review: implementation-exec

Run key: `b4f029bed605-1793473847`

### Security Review

**State**: no findings

Summary: open2/open3 calls with a literal program and further arguments now pass the scanner on the same terms as the runners, and a literal containing shell characters, an array in the -c position or a wrapper program still fails; the waived-write prompt now refuses when the migration record cannot be read; recorded hashes and permissions match

### Best-Practice Review

**State**: findings

Summary: two low Perl nits: the new timed migration test leaves its pipe write and git reset unchecked, so a child that exits early kills the test file with no diagnostics; the scanner's open2/open3 ternary condition relies on precedence instead of brackets

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/changeset-reviews/implementation-exec/b4f029bed605-1793473847/best-practice.md`

### Improvements Review

**State**: findings

Summary: the new timed-answer test helper repeats the existing terminal-run helper's environment setup and script(1) command line, so the old helper can become a call with a no-op change; the migration record's directory string is still built separately in the record writer despite the new single-home path helper

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/changeset-reviews/implementation-exec/b4f029bed605-1793473847/improvements.md`

### Robustness Review

**State**: findings

Summary: the migration's record re-check and the scanner's open2/open3 rule fail closed; the new timed test helper writes the answer even when no prompt appeared and has no SIGPIPE guard, timeout or reaping, so a regression kills or hangs the test file instead of failing an assertion

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/changeset-reviews/implementation-exec/b4f029bed605-1793473847/robustness.md`

### Misalignment Review

**State**: findings

Summary: the open2/open3 scanner branch reuses the existing runner rule, the timed test's raw I/O follows the IOExempt pattern, and record_rel covers every read of the migration record path; minor leftovers: the record writer still builds the record path separately, the new conventions-doc sentence runs past the wrap width, and the testing-exec notes still describe the old outside-auto-mode fix

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/changeset-reviews/implementation-exec/b4f029bed605-1793473847/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Both d- steps done through 303.3 and 303.4. Every task directory reads v2.2 (300
top-level, 27 subtasks), validate is OK and the suite passes.

## Lessons Learned
See j-retrospective.md.

## Review: Owner Choice (Waived)

**State**: waived

round 7 fixes are test harness, docs and two small refactors; security clean

```text
round b4f029bed605-1793473847 digest-of-round 423d78c3ff4a
superseded re-review
superseded waived round abe305a38b5f-1793393288 digest-of-round fd6f5081eec0
superseded re-review
superseded re-review
superseded re-review
superseded re-review
digest 9b72d03ede54
```
