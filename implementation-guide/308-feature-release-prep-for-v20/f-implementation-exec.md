# Release prep for v2.0 - Implementation Execution
**Task**: 308 (feature)

## Task Reference
- **Tracker ID**: internal-308
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/308-release-prep-for-v20
- **Template Version**: 2.2
- **Review Anchor**: b6bd0bd4fbd9f81413401d08a34cc685a0c16ff1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met (v1.1.307 tagged by the owner at b141fc40; d- re-planned for the kept router)
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–10 of d-; Step 11's recorded searches are g-'s (d- says so).

## Step Results

### Step 1: The refusal (D4) and the router's v2.0 route
- **Planned**: `CWF::TaskPath::UnsupportedLayout`, `unsupported_layout`, `is_unsupported_layout`, `dir_is_v20`, `refuse_if_unsupported`, `$LAST_V20_RELEASE`; raise on the `_coalesce` result; narrow the router to `2.1`; convert every test that drives a named v2.0 task.
- **Actual**: as planned. `t/unsupported-layout.t` (new) covers the trap, the clamped label, the message, exit 66 untrapped, `refuse_if_unsupported` on records/directories/brief records/layout hashes, and lookups that return a `'2.0'` record without raising. `CWF::VersionRouter::detect_version` routes only `eq '2.1'`; its v2.0 comments and POD are rewritten to say the router is where a future layout's route is added. `t/versionrouter.t`: the "never routes to v2.0" case overrides the imported `resolve_num_first` to return `format => '2.0'` and asserts `v2.1`; it failed against the unnarrowed pattern (subtest 5) before the narrowing. The v2.0 rows, the in-process v2.0 subtest and the residual subtest are gone; the empty-argv exec test is unchanged and passes.
- **Re-fixtured or removed (AC9)**: `t/inheritance-task-id.t` TC-2 is now the exit-66 refusal through both dispatchers (`inheritance 2.1`, by absolute path, `status 2`, `status --workflow 2.1`), reusing its fixture and runners; TC-5 drops the v2.0 backend; TC-6's v2.0 `--workflow` case now runs on the v2.1 subtask. `t/workflow-manager-control.t` TC-4.5 asserts exit 66 and no skill name. `t/phase-set-consumers.t` TC-19d runs the v2.1 aggregator only; TC-20e deleted (it tested the removed backend). `t/status-aggregator-walker.t`: v2.1 only; TC-4/TC-7 deleted (v2.0 aggregator); the 52 v2.0 golden keys deleted by line range, the 52 v2.1 keys byte-identical (diffed against HEAD). `t/lib/CWFTest/StatusTree.pm` drops its v2.0 branch. `t/workflowfiles.t` and `t/workflowfiles-v20.t` lose their `list()` subtests (Step 6). The remaining `t/` hits for v2.0 names (taskpath, tasklayout, phase-set-history, record-phase-sets, subtask-gate, task-state, security-review-changeset, migrate-v21-to-v22 and others) are lookup, detection or history fixtures that never name a v2.0 task to a single-task helper; they pass unchanged.
- **Deviations**: the f-wip dispatcher subtests in `t/unsupported-layout.t` were dropped (the refusal lives in `t/inheritance-task-id.t` TC-2, per d-/e- r4); this is c- D5's stale line 164–166 (review item 1), built to d-/e-.

