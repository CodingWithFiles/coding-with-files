# Review vendored CwF trees by manifest match - Implementation Plan
**Task**: 309 (feature)

## Task Reference
- **Tracker ID**: internal-309
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/309-review-vendored-cwf-trees-by-manifest-match
- **Template Version**: 2.2
- **Review Anchor**: dee4e7049e4a5df45471f9589b7cd1f11a56e14d
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Implement Review vendored CwF trees by manifest match following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Upstream.pm` (new)
  - Fixed sets (c- D4): `source_pairs`, `cwf_owned`, `source_of`, `never_set_aside`.
  - `parse_install_record` and `ref_ok` (D5).
  - `classify` (D2, D3), with c- D3's call order.
  - Every git call goes through `CWF::Common::pinned_git($root, '-c', 'core.hooksPath=/dev/null', …)`. On a partial clone the gate's reads run under `local $ENV{GIT_NO_LAZY_FETCH} = 1`; that variable is not in `CWF::IO`'s scrub list (IO.pm:504–508), so it reaches the child.
  - **Silent before the gate.** A git failure in call-order steps 1–2 (`diff-tree`, the partial-clone `config` check) is held. It is reported as `git-failed-<step>` only once the gate has passed; if the gate fails, or cannot be evaluated, the result is `none` with no note. A source repository or first install therefore stays byte-identical even on a git error (FR3).
  - **Charset.** The charset rule is not enforced here, because the module cannot see the helper's file-scoped `$SAFE_RULE` (line 198). See `upstream_rules` below.
- `.cwf/scripts/command-helpers/security-review-changeset`
  - **`write_tree()`.** A new sub: `capture_git('write-tree')`, `chomp`, then the `$REV_RE` check with exit 1, exactly as lines 803–808 do today. Those lines are replaced by a call to it, and `T_full` is written with it after the untracked `add` loop (682–684).
  - **Calling `classify`.** Call `CWF::Upstream::classify(git_root => $wt_top, anchor => $anchor, end => $T_full, task_plan => "$rel_task_dir/a-task-plan.md")`.
    - `$wt_top` is the worktree top the helper has already `chdir`ed to (line 391), not `$top`, which names the main tree in a linked worktree (386–387, 446–451). `$wt` is scoped to the block at 388–395, so its value is hoisted into a file-scope `$wt_top`.
    - When `$rel_task_dir` is undef, `classify` is not called (`none`), as `derived_stub_rules` already guards.
  - **Rules.** `upstream_rules` maps `paths` to `derived-upstream` rules of `derived_stub_rules`' shape and appends them to `@rules` (693–696), before the floor loop. It re-checks each path against the helper's own `$SAFE_RULE`, following the precedent at 284–287. A path that fails is dropped from the set-aside and stays in review, so no set-aside path is ever disclosed under a mangled name. The rule lives once, in the file that owns `$SAFE_RULE`.
  - **Notes.** The legend at line 2275 reads `note <token> [<path>]`. Every new note is a token plus at most one word, which is that grammar. But the word is a ref, a sha, a cause or a literal, not a path, and this is a recorded departure: each token's own entry in `security-review.md` § The changeset context block defines what its word is. The legend prints on every run, so it stays unchanged (FR3). On `ok` there are three notes, which is NFR2's bound:
    - `note upstream-ref <ref>`, omitted when `ref_ok` fails;
    - `note upstream-release <sha>`;
    - `note upstream-residual forged-local-commit-undetected`.

    On `unavailable` there is one: `note upstream-unavailable <cause>`. They are appended to the same `notes => [ @$verdict_notes, … ]` list at line 987, so there is no second note channel.
  - **Reset batching.** Reset the active specs in `argv_batches` batches (line 801), since the spec count now grows with the laydown, and update the comment at 787–791 to match.
- `.cwf/lib/CWF/TaskState.pm`: split `baseline_get` (line 916) into `baseline_from_lines(\@lines)`, which returns `($sha, $why)`, and a path wrapper that behaves as before.
- `scripts/install.bash`
  - `install_copy`: add `git fetch --no-tags "$clone_dir" HEAD >/dev/null || log "…"` after the symlink guard.
  - `post_install`, after the version write (393–402), with both steps guarded by `[[ $resolved_sha =~ ^[0-9a-f]{40}$ ]]` and `git cat-file -t`, and every git call hook-free with `|| log`:
    - Copy `release` to `previous` only when `git rev-parse -q --verify refs/cwf/install/release^{commit}` succeeds **and** names a commit other than `$resolved_sha`. A same-release re-run or a `CWF_FORCE=1` reinstall keeps `previous`. A first install or a pre-309 upgrade, which has no `release`, copies nothing and logs nothing.
    - Then write `release`.

### Supporting Changes
- `.cwf/security/script-hashes.json`:
  - Register `.cwf/lib/CWF/Upstream.pm`, with no `permissions` key, like the other lib modules.
  - Refresh the sha256 of `security-review-changeset`, `TaskState.pm`, `security-review.md` and `glossary.md`. Each refresh goes **in the same commit as its edit**, per `.cwf/docs/conventions/hash-updates.md`, and is verified first with `git log <last-hash-set>..HEAD -- <path>`.
- `.cwf/docs/skills/security-review.md`:
  - § Exclusions (from line 233): add a `derived-upstream` bullet covering the stated exception, the residual, the never-set-aside list and the charset rule. The bullet links to the note entries below.
  - § The changeset context block (note list, lines 374–386): add the four `note upstream-*` tokens beside `keepalive-failed`, `wf-undecodable` and `agent-closed`. The `upstream-unavailable` entry lists each cause with its remedy.
  - Amend the cap section's no-classification sentence (line 540).
  - Update the context-block example (341–355).
- `.cwf/docs/glossary.md` § cwfref (513–529): `refs/cwf/install/{release,previous}`, outside the per-task sweep.
- `INSTALL.md`, update section: what an upgrade task's review sets aside, the residual, and the remedy when it falls back to a full review (FR11).
- `BACKLOG.md`: retire "An upgrade's vendored laydown always breaches the changeset review cap, and path exclusion leaves added files unreviewed" with `backlog-manager retire --task=309` (FR12).
- Tests:
  - `t/upstream-classify.t` (new): the classifier from fixture repositories.
  - `t/upstream-pins.t` (new): the pins below.
  - `t/security-review-changeset.t`: integration cases.
  - `t/install-bash-read-tree.t`: replace `%MAP` (line 122) with `source_pairs()`; add the ref cases.
  - `t/validate-security-coverage.t`: the execute-bit pin, as a subtest.

## Implementation Steps
### Step 1: Setup
- [ ] Re-read `derived_stub_rules`, `rule_matches`, the exclusion block (686–815), `probe_measure`, and the fixture helpers in `t/security-review-changeset.t`. New tests reuse those helpers.

### Step 2: Core Implementation (each sub-step test-first, green before the next)
1. **TaskState split.** Test that `baseline_from_lines` agrees with `baseline_get` on the existing fixtures and on a cut-short section. Then split.
2. **`CWF::Upstream`: fixed sets and parsers.** Write `t/upstream-pins.t`:
   - `source_pairs()` equals `CWF_PAIRS`, parsed from `scripts/install.bash` lines 35–36;
   - each destination appears in `cwf-manage`'s clean-tree pathspec (cwf-manage:207), read as text;
   - direct fixture tests of `parse_install_record`: comments, blank lines, a missing `cwf_sha`, upper-case or short hex, duplicate keys;
   - direct fixture tests of `ref_ok`: `v2.0.308`, `main`, `latest` (refused), a leading `-`, `..`, out-of-charset input.

   This replaces c- D5's cross-parser pins. D5 already holds that every drift between the readers fails safe, so a test that extracts `cwf-manage` or validator internals buys no coverage that is worth a new test mechanism. Then write the module.
3. **`classify`.** Write `t/upstream-classify.t` against small fixture repositories in a temp dir: a release commit, an install laid down from it at the mapped paths, and a Baseline. Then implement `classify` in c- D3's order:
   1. `diff-tree` short-circuit;
   2. partial-clone check;
   3. gate;
   4. causes;
   5. release `ls-tree`s;
   6. the per-path rule. The charset rule is not here; it lives in the helper's `upstream_rules`.

   Partial-clone cases:
   - (a) `extensions.partialClone` set, no install record at the Baseline, CwF-owned paths touched → `none`, no note;
   - (b) the same with an install record → `unavailable`, cause `partial-clone`, `paths` empty;
   - (c) a real filtered clone (`clone --filter=blob:none` from a `file://` source with `uploadpack.allowFilter`) whose Baseline blob is missing → `none`, silent, and no fetch. If that clone cannot be built reliably in the test environment, record (c) as a known gap in g- rather than drop it silently.
