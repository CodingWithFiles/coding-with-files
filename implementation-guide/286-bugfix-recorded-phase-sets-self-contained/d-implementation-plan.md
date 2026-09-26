# Recorded phase sets self-contained - Implementation Plan
**Task**: 286 (bugfix)

## Task Reference
- **Tracker ID**: internal-286
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/286-recorded-phase-sets-self-contained
- **Template Version**: 2.1
- **Review Anchor**: 9dabe4e9e4242eba3369bfa63677f004113c5e36
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement c- D1–D9 as revised in design round 2:
- the pool-link vocabulary and cross-type letter check;
- `CWF::PhaseSetHistory` (history replay with task-number continuity, the D5 token
  table, `violations()`, and approvals read from `HEAD`);
- `cwf-manage validate [--verbose]` and `approve-phase-set`;
- docs, comments and tests.

The Task 260 approval is the owner's.

## Preconditions (stop points)
- **P1 — Owner decisions**: all decided (b- § Owner decisions, c- § Owner decisions
  raised here). No open blocker.
- **P2 — Task 260's approval is human-only (D-E).** Step 9 stops. The owner runs
  `approve-phase-set` in their own terminal and commits the store. An agent never
  writes `phase-set-approvals.json`, by any route. No test runs the CLI against this
  repository's tree.
- **P3 — D-G**: the owner adds the deny rules to this repository's
  `.claude/settings.json` and CLAUDE.md. This task edits neither file. The install-time
  half is out of scope (c- § D-G), and is flagged at handover.

## Refinements of c- made here (implementation plan review)
Each one is stricter than c- or reuses existing code. None changes an owner decision.
- **Vocabulary reader.** The logic lives in a dir-taking core,
  `CWF::WorkflowFiles::pool_linked_names_from_dir($dir, $type)`, beside
  `phase_set_from_dir`. It is non-exported and called fully qualified, per
  `WorkflowFiles.pm:44`. `V21::pool_linked_names($type)` is the one-line wrapper that
  binds `$TEMPLATES_DIR`. This is the existing split, and it is what lets the fixture
  tests reach the core.
- **Replay order.** Each commit's records are buffered, and every `D` (including an `R`
  treated as `D` + `A`) is applied before any `A`. Git prints a commit's records in path
  order, so an `A` could otherwise come before its matching `D` and escape D3b.
- **Git hardening.** Every git call in `CWF::PhaseSetHistory` goes through one
  module-level prefix: `--no-replace-objects --literal-pathspecs`. This covers the log,
  both `ls-tree` calls, `cat-file` and the probes, not only the log. The log also gets
  `-c log.showRoot=true`, so a user's `log.showRoot=false` cannot drop the root commit's
  adds.
- **Task-path clamping.** Task-paths are clamped **one segment at a time**, through
  `clamp_task_path` (below). `clamp_name` rejects `/`, so a whole-path clamp would
  withhold every subtask.
- **Rendering.** The reported lines are built inside the same guarded `eval` as `check`
  and `violations`, into an array printed later. On failure none are printed and one
  `internal-error` violation is pushed.
- **TTY guard.** `-t STDIN && -t STDOUT` is written inline in `cmd_approve_phase_set`,
  as in `cwf-apply-artefacts:342`. The `_tty_ok` helper is dropped (improvements
  review): a four-combination unit test of `&&` cannot catch the only real regression,
  a wrong handle at the call site. The subprocess case tests the call site.
- **Unknown `validate` argument.** It goes through `die_msg` and exits 1, the
  `fix-security` pattern. It no longer exits 2.
