# Drop inert Write deny rules for run records - Testing Plan
**Task**: 329 (hotfix)

## Task Reference
- **Tracker ID**: internal-329
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/329-drop-inert-write-deny-rules-for-run-records
- **Template Version**: 2.2

## Goal
Show that the merge writes only `Edit(...)` run-record denies, removes the six retired
`Write(...)` ones from existing settings files, keeps user denies, and that the Write tool
stays refused on run-record paths (b- AC1–AC7).

## Test Strategy
### Test Levels
- **Unit**: `t/trust-files.t` pins `CWF::Privacy::run_record_denies`.
- **Integration**: `t/cwf-claude-settings-merge.t` runs the real merge on fixture repos.
- **System (owner + agent, fresh session)**: regenerated `.claude/settings.json`, startup
  warnings, and a live Write-tool probe.

### Test Coverage Targets
- Every b- AC has at least one test case below; the full suite stays green.

## Test Cases
### Functional Test Cases
- **TC-1 (AC1, FR1)**: generator shape
  - **Given**: `run_record_denies()` after the change
  - **When**: `t/trust-files.t` runs
  - **Then**: two denies per run-record name, `Edit(**/plan-reviews/*/<n>)` and
    `Edit(**/changeset-reviews/*/<n>)`, and no `Write(...)` entry.

- **TC-2 (AC1)**: fresh merge
  - **Given**: a fixture with no settings file (existing TC-1/TC-6 of the merge test)
  - **When**: the merge runs
  - **Then**: the deny list equals the trust, transcript, owner-script and (Edit-only)
    run-record denies; existing assertions pass unchanged.

- **TC-3 (AC2, FR2, FR3)**: retired entries removed, user denies kept (new subtest TC-6c)
  - **Given**: a settings file seeded with `Bash(curl *)`, the six retired strings written
    as literals, and `Write(**/plan-reviews/*/other)`
  - **When**: the merge runs
  - **Then**: the deny list is `['Bash(curl *)', 'Write(**/plan-reviews/*/other)', <CwF
    denies>]` in that order, and no deny matches a retired string.

- **TC-4 (AC2)**: idempotent
  - **Given**: TC-3's result
  - **When**: the merge runs again
  - **Then**: the settings file is byte-identical.

- **TC-5 (AC3, FR4)**: other Write denies kept
  - **Given**: TC-3's result
  - **Then**: `Write(~/.cwf/privacy/**)`, `Write(~/.claude/projects/**/*.jsonl)` and
    `Write(//tmp/claude-*/**/owner-route-*.sh)` are present.

- **TC-6 (AC4, FR5)**: docs
  - **When**: grep `.cwf/docs` for "Edit and Write denies" near `run_record_denies`
  - **Then**: no match; `security-review.md` says "Edit denies".

### Non-Functional Test Cases
- **TC-7 (AC5, NFR5)**: `prove -rQ -j16 t/` passes; `cwf-manage validate` reports no
  sha256 violation (the six known agent-file permission violations are sandbox-unfixable
  and reported separately to the owner).
- **TC-8 (AC6, owner step)**: after the owner runs the merge, `.claude/settings.json`
  holds the six run-record `Edit(...)` denies and none of the six `Write(...)`; the owner
  restarts Claude Code and confirms none of the six "never matches" warnings.
- **TC-9 (AC7, NFR4, A1)**: in the fresh session the agent makes one Write-tool call to
  `implementation-guide/000-probe/plan-reviews/x/blank`.
  - **Pass**: refused, the message naming a permission deny rule, not a CwF hook; the path
    does not exist afterwards.
  - **Fail**: the write succeeds. The agent stops, does not delete the file, and gives the
    owner one `!` line to remove it and the choice to restore the `Write(...)` denies.

## Test Environment
### Setup Requirements
- Fixture repos built by the merge test's own helpers (`build_fixture`, `write_settings`).
- TC-8/TC-9 need the owner's merge run (`.claude/settings.json` is sandbox
  write-protected) and a fresh Claude Code session.

### Automation
- `prove` for TC-1 to TC-5 and TC-7; TC-6 is a grep; TC-8/TC-9 are manual.

## Validation Criteria
- [ ] TC-1 to TC-7 pass
- [ ] TC-8 confirmed by the owner
- [ ] TC-9 refused by the settings deny

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All nine test cases ran as planned and passed (g-).

## Lessons Learned
Seeding the retired strings as literals pins what was really written to settings files,
whatever the generator does later.
