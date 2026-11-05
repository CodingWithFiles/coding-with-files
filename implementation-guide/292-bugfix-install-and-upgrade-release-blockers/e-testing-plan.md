# Install and upgrade release blockers - Testing Plan
**Task**: 292 (bugfix)

## Task Reference
- **Tracker ID**: internal-292
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/292-install-and-upgrade-release-blockers
- **Template Version**: 2.2
- **Review Anchor**: 8581837117bc38c8972e0d7862e7e8f3d301ca48

## Goal
Prove AC1–AC9 of `b-requirements-plan.md` with automated tests written in f- (per
`d-implementation-plan.md` Steps 1–6), plus the checks that cannot be automated
unprivileged, run by hand at g- inside this sandboxed session.

**Pass 3** (`d-implementation-plan.md` Steps 8–11) adds TC-16 – TC-24. They cover:
- the installed baseline read from HEAD;
- a dry run that writes nothing;
- the preflight before laydown;
- the resume marker.
Their requirement is the owner decision recorded there: an update that stops part-way
is finished by re-running the same command.

## Test Strategy
### Test Levels
- **Unit** (Perl `Test::More`, temp dirs): `claude_targets_unwritable`, the
  `apply_embedded_block` outcome table, copier refusals, `context-manager version`.
- **Integration** (temp git repos, local `file://` upstream — the existing
  `t/install-bash-read-tree.t` harness): `install.bash` fresh install and force
  reinstall, both methods; `cwf-manage update` read-tree path.
- **System / manual** (g-, in this sandboxed session): the read-only bind mount over the
  real `.claude/settings.json` and `.claude/skills` against both predicate twins.
- **Regression**: `prove -r t/` green; `t/cwf-manage-update.t` `exact` call-site test
  unchanged.

### Test Coverage Targets
- Every row of the D3 outcome table, every D4 rule (symlink, kind, writable, absent →
  ancestor), every D5 refusal branch, every D6 version case: one test each.
- Each new failure message: asserted once for cause, remedy, and absence of forbidden
  advice.

## Test Cases
### Functional Test Cases
- **TC-1 (AC1, FR1): read-tree upgrade stages `.cwf/version`**
  - **Given**: a consumer repo with an earlier read-tree install committed, including
    `.cwf/version`
  - **When**: `CWF_FORCE=1` reinstall by read-tree; separately `cwf-manage update`
  - **Then**: `git status --porcelain -- .cwf/version` shows one staged entry, never
    `D ` together with `??`; staged content equals the worktree file.
- **TC-2 (AC1): gitignored `.cwf/version`**
  - **Given**: TC-1 setup plus `.cwf/version` in `.gitignore`
  - **When**: force reinstall by read-tree
  - **Then**: install exits 0; `.cwf/version` staged.
- **TC-3 (AC1): copy method unchanged**
  - **Given**: an earlier copy install committed
  - **When**: force reinstall by copy
  - **Then**: `.cwf/version` tracked and modified, not deleted.
- **TC-4 (AC2, FR2): fresh install validates clean**
  - **Given**: a fresh consumer repo, `umask 0077`; repeat with `umask 0022`
  - **When**: fresh install by read-tree; repeat by copy
  - **Then**: `cwf-manage validate` reports no permission violation; no recorded file's
    mode has a bit its pre-clamp mode lacked (nothing raised).
- **TC-5 (AC2): clamp failure is fatal and names the recovery**
  - **Given**: a source tree with one recorded file's content altered (sha mismatch)
  - **When**: fresh install
  - **Then**: non-zero exit; message names `fix-security` and `CWF_FORCE=1`;
    `.cwf/version` not written.
- **TC-6 (AC3, FR3): marker-less insert outcome table** — one subtest per row of
  `d-implementation-plan.md` Step 4's table (installed entry yes/no × sha yes/no ×
  `CWF_UPGRADE_RESOLVE` unset/new/abort/keep)
  - **Given**: a `CLAUDE.md` with user text and no CwF block; manifests built per row
  - **When**: `cwf-apply-artefacts` runs
  - **Then**: the row's outcome (insert / keep / prompt path), exit code and log line;
    user text outside markers byte-identical.
- **TC-7 (AC3): no `CLAUDE.md`**
  - **Given**: no container file, installed entry with sha
  - **When**: apply
  - **Then**: file created containing exactly the marked block.
- **TC-8 (AC3): bad marker shapes**
  - **Given**: lone start; lone end; two pairs; end before start
  - **When**: apply
  - **Then**: abort status; message gives the counts; container byte-identical.
- **TC-9 (AC3): divergent block still prompts**
  - **Given**: a marked block differing from baseline and new
  - **When**: apply with `=abort`
  - **Then**: abort, as today.
