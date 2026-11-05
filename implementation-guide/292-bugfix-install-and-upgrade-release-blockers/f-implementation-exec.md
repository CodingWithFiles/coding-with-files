# Install and upgrade release blockers - Implementation Execution
**Task**: 292 (bugfix)

## Task Reference
- **Tracker ID**: internal-292
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/292-install-and-upgrade-release-blockers
- **Template Version**: 2.2
- **Review Anchor**: 8581837117bc38c8972e0d7862e7e8f3d301ca48
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Owner Decisions Taken Before Exec
- **OD3**: insert the CLAUDE.md block when the source is sha-verified, log one line,
  `CWF_UPGRADE_RESOLVE=keep` opts out (an installed entry is required for the notice
  and the opt-out; a first apply inserts silently).
- **OD6**: the task tree is fixed at `implementation-guide`. Task creation refuses any
  other `base-path`. **Do not** add the planned "honour base-path end-to-end" residue
  BACKLOG entry — it is dropped. Whether to retire the key entirely (its three remaining
  readers) was raised with the owner after the plans and is **not decided**; this phase
  implements the reviewed plan (refuse) and leaves the readers unchanged.

## Step Results

### Step 1: D4 predicate in Perl
- **Actual**: `CWF::ArtefactHelpers::claude_targets_unwritable` and
  `claude_targets_message`. Writability under `use filetest 'access'`; symlink first,
  then kind, then writable; absent targets test the nearest existing ancestor.
  `t/artefacthelpers.t`: 11 new assertions (writable, no `.claude`, dir-for-settings,
  both symlinks, `0400`, absent under `0500`, message cause/remedy/no-bypass).
- **Deviations**: the non-regular case uses a directory, not a fifo (one kind case
  suffices for the `-f` test).

### Step 2: D4 callers
- **Actual**: settings-merge refuses at start (exit 1); `cmd_update` refuses after
  `validate_settings_parseable`, before the lock-protected side effects and
  `$update_in_progress`; `install.bash check_prerequisites` bash twin after the git-root
  and existing-install checks. Tests: TC-U5e (settings-merge), TC-12
  (`t/cwf-manage-update-end-to-end.t`), TC-13 (`t/install-bash-read-tree.t`).
- **Deviations**: settings-merge `--dry-run` is exempt (writes nothing, keeps diagnosis
  possible). TC-U5b/U5c now match the preflight's message, which fires first. TC-12
  lives in the end-to-end file (the planned `t/cwf-manage-update.t` has no update
  harness).

### Step 3: D1 + D2
- **Actual**: `post_install` runs `cwf-manage fix-security` before the version write
  (fatal, names `CWF_FORCE=1`); read-tree `git add -f -- .cwf/version` in both
  `install.bash` and `cmd_update` (`capture_git` with `chdir`). Comment at the `chmod
  u+rx`. Tests TC-1/2/3/4/5 in `t/install-bash-read-tree.t`; TC-1 also end-to-end.
- **Deviations**: two `t/install-bash-reinstall.t` fixtures stubbed hashed files without
  updating the manifest; the new clamp correctly refused them, so a `reseal` helper now
  records the stub in the fixture's own manifest. The `.cwf/version` assertions accept
  "unchanged" because two installs in one second write identical bytes (flake seen in
  the full run); the bug's signature (`D ` + `??`) is still excluded.

### Step 4: D3
- **Actual**: marker-shape check (0/0 or 1/1 start-before-end, else abort with counts);
  one no-block decision after legacy detection per the outcome table; `:741` narrowed
  to the empty-block case. Tests: one subtest per table row, no `CLAUDE.md`, four bad
  shapes, divergent block.
- **Deviations**: none.

### Step 5: D6
- **Actual**: `context-manager.d/version` reads the pool template, exit 1 if unreadable;
  required-field lint ungated; JSON drops `cig_software_version`. `validate-migration.sh`
  and its hash entry deleted; `migrate-v1-to-v2.sh` reworded;
  `cwf-markdown-reader.md` row rewritten. New `t/context-manager-version.t` (13).
- **Deviations**: none.

