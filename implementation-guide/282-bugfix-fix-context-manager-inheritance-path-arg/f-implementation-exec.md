# fix context-manager inheritance path arg - Implementation Execution
**Task**: 282 (bugfix)

## Task Reference
- **Task ID**: internal-282
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/282-fix-context-manager-inheritance-path-arg
- **Template Version**: 2.2
- **Review Anchor**: 00a1f556e1716147fa99c1174a82b9c917ed2405
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met (gate: exit 0; owner decisions 1–6 taken)
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

S0–S12, as planned. The results for each are below.

## Step Results

### S0: Baselines and tooling
- **Actual**:
  - The sweep command was run verbatim before any edit, giving 474 hits.
  - The FR6 inventory was captured by a scratch `iface-capture.pl` over 18 invocation
    forms (`hierarchy`, `inheritance`, `status`, `control`, `gate`). It records the exit
    code, the stdout and stderr digests, and the first line.
  - Scratch scripts are under the task-282 scratch leaf: `sweep-record.pl`,
    `sweep-compare.pl`, `hash-check.pl`, `hash-apply.pl`, `rename-audit.pl`,
    `tracker-rename.pl`, `placeholders.pl`, `retro-extras.pl` and `migrate-rename.pl`.

### S1: Tests first
- **Actual**:
  - New: `t/inheritance-task-id.t` (TC-1 to TC-6, TC-11) and `t/template-copier-branch.t`
    (TC-12 to TC-14).
  - Extended:
    - `t/taskpath.t`: TC-8, TC-9, TC-10, and the tightened `parse_dirname`;
    - `t/versionrouter.t`: TC-7;
    - `t/validate-config.t` and `t/cwf-project-template.t`: TC-15;
    - `t/taskpath-parent-branch-ancestry.t`: TC-11.
  - Red confirmed for `t/taskpath.t` against the stashed old module (it failed on the
    missing `reason_class` export).
- **Deviation**: the other new cases were written alongside their code and not run red
  separately. They assert behaviour the old code demonstrably lacks: an empty Branch
  with no `source-management` block, `parent_path` present, a numeric-only router, and
  `inheritance` refusing paths (the defect itself).

### S2: `CWF::TaskPath`
- **Actual**:
  - `parse_dirname` is `\A…\z/aa`, and its header states the slug is not validated.
  - The `resolve_any` merge keeps the matched directory's `full_path`, `type` and `slug`,
    and re-detects `format` when `resolve_num` picked a same-num sibling.
  - The ancestry check is `_ancestry_ok`: a dirname walk, with its reason recorded in a
    comment.
  - `reason_class` is exported, and the contract comment names it as the one reader.
  - `parent_path` → `parent_num`. The `get_parent`, `get_depth` and
    `parent_branch_ancestry` args are renamed.
  - The header and the form block use the glossary terms. The no-match reason says
    "task-path", not "dir name".

### S3: Router and trampolines
- **Actual**:
  - `detect_version($arg, $base_dir)` calls `resolve_any` and returns `v2.0` or `v2.1`
    only, otherwise the default. `$base_dir` is optional and exists for hermetic tests.
  - Both trampolines pass `detect_version` the first non-dash argument.
  - Side effect: a v1.0 task used to route to a non-existent `-v1.0` backend. It now
    takes the v2.1 default, which detects the format per directory.

### S4: Backends
- **Actual**:
  - All four backends keep the `find_base_dir` check first, then call
    `resolve_arg(undef, undef, $id, $base_dir)`, then exit by `reason_class`. Nothing is
    echoed.
  - `inheritance` detects `--format=json` anywhere in the arguments. A missing argument
    keeps its usage message, and exits 1 as before.
  - The aggregators resolve only inside the positional guard.
  - `hierarchy`, `control` and `gate` use `reason_class`, with their exit codes
    unchanged.
