# Resolve tasks under repo paths with whitespace - Testing Plan
**Task**: 271 (bugfix)

## Task Reference
- **Task ID**: internal-271
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/271-resolve-tasks-under-repo-paths-with-whitespace
- **Template Version**: 2.1
- **Review Anchor**: d3d2cda223574edbcee2ca4ac8256918bd457d0f

## Goal
Define how each of AC1–AC11 is demonstrated, and — for the criteria this task
strengthened specifically — how each test is shown to fail before the fix.

## Test Strategy

### The organising principle: a test that passes before the fix proves nothing

This task exists because a whole defect class was unreachable by the suite. The
strategy therefore has two obligations, not one:

1. every criterion has a test; and
2. every test in the **new** class is demonstrated red against the pre-fix tree
   before it is demonstrated green.

Obligation 2 is why the implementation plan captures the baseline and writes the
fixtures in Step 1, before any production change. A test that fails with
`Undefined subroutine` satisfies neither obligation — it must fail with a **wrong
result set**, driven through an entry point that already exists
(`enumerate_tasks`, `resolve_num`).

### Test Levels
- **Unit** — the two new functions and `_diag_path` in isolation, against fixture
  directories: character class, ordering, dot-entries, symlinks, ENOENT, EACCES.
- **Integration** — `resolve_num` / `enumerate_tasks` / `find_children` /
  `next_task_num` over a fixture tree, i.e. the conversions at their callers.
- **System (end-to-end)** — a real `git init` repo built under a
  whitespace-bearing root via the fixture helper, driven through a helper binary,
  reproducing the Task 254 measurement that opened this task.
- **Regression** — `prove -r t/` unchanged, plus `cwf-manage validate` clean.
- **Static** — the new `glob_enumeration` validator rule, tested as code
  (positive and negative samples) rather than only by running it on the tree.

### Test Coverage Targets
- **Every AC (AC1–AC11) maps to at least one named test case below.** That
  mapping is the coverage target; a percentage over `CWF::TaskPath` would be
  satisfiable without touching the class this task is about.
- **Critical paths — 100%**: every branch of `list_task_dirs` and
  `list_md_files` (present/ENOENT/EACCES, dot-entry, non-parsing entry, wrong
  type), and both fail-closed branches of `next_task_num`.
- **Mutation check**: reverting any single production change made by this task
  turns at least one test red (AC6). This is enumerated in TC-11 rather than
  asserted.

## Test Cases

### Functional Test Cases

- **TC-1 (AC1, structural)**: no `File::Glob` call remains on the discovery path.
  - **Given**: the post-change tree.
  - **When**: `cwf-manage validate` runs the new `glob_enumeration` rule over
    `@SCAN_ROOTS`.
  - **Then**: zero violations, and the only surviving `glob`-family call in those
    roots is `bsd_glob` in `alignment-resolve`.