### Step 6: D5
- **Actual**: `construct_destination` refuses (exit 2, "task not created") a non-object
  parent, legacy snake_case non-default, non-scalar, unsafe (via `base_path_checked`)
  and any other non-default value; key-only messages for unvalidated values. New
  `t/template-copier-base-path.t` (9 subtests).
- **Deviations**: an empty value (either spelling) falls back to the default rather
  than refusing, matching the plan's "non-empty" condition.

### Step 7: Docs, BACKLOG, hashes, suite
- **Actual**: `sandboxing.md` § Limitations bullet; `INSTALL.md` (install note with link,
  update note on staging); `CWF-PROJECT-SPEC.md`; `Versioning.pm` comment. BACKLOG:
  297 R5 restage and sandbox-off items marked delivered (runbook residue stays); 511,
  1689, 1888, 3664, 11168 retired to CHANGELOG under Task 292 via `backlog-manager
  retire`. Ten hash entries refreshed (each verified as this phase's edit by
  `cwf-manage validate` before refresh); validate OK. `prove -r t/`: 149 files, 3030
  tests; one flake (above) fixed and re-run green.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (manual M-1–M-5 run at g-)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval (the residue entry is dropped by owner decision OD6)
- [x] If work deferred: Follow-up task created and linked (n/a)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Pass 2 Results

Owner instruction after the post-exec review: apply findings 1–7. Pass 1 reports
stay under `changeset-reviews/implementation-exec/8581837117bc-1791044920/`.

### 1: integrity gate before anything is registered (security)
- **Actual**: `post_install` runs `fix-security` straight after the skill, rule and
  agent links and before the settings merge and agent-scope arming. On failure it
  removes the `cwf-*` links and says the tree fails its own manifest, naming the
  source and ref. TC-5 asserts no `settings.json` and no `cwf-*` links remain.
- **Deviations**: not at the very start of `post_install`: the manifest records the
  `.claude/` links, so a clamp before them reports every link missing (seen: 10
  unfixable). Two `t/install-bash-reinstall.t` fixtures that stub a hashed file
  without resealing now fail at the gate (correctly) and call `reseal`.

### 2: one remedy per refusal cause (robustness)
- **Actual**: `claude_targets_message` and its bash twin print one remedy per cause
  present, in a fixed order: symlink (replace it), wrong kind (move it aside),
  read-only (sandbox: re-run outside Claude Code; otherwise make it writable). The
  header no longer asserts the sandbox as the cause.

### 3: a failed `git add .cwf/version` after a complete update (robustness)
- **Actual**: clears `$update_in_progress` before `die_msg`, so the message names
  the one command left (`git add -f -- .cwf/version`), not the partial-state banner.
- **Deviations**: no automated test. Inducing the failure needs `git add` to fail
  in `cmd_update` but not in `install.bash`, which runs the same command first.

### 4: bash twin tested on every branch (best-practice)
- **Actual**: new subtest in `t/install-bash-read-tree.t` runs the symlink, kind and
  absent-under-read-only cases through `install.bash` and requires the Perl
  predicate's exact message, so rules and text cannot drift apart unnoticed.

### 5: `sandboxing.md` names `.claude/agents` (best-practice)
- **Actual**: done, plus the two code comments that named only two paths.

### 6: shared test helpers (improvements, misalignment, security)
- **Actual**: `t/context-manager-version.t` and `t/template-copier-base-path.t` use
  `CWFTest::Fixtures` (`write_file`, `read_file`, `run_cmd`, `repo_root`,
  `install_cwf`): no shell, and a signalled child reads as -1, not 0.
  `reseal` uses `compute_file_sha256`; `t/artefacthelpers.t` checks `close`.

### 7: simplifications (improvements, misalignment)
- **Actual**: the copier's refusal is one loop over both spellings, refusing by key
  name only; `base_path_checked` and its import are gone from the copier (an
  unsafe value now gets the same "not supported" refusal) and the `Versioning.pm`
  comment says so. `find_entry` is called once in `apply_embedded_block`.
  `use filetest 'access'` is once per sub. `read_settings` is commented as the
  `--dry-run` guard, and TC-U5b now also exercises it under `--dry-run`.