4. **Helper hook.** Add these integration cases to `t/security-review-changeset.t` (e- lists them):
   - a source fixture (no install record at the Baseline) touching `.cwf/` gives no `derived-upstream` rule and no `upstream-*` note;
   - the same with a git failure forced before the gate;
   - a linked-worktree install;
   - an undef task dir;
   - an out-of-charset upstream path stays in the diff with no `# excluded` line. Then wire in `classify`, `write_tree()`, the reset batching and the notes.
5. **Installer.** In `t/install-bash-read-tree.t`, swap `%MAP` for `source_pairs()` and add:
   - the first install writes `release` and no `previous`, with no log;
   - an update to a new release moves the old one to `previous`;
   - a same-release re-run keeps `previous`;
   - a rejecting `reference-transaction` hook still gives a complete install.

   Then change `install.bash`.

### Step 3: Testing
- [ ] Run `prove -rQ t/` and get it green after each sub-step; run it in the background at the end.
- [ ] Add the execute-bit pin to `t/validate-security-coverage.t`: for every `script-hashes.json` entry with `permissions`, the owner-execute bit equals the git index mode's execute bit.

### Step 4: Documentation
- [ ] Update `security-review.md`, `glossary.md` and `INSTALL.md` as listed above. Refresh each hashed doc's sha256 in the same commit as its edit.

