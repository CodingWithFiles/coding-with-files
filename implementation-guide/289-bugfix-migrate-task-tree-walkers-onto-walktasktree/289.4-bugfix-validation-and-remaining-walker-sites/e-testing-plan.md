# validation and remaining walker sites - Testing Plan
**Task**: 289.4 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.4-validation-and-remaining-walker-sites
- **Template Version**: 2.1
- **Review Anchor**: 159e05dcd0987147aaab8b8df2a45395df4fe324

## Goal
Define test strategy and validation approach for validation and remaining walker sites.

Each b- AC has named cases below; d- says which step writes each and runs it red.

## Test Strategy
### Test Levels
- **Unit**: the library functions directly (`resolve_task_root`, `report_label`,
  `compare`, `PhaseSetHistory::check`, the inference helpers and `format_output`, the
  two validators, `PerlConventions::validate` on fixture files).
- **Integration**: the commands in temp repos: `cwf-manage validate` (through
  `CWFTest::Fixtures::validate_repo`), `record-phase-sets`, `backlog-manager retire`,
  `cwf-checkpoint-commit`.
- **System**: parent AC10/AC11 at this tip, in a scratch clone of this repository.

### Test Coverage Targets
- Every b- AC (AC1–AC11) and every design-added case has a named, passing case.
- **Fail-first**: each non-guard case is shown red on the code before its step, with
  the reason recorded in f-.
- **Guards** (AC3, AC4, AC11, and those marked below) are green before and after.
- Permission cases run, not skip, on this machine (non-root; `permissions_enforced`
  true). g- states that they ran.
- No line-coverage tool exists in this project.

## Test Cases
### Functional Test Cases
Fixture trees are built with `CWFTest::StatusTree::build_valid`/`mk_task` (v2.1)
unless stated. "No 0x1B" means neither stdout nor stderr contains the byte.