### Hashes and suite
Seven hash entries refreshed; `cwf-manage validate` listed exactly this pass's
seven edits before the refresh, and OK after. `prove -r t/`: 149 files, 3034 tests;
the one failure (the two unsealed fixtures above) fixed and its file re-run green.

## Pass 3 Results

The owner approved this pass after Pass 2: up-front checks, and an update that finishes
when re-run. `d-implementation-plan.md` Steps 8–12 cover it, revised after their plan
review.

### Step 8: installed baseline from HEAD
- `cwf-apply-artefacts` gains `committed_manifest`, which `load_manifests` uses outside
  `--bootstrap-init`:
  - no work tree, no HEAD, or the manifest untracked ⇒ the on-disk file, as before;
  - present at HEAD ⇒ that copy;
  - a failed read or bad JSON ⇒ exit 1 naming HEAD's copy, never the on-disk fallback.
- TC-16a–d pass. 16a is the `baseline-exp.pl` case, which failed before this step (exit 1
  with the new manifest) and now replaces the block silently.

### Step 9: dry run writes nothing; marker message
- Guarded under `--dry-run`:
  - `make_path` in `apply_tree_replace`;
  - `make_path` and both `unlink`s in `apply_regenerate_symlinks`.
  TC-17 snapshots every path, mode and link target over two fixtures and finds no change.
- The marker refusal now names:
  - each marker and the line numbers it occurs on, or `absent`;
  - the allowed shapes;
  - the fix ("a marker quoted as an example counts");
  - that `CLAUDE.md` was not changed.
  The old first line is kept, so TC-8's assertion still holds. TC-18 checks the lines
  for all four bad shapes.

### Step 10: preflight
- `run_apply_artefacts` now takes the helper's root, extra arguments and the accepted
  exit codes, and returns how the run ended. The status is decoded with `POSIX`, so a
  signal or a failed spawn never passes.
- The laydown call keeps its message.
- The preflight runs the clone's helper with `--dry-run`, accepting `{0, 2}`:
  - with a TTY and `CWF_UPGRADE_RESOLVE` unset, it runs under `keep`, after a log line;
  - on failure, the message differs for a fresh run and a resumed one.
- TC-19 (two start markers ⇒ refused, tree unchanged, no marker, no banner) passes.
- TC-20 (a signal-killed helper and an exit-3 helper both refuse) passes.

### Step 11: resume marker
- **The marker.** `<main tree's git dir>/cwf-update-in-progress` holds one line,
  `resume_head=<sha>`. It is written with `atomic_write_text` (mode 0600) just before the
  flag is set, and only on a fresh run. It is removed right after `.cwf/version` is
  written.
- **Order at start.** `cmd_update` takes the lock before anything else, then reads the
  marker, then the version.
- **`resuming_update` states:**
  - refuses a symlink, an unreadable file or a malformed line;
  - discards a marker for another HEAD (warning), or one whose four directories are
    clean;
  - otherwise resumes.
- **On a resume:**
  - `%v` comes from `HEAD:./.cwf/version` through the new `parse_version_text`, which
    `read_version_file` also uses;
  - if that file is not committed, the update refuses;
  - the manifest pin is checked against HEAD's manifest (`validate_install_manifest_sha`
    takes the blob);
  - `check_clean_tree` is skipped. Its body moved to `dirty_records`, which both use.
- **Banner.** It says the update stopped part-way and to re-run the same command, and
  points at INSTALL.md.
- **Tests.**
  - TC-21 (fails before the version write, so `.cwf/version` is absent) passes.
  - TC-22 (fails after it, so the source is `file://` of the temporary clone) passes.
  - Both re-runs log the resume, clone the real source, record it with the pin, remove
    the marker and validate.
  - TC-23 covers the stale, clean, truncated, symlink, forged-source, pin-mismatch and
    not-committed states.
  - TC-24 changes the preamble in v0.0.2. `update` with `CWF_UPGRADE_RESOLVE` unset
    succeeds and replaces the block; it failed before Step 8.
  - The Task 156 subtests and TC-12 now assert the new banner.