- **TC-2 (AC2)**: enumeration is identical across the character class.
  - **Given**: for each of space, tab, `[`, `]`, `{`, `}`, `\`, `*`, `?`, a
    fixture repo whose base path contains that character, holding an identical
    two-task tree; plus a space-free control.
  - **When**: `enumerate_tasks` runs against each.
  - **Then**: every case returns the control's task set, in the control's order.
  - **Pre-fix**: space, tab, `[`, `{` and `\` return the empty set (M-measured in
    the b-phase). This case must be observed red first.

- **TC-3 (AC2, discriminating)**: the `*` and `?` cases cannot pass by accident.
  - **Given**: a base named `a*c` **and a sibling `abc`**, each holding a
    distinct task tree.
  - **When**: `enumerate_tasks` runs against the `a*c` base.
  - **Then**: only `a*c`'s tasks are returned.
  - **Pre-fix**: a still-globbing implementation reaches `abc` too and returns a
    different set. Without the sibling this case passes before the fix, which is
    the defect this test case exists to close.

- **TC-4 (AC3)**: every scanned site is dispositioned.
  - **Given**: `c-design-plan.md` Tables A and B.
  - **When**: the scan is re-run post-change.
  - **Then**: each of the thirteen `File::Glob` sites is converted, covered, or
    justified as the table records, and no new site has appeared. Recorded as
    evidence in `g-testing-exec.md`, not as an automated assertion.

- **TC-5 (AC4)**: a whitespace slug is refused honestly.
  - **Given**: a task directory `1-feature-my task`.
  - **When**: `resolve_any('my task')` and the enumeration path run.
  - **Then**: the directory **enumerates** (it is a well-formed task dir), and
    the resolution is refused with a message naming the slug and the reason —
    not `'invalid identifier'` and not `'cannot enumerate tasks (not in a CWF
    repo?)'`.
  - **Pre-fix**: the refusal is the bare `'invalid identifier'`.

- **TC-6 (AC5, ordering)**: order is pinned, not inherited.
  - **Given**: a fixture whose entries are created in an order that differs from
    their sorted order (`10-…`, `2-…`, `1.10-…`, `1.2-…`).
  - **When**: `enumerate_tasks` runs.
  - **Then**: the returned sequence equals the fixed expected sequence
    `1.10, 1.2, 10, 2` — the basename sort M1 measured `glob` to produce.
  - **Note**: creation order is not filesystem order on every filesystem, so this
    case is a necessary but not sufficient guard; it is the repeatable one, and
    it replaces the one-shot live-tree comparison the b-phase originally proposed.

- **TC-7 (AC5, dot-entries and symlinks)**: the two enumeration-widening cases.
  - **Given**: a base holding `.9999-x-y`, a regular *file* named
    `12-feature-foo`, a symlinked task directory, and a normal task directory.
  - **When**: `enumerate_tasks` runs.
  - **Then**: the dot-entry is absent; the regular file is absent (the declared
    D2 narrowing); the symlinked directory **is present** (D6 parity); the normal
    directory is present.

- **TC-8 (AC6, end-to-end)**: the Task 254 measurement, reproduced and fixed.
  - **Given**: a real `git init` repo at `<tmp>/my dir/repo` with a space-free
    task dir, built via `create_git_repo(whitespace_base($tmp))`.
  - **When**: a helper that resolves a task runs inside it.
  - **Then**: it resolves normally.
  - **Pre-fix**: `cwf-checkpoint-commit: cannot enumerate tasks (not in a CWF
    repo?)` — the exact failure in the backlog entry.

- **TC-9 (AC7, fail-closed)**: the allocator refuses rather than allocating.
  - **Given**: four bases — (a) empty, (b) holding only subdirectories that do
    not parse as tasks, (c) holding only directories that parse but whose parent
    does not match the requested prefix, and (d) a **non-existent** path.
  - **When**: `next_task_num` runs against each.
  - **Then**: (a) allocates `1`; (b) returns `undef`; (c) returns `undef` — the
    predicate-drift case, where `$saw_unparsed` differs from the `$saw_subdir` it
    replaces; (d) returns `undef`, **not** `1`.
  - Cases (c) and (d) are the two regressions the implementation review found;
    both turn a refusal into an allocation, so both are pinned here rather than
    left to `prove -r t/` passing.

- **TC-10 (AC9, no substituted surface)**: the interpretation is gone, not moved.
  - **Given**: the post-change tree.
  - **When**: a grep over the five converted files looks for a path-derived
    string reaching a shell (`system` with one interpolated string, backticks,
    `qx//`), a two-argument or piped `open`, or a string `eval`; and for any
    path- or slug-derived interpolation into a pattern without `\Q`.
  - **Then**: no hits.

- **TC-11 (AC6, mutation)**: each production change is load-bearing.
  - **Given**: the green post-change tree.
  - **When**: each change is reverted individually — the dot-entry filter, the
    explicit sort, the `opendir`-first ENOENT branch, the `-d` pre-gate removal
    at `:230`, the `next_task_num` existence guard, the `bsd_glob` switch, and
    each converted site.
  - **Then**: at least one test fails for each.
  - Recorded as a table in `g-testing-exec.md`. A revert with no red test names
    a coverage gap, and the gap is closed rather than noted.

- **TC-12 (validator rule, as code)**: the rule catches what it is for.
  - **Given**: sample source strings — `glob(...)`, `glob "$dir/*"`,
    `glob $pat`, `glob '...'`, `File::Glob::glob(`, and the negatives
    `bsd_glob(`, `File::Glob::bsd_glob(`, `sub globulate`.
  - **When**: the rule's pattern is applied.
  - **Then**: the five positives match, the three negatives do not. M5 measured
    this against both the narrow and wide patterns; the wide one is the shipped
    pattern, so the test pins it.
  - **And**: `cwf-manage validate` is clean on `PerlConventions.pm` **itself** —
    the file is inside its own scan roots and the exemption set is empty, so a
    message string containing a matching call form would make the file violate
    its own rule.

- **TC-18 (D14, the full-path adaptation)**: the converted validator still sees
  its tree. This is the case four of five reviewers independently predicted the
  first version of Step 4b would break.
  - **Given**: the existing `t/validate-consistency.t` TC-R5 fixture.
  - **When**: `validate()` runs after the conversion.
  - **Then**: the violation set is **non-empty** and identical to the pre-change
    run, in the same order.
  - **Why non-empty is the assertion**: a re-joined path (`$path/$path/x.md`)
    makes every `.md` read fail open — `extract_field` returns `'Unknown'` — so
    the validator reports *zero* violations on a broken tree. "Green" is not the
    discriminator here; a specific non-empty set is.

- **TC-19 (D14, symlink containment)**: the refusal still holds, on both halves.
  - **Given**: `t/validate-consistency.t` TC-S1's fixture, **extended with a
    nested task-grammar directory** (`1.9.1-feature-inner`, mismatched
    `**Task**:`) under the outside link target.
  - **When**: `validate()` runs.
  - **Then**: no violation references anything under the link target.
  - **Why the extension**: TC-S1's current target holds one `.md` and no
    subdirectory, so it pins only the node-build half. An implementation that
    filtered correctly for `_build_node` but recursed unconditionally would walk
    into the target, find nothing, and leave TC-S1 green.

- **TC-20 (D14, the trap reports)**: an unreadable task directory is a violation,
  not a silence.
  - **Given**: a tree with one nested task directory at `chmod 000` (skipped as
    root).
  - **When**: `cwf-manage validate` runs.
  - **Then**: the other tasks are still reported on, **and** a violation names
    the unreadable directory, so the exit code is non-zero. A `warn` alone would
    leave `validate: OK` printing over a subtree that was never read.
  - **And**: the directory is named through `CWF::TaskLayout::clamp_name`, so a
    name that fails the clamp is reported by count and class rather than echoed.

- **TC-21 (D14, top-level fatality)**: the base directory is not degraded.
  - **Given**: `implementation-guide/` itself unreadable.
  - **When**: `CWF::Validate::Consistency::validate` runs.
  - **Then**: it is fatal — not an empty violation list. With the `:103` pre-gate
    deleted, `validate`'s wrap of its own top-level `_collect_nodes` call is the
    only thing preserving this, so it is asserted rather than assumed.

- **TC-22 (D15, the line that was actually broken)**: the migration script runs
  under a whitespace path.
  - **Given**: a repo at `<tmp>/my dir/repo` with a v2.0 task directory.
  - **When**: `migrate-v2.1-file-order` runs against it.
  - **Then**: it reaches its format check and reports correctly.
  - **Pre-fix**: it dies at `:40` — `` `$resolver_path $task_path 2>&1` ``
    word-splits — and never reaches the `.md` scan at all.
  - **And**: the `.md` discovery finds the task's files (the full-path
    adaptation), rather than falling through to "not v2.1 format - skipping".
  - **Note**: `grep -rn` over `t/` returns no reference to this script today, so
    this case is new coverage, not a regression guard.

