# Recorded phase sets self-contained - Testing Plan
**Task**: 286 (bugfix)

## Task Reference
- **Tracker ID**: internal-286
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/286-recorded-phase-sets-self-contained
- **Template Version**: 2.2
- **Review Anchor**: dc36c2e7994295f611aa9de88fa683871324e355

## Goal
Show that each b- acceptance criterion (AC1–AC8, AC3a, AC4a) holds under c- as revised,
with its D5 token table authoritative. Show that no existing behaviour changes, using
the census.

## Test Strategy
### Test Levels
- **Unit**:
  - `CWF::WorkflowFiles::pool_linked_names_from_dir` and the V21 wrapper;
  - the `CWF::TaskLayout` vocabulary and rank rule;
  - the `CWF::Validate::Templates` cross-type letter check;
  - `CWF::PhaseSetHistory` (replay, classification, approvals, `violations`);
  - `_approve_phase_set`.
- **Integration**, as subprocesses in a fixture repo (the `t/cwf-manage-fix-security.t`
  pattern with a split-stream runner):
  - `cwf-manage validate [--verbose]`;
  - `approve-phase-set`;
  - `status-aggregator-v2.1` under an argv-logging git shim.
- **System**: this repository (d- Steps 9–10): validate output, owner approval, census,
  timings.
- **Acceptance**: AC mapping below.

### Test Coverage Targets
- Every D5 row (task, repo and store tokens, and each stale reason): at least one case,
  with its disposition (violation or reported) asserted through the validate exit
  status.
- Every FR1 refusal and admission.
- Regression: `prove -r t/` ≥ baseline + new cases, 0 failures; census byte-identical.

## Test Cases
### Functional
Fixtures are built with `CWFTest::Fixtures` (`isolate_git`, `create_git_repo`,
`create_templates_tree`, `create_task_dir`/`create_task_chain`,
`add_phase_set_record`, `commit_all`).

**Vocabulary and record rule** (`t/workflowfiles-v21.t`, `t/tasklayout.t`,
`t/validate-templates.t`)
- **TC-1** (AC1): given a bugfix record containing `h-rollout.md`, which is in the
  vocabulary, `resolve` returns the record, with no carp.
- **TC-2** (AC1): given each malformed class (duplicate, out of order, carrier omitted,
  empty), `resolve` returns the default set, with one carp and a score of 25.
- **TC-3**: an unsupported `Feature` type falls back, with a carp.
- **TC-4**: `pool_linked_names_from_dir`:
  - keeps valid `../pool/<name>` links;
  - drops regular files, wrong targets and dangling links;
  - a directory with zero links gives `determined => 0`;
  - a `classify_entry` die gives `determined => 0`, not a dropped name;
  - the V21 wrapper returns the same result as the core over the real directory.
- **TC-5**: with `hotfix` undetermined, other types' records still resolve.
- **TC-6**: a name held only as a regular file is outside the vocabulary.
- **TC-7**: a cross-type letter clash is a `phase-letter` violation; the same name in
  several types is not.
- **TC-8**: `phase_names_union` output is unchanged.

**Recorded type header: the cheap method** (`t/workflowfiles.t`, `t/tasklayout.t`,
`t/record-phase-sets.t`, `t/validate-workflow.t`)
- **TC-H1** (AC1): the reader returns `type_state` on every path:
  - absent;
  - recorded;
  - unparseable, a second line, or non-ASCII digits → malformed;
  - a header with no Task Reference → recorded;
  - an unreadable file → malformed.
- **TC-H2** (AC1): given a well-formed header whose type differs from the caller's,
  `resolve` uses and returns the recorded type.
- **TC-H3** (AC1): an unusable header (wrong number, including `275.1` vs `275.10`, or an
  unsupported type) falls back to the directory type. The phase-set record still
  applies, and there is no fallback to current templates. `record_candidate` gives
  `state => recorded`, `type_state => malformed`.
- **TC-H4**: with no header, `record_candidate` gives `state => recorded`, `type_state
  => absent`, and the task is counted in the single unrecorded line.
