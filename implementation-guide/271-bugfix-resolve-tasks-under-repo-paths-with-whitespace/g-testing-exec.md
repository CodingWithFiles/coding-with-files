# Resolve tasks under repo paths with whitespace - Testing Execution
**Task**: 271 (bugfix)

## Task Reference
- **Task ID**: internal-271
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/271-resolve-tasks-under-repo-paths-with-whitespace
- **Template Version**: 2.2
- **Review Anchor**: d3d2cda223574edbcee2ca4ac8256918bd457d0f
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status

## The red-before-green obligation, and how it was nearly not met

`e-testing-plan.md` makes one demand above the rest: every test in the new class
must be **observed red against the pre-fix tree** before it is observed green.
Meeting it took two corrections, and both are worth recording because each would
have produced a green suite that proved nothing.

**1. The first red run passed.** The harness pointed `PERL5LIB` at a pre-fix copy
of `CWF::TaskPath` and imported `CWFTest::Fixtures` for the character-class
bases — but that module's own `use lib` **unshifts** the real `.cwf/lib` onto
`@INC`, so the *fixed* module loaded and all nine cases passed against what was
supposed to be the pre-fix tree. Caught by asserting `$INC{'CWF/TaskPath.pm'}`
rather than trusting the environment variable. The fixture builder is now
inlined in the harness so only `PERL5LIB` decides.

**2. The `*` and `?` cases were not discriminating — exactly the defect the plan
wrote TC-3 to prevent, in TC-3 itself.** With the sibling decoy created but
**empty**, the pre-fix code passed: expanding `a*c` reaches `abc` too, but
`abc/implementation-guide` did not exist, so the extra branch matched nothing and
the result set was identical. The decoy has to be *populated*. It now is, and
after the testing-phase review `whitespace_class_bases` **takes a planter
coderef and populates the decoys itself** — an intermediate version returned the
decoy paths and left the planting to the caller, which is the same trap one
indirection further out. Pre-fix, the two cases return **6** tasks — one from the
sibling's tree — and the containment assertion fails.

Only after both corrections did the demonstration mean anything:

```
=== PRE-FIX (.cwf/lib/CWF/TaskPath.pm @ 27793e81) ===
CLASS          TASKS    RESOLVE  NEXT     VERDICT
space          0        undef    5        FAIL
tab            0        undef    5        FAIL
open bracket   0        undef    5        FAIL
bracket pair   0        undef    5        FAIL
open brace     0        undef    5        FAIL
brace pair     0        undef    5        FAIL
backslash      0        undef    5        FAIL
star           6        1.1      5        FAIL (escaped base)
question       6        1.1      5        FAIL (escaped base)
0 pass, 9 fail

=== POST-FIX ===
all nine: 5 tasks, resolve 1.1, next 5, no escape.  9 pass, 0 fail
```

The failure is a **wrong result set**, not `Undefined subroutine` — driven
through `enumerate_tasks`, `resolve_num` and `next_task_num`, which all existed
before the task. That is what AC2 was strengthened for.