- **TC-10 (AC4, FR4): predicate unit cases**
  - **Given**: temp repos — all writable; no `.claude/`; `0400` settings; settings a
    fifo; settings a directory; `.claude/skills` a symlink; settings a symlink; `0500`
    `.claude` with absent `skills`
  - **When**: `claude_targets_unwritable`
  - **Then**: empty for the first two; the right `[path, reason]` for each other. Mode
    cases skipped as root.
- **TC-11 (AC4): settings-merge refuses**
  - **Given**: `0400` `.claude/settings.json`
  - **When**: `cwf-claude-settings-merge`
  - **Then**: non-zero; message names the sandbox and "outside Claude Code"; contains none
    of `disable`, `dangerouslyDisableSandbox`, `allow`; file byte-identical; no temp
    file left in `.claude/`.
- **TC-12 (AC4): `cwf-manage update` refuses before any change**
  - **Given**: an installed fixture with `0500` `.claude/skills`
  - **When**: `cwf-manage update`
  - **Then**: non-zero; refusal text; no "partial state" banner; `git status` and the
    `.cwf/` tree unchanged.
- **TC-13 (AC4): fresh install refuses, then re-run succeeds**
  - **Given**: a fresh consumer with `0400` `.claude/settings.json`
  - **When**: install; then restore `0600` and re-run the identical command
  - **Then**: first run non-zero with the refusal and the tree untouched (no `.cwf/`);
    second run completes, `.cwf/version` present, validate clean.
- **TC-14 (AC6, FR6): copier base-path cases**
  - **Given**: configs — key absent; `implementation-guide`; `docs-tree`; `../x`;
    `.claude/x`; array value; `directory-structure` a string; legacy snake_case `other`
  - **When**: create a top-level task (and a subtask under a default parent)
  - **Then**: first two create and `resolve_any` finds the task; every other case exits
    2, creates no directory, names the key; legacy and non-scalar output does not
    contain the value.
- **TC-15 (AC7, FR7): `context-manager version`**
  - **Given**: a v2.1 task file; a v2.0 file; a malformed header; a copied `.cwf/` tree
    whose pool template says 2.2 plus a 2.2 task; a copied tree with no pool template
  - **When**: `context-manager version <dir> <file>` (and `--format=json`)
  - **Then**: v2.1 ⇒ exit 0, no "Warning"/"Upgrade"; v2.0 ⇒ exit 3 advising 2.1;
    malformed ⇒ reported; 2.2 ⇒ exit 0 with no code change; no pool ⇒ exit 1 naming
    the path; JSON carries `expected_version`, no `cig_software_version`.

#### Pass 3
- **TC-16 (Step 8): installed baseline from HEAD** (`t/cwf-apply-artefacts.t`)
  - **Given**: a git repo with the old manifest committed at HEAD and the new manifest on
    disk; `CWF_UPGRADE_RESOLVE` unset; no TTY.
  - **When**: apply. Run it once for each of these cases:
    - (a) old block untouched;
    - (b) block hand-edited;
    - (c) a corrupt manifest committed at HEAD;
    - (d) the manifest untracked.
  - **Then**:
    - (a) exit 0, new block, no conflict text;
    - (b) exit 1, `no TTY`, container unchanged;
    - (c) exit 1 naming HEAD's manifest, container unchanged;
    - (d) the on-disk manifest is used: the experiment's exit 1 shape for the old block.
- **TC-17 (Step 9): dry run writes nothing**
  - **Given**: a fixture where every strategy has work to do:
    - a missing `.gitignore` line;
    - no `.cwf-rules/` or `.claude/rules/`;
    - a broken `cwf-*` link and a wrong-target `cwf-*` link;
    - a changed block, with `CWF_UPGRADE_RESOLVE=keep`.
  - **When**: `--dry-run`.
  - **Then**: exit 0. A recursive `lstat` + content listing of the root is identical before
    and after, including link targets.
- **TC-18 (Step 9): marker message**
  - **Given**: the four bad shapes of TC-8.
  - **When**: apply.
  - **Then**: the message carries both marker strings, the line number of each occurrence,
    the allowed shapes, "a marker quoted as an example counts" and "CLAUDE.md was not
    changed". TC-8's byte-identity still holds.
- **TC-19 (Step 10): preflight refuses before laydown** (e2e)
  - **Given**: an installed consumer whose committed `CLAUDE.md` has two start markers.
  - **When**: `update` with `CWF_UPGRADE_RESOLVE` unset.
  - **Then**:
    - exit 1, the line-numbered message and "nothing was changed";
    - `git status --porcelain` is empty and `.cwf/E2E-MARKER` is still the old version;
    - there is no resume marker and no "stopped part-way" banner.
- **TC-20 (Step 10): status decoding**
  - **Given**: a helper stub that exits 2, one that exits 3, and one that kills itself
    with `SIGTERM`.
  - **When**: `run_apply_artefacts` with accepted `{0, 2}`.
  - **Then**: exit 2 passes; exit 3 and the signal refuse, with the signal named.
