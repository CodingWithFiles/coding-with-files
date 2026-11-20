# cwf-init fails on symlinked rules and base-path - Implementation Plan
**Task**: 310 (bugfix)

## Task Reference
- **Tracker ID**: internal-310
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/310-cwf-init-fails-on-symlinked-rules-and-base-path
- **Template Version**: 2.2
- **Review Anchor**: 64d7ab210ed3fd5e24f43b16ffa9c7866499d5bb
- **Reviewers launched**: security,improvements,robustness,misalignment,best-practice

## Goal
Implement c-design-plan.md D1–D7 so that a fresh-install `/cwf-init` passes the rules-bundle
check on symlinked `.claude/rules/` files and writes the `.gitattributes` entry when
`base-path` is absent (b- FR1–FR6).

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/cwf-apply-artefacts`:
  - `apply_tree_replace` rewritten as guard → pass 1 → pass 2 (D1–D4);
  - `_install_file` takes `bytes`;
  - `apply_replace` and `'replace'` deleted;
  - guard added to `apply_regenerate_symlinks`;
  - `requires` honoured in `main` (D7);
  - `derive_base_path` / `substitute_entry_lines` (D5).
- `.cwf/lib/CWF/Versioning.pm`: new `base_path_status`; `base_path_checked` wraps it.

### Supporting Changes
- `.cwf/security/script-hashes.json`: the two `sha256` entries above, refreshed in the same
  commit as the edits (`hash-updates.md` § How). Recorded modes are unchanged.
- `t/cwf-apply-artefacts.t`, `t/gitattributes-entry.t`, `t/versioning.t`: the cases e-
  lists.
- `.claude/skills/cwf-init/SKILL.md:72`: reword (D6). This is an **owner step**, because
  the sandbox denies writes under `.claude/skills/`. I give the owner one `! sh` line in f-.

- **Deletes**: apply_replace

The other references to `apply_replace` are history and need no edit:
- old task files;
- the BACKLOG item "Restore CWF_UPGRADE_RESOLVE keep/new coverage without rules-inject",
  which describes Task 167's past state.

Step 4 rewrites the `cwf-rules-bundle` prompt branch, which today has no direct test. So
e- adds that item's `TC-FR5-KEEP` and `TC-FR5-NEW` against `cwf-rules-bundle`, and j-
retires the item under Task 310.

## Implementation Steps
Each step is test-first: write e-'s case for it, see it fail, then make it pass.

### Step 1: `CWF::Versioning::base_path_status` (D5)
- [ ] Move the ladder out of `base_path_checked` (`Versioning.pm:231–284`) into
      `base_path_status($cfg)`. It returns a **hashref**, never a list. A list would
      evaluate to the rejected value in scalar context. This supersedes the list form in
      c- Interface Design.
      - `{ state => 'silent', why => undef }`: a non-hash `$cfg`, an absent
        `directory-structure`, or an absent, null or empty `base-path`.
      - `{ state => 'silent', why => <token> }`: the wrong shape. The tokens are
        `directory-structure is not an object` and `base-path is not a string`. Because
        the ladder owns these, no caller re-checks the shape.
      - `{ state => 'rejected', why => $bad, shown => $shown }`, with `$shown` sanitised
        by the existing :272–276 code.
      - `{ state => 'valid', value => $bp }` otherwise.
- [ ] `base_path_checked($prefix, $consequence, $cfg)` keeps its signature, its
      `read_config` fallback, its return values and its exact message. It calls
      `base_path_status`, and on `rejected` it `warn`s the same line. Add
      `base_path_status` to `@EXPORT_OK`.
- [ ] The existing base-path tests in `t/versioning.t` and `t/fence-converged-sites.t`
      pass unchanged.

### Step 2: `derive_base_path` (D5, FR4)
- [ ] Add `my $DEFAULT_BASE_PATH = 'implementation-guide';` beside the `$EXIT_*`
      constants. The precedent is `CWF::ReportPreserve::_task_tree_name` (:577–585),
      but it can't be reused because it falls back on a *rejected* value too, and here a
      rejected value must drop the row. NFR3's divergence test keeps the two literals in
      step. Hoisting a shared constant would change ReportPreserve, which is outside
      this bug.
- [ ] `substitute_entry_lines($opts, $row, $entry)` calls each substitute with
      `$opts->{git_root}`. Update the one call at `main:1493`.
- [ ] `derive_base_path($git_root)`:
      - Read with `eval { read_json(CWF::Versioning::config_path($git_root)) }`.
      - Warn `gitattributes-entries: cannot use cwf-project.json (<token>); writing the
        implementation-guide entry`. Classify the read in the order `trunk_ref` uses
        (`Versioning.pm:104–113`):
        - a die: `unreadable`;
        - a hash: use it;
        - `is_not_object($data, $why)`: `not an object` (add `is_not_object` to the
          `CWF::IO` import list);
        - any other reason except `absent`: that reason token.
      - Never print `$detail` or `$@`.
      - Then branch on `base_path_status($cfg)->{state}`:
        - `valid`: return `value`;
        - `rejected`: call `base_path_checked($PROG, 'the .gitattributes entry is not
          written', $cfg)` so the shared message is printed once, then return undef;
        - `silent`: if `why` is defined, warn with it as the token above. Return
          `$DEFAULT_BASE_PATH`.

### Step 3: `_install_file` and deleting `apply_replace` (D2, Interface)
- [ ] Change the signature to `_install_file($opts, $id, $dest, $dest_rel, %a)`. It
      croaks unless `exists $a{bytes}`, and writes `$a{bytes}` with `write_bytes(...,
      mode => 0600)` as today. Add `use Carp qw(croak);`.
- [ ] Delete `apply_replace` (:554–614) and its `%STRATEGY` line (:133). Keep the
      `prompt_resolve` comment, because `apply_embedded_block` and `apply_tree_replace`
      still call it.

### Step 4: `apply_tree_replace` (D1–D4, FR1–FR3, FR5)
- [ ] **Guard**: for each pair from
      `claude_targets_unwritable($git_root, qw(.claude .claude/rules .cwf-rules))`,
      `log_error("$id: refused $rel: $reason")`. If any pair came back, return
      `$EXIT_PATH`. Add the function to the `CWF::ArtefactHelpers` import list.
- [ ] **Missing bundle directory**: the `-d $src_dir` check stays. On bootstrap a
      missing directory is a refusal (`$EXIT_PATH`, cause `missing`); on update it is
      warn-and-skip, as today.
- [ ] **Pass 1** runs over `sort keys %$files` and builds `(rel, bytes, on_disk)` items.
      Paths: `$src = $src_dir/<rel>` (under `source_root`) and `$dest = $dest_dir/<rel>`
      (under `git_root`). The two roots may differ, even on bootstrap.
      - **Name first**: refuse any `rel` that is empty, is `.`, or contains `/`, with
        `not a plain file name`. The guard only covers the three top-level directories,
        and `read_bytes` refuses a link only in the last path component.
      - Classify each file with **one `read_bytes` call** (no-follow), using its reason
        (`absent`, `symlink`, `not-regular` or another), not a separate `lstat`.
      - **On update**, read `$src` first:
        - `absent`: warn and skip, before `$dest` is touched (today's order, NFR5);
        - any other failure: refused.
        - Then read `$dest`. `absent` or `symlink` gives `on_disk = ''`; `not-regular`
          is refused with `destination is not a regular file`; any other failure is
          refused with D4's cause.
      - **On bootstrap**, read `$dest`, classified the same way and with the same
        refusals. Then read `$src`:
        - `symlink` or `absent`: the bytes checked are `$dest`'s. If `$dest` was
          absent or a symlink, refuse with `missing` or `is a symlink`, naming
          `.cwf-rules/<rel>`.
        - success: those bytes.
        - `not-regular`: refused, `not a regular file`.
        - any other failure: refused with D4's cause.
- [ ] Compare `_sha($bytes)` (the script's existing wrapper, :902) with the manifest.
      Don't add a new `Digest::SHA` import. On a mismatch, refuse with
      `content does not match the manifest (manifest=<m>, file=<f>)`.
- [ ] After any refusal, finish pass 1 so every cause is reported, then return
      `$EXIT_PATH`. Nothing has been written, not even `make_path`.
- [ ] **Pass 2**: on the first item that needs a write, and only when not a dry run,
      run `make_path($dest_dir)`. For each item:
      - skip it when `on_disk` equals `bytes`;
      - otherwise apply today's baseline / bootstrap-overwrite / prompt logic, but
        prompt with `prompt_resolve(..., _temp_diff_files($on_disk, $bytes))`;
      - install with `_install_file(..., bytes => $bytes)`.
- [ ] Refusal line format: `<id>/<rel>: refused <manifest path>: <cause>`. The
      manifest path is always that of the file whose bytes were read or hashed:
      - `$entry->{source}<rel>` for a source read;
      - `$entry->{dest}<rel>` for a destination read.

      That includes a content mismatch on the bootstrap fallback, which names
      `.cwf-rules/<rel>`, never the symlinked `.claude/rules/<rel>`. Never a link target.
      e- asserts the path for "source symlinked, destination present with the wrong
      content".

### Step 5: `apply_regenerate_symlinks` guard (D3)
- [ ] Before `make_path` (:943), run the same guard, with the same one-line refusals,
      and return `$EXIT_PATH`. The rest of the sub is unchanged.

### Step 6: `requires` (D7)
- [ ] Add `requires => 'cwf-rules-bundle'` to the `claude-rules-symlinks` row.
- [ ] In `main`'s manifest loop:
      - record `$rc_of{$row->{id}} = $rc` after each strategy;
      - before running a row, if its `requires` has a recorded non-zero rc, call
        `log_warn("$row->{id}: skipped: $row->{requires} was refused")` and skip it.
- [ ] The no-manifest branch (:1465–1474) is unchanged.

### Step 7: Docs and hashes
- [ ] Give the owner a scratch script that rewords `SKILL.md:72` to the two-way split:
      - a valid value is used;
      - a rejected value writes no entry, with a warning;
      - an absent, empty or unusable value writes `implementation-guide/** text=auto
        eol=lf`.
- [ ] Refresh the two `sha256` entries (`sha256sum`, then edit), and run
      `cwf-manage validate`.

### Step 8: Validation
- [ ] `prove -rQ t/` is green (run in the background, per the g- habit).
- [ ] The AC3 suites pass unchanged: `t/cwf-apply-artefacts.t` (existing cases),
      `t/security-review-changeset.t`, and the ReportPreserve tests.
- [ ] `cwf-manage validate` is OK.

## Code Changes
`apply_tree_replace`'s loop today reads the source with `-f` + `compute_file_sha256`.
That read follows a symlink to `''`, so the bootstrap mismatch is reported with an empty
digest (`cwf-apply-artefacts:662–670`). The change replaces it with Step 4's two passes. The
read primitive (`read_bytes`, no-follow) and the write primitive (`write_bytes`,
mode 0600) are both reused, so no new I/O code is added.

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

Run key: `252c53b3b177-1795021002`

### Security Review

**State**: no findings

Summary: rule-bundle reads do not follow symlinks and are checked against the manifest hash before anything is written, the symlinked-directory guard runs before any write, and refusals name the manifest path whose bytes were hashed, never a symlink target

### Improvements Review

**State**: no findings

Summary: the only change this round names the hashed file in refusal messages using paths the plan already has; every reused helper exists as cited and nothing removable remains

### Robustness Review

**State**: no findings

Summary: last round's fix is in, so a refused rule file is now named by the copy whose bytes were checked; the two-pass rules install, the symlink guard, the skip of the link step after a refused bundle and the base-path default all keep today's outcomes on the update path

### Misalignment Review

**State**: no findings

Summary: the only change since last round makes a rules-bundle refusal name the file whose bytes were actually hashed; the plan still reuses the existing digest helper, base-path ladder, directory guard and read and write helpers

### Best-Practice Review

**State**: no findings

Summary: the implementation plan follows the Perl best practices; each refusal now names the file whose bytes were actually checked, the install helper croaks without its bytes argument, and the base-path check returns a hashref, so a single-value call cannot yield a rejected value

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
Captured in `j-retrospective.md` § Key Learnings.
