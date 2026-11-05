# Resolve tasks under repo paths with whitespace - Retrospective
**Task**: 271 (bugfix)

## Task Reference
- **Task ID**: internal-271
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/271-resolve-tasks-under-repo-paths-with-whitespace
- **Template Version**: 2.2
- **Retrospective Date**: 2026-09-06
- **Review Anchor**: d016cb2b266599d00c1ba313e2766235c7dcef7e

## Executive Summary
- **Duration**: 1 day (estimated: 1–2 days, variance: at the optimistic end)
- **Scope**: Planned as "replace `glob()` at the enumeration sites". Delivered that,
  and two defects the plan had not anticipated: a migration script that was dead for
  *every* user, and a live command-execution path in both status aggregators that this
  task's own fix made reachable.
- **Outcome**: Success. `glob`-family call sites in `.cwf/lib` and `.cwf/scripts` now
  number **zero**; `prove -r t/` 104 files / 1936 tests all pass; `cwf-manage validate`
  OK; enumeration is 5.0× faster than the code it replaced.

## Variance Analysis
### Time and Effort
- **Estimated**: 1–2 days overall, complexity Medium; no per-phase split was recorded.
- **Actual**: single working day, planning through testing exec, all ten phases.
- **Variance**: within estimate. The estimate held for the wrong reason — the planned
  work was *smaller* than budgeted (two shared functions and thirteen call sites), and
  the unplanned work (the injection path, the dead migration script, three defects
  introduced by the fix itself) consumed the slack. A "Medium" that lands on time with
  half its content unplanned is not a good estimate; it is a lucky one.

### Scope Changes
- **Additions**:
  - **The shell-injection path in both status aggregators.** `` `git log … -- "$dir"/*.md` ``
    interpolated a directory name off disk into a backtick. Double quotes stop word
    splitting but not `$(…)`. Pre-fix the enumeration returned nothing under a
    whitespace checkout, so the sink was unreachable *for exactly the users this task
    unblocks* — fixing enumeration armed it, and `/cwf-status` enables `--sort=modified`
    by default. Reproduced at `490fb87f` with `1-feature-a$(touch${IFS}PWNED)b`; all
    five backtick sites are now list-form pipe opens.
  - **`migrate-v2.1-file-order`.** Its `hierarchy-resolver` shell-out named a helper
    that had been removed from the tree (it became `context-manager hierarchy`), so the
    `-x` guard failed on every invocation and the script was dead for everyone, not just
    whitespace users. Resolution is now in-process via `resolve_num`; the swap also now
    refuses to `rename` over an existing destination. New `t/migrate-v21-file-order.t`
    (9 tests) — nothing in `t/` referenced the script before.
  - **`t/migrate-v21-file-order.t`** and the whitespace fixture apparatus in
    `CWFTest::Fixtures` (`whitespace_class_bases`, `mode_guard`, `_git_or_undef`).
- **Removals**:
  - **`build_glob` was deleted, not exported.** The design expected one site to keep
    globbing legitimately, with the validator rule carrying an exemption for it. During
    review that site (`alignment-resolve`) turned out to need only two literal shapes,
    so the whole `bsd_glob` apparatus went and `expand_source($dir, $leaf)` replaced it.
    The rule's exemption set is now empty *and unused* — the strongest form of the rule
    the design could have asked for, arrived at by deletion rather than by defence.
- **Impact**: net simplification. One fewer exported helper, one fewer enumeration
  idiom, one dead script revived, one live vulnerability closed.

### Quality Metrics
- **Test coverage**: `t/taskpath.t` 36→48, `t/validate-consistency.t` 20→21,
  `t/validate-perl-conventions.t` 25→27, `t/migrate-v21-file-order.t` new (9).
  Every branch of `_list_dir` and both enumerators (present / ENOENT / EACCES-direct /
  EACCES-on-ancestor / dot-entry / non-parsing / wrong type) has a named case.
- **Defect rate**: five defects found *after* the implementation phase believed itself
  done — three introduced by this task (TC-15 fatal enumeration, the too-narrow
  `enumerate_tasks` trap, the `basename`-in-comparator performance regression) and two
  pre-existing but surfaced by it (the injection path, the dead migration script). All
  five closed within the task.
- **Performance**: target was "within 3× of baseline". First measurement was **3.4×
  slower** — a breach. Cause: `sort { basename($a) cmp basename($b) }` calls `basename`
  O(n log n) times. Sorting bare names and joining the directory afterwards inverted it
  to **5.0× faster** (`readdir` 2970/s vs `glob` 593/s).

## What Went Well
- **The review MAP earned its cost twice over.** The five implementation-exec reviewers
  found the dead migration script; the two testing-exec reviewers found the injection
  path. Neither was in the plan, and neither would have been found by the test suite,
  because both were about code paths the tests did not know existed.
- **The revert-one-fails obligation was taken literally** and immediately caught that
  the red-before-green run was invalid — twice. See below.
- **Fixing the root cause rather than the symptom.** `glob()` word-splits because
  Perl's default `glob` is `csh_glob`; the fix was to stop asking a shell-shaped tool
  a directory-shaped question, not to quote harder.
- **Deleting the last globbing site instead of exempting it** left a rule with no
  carve-outs to erode.

## What Could Be Improved
- **A deferral was recorded with a false justification.** The first TC-10 record said
  of the aggregator backticks: "none is reachable by this task's changes". That was
  wrong, and it was wrong in the one direction that matters — it argued a security
  finding into the backlog. It is now corrected in place, saying so, rather than quietly
  amended. The general lesson: "not reachable" is a claim about the *post-change* code,
  and this task's whole purpose was to change reachability.