### Non-Functional Test Cases

- **TC-13 (AC8, performance)**: `Benchmark::cmpthese` over `enumerate_tasks`
  against the live `implementation-guide/` tree, warm cache, repeated
  iterations. Baseline captured in implementation Step 1 (before the conversion);
  comparison run after. **Pass**: post-change rate within 3× of baseline.
  If the memoisation fallback is adopted, it is re-run through the same harness
  with and without, not assumed to help.

- **TC-14 (AC10, reliability)**: unreadable is distinguishable from empty.
  - **Given**: a `chmod 000` directory (skipped when running as root, where the
    mode is not enforced); and separately a directory whose **ancestor** is
    `chmod 000`.
  - **When**: `list_task_dirs` runs.
  - **Then**: both raise, with the exception reporting at the caller's location;
    neither returns an empty list. The ancestor case is the one a `-d` pre-gate
    would swallow.
  - **Teardown**: the mode is restored in an `END`/guard block, so a die between
    `chmod` and restore cannot leave a directory the temp-tree cleanup cannot
    remove.

- **TC-15 (AC10, propagation)**: a partial enumeration is loud, not silent.
  - **Given**: a tree where one *descendant* task directory is unreadable.
  - **When**: `enumerate_tasks` runs.
  - **Then**: the other tasks are returned, a `warn` naming the unreadable
    directory reaches **stderr**, and the error is not folded into the returned
    list. A base-directory failure, by contrast, is fatal.

- **TC-16 (security, diagnostics)**: no diagnostic emits raw filesystem bytes.
  - **Given**: a task directory whose name contains a newline and a control byte.
  - **When**: each refusal path in the five converted files is triggered.
  - **Then**: every emitted message is a single line with control characters
    stripped, and the path is not truncated or replaced (`_diag_path` has no cap
    and no `(unnamed)` fallback — that is why `sanitise_label` was not reused).