- **TC-H5** (AC1a), `record-phase-sets`:
  - report-only lists the missing headers;
  - `--write` adds only the header, and the Phase Set line is byte-identical afterwards,
    including for a legacy doc missing a phase file;
  - a doc with an existing, malformed or wrong-number header is never written, and is
    reported as `type-header-malformed`;
  - `no-title` is refused;
  - read-back;
  - a second `--write` is a no-op.
- **TC-H6**: `task_type_header_set` directly:
  - it refuses an unsupported type;
  - after a refusal the bytes are unchanged;
  - blank-line rule, both cases;
  - a `**Task**:` line only inside a fence counts as absent.
- **TC-H7**: a wrong-number header produces validate's "unusable type header" line,
  not silence.
- **TC-H8**: `clamp_task_path` keeps a subtask path and returns undef for a bad segment.

**Status stays git-free** (`t/phase-set-status-no-git.t`)
- **TC-9** (AC2): `resolve`/`compare` under the shim: the log is empty.
- **TC-10** (AC2): the aggregator subprocess logs no `ls-tree` and no `log … -M`.
- **TC-11** (AC2): `CWF/PhaseSetHistory.pm` is not in `%INC`.

**History replay and classification** (`t/phase-set-history.t`)
- **TC-12** (AC3): classes: agrees; narrowed; widened; both.
- **TC-13** (AC3), dating:
  - a moved directory is dated to its creation;
  - a v1.0 `plan.md` → `a-plan.md` move;
  - a delete then re-add keeps its earliest origin;
  - a move plus heavy edit is linked by task number;
  - coexisting duplicate numbers are unaffected;
  - a carrier committed then deleted, but still on disk, is judged against `%gone`.
- **TC-14** (AC3): a delete and re-add under another type gives `type-changed`; the
  carrier renamed to `a-plan.md` gives `carrier-changed`. Both are also tested within
  one commit where the new path sorts before the old one (D-before-A buffering).
- **TC-15**:
  - the file-order rename agrees (FR6);
  - the `.cig/templates` fallback;
  - a subtask after its parent changed templates reads `differs`;
  - a pre-Task-4 `1-cig-…` dirname takes its type from the layout segment.
- **TC-16**: per-task tokens `no-templates`, `version-mismatch`, `no-type`,
  `not-committed`, `root-commit`, and a per-task `git-failed` after which the run
  continues.
- **TC-17**: repo-wide tokens:
  - `not-a-work-tree`;
  - `no-commits`;
  - `shallow`, three ways (a `file://` clone, `.git/shallow`, `.git/info/grafts`);
  - `git-unavailable`;
  - `no-task-base`;
  - `tree-unreadable` (skipped unless `permissions_enforced`);
  - a parse-invariant break → `git-failed`;
  - a die → `internal-error`.

  In every case, per-task work stops.
- **TC-18**: robustness against config and history rewriting:
  - `log.showSignature=true` and `log.showRoot=false` do not change the result;
  - a date-skewed order is handled;
  - a `git replace` of a historical tree has no effect;
  - a committed task is never `not-committed`.
- **TC-19** (AC3): an edited Baseline Commit changes no class.
- **TC-19a** (AC3), the type check runs first (D3c):
  - a recorded type different from the historical type → `type-changed`;
  - a forged header with the phase set deleted → `type-changed`;
  - a changed type with no templates → `type-changed`, not `unverifiable`;
  - the header deleted and the phase set narrowed → narrowed violation;
  - no header → compared with the directory type.

**Approvals** (`t/phase-set-history.t`)
- **TC-20** (AC4):
  - an approval applies;
  - a name change voids it (`record-changed`);
  - a whitespace-only edit keeps it;
  - `type-changed` applies only when `from_type` matches.
- **TC-21**: stale entries: `no-such-task`, `now-agrees`, `not-recorded`,
  `type-changed-since`.
- **TC-22**: a duplicate task, bad JSON, the wrong shape, or a `HEAD` symlink gives
  `approvals-unreadable`, with none applied.
- **TC-23** (AC4a): a working-tree-only store, a differing working copy or a
  working-copy symlink gives `approvals-uncommitted`, with none applied.
- **TC-24**: a `git replace` of the committed store blob is ignored.
- **TC-25**: hostile `task` text (newline, ANSI escape, fake `validate: OK`) is withheld
  and counted, never echoed.