- **Two defects found by these tests:**
  - **`local $/`.** It leaked from the marker read into `head_sha`, whose `chomp` then
    kept the newline, so every resume read as stale. The slurp is now scoped with
    `do { local $/; … }`, and `read_version_file` likewise.
  - **Marker path.** `--git-path` resolves a symlink at the marker's path, which hid it
    from the symlink check. The path is now `--git-common-dir` plus the name.

### Step 12: docs, BACKLOG, hashes, suite
- **INSTALL.md** § "Recovering an install stuck on an old `cwf-manage`" opens with:
  - the re-run rule;
  - the two cases that cannot re-run that way;
  - the restore commands (`git checkout HEAD --` and `git clean -fd --` on the four
    directories);
  - the existing reinstall fallback.
- **BACKLOG.** The "`cwf_source` pointing at a deleted clone" entry is removed rather
  than narrowed: a re-run now takes the source from HEAD, and nothing else reads the
  stale value. This is a deviation from d-, which said "narrowed".
- **Fixtures.** `t/lib/CWFTest/Fixtures.pm` gains `reseal`, now searching every manifest
  section: the Pass 2 copy only searched `scripts`, and TC-24's entries are under `data`.
  `t/install-bash-reinstall.t` imports it.
- **Hashes.** Both script hashes are refreshed. `cwf-manage validate` is OK. `prove -r
  t/`: 149 files, 3045 tests, PASS.

## Pass 4 Results

Source: g- Pass 2 security finding 1 (blocking). After an integrity failure during
`cwf-manage update`, the Pass 3 banner said to re-run the update, i.e. run the laid-down
`cwf-manage` from the tree that had just failed its manifest. That contradicted
install.bash's do-not-use warning.

- **install.bash.** The `fix-security` gate exits 4 rather than 1. The message is
  unchanged. After the review round, it does this only when `fix-security` exits 3
  (a changed or missing file); see Review Disposition.
- **`cmd_update`.** A `$refuse_tampered` closure removes the resume marker, clears
  `$update_in_progress` (so there is no re-run banner), and dies. The message:
  - names the release (`$source at $ref`, the real upstream source, not the temporary
    clone), which also answers robustness 6 for this path;
  - says not to run CwF from the tree and not to re-run;
  - gives the restore commands for the four directories and the removed `cwf-*` links.

  It runs on install.bash's exit 4, and from `apply_exact_perms_or_die` when an entry
  fails on `sha256` or `existence`. A chmod-only failure keeps `die_msg`, and so the
  re-run banner. The function keeps its name, so the `exact` call-site test is unchanged.
- **TC-25** (`t/cwf-manage-update-end-to-end.t`) runs against a release whose recorded
  `cwf-markdown-reader` is altered without a reseal. It asserts:
  - the update refuses;
  - the integrity message and "do not re-run this update" appear;
  - there is no "re-run the same" banner;
  - there is no resume marker.

  The `apply_exact_perms_or_die` route is not tested: install.bash's gate catches the same
  tree first.
- **Hashes.** `cwf-manage` is resealed. `validate` is OK. `prove -r t/`: 149 files, 3046
  tests, PASS.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/changeset-reviews/implementation-exec/8581837117bc-1791109057/security.md`

Summary: one low pattern risk: a settings-merge comment called the read-time symlink and kind checks redundant outside dry-run, when the preflight is only a check before the write. The resume, the marker, the pinned HEAD reads and the tamper refusal are otherwise sound.

Changeset-context: present; run-attribution: ok.

### Best-Practice Review

**State**: findings

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/changeset-reviews/implementation-exec/8581837117bc-1791109057/best-practice.md`

Summary: the tamper refusal removed the resume marker without checking the result; one fixed-string test used a regex where `eq` fits.

### Improvements Review

**State**: findings

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/changeset-reviews/implementation-exec/8581837117bc-1791109057/improvements.md`

Summary: three small optional cuts: a third whole-tree snapshot walker in `t/`; the Task 156 subtest still commits and tags by hand beside `release`; another literal copy of the four CwF directory names.

### Robustness Review

**State**: findings

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/changeset-reviews/implementation-exec/8581837117bc-1791109057/robustness.md`

Summary: install.bash's exit 4 made a chmod failure read as a tampered release; the tamper restore steps omitted CLAUDE.md, .gitignore and settings.json; the preflight accepted exit 2, which the real run refuses.