- **Deviation (FR6 regression caught at S11)**: `workflow-manager status 1` in this repo
  failed as ambiguous, because two top-level tasks are numbered 1. At baseline it listed
  both.
  - Both aggregators now fall back to the task-num filter **only** for a
    `validate`-passing bare task-num whose reason is `ambiguous`. That filter always
    showed every directory with the number.
  - Every other form must still resolve to exactly one task. An ambiguous slug is still
    refused (TC-6).

### S5: `hierarchy` JSON
- **Actual**: the key `parent_num` is emitted in place of `parent_path`, and the
  markdown `Parent:` line uses it.

### S6: Tracker field
- **Actual**: the ten pool templates now read `- **Tracker ID**: {{trackerId}}`, and the
  copier sets `$vars{trackerId}`.

### S7: One branch producer, setting retired, dead code removed
- **Actual**:
  - **`--task-num`**: validated in `parse_parameters` with a fixed, non-echoing refusal.
    This closes the `../` escape.
  - **Destination check**: `$params{slug}` is set, then the destination basename must eq
    `"$num-$type-$slug"`. The refusal names the expected element only when the type is
    safely shaped, because the type is not config-validated until later. It never names
    the received basename.
  - **Branch**: `branchName = format_branch(...)`. The config read, the private regex and
    the description fallback are gone. The copier prints `Branch:`, and its JSON output
    carries a `branch` key.
  - **Skills**: `cwf-new-task` and `cwf-new-subtask` no longer pass `--destination`, and
    they check out the printed `Branch:`.
  - **Config validation**: `CWF::Validate::Config` no longer requires the block, and
    records a present one in `obsolete_keys` (file and key only). `cwf-manage` prints it
    as `validate: CONFIG - … (reported, not a violation)`.
  - **Block removed** from the template, this repo's config, README and
    `CWF-PROJECT-SPEC.md`. The spec's required section is now a "Retired" note, the
    examples no longer have the block, and the copier and validation summaries are
    updated.
  - **Fixtures**: element-shaped destinations in the symlink-refusal,
    standing-requirements and slug-validation tests; the block dropped from Fixtures.pm,
    the settings-merge and planning-write-guard tests.
  - **Deleted with `git rm`**: `Core.pm`, `t/templatecopier.t` and
    `template-copier-v2.0`. The references at `WorkflowFiles.pm:116`,
    `central-template-pool.md:70` and `standing-requirements.t:13-17` are updated.
  - **Owner action**: the `.claude/settings.json` allowlist entry for
    `template-copier-v2.0` was removed via `/update-config`, and is in this commit.

### S8: Docs and skills
- **Actual**:
  - **Glossary**: entries `task-num`, `task-path`, `task-id` and `tracker id`, with index
    lines. "Not defined here" keeps only task type. The `slug` entry now says "refused
    past `SLUG_MAX_LEN` (50)" and gives the canonical form. The `task branch` entry names
    its one producer.
  - **Preamble**: `## Task-num Validation`, `<task-num>`, and Step 2's three outcomes.
  - **`tools.md`**: rewritten with the current helper names, the three outcomes, and no
    `!`/`$ARGUMENTS` template.
  - **`cwf-status`**: the argument screen, with a model-applied rationale.
  - **Skills**: every skill's `<task-path>` and `--task-path=<path>` placeholders became
    `<task-num>`/`--task-num=<task-num>`, and `cwf-new-subtask` takes `<parent-num>`.
  - **`retrospective-extras.md`**: `parent_num`, and `--task-num=` examples.
  - **Helper usage texts** (D4):
    - `best-practice-resolve`, `plan-mechanical-check`, `alignment-resolve`,
      `control`, `gate`, `task-workflow.d/delete` and `cwf-checkpoint-commit` state that
      either flag takes any task-id.
    - `control`'s usage line said `--current-step <step>`, a form `CWF::Options` rejects.
      It now shows `=`.

