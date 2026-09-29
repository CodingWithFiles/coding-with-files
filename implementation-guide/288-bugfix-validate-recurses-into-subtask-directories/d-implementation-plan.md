# validate recurses into subtask directories - Implementation Plan
**Task**: 288 (bugfix)

## Task Reference
- **Tracker ID**: internal-288
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/288-validate-recurses-into-subtask-directories
- **Template Version**: 2.1
- **Review Anchor**: 3ca23c041f067432ef0e0c88e0ecfcf50a48a269

## Goal
Implement validate recurses into subtask directories following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskPath.pm`: add and export `walk_task_tree` (c- D2). Update the
  enumerator comments at `:101-102`, `:136` and `:139-142`.
- `.cwf/lib/CWF/Validate/Workflow.pm` (c- D3, D5):
  - replace the `-d` root gate with `lstat`/`ENOENT`;
  - stop `opendir … or return ()` from bypassing the walk;
  - after the unchanged top-level loop, add one trapped walk from the (resolved) root;
  - Status-check depth ≥ 2 nodes;
  - add the `**Readable**` violation;
  - update the comments at `:5-6` and `:53-55`.

- `.cwf/lib/CWF/TaskLayout.pm` (c- D6): add and export `clamp_status_value`.
- `.cwf/lib/CWF/Validate/Workflow.pm`, further changes (c- D5, D6):
  - `_check_file($file_abs, $rel_dir, $file)` builds its label through the new private
    `_label`, and clamps the value in `actual` and `fix`;
  - both callers pass a `rel_dir`;
  - D5's unreadable label uses `_label` with no file part.
- `.cwf/lib/CWF/TaskContextInference.pm` (c- D7):
  - `_get_recency_signal` keeps `mtime` on each candidate, sorts by score, then mtime,
    then `version_compare`, then filters with `score > 0`, and keeps the top-5 cap;
  - `_get_progress_signal` sorts by score, then `version_compare` (owner decision);
  - add `version_compare` to the existing `use CWF::TaskPath qw(...)` at `:11`.

### Supporting Changes
- `.cwf/lib/CWF/Validate/PerlConventions.pm:320-322`: row 6's `expected`/`fix` strings
  also name `walk_task_tree`.
- `docs/conventions/perl.md` § Directory enumeration (`:56-67`): name `walk_task_tree`.
  State that Workflow's subtask walk passes `/^\d/` as `select`, and that its top-level
  loop stays hand-rolled.
- `.cwf/security/script-hashes.json`: new `sha256` values for `TaskPath.pm`,
  `Workflow.pm`, `PerlConventions.pm`, `TaskLayout.pm` (manifest `:285`) and
  `TaskContextInference.pm` (`:281`), following `hash-updates.md` § How. `perl.md`
  lives under `docs/` and is not recorded (checked at step 1).
- `t/taskcontextinference.t`: AC15, using the existing `_build_fixture` plus `utime`
  pattern (TC-8a).
- `t/tasklayout.t`: unit tests for `clamp_status_value`, beside the existing
  `clamp_name` tests.
- `t/taskpath.t`: walker unit tests (AC8–AC11).
- `t/validate-workflow.t`: validator tests (AC1–AC6, AC13).
- `t/cwf-manage-phase-set-history.t`: end-to-end AC12 through `cwf-manage validate`.
  Reuse its `fixture()`, `task()` and `manage($repo, 'validate')` helpers. Its TC-30
  already asserts the AC12 shape (a `WORKFLOW` violation, exit 1, and the security
  report still printing).
- `BACKLOG.md` / `CHANGELOG.md`: at retrospective, retire three entries with
  `backlog-manager retire`:
  - "Unreadable unparseable top-level task directory hides its subtree from
    validate";
  - "WORKFLOW Status violation prints path and Status value unclamped";
  - "Task inference recency signal ties are hash-random (Task 78 fix not applied)".

  The walker-migration entry stays open.

## Implementation Steps
### Step 1: Setup
- Facts already settled by reading the code, so nothing needs checking at exec:
  - `clamp_name`/`clamp_task_path` are tested in `t/tasklayout.t` (`:393`).
  - `_get_dir_max_mtime` (`TaskContextInference.pm:492-512`) reads regular files only,
    never the directory's own mtime.
  - `version_compare` (`TaskPath.pm:1298`) returns `<=>`-style, is exported, and is
    already used as a sort tie-break (`Consistency.pm:183`).
- [ ] Confirm `docs/conventions/perl.md` has no entry in `script-hashes.json`. The three
      `.cwf/lib` files do: `TaskPath.pm:289`, `PerlConventions.pm:325` and
      `Workflow.pm:345` in the manifest.
- [ ] Re-read c- D2, D3 and D5, and `Consistency.pm:93-137`. That trap is the pattern
      to copy.
- [ ] **Capture the baseline**: `cwf-manage validate --verbose >
      <scratch>/task-288/validate-before.txt`, before any source edit. Step 5 compares
      against it.

### Step 2: Walker, tests first (AC8–AC11)
- [ ] In `t/taskpath.t`, write the failing subtests. Build tree fixtures with
      `File::Temp`, and use `CWFTest::Fixtures::mode_guard` / `permissions_enforced`
      for the permission cases. The subtests cover:
  - admitted real directories at every depth, with `full_path`/`rel`/`num`/`files`;
  - symlinked directories and files never appear;
  - a rejected directory's digit-named child is not yielded;
  - an unparseable admitted name gives `num => undef` with its other fields intact;
  - an unreadable directory and an unsearchable directory are each reported once,
    with their subtrees skipped and their siblings walked;
  - an absent start gives `()`;
  - an unreadable, unsearchable or symlinked start croaks with `$UNREADABLE_PREFIX`;
  - a missing `select` or `on_unreadable` croaks, naming it;
  - two walks give identical output;
  - a `select` that dies propagates, and `on_unreadable` is not called.
- [ ] Every unsearchable-directory fixture, here and in Step 3, contains at least one
      non-dot entry. An empty unsearchable directory triggers no `lstat` at all, so
      it is (harmlessly) walked as empty, and such a test would fail for the wrong
      reason.
- [ ] Run `prove t/taskpath.t` and confirm red (the function does not exist).
- [ ] Implement `walk_task_tree` and add it to `@EXPORT_OK`.
- [ ] Update the three comments. `prove t/taskpath.t` should now be green.
- [ ] The `walk_task_tree` header comment must say the walker is for **read-only**
      enumeration. Symlink exclusion is checked when each entry is `lstat`ed, and a
      later `opendir` follows links, so it is not a guarantee at the time of use. A
      mutating caller (delete, chmod, write) must re-verify each path itself, for
      example with `lstat` and a dev/ino match immediately before acting, and must not
      trust the node list.

### Step 3: Workflow, tests first (AC1–AC6, AC12, AC13)
- [ ] In `t/validate-workflow.t`, write the subtests:
  - subtask and sub-subtask Status violations (AC1);
  - sidecars and `plan-reviews/` digit directories ignored (AC2);
  - an unparseable subtask and its child both reported (AC3);
  - `WORKFLOW` `**Readable**` for unreadable and unsearchable subtasks, and for the two
    paired top-level cases, with the `off_set_scan()` output unchanged (AC4);
  - containment guards (AC5);
  - off-set/count accessors free of subtasks (AC6);
  - exactly one violation for a top-level phase file (AC13);
  - an unreadable root, an unsearchable root, a dangling root link and a root that is
    a regular file each give a `WORKFLOW` violation, while a symlinked valid root is
    clean and its subtasks are checked (the AC12 unit part).
- [ ] Run `prove t/validate-workflow.t` and **record which subtests are red before the
      fix**. AC1, AC3, AC4 and the AC12 failure cases must be red. AC5 and AC13 may be
      green.
- [ ] Implement the `Workflow.pm` change (see Code Changes), then update the comments at
      `:5-6` and `:53-55`.
- [ ] `prove t/validate-workflow.t` should be green.
- [ ] Add AC12 end to end: with an unreadable/unsearchable `implementation-guide/`,
      `cwf-manage validate` exits non-zero, prints the `WORKFLOW` line, and still prints
      the other validators' output.

### Step 3a: Status clamp, tests first (AC14; FR7)
- [ ] Unit tests for `clamp_status_value` go in `t/tasklayout.t`:
  - every status value the validator accepts passes. Take the set the validator
    actually uses, `CWF::TaskState`'s status map (loaded config, else
    `%DEFAULT_STATUS_MAP`), rather than parsing `cwf-project.json` directly;
  - each of these returns `undef`: ESC, U+202E, a 33-character value, a leading
    space, `Done!`, an embedded newline and a trailing newline;
  - a 32-character value passes.
- [ ] Add AC14 tests to `t/validate-workflow.t`:
  - top-level directory names carrying ESC and carrying U+202E;
  - a subtask segment carrying ESC under a parseable parent. The label keeps the
    parsed numbers, and two such violations differ;
  - Status values carrying ESC, U+202E, and an over-length printable string;
  - `Done` named by task-path.

  Every case asserts on **all** of `file`, `actual` and `fix`.
- [ ] Update the existing assertions at `t/validate-workflow.t:116,129`, which match on
      suffixes, only if needed. Record that red before touching the code.
- [ ] Implement `clamp_status_value`, `_label` and the new `_check_file` signature, and
      change both callers. Everything should go green.

### Step 3b: Recency tie-break, tests first (AC15; FR8)
- [ ] In `t/taskcontextinference.t`, follow TC-8a's fixture and `utime` pattern
      exactly, using files only. The helper ignores directory mtimes.
  - Progress signal (owner decision): two tasks with equal progress scores give the
    same `top` on repeated calls, the lower task number (fail-first).
  - All tasks aged beyond about 11 h: the recency signal is null (fail-first).
  - Two tasks with identical recent mtimes: `top` is the lower task number on
    repeated calls (fail-first, because hash order varies between runs). Run the
    call at least 10 times, or under `PERL_HASH_SEED` variation if that is simpler
    to assert.
  - One recent task and several old ones: the recent task is top (guard).
- [ ] Implement the D7 change. Everything should go green.

### Step 4: Conventions text
- [ ] Update the `PerlConventions.pm` row-6 strings and `perl.md` § Directory
      enumeration. `perl.md` carries the same one-line read-only caveat as the walker
      header.

### Step 5: Hashes and validation
- [ ] Run `sha256sum` on the five `.cwf/lib` files and update their `sha256` entries in
      `script-hashes.json`. These lib modules have **no** `permissions` key
      (`hash-updates.md`). Do not add one.
- [ ] Run `prove -r t/` in full.
- [ ] Run `cwf-manage validate` on this repository and confirm it is green (AC7). The
      five real subtasks under 275 and 283 are now Status-checked.
- [ ] Diff `cwf-manage validate --verbose` against `validate-before.txt`. The off-set,
      unrecorded-count and malformed-header lines must be identical (FR4).

## Code Changes
Only the containment-critical parts are sketched. The rest follows c- D2 and D3 as
written.

### `walk_task_tree` (TaskPath.pm, new)
```perl
sub walk_task_tree {
    my ($start, %opt) = @_;
    for my $k (qw(select on_unreadable)) {
        croak "walk_task_tree: '$k' is required" unless ref $opt{$k} eq 'CODE';
    }
    lstat $start or do { return if $!{ENOENT}; croak "$UNREADABLE_PREFIX: cannot read " . _diag_path($start) . ": $!" };
    croak "$UNREADABLE_PREFIX: refusing symlinked start " . _diag_path($start) if -l _;
    my ($files, $children) = _read_level($start);        # start errors croak (not trapped)
    return _descend($start, '', $children, \%opt);
}
# _read_level($dir): list $dir with _list_dir($dir, sub { 1 }) and lstat each entry.
#   ENOENT → skip the entry. Any other lstat failure → croak "$UNREADABLE_PREFIX: …"
#   (listable but not searchable). ONE failure channel: every "unreadable" is a
#   prefixed croak, never a special return. Classify: -l _ → skip; -f _ → files;
#   -d _ → child. Returns (\@files, \@children).
# _descend($dir, $rel, $children, $opt): for each child, call $opt->{select} OUTSIDE
#   any trap. For each admitted one: eval { _read_level($child) }. A $@ carrying
#   $UNREADABLE_PREFIX → $opt->{on_unreadable}->($child_rel), called after the eval.
#   Any other $@ → die. Otherwise push { full_path, rel, num, files } (num via
#   `my ($num) = parse_dirname(...)`), then recurse into its children, in pre-order.
```
A child's `_read_level` croak is trapped by its parent, so an unreadable directory below
the start becomes a report. The start's croak is not trapped, so it reaches the caller.

### Workflow.pm `validate`
Before:
```perl
return () unless -d $ig_dir;
opendir my $dh, $ig_dir or return ();
```
After:
```perl
lstat $ig_dir or do { return () if $!{ENOENT}; };  # absent → green; else fall through
my @violations;
if (opendir my $dh, $ig_dir) { ... existing top-level loop, unchanged ... }
push @violations, _walk_subtasks($ig_dir);          # new, trapped, see c- D3
return @violations;
```
`_walk_subtasks`:
- **Symlinked root.** It resolves the link with `abs_path`, then `stat`s the result.
  Either an `undef` from `abs_path` or a failed `stat` gives the root violation.
  - This corrects c- D3, which relied on `undef` alone. Measured on this host,
    `Cwd::abs_path` returns a **defined** path for a dangling link (`dl -> nowhere`
    resolves to `…/nowhere`). An `undef`-only check would pass the path to the
    walker, which gets `ENOENT` and returns `()`: a silent green.
  - `validate` has already `lstat`ed the root and found it present, so a resolved
    target that is missing means a dangling link.
- It runs `eval { walk_task_tree($root, select => sub { $_[0] =~ /^\d/ }, on_unreadable
  => ...) }`.
- It maps a `$UNREADABLE_PREFIX` error to the `implementation-guide` violation, and
  rethrows anything else.
- It Status-checks the phase-shaped `files` of nodes whose `rel` contains `/`.

### `clamp_status_value` (TaskLayout.pm, new)
```perl
sub clamp_status_value {
    my ($v) = @_;
    return unless defined $v;
    return $v if $v =~ /\A[A-Za-z0-9][A-Za-z0-9 -]{0,31}\z/;
    return;
}
```
- A bare `return;` is used rather than `return undef` (PBP 124). In scalar context it
  gives the same `undef` as `clamp_name`, and in list context it gives no spurious
  element.
- `\z` is used rather than `$`, so a trailing newline fails the match.

### `_label` / `_check_file` (Workflow.pm)
```perl
sub _label {                       # $rel_dir relative to implementation-guide/
    my ($rel_dir, $file) = @_;
    my $p = CWF::TaskLayout::clamp_task_path($rel_dir);
    unless (defined $p) {
        my @n = map { my ($n) = CWF::TaskPath::parse_dirname($_); defined $n ? $n : () }
                split m{/}, $rel_dir;
        $p = '(unprintable task path)' . (@n ? ' [' . join('/', @n) . ']' : '');
    }
    return defined $file ? "$p/$file" : $p;
}
```
`_check_file($abs, $rel_dir, $file)`:
- It computes `my $label = _label($rel_dir, $file)`.
- `actual` is `(missing)`, or `clamp_status_value($s) // '(withheld)'`.
- `fix` interpolates only `$label` and the clamped value.

