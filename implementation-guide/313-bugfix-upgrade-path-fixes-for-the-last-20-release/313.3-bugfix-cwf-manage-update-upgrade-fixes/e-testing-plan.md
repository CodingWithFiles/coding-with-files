# cwf-manage update upgrade fixes - Testing Plan
**Task**: 313.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.3-cwf-manage-update-upgrade-fixes
- **Template Version**: 2.2
- **Review Anchor**: 30563b1a3668cfcbaae28b519c583df731117046

## Goal
Show that each acceptance criterion in b- (AC1–AC10) holds, by automated tests run with
`prove -rQ t/`, and that the design's safety claims (c- D2a, D3a, D3b) are tested, not
assumed.

## Test Strategy
### Test Levels
- **Unit**: `t/kept-paths.t` (`CWF::KeptPaths`), `t/cwf-laydown-prepare.t` (the helper
  run against fixture trees).
- **Integration**: `t/install-bash-read-tree.t` (install.bash by both methods against a
  fixture release), `t/cwf-manage-check-clean-tree.t` (the D2 filter).
- **System**: `t/cwf-manage-update-end-to-end.t` (a real upstream fixture, installed by
  install.bash, then `cwf-manage update`), reusing its `build_upstream` builder.
- **Acceptance**: each AC maps to named cases below; AC10 is the full suite plus
  `cwf-manage validate`.

### Test Coverage Targets
- **Every AC**: at least one case, by each install method where the AC says so.
- **Critical paths**: every refusal path (FR3 trusted and in-release, sha256, resume)
  and every exit code (0, 1, 5) of the helper.
- **Edge cases**: those named in d- (empty kept list, `.cwf` symlink, `*` component,
  glob characters, stop-and-resume, failing `update-index`, broken tree, failed
  preload).
- **Regression**: the existing suite stays green unchanged, apart from cases whose
  expected output this task changes (named in g-).

## Test Cases
### Functional Test Cases
- **TC-1 (AC1)**: clean-tree filter.
  - **Given**: an installed fixture with each runtime file present and untracked and a
    `.gitignore` without their lines.
  - **When**: `cwf-manage update` runs.
  - **Then**: it proceeds. Separately, it refuses, naming the path, for: another
    untracked file, a modified, deleted or staged change under the four directories, a
    modified tracked runtime file, a runtime path that is a symlink or a directory,
    `.cwf/tool-check/a/b/settings.local.json`, and `.cwf/task-stack.old`.
- **TC-2 (AC2)**: kept files survive.
  - **Given**: the runtime files (untracked) and both tool-check layers (tracked), by
    each method.
  - **When**: a successful update; a stopped then resumed update; a sha256 refusal.
  - **Then**: each kept file is byte-identical with the same tracked state; the four
    directories otherwise match the release; no copy of a kept file exists in the git
    directory, `$TMPDIR` or elsewhere under the repo.
- **TC-3 (AC3, D3b)**: release ships a kept path.
  - **Given**: a release with `.cwf/tool-check/bash/settings.local.json`; a second whose
    `cwf-apply-artefacts --dry-run` leaves a sentinel.
  - **When**: an ordinary update, a resumed update, and install.bash directly, by each
    method.
  - **Then**: exit 5, tree unchanged, the sentinel absent (no release code ran). On a
    resume: the marker stays, the message says the stopped update is on disk and prints
    the restore.
- **TC-4 (AC4)**: created kept file named.
  - **Given**: an installer that skips FR3, creates a kept file, then exits as a sha256
    failure; also the stop-then-resume variant.
  - **When**: `cwf-manage update`.
  - **Then**: the message names that file with its `rm -f -- '<p>'` line, not the update
    lock or existing kept files; running the lines removes it and keeps the owner's.
- **TC-5 (AC5, D6)**: remaining steps.
  - **Given**: a completed update; also one where staging `.cwf/version` fails.
  - **When**: the output is read.
  - **Then**: the steps appear in `INSTALL.md`'s order and names, naming the section;
    restart notice last. Step 7 with its own-terminal note appears with v2.1 phase files
    present, when the check fails, with an unread pool, with a broken task tree, and
    when the preload fails to compile; not otherwise. The update's exit status is
    unchanged in each. No `CWF/` entry is added to `%INC` after the laydown, and a
    forced lazy load fails and shows step 7.
- **TC-6 (AC6)**: owner-only laydown.
  - **Given**: by each method, the laydown with the repair passes not yet run.
  - **When**: modes are read.
  - **Then**: no laid-down entry has a group or other bit; every recorded file is at or
    below its recorded mode; a file outside the four directories keeps its mode; a full
    update then completes and `git add`/`git commit` succeed; the process umask is
    unchanged after a completed and a failed laydown.
- **TC-7 (AC7)**: restore lines.
  - **Given**: a repo without the runtime `.gitignore` lines, a task stack present, and
    a laid-down release that adds files and a hook that would leave a mark.
  - **When**: the refusal's restore lines run as printed.
  - **Then**: added files gone, task stack kept, no mark, the check line prints nothing;
    the message names quitting Claude Code, saving `.githooks` parts and the section.
- **TC-8 (helper, d-)**: `cwf-laydown-prepare`.
  - **Then**: exit 5 with tree unchanged on a release hit; the clear spares kept files;
    directories 0700; an empty kept list writes no entries and skips the index steps; a
    `.cwf` symlink as a leading component and a component named `*` are handled as d-
    states; a false-valued exception exits 1.
- **TC-9 (read-tree, d-)**: index save and restore.
  - **Then**: a tracked kept file stays tracked and unchanged; stop after the clear,
    resume, and it is still tracked; a failing `update-index` makes the laydown die; a
    directory name with glob characters under `.cwf/tool-check/` matches only itself.
- **TC-10 (D7)**: marker record.
  - **Then**: more than 64 entries, an entry over 255 bytes, a missing `kept_end` or a
    non-hex entry each fail closed with a named message.

### Non-Functional Test Cases
- **Security**: TC-3 (no release code before the trusted check), TC-5's `%INC` case,
  TC-9's literal pathspecs, TC-4's quoting of a name with a quote (falls back to
  "remove it by hand").
- **Usability (AC8)**: every printed command is one line without `\`.
- **Drift (AC8, NFR3)**: tests fail when the runtime matchers differ from the
  manifest's `gitignore-entries`, the layer list from the hook's `PLUGINS`/`plugin_dir`,
  the restore lines or step names from `INSTALL.md`.
- **Reliability**: TC-2's stop-and-resume, TC-9's failing `update-index`, TC-5's broken
  tree.
- **Performance**: not tested; the added work is a bounded walk of four directories.

## Test Environment
### Setup Requirements
- bash ≥ 3.2 and git; tests skip cleanly without them, as the existing ones do.
- `$HOME` pinned per test (the Task 256 rule) and a deterministic git identity.
- Fixtures built in `File::Temp` directories; nothing touches the real repo.

### Automation
- `prove -rQ t/`, run in the background during g-.
- No CI; the suite is the gate.

## Validation Criteria
- [ ] TC-1 to TC-10 pass by each method they name
- [ ] Every AC1–AC9 maps to a passing case; AC10: `prove -rQ t/` passes and
  `cwf-manage validate` is OK
- [ ] The drift tests fail when their source is changed (checked once by hand in g-)
- [ ] The existing suite passes

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All ten cases pass; one added in f- review (exit 5 after the tree changed).

## Lessons Learned
A test written for a fix passed without it; revert-and-run each new test.