### S9: Sweep
- **Actual**:
  - Further terms fixed:
    - `migrate-v2.1-file-order`: `$task_path` → `$task_num` and `<task-num>`;
    - the POD examples in `Common.pm`, the `Options.pm` doc, the `Versioning.pm` comment,
      and the `cwf-delete-task` refusal list;
    - two test titles each in `t/taskpath.t` and `t/subtask-gate.t`, and
      `t/common.t`'s strings.
  - `sweep-classification.md` is committed: 311 post-change rows (keep/changed, by
    kind) and a removed-since-baseline list.
  - `sweep-compare.pl` reports **311 hits, 0 unmatched**.

### S10: Hashes and permissions
- **Actual**:
  - Pre-refresh verification is `hash-check.pl`: for every drifted entry, HEAD's blob
    digest equals HEAD's recorded digest. All 31 drifted entries are **OURS**, and there
    is no foreign drift.
  - 31 sha256 values were refreshed, 29 and then 2 after the S4 deviation. The entries
    for `CWF::TemplateCopier::Core` and `template-copier-v2.0` were removed.
  - Permissions: the Edit tool preserved modes. The one scripted edit of a `0400` doc
    was chmod-restored. No recorded ceiling is exceeded.
  - `cwf-manage validate`: **OK**.

### S11: Rename and removal audit (design-alignment §3)
- **Actual**:
  - Step 1, over the whole tree less task records and logs:
    - 0 hits: `taskId`, `Task Path Validation`, `<task-path>`, `<parent-path>`,
      `{task-path}`, `TemplateCopier/Core`, `templatecopier.t`, `template-copier-v2.0`.
    - Remaining hits are intentional:
      - `**Task ID**`: the glossary's note, and test fixtures that model pre-282 wf
        files;
      - `parent_path`: absence assertions;
      - `source-management` and `branch-naming-convention`: the retirement code, spec
        and tests;
      - `TemplateCopier::Core`: the "removed in Task 282" comment.
  - Step 2: no phase skill renamed. Step 3: no template renamed, and validate OK. Step 4:
    no `cwf-manage` subcommand renamed.
  - Step 5, output:
    - `hierarchy 282 --format=json` has no `parent_path`;
    - `status 282 --workflow` has no old term;
    - generated wf files carry `Tracker ID` and no `Task ID` or `{{`, and `**Branch**`
      == `format_branch` (TC-12 and TC-13, in a fixture repo through
      `task-workflow create`).
  - FR6 re-run: every invocation form has the same exit code and first line. Stdout is
    byte-identical except `hierarchy --format=json` (the approved `parent_num` break).
    Stderr differs only in reason wording: no echo, and "task-path" for "dir name".

### S12: Full gates
- **Actual**:
  - `prove -r t/`: 121 files and 2570 tests. **One failure: `t/backlog-roundtrip-live.t`
    TC-ROUNDTRIP-LIVE-CHANGELOG.** It predates this task: it fails identically in a
    clean worktree of HEAD `c146efeb`, and is recorded in BACKLOG as
    "t/backlog-roundtrip-live.t CHANGELOG round-trip fails".
  - `cwf-manage validate`: OK.

## Changeset Review — round 1 (superseded by round 2 below)

Run key: `00a1f556e171-1790200543`. Security returned no findings; best-practice,
improvements, robustness and misalignment returned findings. Each preserved report's
Author Response records what was done:
`changeset-reviews/implementation-exec/00a1f556e171-1790200543/`. The fixes applied
after round 1:
- **Aggregators**: they no longer match on the reason string. A bare task-num goes to
  `resolve_num`, and every other form goes through `resolve_arg`.
- **Router**: `detect_version` follows the same rule and reads `format // ''`.
- **`resolve_any`**: its fallback record is completed with `format`, `depth` and
  `parent_num`.
- **Copier**:
  - the destination check moved to `settle_destination`, which runs after
    `validate_task_type` and uses `format_dirname`, so the extra type regex is gone;
  - `construct_destination` anchors at the git root and refuses a subtask whose parent
    is not exactly one directory. Tests added.
