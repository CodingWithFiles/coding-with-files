# upgrade runbook in INSTALL.md - Testing Plan
**Task**: 313.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.1-upgrade-runbook-in-installmd
- **Template Version**: 2.2
- **Review Anchor**: a8e4b82c01806b0b0479cc04ea257ac4880f8bcc

## Goal
Show that the `INSTALL.md` runbook meets b- AC1–AC9, that its commands work when followed,
and that nothing that reads `INSTALL.md` breaks.

## Test Strategy
### Test Levels
- **Document checks**: reading against each AC, plus greps where a pattern decides it
  (one-line commands, `/tmp/` names, `CWF_FORCE` pins, anchors).
- **Acceptance (walk-through)**: follow the runbook in a scratch repo, from an older
  install to the branch's tree, using a `file://` source (TC-9).
- **Regression**: `prove -rQ t/` and `cwf-manage validate`.

### Test Coverage Targets
- Every AC has at least one test case; every runbook step and every "If it fails" line is
  read against the Domain Fact it cites.
- The walk-through covers the success path; failure branches are covered by reading,
  since forcing a sha256 refusal would need a tampered release.

## Test Cases
### Functional Test Cases
- **TC-1** (AC1): step order and commands
  - **Given**: the edited `INSTALL.md`
  - **When**: the runbook steps are read in order, and `git show v1.1.155:.cwf/scripts/cwf-manage` and the current `cwf-manage` are searched for each command it names
  - **Then**: the order is CHANGELOG → `update` → review and commit → restart → `fix-security` → `validate` → migration task; each reason matches its DF; `update`, `status`, `fix-security`, `validate` exist in both trees

- **TC-2** (AC1, AC5, AC8): `fix-security` output at both versions
  - **Given**: `_print_unfixable` and `cmd_fix_security` at `v1.1.155` and in the current tree
  - **When**: their block format and exit codes are compared with runbook step 5's text
  - **Then**: both print `UNFIXABLE — <path>` blocks with `Note: chmod failed: <reason>` for a permission failure; only an all-`chmod failed` exit 1 leads to a re-run; any other block goes to the committed undo; no branch routes to the exec-bit entry

- **TC-3** (AC2): owner-terminal steps
  - **Given**: FR2's three steps
  - **When**: each is read
  - **Then**: each says "in your own terminal" and why

- **TC-4** (AC3): one installer re-run
  - **Given**: the edited `INSTALL.md`
  - **When**: every `install.bash` invocation is listed and read
  - **Then**: outside fresh-install sections, only the recovery section re-runs it; it names its three triggers, says commit or stash first, commits before `cwf-manage update <tag>`, and says a re-install does not apply `update`'s non-script artefacts, with examples

- **TC-5** (AC4): source conditions
  - **When**: § "Installing from a local clone" and the recovery section are read
  - **Then**: `CWF_SOURCE=file://…` is stated for `update`, with the three conditions, the manifest-is-not-origin note, the no-unpacked-release rule, and the recovery `install.bash` from the same tag

- **TC-6** (AC5, AC8): failure destinations
  - **When**: each "If it fails" line and both undo blocks are read
  - **Then**: each failure names a destination; sha256 destinations restore to `HEAD`; both undo blocks open with quitting Claude Code; the committed undo forbids `update` and `rollback` and states what a revert covers; no text calls a clean `validate` an integrity guarantee

- **TC-7** (AC6): passages point at the runbook
  - **When**: Quick Install 33–42 and 79–90, the method table, Method 1 and Method 2 § Update are read
  - **Then**: each links the runbook and states no upgrade step of its own; no unpinned `CWF_FORCE=1` command remains

- **TC-8** (AC7, security): command shape
  - **When**: `grep -n '\\$' INSTALL.md` within the runbook and recovery sections, `grep -n '/tmp/' INSTALL.md`, and `grep -n 'CWF_FORCE=1' INSTALL.md` are run
  - **Then**: no `\` continuation in the runbook; no fixed `/tmp/` name anywhere; every `CWF_FORCE=1` command carries a `<tag>` pin

- **TC-9** (AC1, acceptance): walk-through
  - **Given**: a scratch git repo under the task scratch dir with CwF installed at the `v2.0.308` tag (the latest release) from this repo by § "Installing from a local clone", committed
  - **When**: runbook steps 2, 3, 5 and 6 are run with `CWF_SOURCE=file://<this repo>` and the branch's commit as the ref
  - **Then**: `update` exits 0, the review shows only CwF trees, `CLAUDE.md`, `.gitignore` and `.claude/settings.json`; after commit, `fix-security` exits 0 and `validate` passes. Run in your own terminal if the sandbox refuses `.claude/` writes (DF1)

- **TC-10** (AC9 and anchors): links and fixed headings
  - **When**: every `](#…)` target in `INSTALL.md` and `README.md` 222 is checked against `cwf-markdown-reader sections INSTALL.md`
  - **Then**: all resolve; the headings `cwf-manage` 70, 585, 1218, `template-copier-v2.1` 344 and `migrate-v2.1-to-v2.2` 690 name are present word for word

### Non-Functional Test Cases
- **Security**: TC-6 and TC-8; the review rounds' security lens.
- **Usability**: TC-3 and TC-6; every failure has one destination.
- **Reliability**: `prove -rQ t/` passes (TC-N9 in `t/cwf-apply-artefacts-hooks.t` reads `INSTALL.md`); `cwf-manage validate` passes.

## Test Environment
### Setup Requirements
- TC-9 needs a scratch repo under `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-313.1/` and the `v2.0.308` tag in this repo.
- No network; every source is `file://`.

### Automation
- No new automated test: the deliverable is prose, and AC3 is checked by reading.
  `prove -rQ t/` runs in the background during g-.

## Validation Criteria
- [ ] TC-1 to TC-10 pass
- [ ] `prove -rQ t/` passes
- [ ] `cwf-manage validate` passes

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Run in g-; TC-11 added from the g- review to run the failure paths.

## Lessons Learned
See j-retrospective.md § Key Learnings.