### Recency sort (TaskContextInference.pm `:405-413`)
```perl
push @candidates, { task => $task, score => $score, mtime => $task_mtimes{$task} };
...
@candidates = sort { $b->{score} <=> $a->{score}
                  || $b->{mtime} <=> $a->{mtime}
                  || version_compare($a->{task}, $b->{task}) } @candidates;
@candidates = grep { $_->{score} > 0 } @candidates;
@candidates = splice(@candidates, 0, 5);          # keep the existing top-5 cap
```
This sorts, then filters, then caps, which mirrors `_get_progress_signal` at
`:448-450`. The filter runs after the sort for consistency with that code; the result
is the same either way.

### Progress sort (TaskContextInference.pm `:448`, owner decision)
```perl
@candidates = sort { $b->{score} <=> $a->{score}
                  || version_compare($a->{task}, $b->{task}) } @candidates;
```
There is no mtime in this signal, so ties go straight to task number.

**Recorded behaviour change.** An `implementation-guide` that is a regular file, or a
link to one, was a silent green before. It now gives a `WORKFLOW` root violation,
because `_list_dir` croaks on `ENOTDIR` with the prefix. That is the right result for a
misconfigured root. The Step 3 root tests cover it.

## Test Coverage
**See e-testing-plan.md for the complete test plan.** The AC-to-test map is in Step 2
and Step 3 above.