- **Smaller fixes**:
  - the migration script uses `validate`;
  - the glossary's `slug` entry says where `SLUG_MAX_LEN` lives;
  - `@OBSOLETE` is also reset in `validate()`;
  - the `task-workflow.d/create` usage line no longer shows `--destination` as
    required.
- **Declined** (reasons are in the Author Response blocks): a shared first-positional
  helper, lifting the copy-live-`.cwf` fixture, and deduplicating the exit-code
  contract text.
- **Gates after the fixes**: `prove -r t/` has only the known backlog failure, validate
  is OK, and the sweep is 309/0.

## Changeset Review — round 2 (superseded by round 3 below)

Run key: `00a1f556e171-1790201043`. All five lenses returned findings:
`changeset-reviews/implementation-exec/00a1f556e171-1790201043/`. The fixes applied
after round 2 were committed in this phase's checkpoint, outside g's review window, so
round 3 was run over f + g together at the owner's request:
- **`CWF::TaskPath::resolve_num_first`** is the one number-first resolver, used by
  both aggregators and the router.
- **Copier**:
  - `construct_destination` anchors at the current worktree's top level and resolves a
    subtask's parent there too (tested from a linked worktree);
  - it prints `Branch:` before the destination line, and refuses control characters in
    `--destination`.
- **Create skills**: they single-quote every value.
- **`inheritance`**: the backends and the trampoline accept
  `--task-num=`/`--task-path=` like `hierarchy` (tested).
- **`hierarchy --format=json`** emits `branch` (an additive key, tested), and
  retrospective-extras reads it instead of composing branch names.
- **Smaller fixes**:
  - helper usage lines use `<task-id>`;
  - the glossary scopes its flag-synonym rule, adds separators, and gives tracker id a
    See line;
  - the stale slug-validation comments and the copier header ordering are fixed.
- **Declined** (reasons are in the Author Response blocks): structured reason classes,
  a shape-based `cwf-status` screen, and trampoline scan dedup.
- **Gates after the fixes**: `prove -r t/` has only the known backlog failure, validate
  is OK, the sweep is 321/0, and 14 more hashes were refreshed (all OURS).

## Changeset Review — round 3 (superseded by round 4 below)

Run key: `00a1f556e171-1790231502`, owner-requested, over f + g from this phase's
anchor. All five lenses returned findings:
`changeset-reviews/implementation-exec/00a1f556e171-1790231502/`.