- **TC-17 (usability)**: the fixture helper reports its own failures.
  - **Given**: `create_git_repo` with git made to fail.
  - **When**: the fixture is built.
  - **Then**: a diagnostic names the failing git subcommand and the decoded `$?`
    status — not a bare `return undef`, which is the same indistinguishability
    defect this task fixes, in the fixture meant to prove the fix.

## Test Environment

### Setup Requirements
- Perl core only (`Test::More`, `File::Temp`, `File::Path`, `Benchmark`,
  `Errno`, `POSIX`); macOS system Perl must pass.
- Fixture roots under the sandbox-writable scratch tree.
  `File::Temp::tempdir` never yields a whitespace-bearing path, so the
  character-class helper in `t/lib/CWFTest/Fixtures.pm` is a prerequisite for
  TC-2, TC-3 and TC-8, not an optional convenience.
- `git` on `PATH` for TC-8 and TC-17.
- TC-14 requires a non-root user; it skips otherwise, and the skip is reported
  rather than silently counted as a pass.

### Automation
- `prove -r t/` is the runner; no new framework.
- Cases live in `t/taskpath.t` (unit/integration), the existing
  `t/perl-conventions.t` family for TC-12, `t/validate-consistency.t` for
  TC-18 to TC-21 (TC-19 extends the existing TC-S1 fixture rather than adding a
  parallel one), a new file for TC-22, and the fixture helper in
  `t/lib/CWFTest/Fixtures.pm` shared by all of them — per FR5, available to any
  test rather than welded into one file.
- The existing whitespace assertion at `t/taskpath.t:364-376` is rewritten onto
  the helper, so the repo ends with one whitespace fixture, not two.

## Validation Criteria
- [ ] AC1 → TC-1; AC2 → TC-2, TC-3; AC3 → TC-4; AC4 → TC-5; AC5 → TC-6, TC-7;
      AC6 → TC-8, TC-11; AC7 → TC-9; AC8 → TC-13; AC9 → TC-10, TC-22; AC10 →
      TC-14, TC-15, TC-20, TC-21; AC11 → the regression run.
      D14 → TC-18, TC-19, TC-20, TC-21; D15 → TC-22.
- [ ] Every new-class test observed **red before green**, and the pre-fix failure
      recorded in `g-testing-exec.md`
- [ ] `prove -r t/` passing
- [ ] `cwf-manage validate` reporting no violations
- [ ] TC-11's mutation table complete, with no revert lacking a red test

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No.
- [ ] **Risk**: high-risk components needing isolation? No.
- [ ] **Independence**: separable parts? No — the fixtures gate everything else.

**Result**: 0 signals triggered — no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned case ran. Results in `g-testing-exec.md`; the summary:

- **TC-13** (performance, "within 3×") initially **failed** at 3.4× slower, then passed
  at 5.0× *faster* after the comparator was fixed. The only planned criterion to invert.
- **TC-15** (partial enumeration is loud, not silent) **failed** and exposed a real
  defect introduced by the implementation. It is the case that justified the whole
  non-functional set.
- **TC-10** was first recorded PARTIAL with a wrong reason ("none is reachable by this
  task's changes"), then reproduced as live and FIXED.
- **TC-22b** (half-migrated tree refused, not repaired) was **added** during testing —
  the implementation had added the guard with no case covering it.
- Test count: `t/taskpath.t` 36→48, `t/validate-consistency.t` 20→21,
  `t/validate-perl-conventions.t` 25→27, `t/migrate-v21-file-order.t` new (9).
  Suite total: 104 files, 1936 tests, all pass.

## Lessons Learned
- **The plan's red-before-green obligation was the single most valuable thing in it**,
  and it was violated twice before it was met: a shared fixture's `use lib` unshifted
  the *real* library ahead of the pre-fix copy on `PERL5LIB`, and the `*`/`?` decoy
  directories were empty so their cases passed for an unrelated reason. Assert
  `$INC{'CWF/TaskPath.pm'}` when a test means to load a specific copy of a module.
- **A decoy that is empty is not a decoy.** Fixtures for a negative case need content
  for the same reason the positive ones do.
- **Fixture files must carry distinguishing markers.** Byte-identical workflow files
  would have let a swap in the wrong direction pass a pair of `-f` assertions; the
  migration test asserts content, not names.
- `POSIX::WIFEXITED` before `WEXITSTATUS`: `>> 8` is 0 for a signal-killed child, so a
  segfaulting migration would otherwise have satisfied an exit-0 assertion.
- A guard added during implementation with no case covering it (TC-22b) is how untested
  code enters a task that believes it is fully covered — the testing phase should
  re-read the implementation diff, not only the test plan.