| ID | AC | Given | When | Then | Kind |
|---|---|---|---|---|---|
| TC-1 | AC11 | Step 1's seven trees | both validators, and `cwf-manage validate --verbose` | library lists and command output match the golden literals | guard |
| TC-2 | AC11 | safe conclusive and inconclusive contexts | `format_output`, plain and verbose | matches literals | guard |
| TC-3 | — | absent, file, symlinked, dangling, `000`-ancestor roots | `resolve_task_root` | `undef`, `undef`, real path, prefixed croak, prefixed croak | fail-first |
| TC-4 | — | clean path; path + file; withheld segment; withheld file | `report_label` | Workflow's existing labels, verbatim | fail-first |
| TC-5 | AC2 | top-level `a-task-plan.md` linked to a file with Status `Bogus` | `Workflow::validate` | no `**Status**` violation | fail-first |
| TC-5b | AC2 | the same, at a subtask | `Workflow::validate` | no violation | guard |
| TC-5c | AC2 | top-level `a-task-plan.md` linked to a file with a mismatched `**Task**` | `Consistency::validate` | no violation | guard (today's listing excludes links; pinned on the walker) |
| TC-6 | FR1 | root a file; root a link to a file | `cwf-manage validate` | one `**Readable**` violation for `implementation-guide/`, exit 1 | fail-first (today: red, but reported twice) |
| TC-7 | AC1 | `000`, then `r--`: a subtask, a top-level task, the root | `cwf-manage validate` | exactly one `**Readable**` violation for it, exit 1 | fail-first |
| TC-7b | AC1 | an ESC-named `000` subtask | `cwf-manage validate` | one violation, label withheld, no 0x1B | fail-first |
| TC-7c | AC1, AC3 | `000` directory under `8x-junk/` | `cwf-manage validate` | exactly one | fail-first |
| TC-7d | S3 | `000` root | `cwf-manage validate` | exit 1, the one violation is WORKFLOW's (the pairing) | fail-first |
| TC-8 | S2 | unreadable root; unreadable depth-1 task | `Workflow::validate` | `off_set_scan->{listed}` 0 for the root; the depth-1 task in `{dirs}` and `{unchecked}` | guard |
| TC-9 | AC5 | ESC in a `**Task**` value; in a `**Branch**` value with a current branch; in a slug | `Consistency::validate` | no 0x1B in any field; no absolute path in `file` or `fix`; `file` is `report_label`'s form | fail-first |
| TC-10 | AC3 | TC-V3, TC-V4 and every other existing validate case | `prove` | pass; TC-20/21 rewritten (b- AC3) | guard |
| TC-11 | AC4 | broken tree plus a tampered hashed file (`t/broken-tree-entry-points.t`) | `cwf-manage validate` | integrity first, banner, exit 65 | guard |
| TC-12 | AC8 | `base` under a `000`, then an `r--` ancestor | `PhaseSetHistory::check` | `tree-unreadable`, not `no-task-base` | fail-first |
| TC-12b | AC8 | `$git_root` under a `000` ancestor | `PhaseSetHistory::check` | `tree-unreadable` | fail-first |
| TC-12c | S5 | absent base; `$git_root` a file; under a file | `PhaseSetHistory::check` | `no-task-base`; `git-unavailable`; `git-unavailable` | guard |
| TC-13 | AC8 | a `feature` task under a `000`, then an `r--` ancestor; an `r--` task directory itself | `TaskLayout::compare` | the "cannot read" carp, `determined => 0`; never "missing", never all `absent` | fail-first |
| TC-14 | AC8 | `--base-dir` under a `000` ancestor | `record-phase-sets` | exit 3, "cannot read the task root", no 0x1B | fail-first |
| TC-14b | S5 | absent `--base-dir` | `record-phase-sets` | today's message, exit 1 | guard |
| TC-15 | AC6 | slug and step with an ESC byte; conclusive and inconclusive | `format_output`, plain and verbose | `(withheld)`, no 0x1B | fail-first |
| TC-16 | AC2 | a task directory holding a link whose target is newest | `_get_dir_max_mtime` | the newest regular file's mtime | fail-first |
| TC-17 | AC8 | a `000` and an `r--` task directory; an ESC-named `000` one | `_get_dir_max_mtime` then `_infer_workflow_step` | no-answer values; exactly one warning naming the directory; no 0x1B | fail-first |
| TC-18 | AC7 | `implementation-guide/` `000` | `backlog-manager retire --task=N` (bootstrap path) | dies "cannot read the task tree", no 0x1B, BACKLOG and CHANGELOG unchanged | fail-first |
| TC-18b | AC7 | one matching directory with an ESC byte in its slug | the same | refusal names it `(withheld)`, no 0x1B | fail-first |
| TC-18c | AC7, S7 | three `1-…` siblings, one ESC-named (TC-AC5c rewritten) | the same | exit 65, banner, no 0x1B, nothing changed | fail-first |
| TC-19 | AC9 | task by number, phase `a`, task directory `000`; then `r--`; then ESC-named `000` | `cwf-checkpoint-commit` | non-zero exit, "cannot read task directory", no 0x1B, `HEAD` and index unchanged | fail-first |
| TC-19b | AC9 | a `post-commit` hook chmods the task directory `000` | `cwf-checkpoint-commit` | the commit stands; "cannot read task directory …; no anchor recorded" | fail-first |
| TC-19c | AC9 | ESC-named task directory with two `a-` files | `cwf-checkpoint-commit` | "expected 1 wf file" with no 0x1B | fail-first |
| TC-19d | S8 | `a-task-plan.md` a symlink | `cwf-checkpoint-commit` | "found 0", nothing written through the link | fail-first |
| TC-20 | AC10 | fixtures calling `list_task_dirs(` and `read_task_level(` outside `TaskPath.pm` | `PerlConventions::validate` | row 8 fires on each | fail-first |
| TC-20b | AC10 | the same calls in a fixture `TaskPath.pm`; a comment; an export entry; `PerlConventions.pm` itself | `PerlConventions::validate` | no row-8 violation | guard |
| TC-20c | AC10 | an `opendir` walker | `PerlConventions::validate` | not caught (the recorded residual) | guard |
| TC-20d | AC10 | this repository | `cwf-manage validate` | OK | guard |
| TC-21 | — | `t/taskpath.t:1226-1231`, re-pointed | an injected non-prefixed error inside each validator's walk | it propagates | guard (re-pointed) |

### Non-Functional Test Cases
- **Regression (parent AC10)**: `<scratch>/task-289.4/ac10.pl`, a scratch clone of
  this tip with `fix-security` applied in the clone, run under this tip's `.cwf/` and
  289.1's (`c4c8dea5`). `workflow-manager status` (text, `--depth=-1`, JSON) and
  `cwf-manage validate --verbose`; every exit 0 and non-empty stdout checked before
  comparing; three byte-stable runs each; stdout and stderr identical.
- **Performance (parent AC11)**: median of 3 wall times for the same four commands,
  both sides; any noticeable change explained.
- **Security (NFR4)**: TC-5, TC-5c, TC-7b, TC-9, TC-15, TC-17, TC-18b/c, TC-19/19c/19d.
- **Usability (NFR2)**: TC-7 asserts the existing unreadable wording; TC-17 and TC-19
  assert the messages named in c-.
- **Reliability (NFR5)**: TC-6, TC-7, TC-12 to TC-14, TC-19: no unreadable case reads
  as empty or missing.

## Test Environment
### Setup Requirements
- Non-root user with permissions enforced; each permission case restores modes with
  `mode_guard`.
- Temp repos from `CWFTest::Fixtures::validate_repo` (a `.cwf/` copy with its
  manifest paths provisioned) for every `cwf-manage validate` case.
- `GIT_CEILING_DIRECTORIES` set for every command run in a temp repo.

### Automation
- `prove -r t/` runs everything except the parent AC10/AC11 script, which g- runs
  by hand from scratch.

## Validation Criteria
- [ ] TC-1 to TC-21 pass; every fail-first case's red recorded in f-
- [ ] Permission cases ran (none skipped)
- [ ] Parent AC10 identical, AC11 recorded
- [ ] `prove -r t/` green and `cwf-manage validate` OK at the tip

## Decomposition Check
No signal beyond b-'s one; no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned case passes. TC-19 and TC-7c ran as guards, not fail-first (see g-).

## Lessons Learned
Before labelling a case fail-first, trace the call path to its target: task
resolution refused before the phase-file read TC-19 aimed at.
