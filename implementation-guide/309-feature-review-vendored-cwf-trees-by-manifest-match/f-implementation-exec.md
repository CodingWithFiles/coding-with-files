# Review vendored CwF trees by manifest match - Implementation Execution
**Task**: 309 (feature)

## Task Reference
- **Tracker ID**: internal-309
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/309-review-vendored-cwf-trees-by-manifest-match
- **Template Version**: 2.2
- **Review Anchor**: ddf5081c250834b05087ed1feb9a371fd5c520e1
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

Steps 1–5 of `d-implementation-plan.md`, each sub-step of Step 2 test-first.

## Step Results

### Step 2.1: TaskState split
- **Actual**: `baseline_from_lines(\@lines)` holds the parse; `baseline_get` wraps it and keeps its scalar-context croak on a cut-short section. `t/checkpoint-anchor.t` gains a subtest comparing the two forms on every existing case.
- **Deviations**: none.

### Step 2.2: `CWF::Upstream` fixed sets and parsers
- **Actual**: `.cwf/lib/CWF/Upstream.pm` (new, registered without `permissions`, mode 0600). `t/upstream-pins.t` (new) pins `source_pairs()` to `CWF_PAIRS` and to `cwf-manage`'s clean-tree pathspec, and tests `parse_install_record`, `ref_ok`, `source_of`, `cwf_owned` and `never_set_aside` directly. `parse_install_record` is strict: a comment, a stray line or a repeated key makes the whole record unreadable. `t/install-bash-read-tree.t`'s `%MAP` now comes from `source_pairs()`.
- **Deviations**: the `cwf-manage` pathspec is found by its sub (`dirty_records`), not by line number, so the pin survives edits above it.

### Step 2.3: `classify`
- **Actual**: implemented in c- D3's order. `t/upstream-classify.t` (new) covers e- TC-1 to TC-6, TC-8, TC-10, TC-11 (a)–(c), TC-17 and NFR5.
- **Correction (fix round 1).** The first version of TC-11(c) removed the source before classifying, so a lazy fetch would have failed silently and the test could not see one; the claim that it closed the gap was wrong. It also relied on `GIT_NO_LAZY_FETCH`, which this host's git (2.43) ignores. Now the gate's two blob reads on a partial clone carry the `--no-lazy-fetch` option: a git that has it reads without fetching, and one too old rejects it, which fails the gate silently. TC-11(c) keeps the source reachable and counts missing objects before and after; removing the option makes it fail (checked), so it is no longer a known gap. On a pre-2.44 git a partial clone therefore gets a full review with no `partial-clone` note, and TC-11(b) asserts whichever applies.
- **Mutation check**: three deliberate breakages (no gate, deletions without the old-release match, `capture_git` in place of `pinned_git`) were each caught by the suite and then reverted; the module's hash afterwards equals the pre-mutation hash.
- **Deviations**: none.

### Step 2.4: helper hook
- **Actual**: `$wt_top` hoisted from the chdir block; `write_tree()` shared by `T_full` and E; `classify` runs after staging and before the rules, also on `--probe`, so FR8's probe sees the same set-aside; `upstream_rules` re-checks `$SAFE_RULE`; `upstream_notes` joins the existing notes list; the reset runs in `argv_batches` batches. New integration subtests: an upgrade laydown with a 1500-line release file stays under the default cap, one `# excluded` line per path, the three notes, the records and `.claude/settings.json` reviewed, an out-of-charset path kept in review; a source repository touching `.cwf/` gets no rule and no note; a linked worktree gives the same set-aside.
- **Deviations**:
  - The "git failure forced before the gate" and "undef task dir" cases are not integration subtests. Nothing outside the helper can make its `diff-tree` fail, and with no task dir the helper renders no context block at all. The first is covered in `t/upstream-classify.t` (a failed `diff-tree` with the gate failing is silent); the second is the `defined $rel_task_dir` guard. g- runs the FR3 AC1 old-versus-new diff on the source fixture.

### Step 2.5: installer
- **Actual**: `install_copy` fetches the clone's HEAD, softly. `keep_release` in `post_install` writes `refs/cwf/install/release` and, when it moves, `refs/cwf/install/previous`, hook-free, guarded by the 40-hex and `cat-file -t` checks, every failure logged. New subtests: first install, update, same-release re-run and `gc --prune=now`, for both methods; a rejecting `reference-transaction` hook still completes the install with the ref written.
- **Deviations**: none.

