# cwf-init fails on symlinked rules and base-path - Implementation Execution
**Task**: 310 (bugfix)

## Task Reference
- **Tracker ID**: internal-310
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/310-cwf-init-fails-on-symlinked-rules-and-base-path
- **Template Version**: 2.2
- **Review Anchor**: 08ba11469f12a951335cd4b5a7986d26da738fae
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
Steps 1–8 of d-implementation-plan.md. The e- cases were written alongside each step.

## Step Results

### Step 1: `base_path_status`
- **Actual**: the ladder moved out of `base_path_checked` into `base_path_status($cfg)`,
  which returns the four documented hashref states. `base_path_checked` now wraps it and
  keeps its signature, return values and message. `base_path_status` is in `@EXPORT_OK`.
- **Deviations**: none. TC-V1 and TC-V2 are in `t/versioning.t`.

### Step 2: `derive_base_path`
- **Actual**:
  - `$DEFAULT_BASE_PATH` sits beside the exit constants.
  - `substitute_entry_lines($opts, $row, $entry)` passes `$opts->{git_root}`.
  - `derive_base_path($git_root)` reads the config with `read_json` and classifies it in
    `trunk_ref`'s order. A non-object gives `not an object`, and any other reason except
    `absent` gives that reason. The warning never quotes `read_json`'s detail.
- **Deviations**: the plan's `eval` was dropped (improvements-1). Nothing on that path
  can die, and `read_json` already reports an unreadable file as `unreadable`.
  - A rejected value calls `base_path_checked` once and drops the row. A silent state
    returns the default, with a warning when it has a shape token.
- TC-G1 to TC-G7 are in `t/gitattributes-entry.t`.

### Step 3: `_install_file`, and deleting `apply_replace`
- **Actual**:
  - `_install_file($opts, $id, $dest, $dest_rel, %a)` croaks without `bytes`;
    `use Carp qw(croak)` added.
  - `apply_replace` and its `'replace'` `%STRATEGY` line are deleted.
  - `compute_file_sha256` is still imported, for its two other callers.

### Step 4: `apply_tree_replace`
- **Actual**: the sub now runs guard → pass 1 → pass 2.
  - `_rules_dirs_refused` holds the guard, shared with Step 5.
  - `_read_dest` and `_read_cause` hold the destination classification and D4's
    cause mapping, so each read is one `read_bytes` call.
  - On bootstrap, a missing source directory is refused; on update it is still
    warn-and-skip.
  - A refusal names the manifest path of the file whose bytes were read. On the
    installed-layout fallback that is `.cwf-rules/<rel>`.
  - `make_path` runs only before the first write, and never on a dry run.
  - The conflict prompt diffs `_temp_diff_files($on_disk, $bytes)`.
  - After review:
    - An absent destination is `undef`, not `''`, so an empty rule file installs
      (robustness-1; TC-B8, TC-U5).
    - Manifest text is validated before it can reach a message. A `source`, `dest` or
      name outside printable ASCII is refused, and so is a digest that is not a sha256,
      which is never echoed. The refusal line escapes with `CWF::Common::printable`.
      This covers security-1 (round 1), and improvements-1 and misalignment-1
      (round 2). The tests are TC-B3o, TC-B3p and TC-B3q (`source`).
    - The load-time manifest validator in `load_manifests` escapes the id, path and
      `files` key it rejects with the same helper. That covers security-1,
      misalignment-1 and best-practice-1 from round 3. TC-B3r tests the `files` key
      and TC-B3s tests `source` (best-practice-1, round 4).
    - Both `schema_version` messages in `load_manifests` escape the version too
      (security-1, round 4; TC-B3t).
    - Round 3 was the round limit. The owner chose re-review, and round 4's two fixes
      are covered by g-'s changeset review.
- **Deviations**: none.

### Step 5: guard in `apply_regenerate_symlinks`
- **Actual**: `_rules_dirs_refused` runs before `make_path` and returns `$EXIT_PATH`.

### Step 6: `requires`
- **Actual**:
  - The `claude-rules-symlinks` row has `requires => 'cwf-rules-bundle'`.
  - `main` records `%rc_of` and skips a dependent row only on a recorded non-zero rc.
  - The no-manifest branch is unchanged.

### Step 7: docs and hashes
- **Actual**:
  - The two `sha256` entries were refreshed and `cwf-manage validate` is OK.
  - The `SKILL.md:72` rewording is the owner script
    `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-310/skill-md-72.pl`.
    It refuses unless the old sentence occurs exactly once. Its sha256 is
    `a74902de3591e29131af9d6e222f0855a9a1983ef921211b46267b2e5770ff9d`. Scratch is
    sandbox-writable, so the owner checks that hash (or reads the script) just before
    running it.
- **Deviations**: the owner step is not run yet. The sandbox denies writes under
  `.claude/skills/`, so the owner runs it on the task branch before g-'s checks. g- greps
  for the new wording, and g-'s changeset review covers the edit.

### Step 8: validation
- **Actual**:
  - The four directly affected suites pass: `t/cwf-apply-artefacts.t` (58),
    `t/gitattributes-entry.t`, `t/versioning.t` and `t/fence-converged-sites.t`.
  - g- runs the full `prove -rQ t/`.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed (the D6 owner edit is pending in g-)
- [x] All success criteria from a-task-plan.md met (g- verifies them)
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: none

## Review: implementation-exec

Run key: `e7f8d4251dc2-1795090560`

### Security Review

**State**: findings

Summary: the load-time path check now escapes rejected manifest values, but the unsupported schema_version messages in the same function still print the manifest's version value raw, so a control-byte string reaches the terminal

Report: `implementation-guide/310-bugfix-cwf-init-fails-on-symlinked-rules-and-base-path/changeset-reviews/implementation-exec/e7f8d4251dc2-1795090560/security.md`

### Best-Practice Review

**State**: findings

Summary: the load-time manifest check now escapes a rejected source or dest path, but only the files-key message is tested; no test reaches the source or dest message, though the rules fixture's new source override could

Report: `implementation-guide/310-bugfix-cwf-init-fails-on-symlinked-rules-and-base-path/changeset-reviews/implementation-exec/e7f8d4251dc2-1795090560/best-practice.md`

### Improvements Review

**State**: no findings

Summary: the escapes added to the load-time manifest path check call the existing printable helper already used by the rules-bundle step, and the new tests extend the existing rules fixture with one optional field; nothing duplicates existing code

### Robustness Review

**State**: no findings

Summary: the manifest-loading check now escapes the id, path and file name it rejects, using the already-loaded config-value sanitiser; nothing new can die, it still exits before any write, and both new tests reach the refusal they target

### Misalignment Review

**State**: no findings

Summary: the load-time manifest validator now escapes the rejected id, path and file key with the same sanitiser the rules-bundle step uses, so both manifest-checking sites agree; the hash entry is refreshed and the tests reuse the existing fixtures

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The rules bundle now passes on an installed layout. It refuses each bad file by name and
cause, and writes nothing until every listed file has been checked. A refused bundle
skips the link step. `.gitattributes` gets the `implementation-guide` entry when the
base-path is absent or the config can't be used.

## Lessons Learned
Captured in `j-retrospective.md` § Key Learnings.

## Review: Owner Choice (Waived)

**State**: waived

round-4 fixes (escape schema_version in load_manifests; TC-B3s/TC-B3t) are reviewed by the g- changeset review

```text
round e7f8d4251dc2-1795090560 digest-of-round ebb4222c5425
superseded re-review
digest 5e2e3bef8d86
```