- **TC-26**: `write_approval`:
  - refuses over an unparseable working store and leaves its bytes unchanged;
  - replaces and sorts entries;
  - writes a new file at 0600;
  - is never called by `check` (the store is unchanged across a `check`).
- **TC-27**: `_approve_phase_set`:
  - not `differs` → refused;
  - `differs` → written;
  - `type-changed` shows both types and writes `from_type`;
  - an unresolvable task → refused;
  - an unreadable store → refused;
  - a subtask's path is shown in full (clamped per segment).

**Validate and CLI, end to end** (`t/cwf-manage-phase-set-history.t`)
- **TC-28** (AC3a), exit status:
  - narrowed or `type-changed` → exit 1, with the violation text naming both remedies;
  - widened → exit 0;
  - `no-commits` → exit 0.
- **TC-29** (AC3a), verbose output:
  - the widened line and the counts appear only with `--verbose`;
  - the exit status is the same either way;
  - the new lines come after the Task-285 lines.
- **TC-30**, failure containment:
  - an `internal-error` from a stub module → exit 1, the detail on stderr only, and the
    security output still printed;
  - a `violations` die after `check` → `internal-error`, and no reported line printed.
- **TC-31**: a subtask narrowed → its full task-path appears in the violation.
- **TC-32**: an unknown validate argument → exit 1 through `die_msg`.
- **TC-33**: `approve-phase-set` with stdin from `/dev/null` → exit 1, the terminal
  message, and nothing written (fixture task only).

### Non-Functional
- **Performance (AC7)**:
  - validate adds ≤ 5 s on this repository, with and without `--verbose`;
  - the status aggregator's slowest of 5 runs is within the Step 1 threshold (slowest
    baseline + 20 %). Otherwise stop for the owner.
- **Security (NFR4)**: TC-18, TC-19, TC-22 to TC-25, TC-30 and TC-33.
  - Code check: every git call in `CWF::PhaseSetHistory` goes through `_git`, with
    `--no-replace-objects --literal-pathspecs`.
- **Reliability (NFR5)**: TC-16, TC-17, TC-30.
- **Usability (NFR2)**: TC-28 (fix text), TC-29 (quiet by default).

### Acceptance (this repository)
- **TC-34** (AC5):
  - default validate: no violations, and one `no-templates` line (1, 1, 1, 2, 3);
  - `--verbose` also shows Task 260 widened and the counts 284 / 1 / 5;
  - after the owner approves and commits: Task 260 is listed as approved, 0 `differs`,
    and the same 5 `unverifiable`.

  All outputs are recorded in g-.
- **TC-35** (AC6): the census diff is empty.
- **TC-35a** (AC1a/AC6), the header backfill on this repository:
  - the report-only run shows 46 missing and 0 malformed;
  - `--write` touches only those 46 docs, one header each;
  - a second report-only run shows 0 missing;
  - the census is still unchanged.

  Recorded in g-.
- **TC-36** (AC8): `prove -r t/` and `cwf-manage validate` are green.

## Test Environment
### Setup Requirements
- Temporary git repos only, through `CWFTest::Fixtures` with `isolate_git`. No network.
- Fixture subprocess runs copy `.cwf/` into the fixture. Stub modules are written only
  into the fixture copy.
- A TTY cannot be simulated (no core pty module). The guard is covered through the
  `/dev/null` subprocess.
- Task 285's scratch `census-all.pl` and `census-all-after.txt`.

### Automation
- TC-1–TC-33 run under `prove -r t/`. TC-34 and TC-35 are run by hand in g-, with
  their output recorded.

## Validation Criteria
- [ ] TC-1–TC-33 and TC-H1–TC-H8 passing
- [ ] TC-35a backfill recorded
- [ ] TC-34 outputs recorded, with 0 `differs` after the owner's approval
- [ ] TC-35 census unchanged
- [ ] Performance within thresholds
- [ ] `prove -r t/` and `cwf-manage validate` green

## Decomposition Check
No new signals. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All cases pass (g-), including TC-34's post-approval half after the owner's
approval (d0ff5e27): 1 approved, 0 differs, 5 unverifiable, validate OK.

## Lessons Learned
Mutation checks on the git hardening showed the tests discriminate; worth keeping
for any security-relevant wrapper.