### Step 5: Validation
- [ ] `cwf-manage validate` is clean.
- [ ] FR3 AC1 is a one-off measurement in g-, not a committed golden file:
  - extract the pre-task helper and its `.cwf/lib` at the Baseline (`git archive dee4e704 .cwf` into a temp dir);
  - run it and the new helper, through `run_helper_binary` (t/security-review-changeset.t:142), on the **same** fixture repository, so commit ids match. Use two fixtures:
    - the Step 2.4 source fixture that touches `.cwf/` with no install record;
    - its forced pre-gate git-failure variant.

    Both change CwF-owned paths, so the comparison exercises the gate and not only the `diff-tree` short-circuit.
  - both runs write the same scratch `.out` (line 906), so copy the first one aside before the second run, then diff the copy against the second.

  There is no live run in this repository.
- [ ] Retire the backlog entry (FR12).

## Code Changes
### Before
```perl
my @rules = (
    declared_rules('review', 'declared-review'),
    derived_stub_rules($rel_task_dir, $task_info->{type}, $opt{phase_stem}, \@untracked),
);
```

### After
```perl
my $full = write_tree();                     # exits 1 unless it names a tree
my $up = defined $rel_task_dir
    ? CWF::Upstream::classify(git_root => $wt_top, anchor => $anchor, end => $full,
                              task_plan => "$rel_task_dir/a-task-plan.md")
    : { state => 'none', paths => [] };
my @rules = (
    declared_rules('review', 'declared-review'),
    derived_stub_rules($rel_task_dir, $task_info->{type}, $opt{phase_stem}, \@untracked),
    upstream_rules($up),                     # [] unless $up->{state} eq 'ok'
);
# upstream_notes($up) joins notes => [ @$verdict_notes, ... ] at line 987
```
`upstream_rules` drops any path failing `$SAFE_RULE`, then builds `{ class => 'derived-upstream', rule => $_, spec => ":(top,literal,exclude)$_", count => 1, resolved => 1 }`. That is the same hash `derived_stub_rules` returns, so the floor, specs, reset, cap, probe and disclosure need no change.

## Test Coverage
**See e-testing-plan.md for complete test plan**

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

## Review: implementation

Run key: `535d01e688a4-1794829518`

### Security Review

**State**: no findings

Summary: upstream set-aside paths are now re-checked against the helper's own path charset and dropped back into review on failure, with a named test; installer ref writes are sha-validated and hook-free; no new attack surface without a decision

### Best-Practice Review

**State**: no findings

Summary: round-3 edits move the file-name charset check into the one helper that owns the pattern and keep test-first steps with failing-input cases; no conflict with the Perl or Claude Code best-practice sources

### Improvements Review

**State**: no findings

Summary: the golden output file is replaced by a permanent no-upstream-output test plus a one-time old-versus-new diff; the plan reuses the existing rule shape, note list and test helpers, and has no step that could be cut

### Robustness Review

**State**: findings

Summary: partial-clone behaviour added in design (silent source repos, missing Baseline blob, partial-clone note) has no test step, and the old-versus-new byte-identical check names no fixture that changes CwF-owned paths and overwrites its first output

Report: `implementation-guide/309-feature-review-vendored-cwf-trees-by-manifest-match/plan-reviews/implementation/535d01e688a4-1794829518/robustness.md`

### Misalignment Review

**State**: findings

Summary: the plan says the note legend's optional field is a generic argument when the helper prints it as a path, and one test-first step still puts the odd-filename rule in the new module after the plan moved it to the helper alone

Report: `implementation-guide/309-feature-review-vendored-cwf-trees-by-manifest-match/plan-reviews/implementation/535d01e688a4-1794829518/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Followed in f-, plus the two security additions above. The keepalive ref is written softly by `install.bash` for both methods.

## Lessons Learned
The plan's partial-clone step relied on `GIT_NO_LAZY_FETCH`, which this host's git (2.43) does not honour; check tool versions in the plan, not in exec.