- **TC-21 (Step 11): resume after a failure before the version write** (e2e)
  - **Given**: v0.0.2's `install.bash` is the real one with `exit 7` inserted before the
    version write; v0.0.3 is good.
  - **When**: `update v0.0.2`, then `update v0.0.3`.
  - **Then**:
    - The first run fails, the banner says re-run, the marker exists and `.cwf/version`
      is absent.
    - The second run logs the resume and exits 0.
    - The marker is gone. `.cwf/version` has the upstream `cwf_source` (not `file://` of
      a temp clone) and `cwf_install_manifest_sha`. `E2E-MARKER` is v0.0.3. `validate`
      passes.
- **TC-22 (Step 11): resume after a failure past the version write**
  - **Given**: the real installer runs, then `exit 7`, so the on-disk `.cwf/version` has a
    `file://` temp source.
  - **When**: re-run with the good ref.
  - **Then**: as TC-21; the recorded source is the upstream one.
- **TC-23 (Step 11): marker states**
  - **Given → Then**:
    - **Stale** (`resume_head` an older sha) ⇒ warning, marker removed, ordinary update.
    - **Clean tree** (fail as TC-21, then restore the four directories from HEAD) ⇒
      marker discarded, ordinary update succeeds.
    - **Malformed** (a truncated line; a symlink at the marker path) ⇒ exit 1 naming the
      file, `git status --porcelain` unchanged, no clone log line.
    - **Forged** (`resume_head` = HEAD, `.cwf/version` on disk edited to another source,
      tree dirty) ⇒ the clone log names HEAD's source. With HEAD's manifest not matching
      its pin ⇒ refused before the clone.
    - **Not committed** (`.cwf/version` gitignored and untracked, marker valid, tree
      dirty) ⇒ "cannot resume" refusal.
- **TC-24 (Steps 8 + 11): preamble change, end to end**
  - **Given**: upstream v0.0.2 changes the preamble template. Its manifest sha and both
    `script-hashes.json` entries are resealed. The consumer's block is untouched.
  - **When**: `update v0.0.2` with `CWF_UPGRADE_RESOLVE` unset.
  - **Then**: exit 0, the new block in `CLAUDE.md`, no conflict text.
- **Regression**: the Task 156 banner subtest asserts the re-run text and the INSTALL.md
  pointer.

### Non-Functional Test Cases
- **Security**: TC-11/12/13 assert no sandbox-bypass write and no disable advice;
  TC-4 asserts nothing raised; TC-6 asserts no unprompted write without a sha; TC-14
  asserts unvalidated values are not echoed.
- **Usability**: each refusal is asserted for cause and remedy (TC-5, 8, 11, 12, 13, 14).
- **Reliability**: TC-13 proves re-run from the state left; TC-12 proves no partial
  state on the update path.
- **Performance**: none beyond NFR1 (at most one extra permission sweep), inspected at g-.

### Manual checks at g- (cannot be automated unprivileged)
- **M-1 (AC4)**: in this sandboxed session, `claude_targets_unwritable` on the real repo
  reports `.claude/settings.json` and `.claude/skills` as not writable; the bash twin
  (a scratch copy of the `check_prerequisites` loop) agrees.
- **M-2 (AC4)**: `cwf-claude-settings-merge` run here refuses with the new message and
  leaves `.claude/settings.json` unchanged.
- **M-3 (AC7)**: `git grep -nE '"2\.[0-9]"' -- .cwf/scripts` — each hit adjudicated
  (expected: migration scripts only).
- **M-4 (AC5)**: read `sandboxing.md` § Limitations and `INSTALL.md` for the statement,
  the link, and no disable/allowlist advice.
- **M-5 (AC8)**: BACKLOG entries closed/narrowed; residue entry present.

## Test Environment
### Setup Requirements
- Temp dirs via `File::Temp` under the sandbox `$TMPDIR`; git repos created per test;
  upstream fixtures built from this checkout as the existing install tests do.
- No network; no writes to the live repo config.

### Automation
- `prove -r t/` (bare; `PERL5OPT` comes from settings env).

## Validation Criteria
- [ ] TC-1 – TC-15 pass
- [ ] TC-16 – TC-24 pass (Pass 3)
- [ ] M-6 (Pass 3): INSTALL.md recovery section states the re-run rule and the
      restore-then-re-run path; BACKLOG `cwf_source` entry narrowed
- [ ] M-1 – M-5 recorded in `g-testing-exec.md`
- [ ] `prove -r t/` green, including the unchanged `exact` call-site test
- [ ] `cwf-manage validate` OK

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All cases pass (g- Pass 2 at `8297af8e`). M-6 deviation: the BACKLOG `cwf_source` entry
was removed rather than narrowed.

## Lessons Learned
TC-20's accepted set {0,2} was narrowed to {0} in f- Pass 4; test plans that pin an
exit-code set should say why each code is accepted, so a narrowing is visible.