## Validation Criteria
- AC1, AC3, AC4 and the AC12 failure cases were red before the fix. Record this in
  `f-implementation-exec.md`.
- `prove -r t/` is green.
- `cwf-manage validate` is green on this repository (AC7), with no sha256 violations
  after the manifest update.
- No change to `off_set_files`, `off_set_scan`, `unrecorded_count` or
  `malformed_type_headers` output on this repository. Compare before and after runs of
  `cwf-manage validate --verbose`.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation
updates, marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation

Plan revision reviewed: `17ab682717dcc5a20fe50522580f637fef89855b`
Run key: `17ab682717dc-1790522369`

### Security Review

**State**: no findings

Summary: the status-value and task-path clamps check against fixed allowed-character sets and every caller goes through them, the walker's read-only caveat is recorded, and the root checks now fail closed; no new attack surface

### Best-Practice Review

**State**: findings

Summary: the new status-value clamp returns failure with 'return undef', which PBP 124 says becomes a true one-element list in list context; use a bare 'return;' or record it as a deliberate match to the existing clamp_name style

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/plan-reviews/implementation/17ab682717dc-1790522369/best-practice.md`

### Improvements Review

**State**: findings

Summary: three setup checks deferred to execution are already answerable from the code — the task-recency helper uses only its files' mtimes (so ageing directories in the new tie-break test is unneeded work), the clamp tests live in tasklayout.t, and version_compare is a sortable comparator already exported; settle them in the plan

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/plan-reviews/implementation/17ab682717dc-1790522369/improvements.md`

### Robustness Review

**State**: findings

Summary: the recency tie-break sketch replaces the lines holding the existing top-5 splice but never re-adds it, so a literal edit leaves the recency candidate list unbounded; keep the splice after the new score>0 grep

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/plan-reviews/implementation/17ab682717dc-1790522369/robustness.md`

### Misalignment Review

**State**: findings

Summary: the recency tie-break fix leaves the sibling progress signal with hash-random ties (owner decision: extend or backlog); the status-values unit test reads the config file directly instead of the TaskState loader with its default fallback; the directory utime in the recency test is unneeded because the mtime helper counts regular files only

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/plan-reviews/implementation/17ab682717dc-1790522369/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All steps executed in order, tests first; deviations are listed in `f-`.

## Lessons Learned
- None beyond `j-`.