- **A bad header does not invalidate the phase set** (round 3 robustness review;
  refines c- D1's "a malformed header makes the whole record malformed").
  - An unusable header is one that is malformed, has a number that is not `eq` the
    directory's, or names an unsupported type. Only the header is set aside: the type
    falls back to the directory name's, and the phase-set record stands.
  - Otherwise a damaged header would push the status path onto the type's current
    templates, which is the dependency this task removes. It would also break the rule
    that the history check compares "every record `resolve` uses".
  - The decision is made in one place, `CWF::TaskLayout::_recorded_type($task_dir,
    $rec)` → `{ type_state => recorded | absent | malformed, type }`. Both `resolve` and
    `record_candidate` call it.
  - `validate` reports `type_state eq 'malformed'` on its own line (`task(s) with an
    unusable type header`), reported rather than a violation. The history type check
    already turns a real type forgery into `type-changed`.
  - `record-phase-sets` reports such a doc as `type-header-malformed` and never writes
    it.
- **Header writer.** `task_type_header_set` writes the `$num` it is given and does not
  compare it with the directory (improvements review). Its only caller derives `$num`
  from the directory. The read-back and `resolve`'s `eq` check both catch a wrong
  value.
- **Header backfill write path.** The pass reuses `record-phase-sets`' existing `_write`,
  parameterised as `_write($item, $do_write, $read_back_ok)`: the `in_dir` walk, the
  `lstat` recheck, the eval'd write, the read-back and the failure mapping. One copy of
  that code, not two. Selection stays separate, so the header pass never calls
  `phase_set_record_set`.
- **Task-path clamp.** An exported `CWF::TaskLayout::clamp_task_path($path)` sits beside
  `clamp_name`. It returns the path if every `/` segment passes `clamp_name`, otherwise
  undef. `PhaseSetHistory` and `cwf-manage` use it; there are no inline copies.
  `TaskStack.pm:614` is left as it is (out of scope).

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/WorkflowFiles.pm`:
  - `pool_linked_names_from_dir($dir, $type)` (the core);
  - `our $TASK_HEADER_RE`;
  - `recorded_phase_set` gains `type_state`, `type` and `type_num` on every return
    path (c- D1);
  - the caller comment on `phase_entry_name`.
- `.cwf/lib/CWF/TaskState.pm`: `task_type_header_set($plan, $num, $type)` (c- D1b).
- `.cwf/scripts/migrations/record-phase-sets`: the separate header-backfill pass (c-
  D1b). It never calls `phase_set_record_set` on a doc that already has a recorded phase
  set.
- `.cwf/lib/CWF/Validate/Workflow.pm`: the unrecorded count becomes `state eq
  'candidate' || type_state eq 'absent'`. A new accessor, `malformed_type_headers()`,
  counts `type_state eq 'malformed'` for the reported line.
- `.cwf/lib/CWF/WorkflowFiles/V21.pm`: the `pool_linked_names($type)` wrapper.
- `.cwf/lib/CWF/TaskLayout.pm`:
  - `_version_vocabulary`, and exported `version_vocabulary`;
  - the rank change in `_record_well_formed`;
  - `_recorded_type($task_dir, $rec)`, the one decision on the header;
  - in `resolve`, a usable recorded type wins over the caller's type and is returned;
    an unusable header falls back to the directory type, and the phase set stands;
  - `record_candidate` adds `type_state` (from `_recorded_type`) and keeps `state`
    unchanged;
  - exported `clamp_task_path`;
  - the header and sub comments are rewritten;
  - `phase_names_union` is untouched.
- `.cwf/lib/CWF/Validate/Templates.pm`: the cross-type `phase-letter` check (D1a), and
  `classify_entry`'s caller comment.
- `.cwf/lib/CWF/PhaseSetHistory.pm` (new): `check`, `violations`, `load_approvals`,
  `write_approval`, plus the private `_probe_repo`, `_replay`, `_historical_type`,
  `_historical_set`, `%FILE_ORDER_RENAME`.
- `.cwf/scripts/cwf-manage`:
  - `cmd_validate`: `--verbose` parsing, the guarded call before `@all_violations`
    (D7), and the reported lines;
  - `cmd_approve_phase_set` (inline TTY guard), `_approve_phase_set($git_root,
    $task_path, $out_fh)`, dispatch and help.

### Supporting Changes
- `.cwf/docs/glossary.md` (hash-recorded, 0400):
  - `recorded phase set` rewritten to cover both parts, including the recorded type;
  - `layout` updated: the recorded type comes first, the directory name is the
    fallback;
  - new entries `version vocabulary`, `reference commit`, `historical set` and
    `phase-set approval`, with index lines.
- `.cwf/docs/abstractions/central-template-pool.md` (hash-recorded, 0400).
- `.cwf/security/script-hashes.json`: add `CWF::PhaseSetHistory`, and refresh:
  - `V21.pm`, `TaskLayout.pm`, `WorkflowFiles.pm`, `TaskState.pm`;
  - `.cwf/lib/CWF/Validate/Templates.pm`, `.cwf/lib/CWF/Validate/Workflow.pm`;
  - `cwf-manage`, `record-phase-sets`;
  - the glossary and `central-template-pool.md`.
- **The 46 legacy plan docs**: type headers written by `record-phase-sets --write` (code),
  in Step 9. Never edited by hand.
- `t/lib/CWFTest/Fixtures.pm`: `commit_all($repo, $msg, $epoch)` (fixed author and date,
  under `isolate_git`).
- Tests:
  - `t/tasklayout.t`
  - `t/workflowfiles.t`
  - `t/record-phase-sets.t`
  - `t/workflowfiles-v21.t`
  - `t/validate-templates.t`
  - `t/phase-set-history.t` (new)
  - `t/phase-set-status-no-git.t` (new)
  - `t/cwf-manage-phase-set-history.t` (new: validate and the CLI end to end, using
    `t/cwf-manage-fix-security.t`'s fixture pattern)
- `CHANGELOG.md`: at the retrospective.

## Implementation Steps

### Step 1: Baseline
- [ ] Run `prove -r t/` in the **foreground**, before any edit. Record the pass count.
- [ ] Time a whole-tree `status-aggregator-v2.1` run five times. **Threshold = the
      slowest run + 20 %.**
- [ ] Re-run Task 285's `census-all.pl`; its output must be identical to
      `census-all-after.txt`. If it is not, **stop for the owner** before any edit.

### Step 2: The vocabulary (c- D1, D1a), tests first
- [ ] `t/workflowfiles-v21.t`: `CWF::WorkflowFiles::pool_linked_names_from_dir` over a
      fixture templates tree (`create_templates_tree`), plus one case showing the V21
      wrapper returns the same as the core over the real directory:
  - it keeps valid `../pool/<name>` links;
  - it drops regular files, wrong targets and dangling links;
  - a readable directory with zero links → `determined => 0`;
  - a `classify_entry` die (a local wrapper that dies) → `determined => 0`, not a
    silently dropped name.
- [ ] `t/tasklayout.t`:
  - TC-20b's `off-set name` case becomes an admission (no carp);
  - an unsupported `Feature` type → fallback with a carp;
  - `V21::pool_linked_names` locally undetermined for `hotfix` → other types still
    recorded;
  - a regular-file-only name → outside the vocabulary.
- [ ] `t/validate-templates.t`: two types linking different names at one letter → a
      `phase-letter` violation; the same name in several types → no violation.
- [ ] Watch them fail, then implement. The `require CWF::Validate::Templates` sits
      outside the `eval`, and only `classify_entry` is inside it. `phase_letter_of`
      runs over the derived names.
- [ ] `prove t/tasklayout.t t/workflowfiles-v21.t t/validate-templates.t
      t/validate-templates-classify-entry.t t/record-phase-sets.t t/validate-workflow.t
      t/phase-set-consumers.t` green.

### Step 2a: The recorded type header (c- D1, D1b), tests first
- [ ] `t/workflowfiles.t`, for the `recorded_phase_set` header result:
  - absent;
  - recorded;
  - unparseable;
  - a second line;
  - non-ASCII digits;
  - a header with no Task Reference section (`type_state => recorded`);
  - an unreadable file (`malformed`);
  - `type_state` present on every return path.
- [ ] `t/tasklayout.t`:
  - a recorded type wins over a caller-supplied type, and is returned;
  - a mismatched number is unusable, including `275.1` vs `275.10` (string `eq`);
  - an unsupported recorded type is unusable;
  - an unusable header → the type is the directory's, the phase-set record still
    applies, and the status path does **not** fall back to the current templates;
  - `record_candidate`: with no header → `state => recorded`, `type_state => absent`;
    with a malformed header or a wrong number → `state => recorded`, `type_state =>
    malformed`;
  - `clamp_task_path` on a subtask path (kept) and on a bad segment (undef).
- [ ] `t/record-phase-sets.t`:
  - report-only lists the missing headers;
  - `--write` adds only the header, and the Phase Set line is byte-identical
    afterwards, including for a legacy doc missing a phase file;
  - a doc with any `**Task**:` line before its first `##` is never written, and is
    reported (including a wrong-number header, as `type-header-malformed`);
  - `no-title` is refused;
  - read-back;
  - `task_type_header_set` directly:
    - an unsupported type is refused;
    - after any refusal the bytes are unchanged;
    - blank-line rule: a blank next line is not doubled, and a missing one is added;
    - a `**Task**:` line only inside a fence before the first `##` is absent, so the
      doc gets a header;
  - a second `--write` is a no-op (idempotence).
- [ ] `t/validate-workflow.t`: a missing header counts toward the single unrecorded
      count, with no second line. A wrong-number header gets the "unusable type
      header" line, not silence.
- [ ] Watch them fail, then implement.
- [ ] **Green gate**: `prove t/workflowfiles.t t/tasklayout.t t/record-phase-sets.t
      t/validate-workflow.t t/phase-set-consumers.t t/statusaggregator.t
      t/status-missing-phase.t t/status-terminality.t`, before Step 3 builds on this.

### Step 3: D2, the no-git test
- [ ] `t/phase-set-status-no-git.t` puts an argv-logging, pass-through `git` shim first
      on `PATH`. It asserts:
  - (a) `resolve` and `compare` in-process → the log is empty;
  - (b) `status-aggregator-v2.1` as a subprocess → no `ls-tree` and no `log … -M` in
    the log;
  - (c) `CWF/PhaseSetHistory.pm` is not in `%INC`.

### Step 4: The history replay and classification (c- D3, D3a, D3b, D4, D5), tests first
- [ ] Fixtures in `t/phase-set-history.t` are built with `isolate_git`,
      `create_git_repo`, `create_templates_tree` (rooted at `<repo>/.cwf`),
      `create_task_dir`/`create_task_chain`, `add_phase_set_record` and `commit_all`.
- [ ] Cases, one per D5 row plus:
  - **Dating**:
    - a moved directory is dated to its creation;
    - a v1.0 `plan.md` → `a-plan.md` move;
    - a delete then re-add keeps its earliest origin;
    - delete-and-re-add under another type → `type-changed`;
    - carrier renamed to `a-plan.md` → `carrier-changed`;
    - moved plus heavily edited → linked by number;
    - **same-commit delete-and-re-add where the new path sorts before the old** (both a
      type change, `286-feature-x` → `286-bugfix-x`, and a slug change) →
      `type-changed`, or the earliest origin kept. This pins the D-before-A buffering;
    - coexisting duplicate numbers are unaffected;
    - committed, then deleted, but still on disk → judged against `%gone`.
  - **Rules**:
    - the file-order rename agrees;
    - the `.cig/templates` fallback;
    - a subtask after its parent changed templates;
    - a pre-Task-4 `1-cig-…` dirname takes its type from the layout segment;
    - a committed task is never `not-committed`;
    - a date-skewed commit order is still handled (`--topo-order`);
    - `log.showSignature=true` and `log.showRoot=false` in the isolated config do not
      change the result (a task added in the root commit is still dated);
    - a `git replace` of a historical template tree does not change the result.
  - **Repo-wide rows**:
    - `not-a-work-tree`;
    - `no-commits` (a fresh `git init`);
    - `shallow`, three ways: a `file://` `--depth 1` clone (asserted shallow first), a
      `.git/shallow` marker, and a `.git/info/grafts` marker;
    - `git-unavailable`;
    - `no-task-base`;
    - `tree-unreadable` (`mode_guard`, skipped unless `permissions_enforced`);
    - a parse-invariant breach → `git-failed`;
    - a monkey-patched die → `internal-error`, distinct from `git-failed`.
  - **Per task**: a failing `ls-tree` (shim) → `git-failed`, and the run continues.
  - **Type check (c- D3c)**:
    - a recorded type different from the historical type → `type-changed`;
    - a forged header with the phase set deleted → `type-changed` (the type check runs
      for every committed task, whatever the state of its phase set);
    - a changed type with no templates at the reference → `type-changed`, not
      `unverifiable` (the type check is decided first);
    - the header deleted and the phase set narrowed → narrowed violation (the set
      comparison runs whatever the `type_state`);
    - no header → compared with the directory type.
- [ ] Implement:
  - `_probe_repo`: git runnable, work tree, `HEAD` present, the three shallow probes.
  - `_git(@args)`: the one wrapper around `capture_git({ chdir => $git_root }, …)` that
    prepends `--no-replace-objects --literal-pathspecs`. Every git call in the module
    goes through it.
  - `_replay`: one `_git` call with c- D3's options plus `-c log.showRoot=true`.
    - It parses `-z` records, asserting the parse invariant.
    - It buffers each commit and applies every `D` before any `A`, then `A`/`R`, with
      `%gone` keyed by task number.
    - It records for each carrier path its origin commit, origin path, first historical
      type and first carrier name.
  - `_historical_type`: c- D3a.
  - `_historical_set`: c- D4, memoised per call.
  - `check`: probes, `find_base_dir` + `path_contained`, then `enumerate_tasks` +
    `record_candidate`, then the D5 table. Everything runs inside
    `eval { …; 1 } or do`, which maps `UNREADABLE_PREFIX` → `tree-unreadable` and any
    other die → `internal-error`.
  - `violations`: the D5 violation rows as hashrefs (category `WORKFLOW`, field
    `**Phase Set**`, clamped `actual`/`expected`, and c- D7's `fix`).

### Step 5: Approvals (c- D6), tests first
- [ ] Cases in `t/phase-set-history.t`, each working on a committed store:
  - an approval applies;
  - a name change → stale `record-changed`;
  - a whitespace-only edit → still applied;
  - `no-such-task`, `now-agrees`, `not-recorded`, `type-changed-since`;
  - a duplicate task, bad JSON or a wrong shape → `approvals-unreadable`, none applied;
  - a symlink committed at `HEAD` (mode `120000`) → `approvals-unreadable`;
  - a working-tree-only store, a differing working copy, or a working-copy symlink →
    `approvals-uncommitted`, and not applied;
  - a `type-changed` approval applies only with a matching `from_type`;
  - a `git replace` of the committed store blob → the replacement is ignored, and only
    the committed content applies;
  - **hostile store content**: a `task` value holding a newline, an ANSI escape and a
    fake `validate: OK` line → it is withheld and counted in the stale report, and never
    echoed;
  - a subtask approval → its task-path is printed in full (clamped per segment);
  - `write_approval` refuses over an unparseable working store and leaves its bytes
    unchanged, replaces and sorts entries, and writes a new file at 0600 (proving
    `mode => 'preserve'` is passed).
- [ ] `_approve_phase_set` cases on a fixture repo, with an explicit `$out_fh`:
  - not `differs` → refusal;
  - `differs` → written, and the display lists the clamped names;
  - `type-changed` → the display shows both types, and `from_type` is written;
  - an unresolvable task → refusal;
  - an unparseable working store → refusal naming the file.
- [ ] Implement `load_approvals` (`ls-tree` mode check, `cat-file blob`, `JSON::PP`,
      the working-tree comparison through `read_regular`) and `write_approval`
      (`atomic_write_json`, `mode => 'preserve'`).

### Step 6: `cwf-manage validate` (c- D7), tests first
- [ ] `t/cwf-manage-phase-set-history.t` copies `.cwf/`, runs `git init`, and runs
      validate with the fixture as cwd, following `t/cwf-manage-fix-security.t`. It
      has **its own runner with stdout and stderr captured separately**; the precedent's
      runner merges them. The `internal-error` case is forced by overwriting the
      fixture's copied `PhaseSetHistory.pm` with a stub whose `check` dies. That makes
      the security check fail too, which the case expects and asserts. Cases:
  - narrowed → exit 1, with the violation text;
  - `type-changed` → exit 1;
  - widened → exit 0, and its line appears only with `--verbose`;
  - the counts line appears only with `--verbose`;
  - the exit status is the same with and without `--verbose`;
  - `no-commits` → exit 0 with its line;
  - `internal-error` → exit 1, the detail on stderr and not stdout, and the security
    output still printed;
  - a stub whose `violations` dies after `check` succeeds (a malformed result) →
    `internal-error`, and no reported line printed;
  - a subtask narrowed → its task-path appears in full in the violation;
  - an unknown validate argument → exit 1 through `die_msg`;
  - the reported lines come after the Task-285 lines.
- [ ] Implement:
  - the `--verbose` parse;
  - one guarded `eval { check; violations; build the reported lines into an array; 1 }
    or do { internal-error violation }`, before `@all_violations` is assembled, with
    its violations added to that list;
  - the array printed after the Task-285 lines, with every value clamped and
    task-paths clamped per segment.

### Step 7: The `approve-phase-set` CLI
- [ ] In `t/cwf-manage-phase-set-history.t`, against the fixture repo only:
  - stdin from `/dev/null`, stdout captured → exit 1 with the terminal message, and
    nothing written. The task-path given is a fixture task, never one from this
    repository.
- [ ] Implement the dispatch, the inline guard (`-t STDIN && -t STDOUT`) and the help
      line.

### Step 8: Docs, comments, hashes
- [ ] `chmod u+w` the two hash-recorded docs, edit them per c- D9, then restore 0400.
- [ ] Edit the caller comments in `.cwf/lib/CWF/WorkflowFiles.pm` and
      `.cwf/lib/CWF/Validate/Templates.pm`.
- [ ] Pre-refresh verification (hash-updates.md):
      `git log --oneline <last-hash-set-commit>..HEAD -- <path>` for each refreshed path,
      recorded in f-.
- [ ] `sha256sum` each changed or new file, and edit `script-hashes.json` by hand.
      `cwf-manage validate` must be green.

### Step 9: This repository (STOP for the owner)
- [ ] **Header backfill, by code**:
  - `.cwf/scripts/migrations/record-phase-sets` (report-only). Expected: 46 docs lack a
    header, 0 have a malformed header, and every directory type is supported. Anything
    else stops for the owner.
  - Then run `--write`. Every read-back must pass.
  - `git diff --stat` must touch only those 46 plan docs, by one line each (the header,
    plus a blank line where one was missing).
  - Re-run report-only: 0 missing.
  - Commit with the step.
- [ ] `cwf-manage validate`. Expected:
  - no violations;
  - one line: 5 task(s) cannot be checked against history (`no-templates`): 1, 1, 1,
    2, 3.
- [ ] `cwf-manage validate --verbose`. Expected additionally:
  - Task 260's widened line;
  - counts of 284 agrees, 1 differs, 5 unverifiable.

  Anything else stops for the owner.
- [ ] Time both runs (target ≤ 5 s added) and record the figures.
- [ ] **STOP.** Ask the owner to run
      `.cwf/scripts/cwf-manage approve-phase-set <Task 260's task-path>` in their
      terminal and commit `implementation-guide/phase-set-approvals.json`. Then re-run
      with `--verbose`. Expected: Task 260 is approved, with 0 `differs` and the same
      5 `unverifiable` (FR9).

### Step 10: Regression and census
- [ ] `prove -r t/` in the foreground. The count must be at least the baseline plus the
      new tests.
- [ ] Census diff against `census-all-after.txt`: no change (FR11), including after the
      header backfill.
- [ ] Re-time the status aggregator. If it is over the Step 1 threshold, **stop for the
      owner** with the numbers.

## Code Changes
c- D1–D7 specify the shapes. The only before/after that is not obvious is the rank
lookup in `_record_well_formed`:

Before: `my $set = _type_set($version, $type); … @rank{ @{ $set->{files} } } = …`

After: `return 0 unless _type_set($version, $type)->{determined}; my $voc =
_version_vocabulary($version); return 0 unless $voc->{determined}; @rank{ @{
$voc->{files} } } = …`

## Test Coverage
**See e-testing-plan.md for the complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decomposition Check
- [ ] **Time / People / Risk**: no.
- [x] **Complexity**: four modules touched, one new, each with its own entry point. One
      task.
- [ ] **Independence**: D1 could ship alone; the owner asked for all of it.

## Plan Review — implementation

Plan revision reviewed: `7ddd3fe3abaef5a300882ff134b9b9b8eb5874fa`
Run key: `7ddd3fe3abae-1790437734`

### Security Review

**State**: no findings

Summary: both prior security fixes applied (every history and approvals git call bypasses git replace; hostile approval-store text is withheld); the new type header cannot quietly change a task's type, because the number must match, unsupported types are refused, and validate checks it against history

### Best-Practice Review

**State**: findings

Summary: the recorded-type-header step changes what resolve returns and the shape of recorded_phase_set for every consumer, but unlike the preceding step it has no green-gate prove run over the consumer suites, so a regression surfaces only in the final full run

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/plan-reviews/implementation/7ddd3fe3abae-1790437734/best-practice.md`

### Improvements Review

**State**: findings

Summary: prior TTY-helper and header-state fixes applied; the new header backfill should reuse record-phase-sets' existing walk/lstat/read-back write sub via a writer callback rather than copy it, and the header writer's own directory-number check duplicates the read-back and resolve checks

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/plan-reviews/implementation/7ddd3fe3abae-1790437734/improvements.md`

### Robustness Review

**State**: findings

Summary: a malformed or wrong-number plan-file type header makes the status path fall back to current templates, but record_candidate still reports the phase set as recorded and validate's count ignores it, so the task is compared against a set it no longer uses and validate stays green; the header writer's refusal, blank-line and idempotence paths are untested; the header step has no regression gate before later steps build on it

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/plan-reviews/implementation/7ddd3fe3abae-1790437734/robustness.md`

### Misalignment Review

**State**: findings

Summary: per-segment task-path clamping is planned inline at three or more new output sites (history violations, approval display, validate lines) on top of an existing private copy in TaskStack; add one exported clamp_task_path beside clamp_name in TaskLayout, as clamp_name's own owner-ships-the-clamp rationale requires

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/plan-reviews/implementation/7ddd3fe3abae-1790437734/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps executed in order; deviations are in f-. The census needed a re-baseline
(Task 285 finishing and Task 286 existing), flagged in f- Step 1.

## Lessons Learned
A census baseline taken by an earlier task goes stale as tasks progress; take it
at the start of exec.