## Test Results

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status |
|---|---|---|---|---|
| TC-1 | No csh-glob call remains on the discovery path | 0 rule violations | 0; the census over `.cwf/scripts` + `.cwf/lib` returns **zero** `glob`-family call sites — not even `bsd_glob`, which was deleted during review | **PASS** |
| TC-2 | Enumeration identical across the character class | control set, control order | 9/9 bases return the 5-task set; red pre-fix on 7, and on the other 2 after TC-3's fixture was corrected | **PASS** |
| TC-3 | `*`/`?` cannot pass by accident | only the base's tasks | decoy trees planted; pre-fix returns 6 tasks and escapes the base, post-fix 5 and contained | **PASS** |
| TC-4 | Every scanned site dispositioned | 13 sites, no new one | see § Site reconciliation below | **PASS** |
| TC-5 | Whitespace slug refused honestly | enumerates; reason names the cause | directory enumerates; reason is `invalid identifier: contains whitespace` | **PASS (amended)** |
| TC-6 | Order pinned, not inherited | fixed sequence | `1-feature-a, 10-feature-j, 2-bugfix-b` and `1.10-chore-k, 1.2-chore-c` from a creation order that differs | **PASS** |
| TC-7 | Dot-entries, plain files, symlinks | dot absent, file absent, symlink present | all four assertions hold | **PASS** |
| TC-8 | The Task 254 measurement, end to end | resolves normally | see § TC-8 below — the backlog's exact error reproduced pre-fix, gone post-fix | **PASS** |
| TC-9 | Allocator refuses rather than allocating | (a) 1, (b) undef, (c) undef, (d) undef | all four, including the predicate-drift case (c) | **PASS** |
| TC-10 | No substituted shell surface | no hits | five pre-existing sites found, one of them a live command-execution path this task's own fix made reachable; all five converted — see § TC-10 | **PASS (after fix)** |
| TC-11 | Each production change is load-bearing | ≥1 red per revert | 10/10 mutations red — see § TC-11 below | **PASS** |
| TC-12 | Validator rule as code | 5 positives, 3 negatives | 7 positives (incl. both `csh_glob` forms), 5 negatives; plus the file does not violate its own rule | **PASS** |
| TC-18 | Converted validator still sees its tree | non-empty, unchanged set | TC-R5's four assertions hold; the double-prefix mutation drives it to zero and goes red | **PASS** |
| TC-19 | Symlink containment, both halves | nothing under the link target | fixture extended with `1.9.1-feature-inner`; removing the `-l` filter goes red | **PASS** |
| TC-20 | Unreadable task dir is a violation | violation + rest of tree walked | `**Readable**` violation raised, named through `clamp_name`, rest reported | **PASS** |
| TC-21 | Base directory failure is fatal | dies, not empty | `cannot validate the task tree` | **PASS** |
| TC-22 | Migration script under a whitespace path | reaches its format check | exits 0 and performs the swap — see § TC-22 | **PASS (scope changed)** |

### Non-Functional Tests

| Test ID | Test Case | Target | Actual | Status |
|---|---|---|---|---|
| TC-13 | Performance vs baseline | within 3× | `readdir` 2970/s vs `glob` 593/s — **5.0× FASTER**, not slower. See § TC-13 | **PASS** |
| TC-14 | Unreadable ≠ empty, incl. ancestor EACCES | both raise | both raise `cannot read`; ancestor case is the one a `-d` gate swallowed | **PASS** |
| TC-15 | Partial enumeration is loud, not silent | warn + others returned | **failed first, fixed** — see § TC-15 | **PASS (after fix)** |
| TC-16 | No raw filesystem bytes in a diagnostic | one line, stripped, not truncated | driven through `list_md_files` on a directory named `1-feature-a\tb\x01c` — the croak strips both bytes and still names the path | **PASS (route corrected)** |
| TC-17 | Fixture reports its own failures | names subcommand + decoded status | `_git_or_undef` names the git subcommand, and decodes with `WIFEXITED` before `WEXITSTATUS` | **PASS (after fix)** |
| TC-22b | Half-migrated tree is refused, not repaired | exit non-zero, nothing renamed over | the guard added during implementation had no test; it does now, with per-file content markers | **PASS (added)** |

## Test Failures

### TC-15 — a real defect the plan predicted and the implementation missed

The plan's Step 6 says: *base-directory failure is fatal; a descendant failure is
reported and the scan continues*. Only the first half shipped. Measured:

```
$ enumerate_tasks($ig)     # with $ig/1-feature-a at chmod 000
died: [CWF] TaskPath: cannot read .../1-feature-a: Permission denied
returned 0 tasks
```

**Why this mattered more than the plan implied.** `enumerate_tasks` is what
`resolve_any` calls, and `resolve_any` is how every helper turns an identifier
into a task. So a single unreadable subtask directory would have made *every CWF
command in the repository* die — a strictly worse outage than the silent empty
list this task set out to remove, introduced by the fix for it.

Fixed in `enumerate_tasks`: the per-task `find_descendants` call is trapped, the
omission is reported as a `warn` to stderr naming the task, and the scan
continues. The trap discriminates on the croak prefix and rethrows anything else.
The base-directory `list_task_dirs` call stays deliberately outside it. Pinned by
a new subtest asserting all three properties (no die, other tasks returned,
warning emitted).

### TC-10 — first recorded PARTIAL with a wrong reason, then FIXED

The scan found no *new* shell surface, but it found five pre-existing sites the
criterion covers:

- `.cwf/scripts/command-helpers/status-aggregator-v2.0:122,127` and `-v2.1:200,205`
  — `` `git log ... -- "$task_dir"/*.md` ``
- `.cwf/lib/CWF/Validate/Consistency.pm:210` — `` `git -C "$git_root" rev-parse` ``

The first version of this record deferred them to the backlog on the ground that
*"none is reachable by this task's changes"*. **That sentence was wrong, and the
changeset security reviewer caught it.** `$task_dir` is a full path from
`list_task_dirs`, so its last component is a directory name off the disk, and
`parse_dirname`'s slug capture is `.+` — which admits `$(…)`. Double quotes stop
word splitting, not command substitution. And the reachability runs the wrong
way: **before this task the enumeration returned nothing under a whitespace
checkout**, so `get_task_timestamps` was never called for that population;
fixing the enumeration without fixing this would have converted a dormant
command-execution path into a live one, for precisely the users the task exists
to unblock. `/cwf-status` auto-enables `--sort=modified`, so it is the default
path, not an exotic flag.

Reproduced independently, against the implementation-phase commit `490fb87f`
(enumeration already fixed, sink not), with a task directory named
``1-feature-a$(touch${IFS}PWNED)b``:

```
--- directory name on disk:
1-feature-a$(touch${IFS}PWNED)b
VULNERABLE (pre-fix sink @490fb87f): touch executed
SAFE (post-fix): no execution
```

All five sites are now list-form (`open my $ph, '-|', 'git', …`) via a local
`_git_line` in each aggregator, and the `| sort -n | head -1` pipeline is gone
with the shell — `--reverse -1` asks git for the same record. The pathspec is
the enumerated `list_md_files` result, so the shell-expanded `"$task_dir"/*.md`
is gone too. `CWF::TaskPath::branch_exists:922` is the same class, is not on any
path this task touches, and keeps its existing backlog entry.

**TC-10 now passes.** The backlog entry filed while it was PARTIAL has been
superseded and is noted as such.

## TC-4 — site reconciliation, against a re-run of the scan

Reconciled against a **fresh scan**, not against Table B's previous version —
that table lost rows twice by comparing itself to itself.

- **`glob`-family call sites in `.cwf/scripts` + `.cwf/lib`: zero.** Table A's
  thirteen are all converted. The one site Table A expected to *keep* globbing
  (`alignment-resolve`) was deleted during changeset review instead, so the
  validator rule's exemption set is empty **and unused**.
- **`opendir` sites: nineteen.** Twelve more than Table B carried. All twelve are
  outside the task-tree domain — template pools, scratch directories, plugin and
  agent directories, the changeset helpers — and enumerate different questions.
- **The five task-tree enumerators Table B dispositioned out of scope**
  (`Validate/Workflow.pm:49,55`, `Backlog.pm:747`,
  `TaskContextInference.pm:509,548`, `TaskLayout.pm:231`) are unchanged, and are
  now a BACKLOG entry carrying each row's reason rather than a table nobody
  re-reads.

## TC-8 — the backlog entry's exact failure, reproduced and fixed

A real `git init` repo at `<tmp>/my dir/repo`, driven through two real helpers.

**Pre-fix** (`.cwf` tree from `27793e81` via `git archive`):

```
--- context-manager hierarchy 25
Error: cannot enumerate tasks (not in a CWF repo?)
--- status-aggregator-v2.1
Task Progress:
```

**Post-fix**:

```
--- context-manager hierarchy 25
Task: 25 (feature)
Path: /tmp/.../my dir/repo/implementation-guide/25-feature-alpha
Format: v2.1
--- status-aggregator-v2.1
Task Progress:
- 25 (feature): alpha - 0%
```

`Error: cannot enumerate tasks (not in a CWF repo?)` is the string the backlog
entry quotes. It is gone.

## TC-22 — scope changed during implementation

The plan expected `migrate-v2.1-file-order` to die at `:40` under a whitespace
path and to work elsewhere. It did not work anywhere: the `hierarchy-resolver`
helper it shells out to **had been removed from the tree** (it became
`context-manager hierarchy`), so the `-x` guard above `:40` failed on every
invocation and `:40` was never reached. The script was dead for every user.
Resolution is now in-process via `resolve_num`. The new test is therefore new
coverage of a *repaired* script rather than a regression guard, and it asserts
the swap actually happens.

