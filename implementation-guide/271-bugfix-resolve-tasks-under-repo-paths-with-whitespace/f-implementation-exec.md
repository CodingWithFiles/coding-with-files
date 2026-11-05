# Resolve tasks under repo paths with whitespace - Implementation Execution
**Task**: 271 (bugfix)

## Task Reference
- **Task ID**: internal-271
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/271-resolve-tasks-under-repo-paths-with-whitespace
- **Template Version**: 2.2
- **Review Anchor**: d3d2cda223574edbcee2ca4ac8256918bd457d0f
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Actual Results

### Step 1: Baseline, fixtures, and failing tests
- **Planned**: `cmpthese` baseline first; character-class fixture helper; discriminating `*`/`?` cases; `create_git_repo` onto `run_quiet` with per-call diagnostics; failing tests through the public entry points; guarded `chmod 000` restore.
- **Actual**: Done, with the baseline deferred to Step 8 (see Deviations). `whitespace_class_bases` added to `t/lib/CWFTest/Fixtures.pm`, covering space, tab, `[`, `[a-z]`, `{`, `{a,b}`, `\`, `*`, `?` — nine bases. `a*c` and `a?c` each get a sibling `abc` decoy, and the test asserts no enumerated task's `full_path` escapes its base, so a fix that still expands is distinguishable from one that does not. `create_git_repo` now calls `CWF::Common::run_quiet` through a local `_git_or_undef` that names the failing git subcommand and the decoded status via `POSIX::WEXITSTATUS($?)`. The unreadable-directory cases restore their mode from a `ModeGuard` destructor and skip under `$> == 0`.
- **Deviations**: The `cmpthese` baseline was taken in Step 8 against the *pre-conversion* code reconstructed in the harness itself (the harness runs both forms side by side over the live tree), not captured before Step 3. This is strictly better than the plan's sequencing: it removes the risk of comparing two different trees, and the pre-conversion form is a five-line reimplementation, not a guess.

### Step 2: The two shared functions
- **Planned**: `list_task_dirs($dir, $saw_ref)` and `list_md_files($dir)` in `CWF::TaskPath`, exported; one flat sorted list of full paths; optional scalar-ref out-parameter; `opendir` first, branch on the errno; no `-d` pre-gate; named-array return.
- **Actual**: Both added, exported, with `use Carp qw(croak);` and `use Errno ();`. ENOENT is a bare `return;`; any other errno croaks through the new private `_diag_path`. `-d`/`-f` type tests and `parse_dirname`/`\.md\z` name tests are applied per entry; dot-entries are skipped, matching what the old pattern selected.
- **Deviations**: **Two.** (1) The out-parameter is named `$saw_dirs_ref`, not `$saw_unparsed`. Step 4's own bullet requires the guard's selected set to stay identical to `$saw_subdir`'s — *any* entry passing `-d`, parsed or not — and "unparsed" is a narrower predicate than that. Keeping the plan's name would have made the parameter's name contradict its stated contract. (2) The return is `map { "$dir/$_" } sort @names`, not a named array of full paths sorted through `basename`. See Step 8: sorting full paths through `basename` calls it twice per comparison and was, on measurement, the entire cost of the conversion. Sorting the names is both simpler and faster, and the scalar-context contract is unchanged (`map` in scalar context yields the count; the absent-directory `return;` still yields `undef`).

### Step 3: Convert the call sites
- **Planned**: Remove the `-d` half of `enumerate_tasks`' pre-gate; convert sites 1–13; re-join before the guards in `cwf-apply-artefacts` and retain its `sort`; `bsd_glob` with pinned flags at `alignment-resolve`; remove `build_glob` and drop it from both `context-inheritance` imports.
- **Actual**: All thirteen converted. `enumerate_tasks`' `-d` is gone with the reason recorded at the line. Site 1 (`resolve_num`) filters with `eq` on `parse_dirname`'s number. Site 4 (`find_children`) drops the `$num.*-*-*` prefix and keeps its `get_parent` check, which was always the real filter. Sites 7–10: both status aggregators' two-pattern branch (`*-*-*` vs `[0-9]*-*-*`) collapses to one call, because `parse_dirname` requires the leading digit unconditionally. Sites 11–12: `cwf-apply-artefacts` gets a local `list_cwf_rule_files`, which re-joins before the caller's `-l`/`-f` guards and returns sorted. Site 13: `File::Glob::bsd_glob` with `GLOB_QUOTE|GLOB_BRACE|GLOB_TILDE|GLOB_NOMAGIC|GLOB_ALPHASORT` pinned in `$GLOB_FLAGS`, and `glob_quoted`'s header rewritten to carry all four parts of the invariant. `build_glob` deleted with its `@EXPORT_OK` entry; both `context-inheritance` imports dropped.
- **Deviations**: `cwf-apply-artefacts` got a **local** helper rather than an in-place `opendir` at each of its two sites. Its patterns are `cwf-*.md` under two non-task roots, so `list_md_files` would have been reuse by implementation rather than by meaning; two sites in one file with one pattern is the case a file-local helper exists for. It warns rather than returning silently on an unreadable directory, because both callers read the empty list as "nothing to do" and exit 0.

### Step 4: `next_task_num`, and the fail-closed signal it depends on
- **Planned**: Define the out-parameter exactly and keep the guard's selected set identical; add an explicit existence check before the call so ENOENT cannot become an allocation of 1; preserve the `undef`-means-stop contract; pin both with a test.
- **Actual**: `$saw_subdir` is now populated by `list_task_dirs`' out-parameter over post-dot-skip entries passing `-d`, before the parse test — the same set as before. The `-d $scan_dir` guard is added ahead of the call, with the reason recorded: the `-d` gate is the wrong instrument in general, but at an allocating site every direction it fails in is the safe one. The existing `t/taskpath.t` fail-closed cases (`subdirs present but none parse -> undef`, `missing base dir -> undef`) both still pass unchanged, and the whitespace regression case still asserts `238`, not `1`.

### Step 4b: The two consumers outside `CWF::TaskPath` (D14, D15)
- **Planned**: Drop both re-joins; delete `Consistency.pm:103`; one trap in `_collect_nodes`, fatal at `validate`'s top-level call; a violation not a warn; `-l` as a filter on the call; `clamp_name` for validator text; fix `migrate-v2.1-file-order:40` first, then `:62`.
- **Actual**: All of it. `_build_node` consumes full paths and its `-f` filter is gone (subsumed). `_collect_nodes` is `grep { !-l $_ } list_task_dirs($dir)` with one block `eval` around the `_build_node` call *and* the recursion; a trapped failure pushes a `_violation` with all five mandatory fields, named through `CWF::TaskLayout::clamp_name` with a count-and-class fallback. `$@` is deliberately not interpolated into it — it carries a filesystem-derived path and validator text uses clamp_name's never-echo policy. `:103`'s `-d` pre-gate is deleted; `validate` wraps its top-level call and re-croaks with `[CWF] Consistency:` context. The `:76-77` symlink comment is rewritten onto the new basis.
- **Deviations**: **The `:40` fix became a deletion rather than a quoting repair, and the reason is a fact none of the five plan-review rounds had.** `hierarchy-resolver` **no longer exists** — it became `context-manager hierarchy` — so the `-x $resolver_path` guard two lines above `:40` failed on *every* invocation, on every path. The script was dead for all users, not only ones with whitespace in their checkout path; `:40` was unreachable. Since `CWF::TaskPath::resolve_num` is what that helper called anyway, and this script now loads `CWF::TaskPath` for `list_md_files`, the subprocess, the output format and the shell are all gone rather than quoted. This makes D15's stated rationale ("broken for exactly the users this task exists to unblock") true, which the quoting repair alone would not have.

### Step 5: Diagnostics — a bounded census
- **Planned**: D13's refusal names the slug and the cause; census bounded to the seven converted files; `TaskPath.pm:458` needs no filter; `resolve_num`'s ancestor-walk diagnostic reports `$ancestor_num` under `$base_dir`; the two new sinks go through `_diag_path`.
- **Actual**: The census is clean. `_diag_path` (private, one line, control bytes stripped, no cap and no fallback) carries `list_task_dirs`/`list_md_files`' croak and `resolve_num`'s re-raise. The ancestor walk traps the croak and re-raises naming `$ancestor_num` under `$base_dir`, so no readdir-derived byte reaches the message. `TaskPath.pm:458` is unchanged, as planned. `Consistency.pm`'s existing violation messages are examined and dispositioned unchanged.
- **Deviations**: **D13 names the cause but NOT the slug.** `t/taskpath.t`'s TC-8 asserts that *every* reason `resolve_any` returns is input-free — it feeds `'1; rm -rf'` and asserts no echo — and the module's own Returns block states the same contract. Echoing the rejected atom would have put attacker-chosen text in an operator's terminal to fix a message-quality problem. The reason is now `'invalid identifier: contains whitespace'`: it names whitespace as the cause, keeps the `invalid` leading token the REASON-TOKEN CONTRACT keys exit codes off, and echoes nothing. TC-8 was widened to assert the non-echo property directly rather than the exact string, which is the property that actually mattered.

### Step 6: Error propagation
- **Planned**: Trap boundary covers every call reachable from `resolve`; block `eval` with `if (my $err = $@)`; per-directory report is a `warn` to stderr, never folded into the returned list; base-directory failure fatal, descendant failure reported, helper top levels trap.
- **Actual**: `list_md_files` sits inside `detect_format`, and `resolve_num`'s ancestor walk traps and re-raises, so the boundary is where the plan put it. `Consistency.pm`'s descendant failure is a violation (stronger than the planned `warn`, per Step 4b) and its base-directory failure is fatal. `migrate-v2.1-file-order` traps `list_md_files` and exits with its own `ERROR:` line.
- **Deviations**: Two `eval` sites use `eval { ...; 1 } or do { ... }` **without** capturing `$@`, because neither interpolates it (`Consistency.pm`'s violation uses `clamp_name`; `resolve_num`'s re-raise names the level). The lexical capture defends against `$@` clobbering *when the value is used*; capturing a value that is then discarded is dead code. Where `$@` **is** used — `Consistency::validate`'s re-croak — it is read immediately in the `or croak "... $@"` expression.

### Step 7: The validator rule
- **Planned**: Add the `glob_enumeration` row scoped to the existing `@SCAN_ROOTS`; pattern `(?<!\w)glob\s*[("'\$]`; messages must not contain a matching call form; record the `<...>` limitation; rename `@PHASE_SET_RULES`; write the prose rule.
- **Actual**: ROW 6 added with an empty exemption set, `@SCAN_ROOTS` and `@GRANDFATHERED` untouched. `@PHASE_SET_RULES` renamed to `@SOURCE_RULES` (three references, all in-file) with the table header rewritten to say what the table now is. Prose rule written into `docs/conventions/perl.md` under Convention and Enforcement, and the file's Index Entry summary updated so `alignment-resolve` surfaces it.
- **Actual (the row caught the author):** the first run of `cwf-manage validate` after adding the row reported `glob_enumeration` against `.cwf/lib/CWF/TaskPath.pm` — from a **trailing** comment (`# glob('*.md') never matched these`). `_strip_pod_and_comments` blanks whole-line comments but deliberately leaves trailing ones, to avoid mangling `qr/#/`. Reworded; the rule's own `actual`/`expected`/`fix` strings were already written to avoid the trap. Final `cwf-manage validate`: **no CONVENTIONS violations**.

### Step 8: Measurement
- **Planned**: Re-run `cmpthese` and compare against the Step 1 baseline using D11's 3× criterion; memoise only if breached, and measure the memoisation rather than assume it.
- **Actual**: **The criterion was breached, the cause was found, and the fix left `readdir` five times FASTER than the code it replaced.** First measurement over the live 270-task tree: `glob` 526/s, `readdir` 154/s — 3.4× slower, a breach. The cause was not the `opendir`, the `readdir` or the per-entry `-d`: it was `sort { basename($a) cmp basename($b) }`, which calls `basename` twice per comparison — roughly 4,400 calls to rebuild a key that was already in hand. Sorting the entry **names** and joining afterwards removed it. Final measurement, 3000 iterations: **`glob` 593/s, `readdir` 2970/s — `readdir` is 5.0× faster.** No memoisation needed, and none added.

### Step 9: Integrity and records
- **Planned**: `prove -r t/` green; reconcile Table B against a re-run of the scan; rehash every changed `.cwf/` file and restore recorded permissions; `cwf-manage validate` clean; retire the sweep entry and add the follow-ups.
- **Actual**: `prove -r t/` — **104 files, 1924 tests, all pass.** Ten `.cwf/` files rehashed from an explicit list (never a scan, so the refresh can only absorb files named here); `cwf-manage fix-security` clamped five scripts back to their recorded `0500` ceiling; `cwf-manage validate: OK`. Both BACKLOG entries retired to CHANGELOG under Task 271, two follow-ups added.
- **Table B reconciliation, against a re-run of the scan, not against the table**: the `glob` census over `.cwf/scripts` and `.cwf/lib` now returns **zero call sites** — only comments and the rule's own pattern text. The `opendir` census returns nineteen sites, twelve more than Table B carried. All twelve are outside the task-tree domain (template pools, scratch directories, plugin and agent directories, the changeset helpers) and were never in scope. The five task-tree enumerators Table B dispositioned as out-of-scope are unchanged and are now a recorded backlog entry rather than a table row.

## Blockers Encountered

None. One discovery changed the shape of a step rather than blocking it: `migrate-v2.1-file-order` depends on a helper that no longer exists, recorded under Step 4b.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

Two design items deliberately deferred and recorded on BACKLOG rather than silently dropped: the five remaining hand-rolled task-tree enumerators (Table B's out-of-scope rows, each with its own reason), and an audit of the command-helper top levels against Step 6's trap rule now that `resolve_num` can die.

## Files Changed

**Library**
- `.cwf/lib/CWF/TaskPath.pm` — `list_task_dirs`, `list_md_files`, `_diag_path`; `build_glob` removed; sites 1–6 and `next_task_num` converted; `enumerate_tasks`' `-d` pre-gate removed; `resolve_any`'s whitespace refusal reason; stale invariant comments corrected.
- `.cwf/lib/CWF/Validate/Consistency.pm` — both enumerations converted; `-d` pre-gate deleted; one trap per loop body emitting a violation; `-l` as a filter on the call; `clamp_name` for validator text.
- `.cwf/lib/CWF/Validate/PerlConventions.pm` — ROW 6 `glob_enumeration`; `@PHASE_SET_RULES` → `@SOURCE_RULES`.

**Helpers**
- `.cwf/scripts/command-helpers/status-aggregator-v2.0`, `-v2.1` — sites 7–10.
- `.cwf/scripts/command-helpers/cwf-apply-artefacts` — sites 11–12 via a file-local enumerator.
- `.cwf/scripts/command-helpers/alignment-resolve` — the glob apparatus **deleted**, not rewritten (see Changeset Review below); `expand_source` reads the two shapes `@SOURCE_GLOBS` actually holds.
- `.cwf/scripts/cwf-manage` — `cmd_validate` traps the now-fatal `Consistency::validate` and converts the failure into a violation, so an unreadable task tree cannot suppress the integrity report.
- `.cwf/scripts/command-helpers/context-inheritance-v2.0`, `-v2.1` — `build_glob` dropped from the import list (mandatory: an `@EXPORT_OK` import of a deleted name dies at load).
- `.cwf/scripts/migrations/migrate-v2.1-file-order` — dead resolver shell-out replaced with an in-process `resolve_num`; `.md` scan onto `list_md_files`.

**Tests**
- `t/lib/CWFTest/Fixtures.pm` — `whitespace_class_bases`; `create_git_repo` onto `run_quiet` with per-call diagnostics.
- `t/taskpath.t` — `build_glob` subtest removed; three new subtests (character class, enumerator contract, refusal reason); TC-8 widened to the non-echo property.
- `t/validate-consistency.t` — TC-S1's fixture extended with a nested task directory; unreadable-directory violation and unreadable-scan-root fatality.
- `t/migrate-v21-file-order.t` — **new**; end-to-end under a repo root containing a space. Nothing referenced that script before.

**Records**
- `docs/conventions/perl.md` — the prose rule and its enforcement entry.
- `.cwf/security/script-hashes.json` — eleven refreshed digests.
- `BACKLOG.md`, `CHANGELOG.md` — two entries retired, three follow-ups added.

## Changeset Review — implementation-exec

Five reviewers launched, five terminal states, all `findings`. Every finding was
adjudicated and **all were applied**; none was rejected. The reports agreed
heavily, so the list below is by change rather than by reviewer.

**The change that mattered most: the last glob site was deleted, not defended.**
The improvements lens checked `@SOURCE_GLOBS` against `glob_quoted`'s brand-new
four-part invariant and found part 1 ("this site NEEDS pattern expansion") false
of the patterns actually in the list — three are "every `*.md` directly inside a
fixed directory", the fourth is a literal filename. So `bsd_glob`, the pinned
`$GLOB_FLAGS`, the `File::Glob` import, `quote_glob`'s hand-rolled
metacharacter blocklist (which a plan-phase review had already measured leaking
on form feed and vertical tab), ~25 lines of invariant header and a permanent
documented exception in `docs/conventions/perl.md` are all gone, replaced by a
15-line `expand_source`. The rule's exemption set is now empty **and** unused.
Verified behaviour-identical: 17 entries before, 17 after.

**Availability of the integrity gate.** The security lens traced
`Consistency::validate`'s new fatality into `cwf-manage:636`, an untrapped list
literal — one `chmod 000` on `implementation-guide/` would have killed the run
before the already-computed `@security` violations printed, before six further
validators ran, and before the SECTION_REFS-skipped guard fired. Trapped at that
level and converted to a `CONSISTENCY` violation: exit code still red, everything
else still reports.

**A rule that missed the function it was written for.** `csh_glob` is the
word-splitting implementation, and the `(?<!\w)` lookbehind — added to exclude
`bsd_glob` — excluded it by the same accident. `use File::Glob qw(csh_glob)`
would have reintroduced the defect with the rule silent. Named explicitly now,
and the residual the class genuinely does not cover (`glob @list`,
`glob join(...)`) is stated at the row and in the prose rather than overclaimed.

**Two traps relabelled every exception.** Both `eval`s covered more than the
enumeration — `_extract_fields`/`status_get` in one, `parse_dirname`/`basename` in
the other — so an unrelated fault would have been reported to an operator as a
permissions problem with a "chmod or delete this directory" fix. Both now
discriminate on the croak prefix and rethrow anything else.

**The silent empty list, reintroduced by me, in the function written to remove
it.** `cwf-apply-artefacts`' new `list_cwf_rule_files` warned and returned empty
on *every* `opendir` failure while its own header claimed otherwise; both callers
read empty as "nothing to do" and return `EXIT_OK`. Now ENOENT returns and
anything else dies. Its caller's `-d $rules_dir` pre-gate — the exact construct
the new convention text forbids two paragraphs later — is gone with it.

**A resurrected file-mutating script with a hole in its overwrite guard.** The
"already migrated" check needs *both* targets, so a half-migrated tree fell
through to `rename($old_f, $new_e)`, which unlinks the destination silently. That
logic predates this task; its *reachability* does not. Guarded.

**Applied without argument** (each small, each correct): a false invariant I had
just written down — a POSIX filename *may* contain a newline, so the `^…$` claim
at `resolve_num` was wrong, restated truthfully with the anchor narrowing put on
the backlog; a raw readdir-derived path in a new `die` in the migration script,
inside the very census Step 5 declared clean; `\Q` on the interpolated
`$task_num` in both aggregators, which is what `e-testing-plan.md` TC-10 asserts;
the scalar-context contract and the link-following `-d` documented at the
functions rather than only in the design record; the two enumerators' shared body
factored into `_list_dir`, since the duplicated part *was* the
absent-vs-unreadable contract; `perl.md`'s Index Entry summary, which had
overrun `alignment-resolve`'s 200-character cap and was being truncated
mid-clause in the alignment set handed to these very reviewers; the `-d`
prohibition given its one stated exception (allocating sites) rather than
shipping absolute alongside two contradictions; the "same question, not merely
the same `opendir`" clause, without which the convention cannot express why five
hand-rolled enumerators are legitimately staying; `PerlConventions`' file-header
rule list, two rows stale before this task added a third.

**And four in the tests, three of them mine and embarrassing given the subject**:
the new test drove its subject through a shell with a hand-quoted checkout path —
the precise construct this changeset deletes from two other files; it decoded
exit status with `>> 8`, which is `0` for a signal-killed child, while its
sibling fixture in the same commit used `POSIX::WEXITSTATUS` and said why; its
header comment described the `hierarchy-resolver` mechanism this changeset had
just deleted, along with a `.cwf` symlink that mechanism needed and the new one
does not; and `ModeGuard` was written twice, in two files that both already load
the shared fixture module this task was editing — now `CWFTest::Fixtures::mode_guard`,
with `$!`/`$@` localised in the destructor. Also folded in: `plant_fixture` and
`make_fixture_base` collapsed to one, and the older hand-built "my repo" fixture
removed in favour of the shared character-class helper, which is what
`e-testing-plan.md` had committed to.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/changeset-reviews/implementation-exec/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/changeset-reviews/implementation-exec/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/changeset-reviews/implementation-exec/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/changeset-reviews/implementation-exec/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/changeset-reviews/implementation-exec/misalignment.md`

## Post-review verification

`prove -r t/` — 104 files, 1923 tests, all pass. `cwf-manage validate: OK` after
a second hash refresh and permission clamp. The `readdir`-vs-`glob` measurement
was re-run after the `_list_dir` extraction: `readdir` 2655/s, `glob` 604/s —
still 4.4× faster, well inside D11's criterion.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
- **Perl's default `glob` is `File::Glob::csh_glob` and applies csh word splitting.**
  Under a whitespace path every enumeration returned empty, and every caller read empty
  as "not a CWF repo". The fix was to stop asking a shell-shaped tool a directory-shaped
  question, not to quote harder.
- **Absent and unreadable are different answers**, and a `-d` pre-gate collapses them.
  `opendir(...) or do { return if $!{ENOENT}; croak ... }` keeps them apart. The
  exception is an allocating site: `next_task_num` fails closed, because scanning an
  unreadable tree as empty reissues a live task number.
- **A comparator runs O(n log n) times.** `sort { basename($a) cmp basename($b) }` cost a
  3.4× regression; sorting bare names and joining afterwards made it 5.0× faster.
- **Two croak sites and their trap must share a constant.** They did not, so
  `enumerate_tasks` rethrew and reproduced the fatal enumeration TC-15 exists to prevent
  — for every CWF command, via `resolve_any`. `$UNREADABLE_PREFIX` now settles it.
- **This phase's review MAP found a defect no test could have.** The dead
  `migrate-v2.1-file-order` script was broken for every user, not just this task's, and
  nothing in `t/` referenced it.
- **The `**State**` / `Report:` shapes are exact.** Writing `### <Lens> Review` instead
  of `##` made the closure gate refuse the checkpoint with "all N launched reviewers are
  non-terminal". The gate was right; the record was wrong.