### Misalignment Review

**State**: findings

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/changeset-reviews/implementation-exec/8581837117bc-1791109057/misalignment.md`

Summary: the new integrity branch shifted install.bash's status, against the decode-not-shift rule; the project spec overstated the copier's legacy-spelling refusal; new task-doc text cites with `§ "Heading"`.

The alignment set again reported one defective entry (`central-template-pool`, truncated `applies-when`), checked by hand.

## Review Disposition

The Pass 4 round applied the following. `cwf-manage` and `cwf-claude-settings-merge` were resealed afterwards, `validate` is OK, and `prove -r t/` gives 149 files, 3046 tests, PASS.

- **Robustness 1.** `fix-security` now exits 3 when an entry fails on `sha256` or `existence`, and 1 otherwise. install.bash exits 4 only on that 3. Any other failure:
  - gets its own `die` ("without finding a changed file");
  - under update, keeps the re-run banner.

  `t/cwf-manage-fix-security.t` asserts 3 in the four tamper and missing-file cases. The chmod-only install.bash branch is untested, because it needs a filesystem that refuses chmod. Exit 4 is not otherwise reserved under `set -e`; no unguarded command there returns it today.
- **Robustness 2.** The tamper message also says to revert the update's changes to `CLAUDE.md`, `.gitignore` and `.claude/settings.json`.
- **Robustness 3.** The preflight accepts only 0, as the real run does.
- **Misalignment 1.** A new `child_status` decodes `system()`'s status for three callers:
  - `run_apply_artefacts`;
  - the install.bash call;
  - `run_settings_merge`, which closes the held improvements 3 from Pass 3.
- **Misalignment 2.** `CWF-PROJECT-SPEC.md` now says "under either spelling".
- **Best-practice 1.** The marker unlink is checked. A failure other than `ENOENT` is named in the refusal.
- **Best-practice 2.** `eq` replaces the regex.
- **Security 1.** The settings-merge comment now says the read-time checks guard every path.

**Held for the owner** (advisory):
- **Improvements 1–3.** The snapshot walker could move into `Fixtures`; that touches two other test files. The Task 156 subtest could use `release`. The four-directory list stays as literals.
- **Misalignment 3.** The `§ "Heading"` citations are in task history docs only.
- **Earlier rounds.** These stay held:
  - best-practice 2 (the failed `git add` branch);
  - the end-to-end test's local helpers;
  - the `.claude` list copies, `tasks_named`, `upgrade_recommended`, the copier test's hand copy, and `mkdir -p`.
- **Robustness 6** is now addressed for update: the tamper refusal names the real source.
- **The advisory note.** A pre-292 target's preflight `--dry-run` can still create `.claude/rules` or remove broken links. That is harmless.
## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All seven plan steps implemented; `cwf-manage validate` OK; `prove -r t/` green (149
files). Five exec reviewers all returned `findings` (advisory; held for owner review).

Pass 2: owner-selected findings 1–7 applied, plus the reinstall-message overclaim the
pass-2 round found; `cwf-manage validate` OK; `prove -r t/` green. Remaining pass-2
findings are advisory and held for the owner.

Pass 3 implemented d- Steps 8–12:
- the installed baseline is read from HEAD;
- a dry run writes nothing;
- a preflight runs before laydown;
- an update that stops part-way resumes on re-run;
- INSTALL.md gives the recovery steps.
The review round's agreed fixes are applied (see Review Disposition). `cwf-manage
validate` is OK; `prove -r t/` gives 149 files, 3045 tests, PASS.

Pass 4 fixed g- Pass 2's blocking security finding. An integrity failure during update
now ends with its own refusal, not the re-run banner, and fix-security tells a changed
file from a chmod failure (exit 3 against 1). The review round's agreed fixes are applied.
`validate` is OK; `prove -r t/` gives 149 files, 3046 tests, PASS.

## Lessons Learned
Review rounds caught a blocking security defect (re-run offered after a tamper
signal) that the tests encoded as correct. Fail-first exports of an older tree
need a control export of the fixed tree to separate archive-mode noise.