## TC-11 — mutation table

Each production change reverted individually; at least one test must go red.

| Reverted change | Test | Result |
|---|---|---|
| dot-entry filter | `t/taskpath.t` | RED |
| explicit sort | `t/taskpath.t` | RED |
| `opendir`-first ENOENT branch | `t/taskpath.t` | RED |
| `-d` pre-gate restored on `enumerate_tasks` | `t/taskpath.t` | RED |
| `next_task_num` existence guard | `t/taskpath.t` | RED |
| descendant trap (fatal again) | probe | RED |
| `Consistency`: `-l` containment filter | `t/validate-consistency.t` | RED |
| `Consistency`: trap reports nothing | `t/validate-consistency.t` | RED |
| `Consistency`: full paths re-joined (double-prefix) | `t/validate-consistency.t` | RED |
| rule: `csh_glob` alternation removed | `t/validate-perl-conventions.t` | RED |

**10/10 red. No revert lacks a red test**, so no coverage gap to close.

**A method note worth carrying forward.** The first mutation harness edited the
working tree and restored with `git checkout -- <file>`. One iteration hit
`index.lock` contention, and the *next* restore reset the file to `HEAD` —
silently discarding the uncommitted TC-15 fix made minutes earlier. It was caught
by `git status` showing a file clean that should have been modified. The
remaining case was re-run against a **scratch copy on `PERL5LIB`** instead, with
an assertion on `$INC{...}` proving the mutant was the module loaded. Pointing
`git checkout --` at a working tree holding uncommitted work is the wrong
instrument, and the same `use lib`-precedence trap that invalidated the first red
run applies to every harness of this shape.

## TC-13 — performance

`Benchmark::cmpthese`, 3000 iterations, live `implementation-guide/` tree (270
task directories), both forms in one process:

```
          Rate    glob readdir
glob     593/s      --    -80%
readdir 2970/s    401%      --
```

**`readdir` is 5.0× faster**, against a criterion of "within 3× slower". No
memoisation adopted, and none needed.

The first measurement was the opposite — `readdir` 154/s against `glob` 526/s, a
**3.4× breach**. The cause was neither `opendir`, `readdir` nor the per-entry
`-d`: it was `sort { basename($a) cmp basename($b) }`, calling `basename` twice
per comparison to rebuild a key already in hand (~4,400 calls for 270 entries).
Sorting the entry *names* and joining afterwards removed it. Re-measured after
the `_list_dir` extraction added a coderef call per entry: 2655/s vs 604/s, still
4.4× faster.

## Changeset Review — testing-exec