- **The performance criterion was checked late.** A 3.4× breach discovered after the
  code was written is a rewrite; the same measurement taken against a two-line spike
  would have chosen the right comparator for free.
- **`git stash` and `git checkout --` each silently destroyed uncommitted work.** The
  first was recovered with `git stash pop`; the second (an `index.lock` collision during
  the mutation harness) discarded the TC-15 fix and was caught only because `git status`
  showed a file clean that should have been dirty.
- **The exec review heading level was got wrong twice** (`###` instead of `## <Lens>
  Review`), and the closure gate refused both checkpoints with "all N launched reviewers
  are non-terminal". The gate did its job; the cost was two round-trips.

## Key Learnings
### Technical Insights
- **Perl's `glob` is `File::Glob::csh_glob`** and applies csh word splitting to its
  argument. `bsd_glob` does not. Any enumeration built on the default `glob` is
  silently wrong under a path containing whitespace — and "silently" means *empty*,
  which every caller here read as "not a CWF repo".
- **An absent directory and an unreadable one are different answers.** A `-d` pre-gate
  collapses them into "empty", which is how an EACCES on an *ancestor* got swallowed.
  `opendir(...) or do { return if $!{ENOENT}; croak ... }` keeps them apart. The
  exception is an allocating site: `next_task_num` fails closed with
  `return undef unless -d $scan_dir`, because handing out a number based on an empty
  scan of an unreadable tree reissues a live number.
- **Two croaks that must be caught together need a shared constant.** The
  `enumerate_tasks` trap matched `cannot read`, but `resolve_num`'s re-raise says
  `cannot resolve task N … directory unreadable`. No match meant a rethrow, reproducing
  the fatal enumeration TC-15 exists to prevent, for every CWF command via `resolve_any`.
  `$UNREADABLE_PREFIX` is now the single string all three sites agree on.
- **A comparator is called O(n log n) times.** Anything derivable before the sort
  belongs before the sort.
- **Fixing a bug can arm a vulnerability.** The status aggregators' injection sink was
  dormant purely because enumeration was broken. A security review scoped to "what did
  this diff touch" would have missed it; the one that found it asked what the diff made
  *reachable*.

### Process Learnings
- **A red-before-green run can lie, and did — twice.**
  1. `CWFTest::Fixtures` carries `use lib "$FindBin::Bin/../.cwf/lib"`, which *unshifts*
     the real library onto `@INC` ahead of the `PERL5LIB` pointing at the pre-fix copy.
     The "red" run was testing the fixed code. Caught by asserting `$INC{'CWF/TaskPath.pm'}`
     names the intended file; fixed by inlining the fixture builder.
  2. The `*` and `?` decoy directories were empty, so the cases passed pre-fix for a
     reason unrelated to globbing. Fixed by planting content in them.
  A green test proves nothing until you have seen it red *for the stated reason*.
- **`git status` before every commit is not bureaucracy**; it was the only signal that
  `git checkout --` had reset a file to HEAD.
- **The closure gate's denominator is per-phase and deliberate** (five reviewers for
  implementation-exec, two for testing-exec). It refused closure correctly both times;
  the failure was in the record's heading level, not the gate.

### Risk Mitigation Strategies
- **Risk 2 (a partial fix looks green) fired exactly as written.** The mitigation —
  drive the fixture end-to-end and verify each fix is individually load-bearing — is
  what exposed both invalid red runs. Worth keeping verbatim in future bugfix plans.
- **Risk 3 (whitespace is one member of a wider metacharacter class)** was mitigated by
  deciding the class in requirements rather than inheriting it from a fixture; the
  `*`/`?`/`$` decoys exist because of that decision.
- **Risk 4 (unrelated noisy failures under a whitespace fixture)** did not materialise.
- **Unanticipated**: no risk covered "the fix changes what is reachable". A reachability
  delta is a distinct risk class from a behaviour delta, and bugfix plans do not
  currently prompt for it.

## Recommendations
### Process Improvements
- **When deferring a security finding, state the reachability claim against the
  post-change tree and say how it was checked.** "Not reachable" with no reproduction is
  the shape this task got wrong.
- **Take the non-functional measurement against a spike, before the implementation is
  written.** A performance criterion discovered breached at review time costs a rewrite.
- **Add a reachability question to bugfix planning**: does this fix make any previously
  dead code path live? Both unplanned findings answer to that one question.

### Tool and Technique Recommendations
- The `revert-one-fails` mutation harness is worth standardising for any task claiming
  "the class is reachable, not merely fixed" — but it must run against a **scratch copy
  on `PERL5LIB`**, never `git checkout --` in the live tree.
- `$INC{'Module.pm'}` as an assertion in any test that means to load a *specific* copy
  of a module. `use lib` in a shared fixture beats `PERL5LIB` silently.

### Future Work
- The residual of AC9 is tracked in BACKLOG; nothing in it is a whitespace defect.
- Consider a validator rule for interpolated backticks in `.cwf/scripts`, of the same
  shape as the new `glob_enumeration` rule. This task fixed five such sites by hand and
  has no guard against the sixth.

## Status
**Status**: Finished
**Next Action**: Task complete — awaiting merge decision
**Blockers**: None identified
**Completion Date**: 2026-09-06
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md` … `e-testing-plan.md` in this directory
- Execution: `f-implementation-exec.md`, `g-testing-exec.md`
- Changeset review reports: `changeset-reviews/implementation-exec/` (5),
  `changeset-reviews/testing-exec/` (2)
- Commits: `490fb87f` (implementation exec), `77e60f95` (preserved reports),
  `d016cb2b` (testing exec)