**Applied after round 3** (each report's Author Response has the detail):
- **Copier**:
  - anchors at `find_git_root` again (owner decision): the linked-worktree anchor
    disagreed with every reader. The which-tree question is BACKLOG "Task-tree root
    differs across helpers in a linked worktree" (High).
  - JSON is encoded with `JSON::PP`.
  - The argv loop is `\A…\z/s` and no longer echoes an unknown argument (found while
    testing the control-character fix: an embedded newline fell through to a raw echo).
  - `--destination` and `--description` refuse `\p{Cc}` and U+2028/9;
    `--baseline-commit` must be a full hex id.
- **`hierarchy`**: JSON is encoded; `branch` is empty unless the slug is canonical.
  Retrospective-extras refuses to suggest a checkout on an empty `branch`.
- **`CWF::TaskPath`**:
  - `_ancestry_ok` takes `parse_dirname` in list context, so a `"0"` slug no longer
    ends the check;
  - `_coalesce` agrees by directory, not task-num;
  - `parse_id_args` is the one argv parser for `hierarchy` and both backends, and it
    refuses an unknown `--format`.
- **Skills and docs**:
  - the create skills stop on failure or a missing `Branch:`;
  - the single-quote rule lives once, in `shell-hygiene.md`;
  - `checkpoint-commit.md` single-quotes the why-message.
- **Tests**: control-character, Branch-first, forged-name, `"0`-ancestor, directory-agree,
  `parse_id_args` and mistyped-`--format` cases; the tempfile pattern in both new files.
- **Not changed**: the raw worktree use in g (the planned baseline, recorded as it
  happened). The `'\''` residual is BACKLOG "Pass free-text descriptions by file, not
  on the command line" (Medium).
- **Gates**: `prove -r t/` has only the known backlog failure (121 files, 2576 tests);
  validate is OK; the sweep is 333/0; 8 hashes refreshed, all pre-verified OURS.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/changeset-reviews/implementation-exec/00a1f556e171-1790260953/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/changeset-reviews/implementation-exec/00a1f556e171-1790260953/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/changeset-reviews/implementation-exec/00a1f556e171-1790260953/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/changeset-reviews/implementation-exec/00a1f556e171-1790260953/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/changeset-reviews/implementation-exec/00a1f556e171-1790260953/misalignment.md`

Run key: `00a1f556e171-1790260953` (round 4; changeset-context: present;
run-attribution: ok). The helper's changeset (f + g, 2156 production lines) was over
the 2000 cap, so the owner chose the review route. The reviewers read a hand-built
changeset of the round-3 fix commit only (`f10cfc45..eb5785fb`, 1048 lines, round-3
reports excluded); everything before `f10cfc45` was reviewed in round 3.

**Applied after round 4** (each report's Author Response has the detail):
- **Copier**:
  - a rejected `--task-type` is no longer echoed. The `/s` argv match had let a newline
    reach that echo.
  - One `$LINE_BREAKING` `qr//` serves both control-character refusals.
  - JSON uses the house `pretty` encoder chain.
- **`hierarchy`**: the house encoder chain, and a named `$canonical` for the branch gate.
- **`CWF::TaskPath`**: `%args` for `%a`.
- **Skills and docs**:
  - the create skills say an exit-3 copy failure can leave a partial directory, which
    the report must name;
  - three links name their heading.
- **Tests**:
  - every line-break row in TC-14 pins its refusal reason;
  - NEL is passed UTF-8-encoded;
  - a newline-in-task-type row is added;
  - JSON assertions decode instead of matching spacing.
- **Declined**:
  - the canonical-slug gate stays in `hierarchy`, not `format_branch`, because it would
    blank legacy dotted-slug parents' ancestry;
  - `parse_dirname` stays list-only, not context-sensitive.
- **Gates**:
  - `prove -r t/` has only the known backlog failure (121 files, 2576 tests);
  - validate is OK;
  - the sweep is 333/0;
  - 4 hashes refreshed, all pre-verified OURS.

## Blockers Encountered
None. Skills are write-protected from Bash, so their edits went through the Edit tool.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (verification in g)
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed (deviations above)
- [x] No planned work deferred. The CHANGELOG, BACKLOG retirements and the PreToolUse
      follow-up are retrospective items, as planned.
- [x] Follow-up at retrospective: BACKLOG "Extend flexible task identifiers to the
      version-router trampoline helpers" is delivered by this task and retires too.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- `context-manager inheritance` and `workflow-manager status` accept any task-id. They
  route by the resolved task's format and refuse unresolved input without echoing it.
- A full task-path is checked against its ancestors.
- The Branch field has one producer, and the copier refuses a disagreeing destination.
- `source-management` is retired, and the dead copier copies are gone.
- The glossary defines task-num, task-path, task-id and tracker id.
- The sweep record is clean.

## Lessons Learned
- "Tests pass" was claimed for two round-2 fixes that had no test. Name the TC that tests
  each fix.
- A no-echo fix has to be checked on every message the input can reach. Round 3 moved an
  echo rather than removing it.
- Fixes applied after the last review round, here after round 4, reach the checkpoint
  unreviewed. See `j-retrospective.md`.

## Review: Owner Choice (Reviewed)

**State**: reviewed

owner chose review: round 4 read the round-3 fix commit f10cfc45..eb5785fb; everything earlier was read in round 3

```text
window 00a1f556e1716147fa99c1174a82b9c917ed2405 phase f production 2156 cap 2000 files 122
digest 48830b8ee780
```