### Step 2: Every single-task helper reaches a raise site
- **Trace** (c- D5's list, run over a v2.0 fixture in `t/unsupported-layout.t` AC3(b); every one exits 66 with the message):
  - through `_coalesce` (no change): `context-manager hierarchy`/`inheritance`, `context-inheritance-v2.1`, `status-aggregator-v2.1 <num>` (`Core.pm:168`), `workflow-manager control`/`status`/`gate`, `task-stack push`, `cwf-checkpoint-commit`, `plan-round-resolve`, `plan-mechanical-check`, `task-workflow delete`;
  - call added on the task directory: `cwf-set-status` (before the closure gate, only when `task_type_of(dirname)` is defined; the file is byte-identical and a non-phase file still updates), `cwf-record-code-review-disposition` (after `TaskLayout::resolve`'s `determined` check, on `$task_dir`, never the layout hash);
  - call added on the record (direct `resolve_num` callers acting on their argument): `cwf-active-hours`, `checkpoints-branch-manager` (task from the branch), `migrate-v2.1-file-order`, `cwf-record-finding-resolution`, `security-review-changeset`, `CWF::Backlog::resolve_task_title_from_dir`, `CWF::ReportPreserve` (after its `eval`, so a trapped refusal is not downgraded; tested in `t/review-report-preserve.t`, which has the marker fixture);
  - `template-copier-v2.1`: Step 5;
  - `cwf-apply-artefacts`: acts on no task (`<git_root> <source_root>`), no call. **c- D5 misclassified it** (review item 3; recorded here as d- said).
- **Re-grep** `resolve_num(` in `.cwf/`: the seven above act on their argument; `TaskContextInference` (88, 117, 214) and `task-workflow.d/delete:114` (a stale-stack-entry check) are lookups; `TaskPath.pm`'s own uses are the resolver internals. No further caller found.

### Step 3: TaskLayout fallback (D3)
- **Actual**: `'2.0'` only on `CWF::TaskPath::dir_is_v20`'s evidence. Tests: empty, `plan.md`-only, damaged v2.1, both name sets, disagreeing and mixed headers → `'2.1'` (and `refuse_if_unsupported` passes on the header cases); v2.0 names → `'2.0'`; a `BrokenTree` and an unknown detector error propagate.
- **Deviation**: d-'s one-line `After` sample regressed two existing tests: NFR1's one-directory-listing rule (`compare()` lists once; the detector lists again) and TC-21 (a symlinked `a-task-plan.md` beside `a-plan.md`). The kept form tests the two v2.1-only names first with `-f` and asks the detector only when neither exists. The detector gives the same answer whenever either name is present, so D3 holds; the existing `-f`-as-discriminator rationale is kept in the comment.

### Step 4: Lookups that skip
- **Actual**: `TaskContextInference::correlate_signals` never chooses a v2.0 task and never errors on one (a v2.0-only signal set is `no_signals`). After the review round (robustness-1): a recency or progress vote for a v2.0 task is dropped, but a branch, worktree or state vote for one makes the result `uncorrelated`, so the planning-write guard denies on HEAD of a v2.0 branch. `TaskStack::check`: a v2.0 top is corrupt (`the top task uses the old v2.0 phase-file names`) with the shared repair message; `pop` repairs it; task creation refuses with the corrupt message, not exit 66; `expected_for_head` treats a v2.0 branch as `unresolved`, so `sync` leaves an empty stack. `SubtaskGate::nonterminal_children` skips a v2.0 child with one notice, the name through `clamp_name`. `context-inheritance-v2.1` omits a v2.0 parent with a stderr notice, a text marker and a JSON `unsupported` marker, exit 0, both directions (v2.0 > v2.1, v2.1 > v2.0 > v2.1), the hostile name `(withheld)`. Planning-write guard: test only (a v2.0 sibling does not stop a v2.2 exec-phase crown write; a v2.0 stack top still denies); no guard change was needed.

### Step 5: Sweeps
- **Actual**: `Validate::Workflow::unsupported_tasks()` over every node, independent of the pool read; a subtask's own format refusal now goes to `undetected_format_tasks` (empty or undetectable subtasks do not). `cwf-manage validate` prints `N task(s) use the old v2.0 phase-file names … : <names>` outside the exit code, names clamped. `PhaseBaseline` gains the `unsupported` kind (task subject, workflow source; incomplete for an undetected task). `status-aggregator-v2.1`: a v2.0 row `? <num> (<type>): <slug> - not read (old v2.0 phase-file names)`, JSON `unsupported: true` with no `workflow_files` and null progress, slug and name clamped; the parent's progress is unchanged. `migrate-v2.1-to-v2.2` names a v2.0 top-level task and a v2.0 subtask as `unsupported: …`, the label through `clamp_task_path`. `template-copier-v2.1` refuses (exit 66) before anything is created when the destination is a v2.0 task directory. `record-phase-sets` skips v2.0 tasks and reports them by clamped name, writing nothing.
- **Sweep re-grep** (`enumerate_tasks`/`find_*`/`list_task_dirs` callers in `.cwf/`): writers are `migrate-v2.1-to-v2.2` and `record-phase-sets` (both handled) and `template-copier-v2.1` (writes only its destination, guarded). Readers: `PhaseSetHistory` (history, FR4), `StatusAggregator::Core`, `SubtaskGate`, `TaskContextInference` (406, 463, signals), `task-workflow.d/delete` (siblings/children checks after its own refusal).

### Step 6: Removal
- **Actual**: deleted `context-inheritance-v2.0`, `status-aggregator-v2.0`, `migrate-v1-to-v2.sh`, `rollback-migration.sh`, `.cwf/docs/migration.md`, `.cwf/migration-backup/20251213-233514/migration-state.json`; `CWF::WorkflowFiles::list` and its export (and the now-unused `CWF::TaskPath` load); the two `*::Core` POD lines rewritten. `.claude/settings.json`: the two `-v2.0` grants removed (the Edit went through without a prompt). Manifest: four entries dropped; every changed hashed file re-recorded by hand (`sha256` of the file I edited, then `cwf-manage validate`), never from validate's own list.
- **§3 removal audit**: repo grep for each removed name outside `implementation-guide/`, `CHANGELOG.md`, `BACKLOG.md` finds only the new settings-merge test fixtures; `.cwf/templates` holds no v2.0 file; `cwf-check-tree-symlinks .cwf .claude` clean; `cwf-manage validate` OK (33 baselined). `.gitignore:24` `.cig/migration-backup/` is the pre-rename path, not this task's directory; left.

### Step 7: Settings prune (D6)
- **Actual**: `is_dead_cwf_allow_entry` also matches `Bash(<helper>:*)` and `Bash(<helper> <scope>:*)`, the scope only `%ROUTE_SCOPED_GRANT`'s for that path; the helper directory is one constant shared with `partition_manifest`. Hook-shape captures narrowed to `[A-Za-z0-9._-]+`. `prune_dead_cwf_entries` returns the removed entries; the merge prints `[CWF] settings: removed stale CwF permission: <entry>` per entry (`would remove` under `--dry-run`) and no count line. Test: both v2.0 grants removed and reported; adopter shapes, the live `--halt` grant, an unnamed scope, a name with a space and three control-byte shapes kept and never printed; a second run reports nothing.

### Step 8: Upgrade with a v2.0 task
- **Actual**: `t/cwf-manage-update-end-to-end.t` "Task 308": `update v0.0.1 → v0.0.2` over a consumer holding a v2.0 task exits 0, its four files byte-identical, `git status` clean in its directory.

### Step 9: History
- **Actual**: no code; `t/phase-set-history.t` (TC-13, the `a-plan.md` move, TC-16) passes unchanged after Step 6.

### Step 10: Docs, skills, backlog
- **Actual**: glossary entry "v2.0 phase-file names" (exit 66 beside 65's broken task tree, the shared trap, `dir_is_v20`), the `status-aggregator-v2.0` exception paragraph removed; `README.md` § Version Information (v2.2 current, v2.1 deprecated with its migration, v2.0 unread since `v2.0.x`, last read by `v1.1.307`); `CLAUDE.md:8`; `INSTALL.md` § "Format v2.2: migrating phase files" and a new § "Format v2.0 is no longer read"; `docs/conventions/design-alignment.md` (version-suffix example, the dispatch list, and §4: the Task 306 aliases stay one release past `v2.0.x`); `.cwf/docs/abstractions/central-template-pool.md` (the v2.0 exception bullet, including its `detect_version` text, removed); `.cwf/docs/dead-code-audit.md`, `phases.md`, `workflow-overview.md`, and the three `phases/*.md` files. Skill bodies: the v2.0/v1.0 alternatives dropped from the seven phase skills, `cwf-extract`'s map reduced to the current names, and the four "(v2.0 …)" descriptions reworded. `DESIGN.md`, `CWF-PROJECT-SPEC.md`, `COMMANDS.md` and `state-tracking.md` had no v2.0 statement.
- **BACKLOG** (`backlog-manager`): retired under Task 308, each with a note: "Remove the v2.0 workflow-file format and its aggregator", and the three `detect_version` items, because the v2.0 route was the whole subject of each — "Status sweep picks one aggregator version for the whole tree, defaulting to v2.0", "Implement Interface-Based Version Dispatch for status-aggregator" (TC-F11 needs a mixed v2.0/v2.1 corpus) and "Versioned status-aggregator carries its logic twice" (one copy removed). "Delete the never-used aggregate and get_workflow_status from CWF::StatusAggregator::Core" gets an appended update, since it cross-referenced a retired entry.
- **Deviation**: the INSTALL heading is "migrating phase files" (the owner's wording in the task request) where d- wrote "migrating tasks".

## Blockers Encountered

None. Two auto-mode refusals during the work, both correct: piping `cwf-manage validate`'s sha256 list straight into the rehash script (re-recorded instead only for files named from my own edits), and a hook block on `awk`/`sed`/`cat` (used Read/Edit/`sawk`/`ssed`).

## Deviations recorded for the owner (from the pre-exec plan review)

1. c- D5 (lines 164–166) still puts the dispatcher exit-66 refusal in `t/versionrouter.t`; built to d-/e- (once, in `t/inheritance-task-id.t` TC-2), and e- TC-3 is read as leaving both dispatchers to TC-2.
2. `.claude/settings.json` is outside the sandbox's writable set like `.claude/skills/`; d- Risks named only the skills. Both Edits went through.
3. c- D5 lists `cwf-apply-artefacts` as a single-task helper; it acts on no task.
4. Earlier owner-visible notes carried from d-: the `*::Core` modules are kept, not folded into the `-v2.1` helpers (misalignment-2).
5. Pass 2 of f-: an earlier attempt this session deleted `CWF::VersionRouter` before the owner's decision to keep it; that work was never committed and was restored to HEAD, and this run starts from the re-planned c-/d-/e-.
6. Over the cap (2524 production lines > 2000; about 1263 are whole-file deletions). The owner chose **Review**. The round ran over the whole changeset with `--max-lines=2600` rather than split, because the review-capture files are one per lens per phase, so a split would overwrite the first half's reports. The halt stands until the owner discharges it with `--clear`.
7. The fix round changes two behaviours that d-/e- planned: the guard behaviour in item Step 4 above (e- TC for the v2.0 candidate now asserts both directions), and validate's subtask pass, which no longer counts an empty or notes-only subtask directory as undetected (robustness-2; Step 5 now holds as written).
8. Fix round, no behaviour change: `CWF::TaskPath::is_v20_record`, `$V20_NAMES`/`$V20_REMEDY` as the one wording (the validate line now reads "for each, keep it as history, …"), one `task_row` record, `CWFTest::Fixtures::create_v20_task` in eleven tests, `record-phase-sets` names v2.0 tasks by number, the settings prune reuses `clamp_name`, `_classify_format`, the dry-run verb, and the INSTALL heading references.
9. Second fix round: one named `_split_v20_votes`; an uncorrelated result carries its `reasons`, a deliberate v2.0 vote shown as `<signal>(v2.0)`; `$V20_UNREAD`; `_dead_script` in the settings prune, its comments corrected; the last hand-rolled v2.0 fixture in `t/review-report-preserve.t` replaced.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed (Step 11 is g-'s)
- [x] All success criteria from a-task-plan.md met, apart from those g- measures
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed (deviations above)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (none deferred)

## Review: implementation-exec

Run key: `91495c39fcbe-1794703758`

### Security Review

**State**: no findings

Summary: the second fix round adds no shell spawn or new input; a non-heuristic vote for a v2.0 task still makes task inference inconclusive so the write guard refuses, the settings prune still removes only clamp-passing names of missing scripts, and the hash digests match the files

### Best-Practice Review

**State**: no findings

Summary: the v2.0-vote rule is now one named sub whose result also supplies the reasons, so an inconclusive result names a v2.0 branch vote; the settings-prune comments now credit the name clamp, and the shared clamp-then-exists check matches the Perl subroutine and comment practices

### Improvements Review

**State**: findings

Summary: last round's fixes all reuse existing helpers; task inference still builds its uncorrelated result in four places, so the new reasons field was added four times and only one copy sorts its candidates

Report: `implementation-guide/308-feature-release-prep-for-v20/changeset-reviews/implementation-exec/91495c39fcbe-1794703758/improvements.md`

### Robustness Review

**State**: no findings

Summary: an inconclusive task inference now names a v2.0 branch vote as the cause in its reasons, every inconclusive return carries that list so the output step cannot hit a missing value, and the settings prune still removes only names that pass the strict name check

### Misalignment Review

**State**: no findings

Summary: the second fix round reuses the shared v2.0 wording variables, the shared v2.0 task fixture and one dead-script check; both earlier alignment findings are fixed and no other convention is broken

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
`prove -rQ t/`: Files=176, Tests=3666, Result: PASS. `cwf-manage validate`: OK (33 baselined). Late fixes found by the full run: `CWF::WorkflowFiles` keeps its `CWF::TaskPath` load (dropping it, which d- did not ask for, broke callers that reach TaskPath through it); `t/task-workflow-delete-containment.t` TC-18's leftover is now `notes.md`, since an `e-testing-plan.md`-only directory resolves as damaged v2.1 under D3; two test-hygiene fixes for `t/test-suite-io.t`. After the review round's fixes: `prove -rQ t/` Files=176, Tests=3666, PASS; `cwf-manage validate` OK.

## Lessons Learned
*To be captured during retrospective*

## Review: Owner Choice (Waived)

**State**: waived

Round 3 had one minor reuse finding; its fix is a local result builder in TaskContextInference, suite green.

```text
round 91495c39fcbe-1794703758 digest-of-round 0fa2a23786d7
digest 39299e4db5e7
```