Two reviewers (this phase's set, per `%PHASE_LENS_OVERRIDE`), both `findings`.
All findings adjudicated; **all applied**, none rejected. The two that changed
what shipped:

**A live command-execution path, and my own record excusing it.** Traced in
§ TC-10 above. The finding is the reason this phase changed production code
rather than only tests, and the reason a sentence in this file was corrected
rather than left standing.

**A trap that did not recognise its own module's croak.** `enumerate_tasks`
discriminated on the literal `[CWF] TaskPath: cannot read`, but `resolve_num`'s
re-raise reads `cannot resolve task N under X: directory unreadable` — no match,
so the trap **rethrew it**, reproducing exactly the fatal enumeration TC-15 was
written to remove, via `resolve_any`, for every CWF command. Not statically
reachable (the ancestors were listed moments earlier) but live whenever a mode
changes between the listing and `find_children`' re-walk. Both croaks now carry
one `$UNREADABLE_PREFIX` constant and all three traps match on it by `index`,
with the drift recorded at the constant so the next croak does not repeat it.

**Also applied.** `cwf-manage`'s new trap was blanket where the in-module ones
discriminate, so a genuine module fault would have been reported as a
permissions problem — it now matches the same prefix and lets anything else
propagate. `list_cwf_rule_files`' new `die` interpolated a path raw, diverging
from the policy this changeset established one file away. `mode_guard` discarded
`chmod`'s return, so the exact failure it exists to prevent — an unremovable
`0000` directory poisoning later runs — would have happened silently; it now
warns, and it *captures* the mode instead of every caller passing a literal
`0700` for a directory it never created. The root-check skips were a proxy for
the real precondition and are now a `permissions_enforced` probe. Containment
used a bare prefix test that a sibling named `${ig}-evil` would satisfy.

**And four in the tests, all of them mine:**

- **The "scan continues" assertion could not fail.** Its second disjunct was
  satisfied by the unreadable violation asserted three lines above, and the
  fixture compounded it: the readable task carried no violation to find and
  sorted *after* the locked one, so an implementation that aborted the loop
  would still have passed. The locked directory now sorts **first**, the
  readable one carries a real `**Task**` mismatch, and the assertion names that
  violation.
- **The new refusal-to-overwrite guard had no test**, and the swap direction was
  unassertable because all three fixture files were byte-identical. Added a
  half-migrated fixture, and a `MARKER:` line per file so a swap in the wrong
  direction is distinguishable from the right one.
- **TC-16 tested the sanitiser, not the sanitising** — it called `_diag_path`
  directly, so deleting the call from the croak would have left it green. Now
  driven through `list_md_files` on a control-byte-named directory.
- **`$? >> 8` where 0 carries meaning**, in `_git_or_undef` — which takes the
  raw status from `run_quiet` *specifically* so it can decode it, then decided
  on the shifted code. `WIFEXITED` first now, matching four other test files.

`whitespace_class_bases` now takes a planter coderef and populates the decoys
itself. Its previous shape returned decoy paths with a comment conceding "a
caller that ignores them gets a case that passes before the fix" — a helper
whose correct use depends on undocumented extra work is the wrong side of the
boundary, and that trap had already fired once during this phase.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/changeset-reviews/testing-exec/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/changeset-reviews/testing-exec/best-practice.md`

## Post-review verification

`prove -r t/` — 104 files, **1936 tests, all pass**. `cwf-manage validate: OK`
after a further hash refresh and permission clamp. The character-class red/green
demonstration and TC-8's end-to-end case were both re-run after the fixes and
still hold.

## Coverage Report

- **`prove -r t/`: 104 files, 1936 tests, all pass.**
- **`cwf-manage validate`: OK** — hashes refreshed, permissions clamped to their
  recorded ceilings.
- **AC coverage**: AC1→TC-1; AC2→TC-2,TC-3; AC3→TC-4; AC4→TC-5; AC5→TC-6,TC-7;
  AC6→TC-8,TC-11; AC7→TC-9; AC8→TC-13; AC9→TC-10 (partial, residual tracked),
  TC-22; AC10→TC-14,TC-15,TC-20,TC-21; AC11→the regression run.
  D14→TC-18..TC-21; D15→TC-22.
- **Critical-path branches**: every branch of `_list_dir` and both enumerators
  (present / ENOENT / EACCES-direct / EACCES-on-ancestor, dot-entry,
  non-parsing entry, wrong type) and both fail-closed branches of
  `next_task_num` are exercised by named cases.
- **Test count delta**: `t/taskpath.t` 36→48, `t/validate-consistency.t` 20→21,
  `t/validate-perl-conventions.t` 25→27, plus `t/migrate-v21-file-order.t` (new,
  9). One subtest was removed with `build_glob`.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
- **Fixing a bug can arm a vulnerability.** The status aggregators' `` `git log … --
  "$task_dir"/*.md` `` sink was dormant only because enumeration was broken; this task's
  fix made it live, and `/cwf-status` enables `--sort=modified` by default. A review
  scoped to "what did this diff touch" would have missed it. The question that found it
  was "what did this diff make *reachable*".
- **A deferral is a claim, and this one was false.** The first TC-10 record said "none is
  reachable by this task's changes" and argued a security finding into the backlog on
  that basis. Corrected in place, saying so — never quietly amended.
- **A green test proves nothing until it has been seen red for the stated reason.** Two
  invalid red runs here: `use lib` in a shared fixture outranking `PERL5LIB`, and empty
  decoy directories.
- **`git status` before every commit is not bureaucracy** — it was the only signal that
  `git checkout --` had silently reset `TaskPath.pm` to HEAD after an `index.lock`
  collision, discarding the uncommitted TC-15 fix.
- **The two-reviewer MAP is the correct denominator for this phase**, and its verdict
  was worth more than the count suggests: two reviewers produced the task's most serious
  finding.
- Take non-functional measurements against a spike before the implementation exists; a
  performance criterion found breached at review time costs a rewrite.