### Step 3: execute-bit pin
- **Actual**: `t/validate-security-coverage.t` gains a subtest: every recorded `permissions` entry tracked here has its owner-execute bit equal to git's `100755`. It passes.

### Step 4: documentation
- **Actual**: `security-review.md` § Exclusions (the class, its gate, deletions, never-set-aside, residual), the context-block example and note list (four `upstream-*` tokens, each cause with its remedy), and the two no-classification sentences; `glossary.md` § cwfref (the install refs); `INSTALL.md` (reviewing an update). Hashes refreshed for every hashed file edited: `TaskState.pm`, `security-review-changeset`, `security-review.md`, `glossary.md`; `Upstream.pm` registered.

### Step 5: validation
- **Actual**: `cwf-manage validate` clean. The backlog entry is retired under Task 309. FR3 AC1's old-versus-new diff, TC-9, TC-12, TC-14 and the NFR1 call count are g-'s.

### Fix round 1 (run `9a5417fa2d4c-1794858179`)
- **Release in the repository's own history refused** (security-1): a commit sharing history with HEAD gets the new cause `release-in-history`. The residual narrows to an orphan commit made locally, which is what FR6's "forged local commit" names. Corrected in fix round 2: that needs no plumbing (`git checkout --orphan` then an ordinary commit), and the docs and comments now say so. A repository whose own history contains CwF's commits (a fork, or CwF merged in unsquashed) is always reviewed in full, and the remedy is to accept that; a squashed subtree install shares no CwF history and is unaffected (corrected in fix round 2: the first wording blamed merge-based installs and offered a migration that cannot help). Fix round 2 also reads the gate as a possible partial clone when the config check itself fails, so no read can fetch. Fixtures now give the source repositories their own roots.
- **Echoed ref limited to a release tag** (security-2): `ref_ok` accepts `v<major>.<minor>.<patch>` only; anything else is left out of the note.
- **Notes only on a real set-aside** (robustness-2): the `upstream-*` notes print only when an active derived-upstream rule survives; a new helper subtest covers a record naming another release.
- **No-fetch on a partial clone** (security-3, robustness-1): see the Step 2.3 correction.
- **Smaller fixes**: `cwf_owned` removed; `$CWF::Common::REV_RE` reused; ASCII-only classes in the git-output parsers; `tap_utf8()` in both new tests; `write_file` given the mode; the glossary paragraph moved after the sentence it had split; new cross-references written as links.

## Blockers Encountered

None.

## Owner revisit point

The owner accepted c- D5 (the new module's own install-record parser and ref predicate, with `cwf-manage` and `CWF::Validate::Security` unchanged) with reservations: "let's run with it for now and see how we get on". Nothing in this phase changed that. If a later phase finds the three readers drifting, the decision goes back to the owner, not to the agent.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (measured in g-)
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: none deferred; the g- items above are g-'s by the plan

## Review: implementation-exec

Run key: `11bf7b943e53-1794859181`

### Security Review

**State**: no findings

Summary: the residual wording now says ordinary orphan-branch commits suffice, in all five places; an unknown partial-clone state blocks lazy fetch and still sets nothing aside; updated manifest hashes match the files on disk

### Best-Practice Review

**State**: no findings

Summary: the config-failure fallback is a block if with a comment saying why, and the reworded residual docs and comments now agree with each other and with the code; nothing departs from the Perl or Claude Code sources

### Improvements Review

**State**: findings

Summary: the fix reuses the existing partial-clone gate argument; the only extra copying is that how a local orphan release commit gets made is spelled out in the upstream module header, the security-review doc and INSTALL.md, so one wording fix needed four edits

Report: `implementation-guide/309-feature-review-vendored-cwf-trees-by-manifest-match/changeset-reviews/implementation-exec/11bf7b943e53-1794859181/improvements.md`

### Robustness Review

**State**: no findings

Summary: the corrected release-in-history remedy is now accurate; a failed partial-clone config check now reads the install record without network fetches, and either outcome sets nothing aside

### Misalignment Review

**State**: no findings

Summary: fix round 2 rewords the orphan-commit residual and the shared-history remedy the same way in the skill doc, module comments and install guide with no stale wording left; the partial-clone fallback reuses the existing cause-holding idiom and git wrapper; both hash entries refreshed

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Committed as 1e251968. Three review rounds; 14 findings applied, 1 dropped at the round limit with its reason recorded. Suite 178 files, 3,692 tests.

## Lessons Learned
A test that cannot see the failure it guards is no test: the first partial-clone test could not detect a fetch, so it passed with the guard ineffective. The rewrite counts missing objects before and after.
