# Install and upgrade release blockers - Implementation Plan
**Task**: 292 (bugfix)

## Task Reference
- **Tracker ID**: internal-292
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/292-install-and-upgrade-release-blockers
- **Template Version**: 2.1
- **Review Anchor**: 7af51fb824080e89010da97f10f5dcdcb30f07d0
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Implement D1–D6 of `c-design-plan.md` with tests, in an order that keeps every commit green.
**Gate**: owner decisions on OD3 (insert vs leave alone) and OD6 (refuse vs honour
end-to-end) are taken at the plan review before f- begins; Steps 4 and 6 below implement
the recommendation and change only if the owner picks the alternative.

**Pass 3** (Steps 8–12, owner-approved after Pass 2): an update that stops part-way
must be re-runnable, and the refusals it can predict must come before anything changes.
Checking the design turned up a live defect on the same path. The laydown replaces
`.cwf/install-manifest.json` before `cwf-apply-artefacts` reads it as the record of what
was installed. So every update compares `CLAUDE.md` against the *new* preamble's sha.
An untouched old block then reads as a user edit, and a non-interactive update aborts
after laydown. It is latent only because the preamble has not changed since Task 127;
it was measured with `task-292/baseline-exp.pl`: exit 0 with the old manifest, exit 1
with the new one.

**Owner decision (2026-10-03, recorded here).** This reverses the accepted limit at
`c-design-plan.md:107-114`, which judged a pre-laydown check not worth it and left the
deleted-clone `cwf_source` to BACKLOG. It adds one requirement for this pass: an update
that stops part-way is finished by re-running the same command. Steps 10–11 are the
design for it, and they are reviewed here.

**Pass 3 narrows the up-front checks** to the `cwf-apply-artefacts --dry-run` preflight.
The other candidates are now handled by re-running the update:
- an install.bash exit code meaning "refused, nothing changed";
- a `fix-security` check of the clone (it checks the installed tree, so it cannot be aimed
  at the clone before laydown);
- regular files at the link paths;
- an early sandbox check (already done before the clone).
Each of those fails safe, and the resume (Step 11) makes it recoverable.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

Each step: write the failing test(s) in the existing `t/` file named, make them pass,
refresh any touched `script-hashes.json` entry, `prove` that file, then the next step.
`prove -r t/` and `cwf-manage validate` at the end of f-.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/ArtefactHelpers.pm` — new exported `claude_targets_unwritable` (D4).
- `.cwf/scripts/command-helpers/cwf-claude-settings-merge` — start-of-run refusal (D4).
- `.cwf/scripts/cwf-manage` — `cmd_update`: predicate before `$update_in_progress`
  (D4); `git add -f -- .cwf/version` after `write_version_file` on read-tree (D1).
- `scripts/install.bash` — `check_prerequisites` bash predicate (D4); `post_install`:
  `fix-security` clamp (D2), stage `.cwf/version` on read-tree (D1); comment at `:270`.
- `.cwf/scripts/command-helpers/cwf-apply-artefacts` — `apply_embedded_block`: marker
  shape check; sha-gated insert in both branches; `keep` opt-out; log line (D3).
- `.cwf/scripts/command-helpers/template-copier-v2.1` — `construct_destination` base-path
  refusal (D5).
- `.cwf/scripts/command-helpers/context-manager.d/version` — pool-derived version,
  ungated required fields, one JSON version field (D6).
- `.cwf/scripts/validate-migration.sh` — **deleted** (D6).
- `.cwf/scripts/migrate-v1-to-v2.sh` — reword the two references at `:320-327` (D6).

### Supporting Changes
- `.cwf/security/script-hashes.json` — refresh every edited entry; remove
  `validate-migration.sh`.
- `.cwf/lib/CWF/Versioning.pm` — `:109-116` comment: copier no longer a reader of the
  key's value beyond refusal.
- `.cwf/docs/sandboxing.md` — § Limitations bullet (FR5).
- `INSTALL.md` — link to that bullet from install and update sections; one line on
  `.cwf/version` staging (D1).
- `CWF-PROJECT-SPEC.md:82` — task tree fixed at `implementation-guide`.
- `.cwf/docs/reference/cwf-markdown-reader.md:379` — the `context-manager.d/version`
  row justifies its presence lint by "runs only on a v2.0 file"; rewrite it for the
  ungated check (why the Task Reference check still cannot misfire on any version) and
  fix the line citation. Hash-tracked if listed ⇒ refresh.
- `BACKLOG.md` — close/narrow six entries; add the "honour base-path end-to-end" residue
  (FR8). (The `file://` cwf_source entry was added at c-.)
- Tests: `t/artefacthelpers.t`, `t/cwf-claude-settings-merge.t`, `t/cwf-manage-update.t`,
  `t/install-bash-read-tree.t`, `t/install-bash-reinstall.t`, `t/cwf-apply-artefacts.t`,
  a new `t/template-copier-base-path.t` (the existing `template-copier-*.t` files are
  split per concern), a new `t/context-manager-version.t` (no test exists for it).

- **Deletes**: $CIG_SOFTWARE_VERSION, $EXPECTED_TEMPLATE_VERSION, validate-migration.sh

### Pass 3 changes
- `.cwf/scripts/command-helpers/cwf-apply-artefacts`:
  - `load_manifests` reads the installed baseline from HEAD (Step 8);
  - `--dry-run` writes nothing in any strategy (Step 9);
  - the marker refusal names the marker text, the line numbers and the fix (Step 9).
- `.cwf/scripts/cwf-manage` `cmd_update`:
  - runs the clone's `cwf-apply-artefacts --dry-run` before laydown, through a
    generalised `run_apply_artefacts` (Step 10);
  - writes and reads the resume marker; `read_version_file` gains a parse-from-string
    core so the pre-update version can be read from HEAD (Step 11);
  - the `die_msg` banner says to re-run (Step 11).
- `INSTALL.md` § "Recovering an install stuck on an old `cwf-manage`": the re-run rule,
  and the manual restore for an update driven by a pre-292 `cwf-manage`.
- `BACKLOG.md`: narrow the "`cwf_source` left pointing at a deleted clone" entry.
- `.cwf/security/script-hashes.json`: the two scripts.
- Tests:
  - `t/cwf-apply-artefacts.t`;
  - `t/cwf-manage-update-end-to-end.t` (resume, preflight, preamble change);
  - `t/lib/CWFTest/Fixtures.pm` gains `reseal`, moved from `t/install-bash-reinstall.t`,
    which then imports it.

## Implementation Steps
### Step 1: D4 predicate in Perl
- [ ] `claude_targets_unwritable($git_root, @rel)` — one rule set, implemented identically
      in the bash twin (Step 2). For each rel, in order:
      - **symlink** (`-l`) ⇒ refuse, reason "is a symlink" — the install would write
        through it (symlinks into `.claude/skills`, a rename that replaces a linked
        `settings.json`), so a linked target is not ours to write. Both twins test this
        first (`-l` / `[[ -L ]]`).
      - **exists** ⇒ refuse on kind mismatch (`settings.json` must be a regular file, the
        rest directories), or if not writable.
      - **absent** ⇒ walk up to the nearest existing ancestor (stopping at `$git_root`);
        refuse if it is not a directory or not writable. A repo with no `.claude/` at all
        is the ordinary fresh-install case and must pass.
      - **Writability must ask the kernel, not the mode bits.** Measured in this session
        (`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-292/wtest.pl`): on
        the sandbox's read-only bind mount, Perl's default `-w` reports
        `.claude/settings.json` *writable*; under `use filetest 'access'` it reports *not*.
        So the writability test is `-w $path` (by name — the pragma cannot use `_`) inside
        a `use filetest 'access'` scope; `lstat` is used only for the symlink and kind
        tests. bash `[[ -w ]]` already uses `access(2)`.
      Returns `[rel, reason]` pairs in list order. Export it.
- [ ] Shared message builder in the same module (`claude_targets_message(@pairs)`), so
      the two Perl callers print identical text; each path shell-quoted, with its reason.
- [ ] Tests (`t/artefacthelpers.t`): writable tree ⇒ empty; **no `.claude/` at all ⇒
      empty**; `chmod 0400` settings ⇒ refused; non-regular `settings.json` (fifo or dir)
      ⇒ refused; symlinked `.claude/skills` and symlinked `settings.json` ⇒ refused;
      absent target under a `0500` `.claude` ⇒ refused. Skip the mode cases when running
      as root. A read-only bind mount cannot be built unprivileged, so that case is a
      g-phase check run inside this sandboxed session, against the real
      `.claude/settings.json`, for both twins.

### Step 2: D4 callers
- [ ] `cwf-claude-settings-merge`: call with `.claude`, `.claude/settings.json` before
      any read-modify-write; on non-empty, print message, exit non-zero, write nothing.
- [ ] `cwf-manage cmd_update`: call with the full list right after
      `validate_settings_parseable` (before `check_clean_tree` and `:522`); `die_msg`
      while `$update_in_progress` is still 0, so no partial-state banner.
- [ ] `install.bash` `check_prerequisites`: bash loop over the same five paths with the
      same rules in the same order (`-L`, then `-e` with `-f`/`-d` and `-w`, else nearest
      existing ancestor `-d` and `-w`), all quoted; `die` with the same text. Placed
      **after** the "must run from git root" check (`:72-76`, the paths are relative) and
      **after** the existing-install exit 3, so that refusal is unchanged. Comment naming
      the Perl twin, and vice versa.
- [ ] Tests: settings-merge with a `0400` settings ⇒ non-zero, message names sandbox and
      contains no "disable"/"dangerouslyDisableSandbox"/allowlist advice, file
      byte-identical. `cwf-manage update` in a fixture with `0500` `.claude/skills` ⇒
      refused, `.cwf/` untouched, no "partial state" text. `install.bash` fresh install
      with `0400` settings ⇒ refused before clone, tree untouched; then `chmod` back and
      re-run the same command ⇒ complete install (FR4's re-run-from-state-left).

### Step 3: D1 + D2 in install.bash and cwf-manage
- [ ] `post_install`, after the agent-scope seed: run `.cwf/scripts/cwf-manage
      fix-security`; non-zero ⇒ `die` naming `fix-security` and the `CWF_FORCE=1`
      reinstall.
- [ ] After the `.cwf/version` write: `if [[ "$CWF_METHOD" == read-tree ]]; then git add
      -f -- .cwf/version || die "...";`.
- [ ] `cmd_update`: after `write_version_file`, when `$laydown_method eq 'read-tree'`,
      `CWF::Common::capture_git({ chdir => $git_root, ... }, 'add', '-f', '--',
      '.cwf/version')` per `docs/conventions/perl.md` § "Capturing git" (the process has
      already `chdir`ed back to the caller's cwd at `:560`, so a bare `system` would run
      in the wrong directory); non-zero ⇒ `die_msg`.
- [ ] One-line comment at `install.bash:270` (raise-then-clamp).
- [ ] Tests (`t/install-bash-read-tree.t`, `t/install-bash-reinstall.t`):
      - fresh install, both methods, under `umask 0077` and `0022` ⇒ `cwf-manage validate`
        reports no permission violation; no laid-down mode exceeds its pre-clamp mode;
      - commit an install (incl. `.cwf/version`), force-reinstall read-tree ⇒ `git status
        --porcelain -- .cwf/version` shows a staged entry, never `D ` + `??`;
      - same with `.cwf/version` in `.gitignore` ⇒ still staged, install succeeds;
      - copy method ⇒ `.cwf/version` tracked-modified, unchanged behaviour.
      - `t/cwf-manage-update.t`: after update on read-tree, `.cwf/version` staged with the
        final content; `exact` call-site test still passes unchanged.

### Step 4: D3 in cwf-apply-artefacts
- [ ] Marker-shape check at the top of `apply_embedded_block`: count both markers; allow
      0/0 or 1/1 with start before end; else `log_error` with counts and return the
      existing abort status.
- [ ] No-block decision at **one point**, immediately after legacy detection (`:715`),
      before the manifest branches split — not two edits in the two branches. When
      `!defined $on_disk_block`, the outcome is this table (`sha` = the entry carries a
      non-empty `sha256`, which by then has matched — a mismatch already returned
      `EXIT_PATH` at `:698`):

      | installed entry | sha | `CWF_UPGRADE_RESOLVE` | outcome |
      |---|---|---|---|
      | no  | yes | unset / new / abort / keep | insert silently (today's bootstrap behaviour; `keep` does not apply — there is nothing on disk to keep, and a first apply must not yield no preamble) |
      | yes | yes | unset / new / abort | insert, log "no CwF block in CLAUDE.md; inserted (set CWF_UPGRADE_RESOLVE=keep to leave it out)" (`abort` governs conflicts; this is not one) |
      | yes | yes | keep | leave container byte-identical, log "kept marker-less" |
      | either | no | any | fall through to `prompt_resolve` (no unverified, unprompted write of agent instructions in either branch — this changes the bootstrap branch, which today inserts silently; shipped entries always carry a sha) |

      With that in place the `!defined $on_disk_block` arm of `:741` is unreachable;
      narrow `:741` to the `eq ''` case it still serves, with a one-line comment.
- [ ] Tests (`t/cwf-apply-artefacts.t`): one subtest per table row (resolve values
      enumerated), each asserting outcome, exit code, log line and that text outside the
      markers is byte-identical; no `CLAUDE.md` ⇒ created with block; lone start, lone
      end, two pairs, end-before-start ⇒ abort status, container byte-identical; divergent
      block ⇒ still prompts (`=abort` ⇒ abort).

### Step 5: D6 template version
- [ ] `context-manager.d/version`: `$CURRENT = template_version("$FindBin::Bin/../../../templates/pool/a-task-plan.md.template")`
      (verify the relative depth against the existing `use lib` line); undef ⇒ exit 1
      naming the path. Replace both constants; drop `cig_software_version` from JSON and
      the "CIG Software Version" text line (print `Current Template Version`); drop the
      `eq "2.0"` gate on the required-fields check.
- [ ] Delete `validate-migration.sh` + its hash entry; reword `migrate-v1-to-v2.sh:320-327`
      to drop the reference.
- [ ] Tests (`t/context-manager-version.t`, new): v2.1 task file ⇒ exit 0, no
      "Warning"/"Upgrade"; v2.0 file ⇒ exit 3 advising 2.1; malformed header ⇒ reported;
      copy of `.cwf/{scripts,lib,templates}` into a tempdir with the pool bumped to 2.2 ⇒
      a 2.2 task exits 0 with no code change; pool template removed ⇒ exit 1 naming it.

### Step 6: D5 template-copier
- [ ] `construct_destination`: first check `ref` on both parent keys —
      `directory-structure` and legacy `directory_structure`, if present, must be hashes,
      else refuse naming the key (today `:286` dies under strict refs with exit 255 on a
      string parent; `base_path_checked` guards the same way at `Versioning.pm:149`).
      Then read `{'directory-structure'}{'base-path'}` (raw) and
      `{directory_structure}{base_path}` (legacy). Order: legacy non-default ⇒ refuse;
      raw non-scalar ⇒ refuse; raw defined, non-empty, ≠ `implementation-guide` ⇒ call
      `base_path_checked('template-copier', 'task not created', $config)`; empty return ⇒
      refuse (helper printed the sanitised reason), else refuse as unsupported. All
      refusals `exit 2` via `die_msg`. **The parent-key, legacy and non-scalar refusals
      name the key only, never the value** — those values have not passed the allowlist.
      Only the "unsupported" refusal echoes a value, and only after the allowlist. The
      base keeps today's shape: `"$root/implementation-guide"` when a git root exists,
      the relative path outside git (`:287-288`).
- [ ] Tests (`t/template-copier-base-path.t`): key absent ⇒ task created and resolvable
      by `CWF::TaskPath::resolve_any`; `implementation-guide` ⇒ same; `docs-tree` ⇒
      refused, no directory; `../x`, `.claude/x` ⇒ refused with the helper's reason, no
      directory; array value ⇒ refused; `directory-structure` a string ⇒ refused, exit 2
      (not 255); legacy snake_case `other` ⇒ refused naming the hyphenated key; for the
      legacy and non-scalar cases assert the value does **not** appear in the output;
      subtask under a default parent ⇒ created.

### Step 7: Docs, BACKLOG, hashes, full suite
- [ ] `sandboxing.md` § Limitations bullet; `INSTALL.md` links + `.cwf/version` line;
      `CWF-PROJECT-SPEC.md:82`; `Versioning.pm` comment.
- [ ] BACKLOG: entry 297 R5 (`.cwf/version` restage + sandbox-off → done; runbook
      residue stays), 511, 1689, 3664, 1888 (→ narrowed; new residue entry "honour
      `directory-structure.base-path` end-to-end", naming the three callers that still
      honour it), 11168 — closed with "Delivered by Task 292".
- [ ] Refresh every touched hash; chmod edited hashed scripts back to recorded modes;
      `cwf-manage validate` OK; `prove -r t/` green.

### Step 8: installed baseline from HEAD (cwf-apply-artefacts)
- [ ] In `load_manifests`, outside `--bootstrap-init`, take the installed manifest from
      HEAD. Run every read through `CWF::Common::capture_git({ chdir => $git_root, stderr
      => 'discard' })`:
      - **Not a work tree, or no HEAD commit** (`rev-parse --verify --quiet HEAD` fails) ⇒
        use the on-disk file, as now.
      - **Path absent at HEAD** (`ls-tree --name-only HEAD -- .cwf/install-manifest.json`
        prints nothing: an untracked or pre-manifest `.cwf/`) ⇒ use the on-disk file.
      - **Present at HEAD** ⇒ read `cat-file blob HEAD:./.cwf/install-manifest.json` and
        decode it with `JSON::PP`. A failed read or bad JSON ⇒ `log_error` naming HEAD's
        manifest, and exit `$EXIT_ABORT`. Never fall back here: the fallback is the
        defective new manifest.
      `./` resolves the path against `$git_root`, not against an enclosing repo's top
      level.
- [ ] Why HEAD is the right record: `check_clean_tree` requires `.cwf/` to match HEAD when
      an update starts, and the D12 pin checks the on-disk copy against `.cwf/version`. So
      HEAD holds the validated pre-update manifest. It still does after laydown, and on a
      resume, which Step 11 allows only while HEAD has not moved.
- [ ] The helper is the *target* version's own copy (`run_apply_artefacts` runs the
      laid-down one), so this fix takes effect on the first update to 292, even when a
      pre-292 `cwf-manage` drives it.
- [ ] The existing schema-version check applies to the HEAD manifest unchanged.
- [ ] Tests (`t/cwf-apply-artefacts.t`):
      - HEAD holds the old manifest, the new one is on disk, the old block is untouched ⇒
        exit 0, block replaced, no prompt text;
      - same with the block user-edited ⇒ conflict (exit 1 without a TTY);
      - a corrupt manifest committed at HEAD ⇒ exit 1 naming it, container unchanged;
      - a repo with the manifest untracked, and no repo at all ⇒ on-disk used (the
        existing tests cover the second).

### Step 9: dry-run writes nothing, and the marker message (cwf-apply-artefacts)
- [ ] Guard every write under `--dry-run`:
      - `make_path` in `apply_tree_replace` (`:623`);
      - `make_path` (`:887`) and both `unlink`s (`:894`, `:923`) in
        `apply_regenerate_symlinks`.
      `prompt_resolve` is unchanged: Step 10 decides prompting for the preflight.
- [ ] The marker refusal at `:707-715` names:
      - each marker's text and the line numbers of each occurrence;
      - the allowed shapes: one of each with the start first, or neither, in which case
        CwF inserts its block;
      - the fix: "remove the extra marker lines (a marker quoted as an example counts),
        then re-run". It also says "`CLAUDE.md` was not changed".
      No function is shared; there is one caller.
- [ ] Tests:
      - dry run over a fixture where every strategy has work to do (missing `.gitignore`
        line, absent `.cwf-rules/` and `.claude/rules/`, a broken and a wrong-target
        `cwf-*` link, a changed block) ⇒ every file, link and directory under the root is
        byte-identical before and after;
      - dry run, no TTY, a divergent block ⇒ exit 1;
      - for each bad shape, the message carries the marker text and the line numbers.

### Step 10: preflight in cmd_update
- [ ] Generalise `run_apply_artefacts` to take the helper's root, extra arguments and the
      exit codes it accepts.
      - It decodes the status the way the install.bash call at `:569-571` does: `-1` is a
        failed spawn, a signal is a kill, and only a normal exit with an accepted code
        passes.
      - It returns the outcome, and the caller picks the message.
      - The existing laydown call keeps its message and its accepted set `{0}`.
- [ ] Insert after the checkout (`:525`) and before the resume marker and
      `$update_in_progress = 1`. If `$clone_dir/.cwf/scripts/command-helpers/cwf-apply-artefacts`
      is executable, run it as `($git_root, $clone_dir, '--dry-run')`, accepting `{0, 2}`
      (2 means the source has no manifest, which is not a refusal).
- [ ] **Prompting.** When `CWF_UPGRADE_RESOLVE` is unset and STDIN and STDOUT are both TTYs,
      run the child with `CWF_UPGRADE_RESOLVE=keep`, after logging "conflicts are asked
      about during the update itself".
      - Otherwise pass the environment through, so without a TTY a conflict still refuses
        and `abort` still aborts.
      - This sits in `cmd_update` rather than in the helper, so it also covers a rollback
        to a pre-292 helper that has `--dry-run` but would prompt.
- [ ] **On failure**, while the flag is 0:
      - a fresh run says "pre-update check failed (cwf-apply-artefacts exit N); nothing was
        changed. Fix the cause above and re-run.";
      - a resumed run says "the update that stopped part-way is still on disk; fix the cause
        above and re-run, or restore per INSTALL.md".
- [ ] An older target without the helper skips the check, which leaves today's behaviour.
- [ ] **Trust.** The preflight runs the clone's code before laydown. That is the same source
      the laydown runs anyway (`install.bash` from the clone), so no new trust is added.
      It does run before the copy method's symlink-escape guard. That is accepted:
      - the dry run only reads the clone;
      - it logs artefact ids and repo-relative paths, never content;
      - with a TTY it shows no diff, because `keep` is set.
- [ ] Tests (e2e):
      - consumer `CLAUDE.md` with two start markers, `update` with `CWF_UPGRADE_RESOLVE`
        unset ⇒ exit 1, message with line numbers, `git status --porcelain` empty,
        `.cwf/E2E-MARKER` still the old version, no marker, no banner;
      - unit: a helper killed by a signal is not accepted (stub that kills itself).

### Step 11: resume marker (cmd_update)
- [ ] **Path**: `git rev-parse --path-format=absolute --git-path cwf-update-in-progress`,
      run in `$git_root`. It is not wiped by the laydown, not shown by `git status` and
      never committed.
- [ ] **Content**: one line, `resume_head=<40-hex HEAD sha>`.
      - It is a marker only. Nothing in it chooses a source or a ref, so a forged marker
        can at most claim a resume, and the checks below bound what a claim can do.
      - Written with `CWF::ArtefactHelpers::atomic_write_text($path, $line, mode =>
        0600)`, just before `$update_in_progress = 1`, unless a valid marker already
        exists.
- [ ] **Read** it at the very start of `cmd_update`, before `read_version_file`. Install.bash
      may have removed `.cwf/version` or rewritten it with the deleted clone as source:
      - **Absent**: as now.
      - **A symlink, unreadable, or not exactly one `resume_head=<40 hex>` line**:
        `die_msg` naming the file and "remove it to start afresh", while the flag is 0.
      - **`resume_head` ≠ HEAD**: warn "discarding a stale resume marker from an update at
        <sha>", remove it, run as normal. The user committed since, so the tree is theirs
        again and the clean-tree check protects it.
      - **`resume_head` = HEAD, the four directories clean against HEAD** (the
        `check_clean_tree` test, run without dying): nothing to resume. Remove the marker
        and run as normal. This covers a user who restored by hand and never committed.
      - **`resume_head` = HEAD, the four directories dirty**: resume.
        - Log "resuming the update that stopped part-way".
        - Take `%v` from `HEAD:./.cwf/version` (`capture_git`, parsed by the
          `read_version_file` core, which now takes the text). That is the pre-update file,
          with the real `cwf_source`, the original `cwf_method` and the pin.
        - If `.cwf/version` is not at HEAD (a consumer that ignores it), refuse:
          `die_msg("cannot resume: .cwf/version is not committed; restore per
          INSTALL.md")`.
        - Replace `validate_install_manifest_sha` with the same check against HEAD's
          manifest blob.
        - Skip `check_clean_tree`: the dirt is this update's own laydown, which the re-run
          lays down again in full.
        - Take `$method` and `$source` from this `%v`, so `CWF_SOURCE` still overrides as
          `resolve_source` does today.
        - Everything else runs as normal: the ref argument, the clone, the preflight, the
          full laydown and every later step.
- [ ] **Remove** it once `.cwf/version` is written and staged. If `git add` fails, still
      remove it, because the update is complete.
- [ ] **Banner** (`die_msg` when `$update_in_progress`): replace the reinstall advice
      with:
      ```text
      The update stopped part-way. Fix the cause above, then re-run the same
      `cwf-manage update` command; it redoes the update from the laydown.
      ```
      Keep one line pointing at INSTALL.md for a tree too damaged to run `cwf-manage`.
- [ ] **Manual path (INSTALL.md, not coded)**: restore the four directories from HEAD,
      then re-run. It covers two cases:
      - an update driven by a pre-292 `cwf-manage`, which writes no marker;
      - a laydown that died before `cwf-manage` was laid down again.
      After the restore the tree is clean, so the marker (if any) is discarded and the
      re-run is an ordinary update.
- [ ] Tests (e2e):
      - **Failure before the version write.** v0.0.2's `install.bash` is the real one with
        `exit 7` inserted before `cat > .cwf/version`, so `.cwf/version` is absent.
        - The update fails, the banner says re-run, and the marker exists.
        - `update v0.0.3` (good) succeeds and names the resume.
        - The marker is gone. `.cwf/version` has the real `cwf_source` and the pin.
          `validate` passes.
      - **Failure after the version write.** The real installer runs, then `exit 7`; the
        on-disk version has a `file://` source. A re-run succeeds with the real source.
      - **Clean tree with a marker.** Fail as above, restore the four directories from
        HEAD, edit nothing, re-run ⇒ marker discarded; ordinary update succeeds.
        Separately, after the restore, dirty one `.cwf/` file and remove the marker by
        moving HEAD (commit an unrelated file) ⇒ the clean-tree check refuses.
      - **Stale marker** (`resume_head` an old sha) ⇒ warned, removed, normal run.
      - **Forged marker**: `resume_head` = HEAD and `.cwf/version` on disk edited to
        another `cwf_source` (dirty) ⇒ the clone comes from HEAD's source. With HEAD's
        manifest not matching the pin ⇒ refused before the clone.
      - **Malformed marker** (truncated, a symlink) ⇒ refused before any change.
      - **The preamble changes in v0.0.2** (template, manifest sha and both resealed).
        `update` with `CWF_UPGRADE_RESOLVE` unset ⇒ success, new block in `CLAUDE.md`,
        no conflict text. This is Step 8's end-to-end proof.
      - The Task 156 banner test now asserts the re-run text.

### Step 12: docs, BACKLOG, hashes, suite
- [ ] INSTALL.md recovery section: the re-run rule, the manual restore-then-re-run path
      (Step 11), and the existing reinstall fallback. The banner's INSTALL.md line points
      at it.
- [ ] BACKLOG:
      - the `cwf_source`/deleted-clone entry → narrowed: a re-run now restores the real
        source, so only an abandoned update leaves it;
      - the robustness advisory "marker check after laydown" → closed by Step 10.
- [ ] Hashes for the two scripts, perms restored, `validate` OK, `prove -r t/` green.

## Code Changes
Shapes are fixed by the design; the two non-obvious ones:

```perl
# cwf-apply-artefacts — marker shape, before _split_block
my $n_s = () = $current =~ /\Q$marker_s\E/g;
my $n_e = () = $current =~ /\Q$marker_e\E/g;
unless (($n_s == 0 && $n_e == 0)
     || ($n_s == 1 && $n_e == 1 && index($current, $marker_s) < index($current, $marker_e))) {
    log_error("$id: $entry->{container} has $n_s start / $n_e end CwF markers; repair by hand");
    return $EXIT_ABORT;
}
```

```bash
# install.bash check_prerequisites — twin of CWF::ArtefactHelpers::claude_targets_unwritable
for t in .claude .claude/settings.json .claude/skills .claude/rules .claude/agents; do
    if   [[ -L "$t" ]]; then bad+=("$t (is a symlink)")
    elif [[ -e "$t" ]]; then ... kind (-f / -d) then -w ...
    else a="$(dirname -- "$t")"; while [[ ! -e "$a" ]]; do a="$(dirname -- "$a")"; done
         [[ -d "$a" && -w "$a" ]] || bad+=("$t (cannot be created)"); fi
done
```

```perl
# ArtefactHelpers — writability asks the kernel; the default -w reads mode bits only
{ use filetest 'access'; push @bad, [$rel, 'not writable'] unless -w $abs; }
```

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

## Plan Review — implementation

Plan revision reviewed: `6a60f07388050c2b2f47cc7090f46f785fa3bbbd`
Run key: `6a60f0738805-1791068594`

This round reviewed the Pass 3 material (Steps 8–12). The previous round
(`c524176cc5f2-1791030441`) reviewed Steps 1–7, and its findings are applied above.

Mechanical check: unchanged from the previous round, plus two `path-advisory` hits that
are not defects: `task-292/baseline-exp.pl` is a scratch experiment, and
`.cwf/E2E-MARKER` is created by the e2e fixture.

### Security Review

**State**: findings

Summary: the resume record's stored version data decides which source the update clones and lets it skip the clean-tree and manifest-pin checks, gated only by a HEAD sha anyone can forge, so a file git status never shows can silently redirect an update; derive it from the committed version file instead

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/plan-reviews/implementation/6a60f0738805-1791068594/security.md`

### Best-Practice Review

**State**: findings

Summary: the resume-path manifest read silently falls back to the defective laid-down manifest when the HEAD copy is corrupt, and the preflight's exit-2 exemption risks passing a signal-killed check if it decodes the status before testing it

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/plan-reviews/implementation/6a60f0738805-1791068594/best-practice.md`

### Improvements Review

**State**: findings

Summary: the dry-run no-prompt change belongs in cwf-manage, which can set CWF_UPGRADE_RESOLVE=keep for the preflight child, so it also covers rollback to older helpers; the resume and preflight work reverses a design-phase decision that no earlier phase records

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/plan-reviews/implementation/6a60f0738805-1791068594/improvements.md`

### Robustness Review

**State**: findings

Summary: a failure before install.bash rewrites the version file can't be resumed (the version file is read before the resume record); a record left by an abandoned update turns off the clean-tree check indefinitely; a damaged record is trusted; the dry-run preflight still creates and removes .claude/rules symlinks; a corrupt HEAD manifest falls back silently to the new one

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/plan-reviews/implementation/6a60f0738805-1791068594/robustness.md`

### Misalignment Review

**State**: findings

Summary: the resume record is written with a raw O_EXCL sysopen the project already replaced with atomic_write_text because a truncated record is trusted forever; the record re-parses the version-file format instead of reusing read/write_version_file; the dry-run preflight hand-rolls a second helper invocation beside run_apply_artefacts

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/plan-reviews/implementation/6a60f0738805-1791068594/misalignment.md`

### Applied

- **Security 1.** The record is now a marker holding only `resume_head`. On resume, `%v`
  comes from `HEAD:./.cwf/version`, and HEAD's manifest is checked against its pin. If the
  version file was never committed, the update refuses to resume. Forged-marker tests are
  added. This overrides the improvements review's "keep `%v` in the record", which it
  weighed without the forgery case.
- **Security 2.** The preflight runs before the copy method's symlink guard. This is
  accepted, with the reasons given in Step 10.
- **Robustness 1–7.**
  - The marker is read before `read_version_file`.
  - A clean tree means nothing to resume.
  - A malformed marker is refused.
  - Every dry-run write is guarded, and a whole-tree byte-identity test is added.
  - The resumed-preflight failure gets its own message.
  - Only an absent HEAD path falls back.
  - The manual path is stated for both cases.
- **Best-practice 1.** Same fix as robustness 6.
- **Best-practice 2.** The generalised `run_apply_artefacts` accepts only a normal exit
  with an accepted code; a signal-kill test is added.
- **Improvements 1.** `cmd_update` sets `keep` for the preflight child when a TTY is
  present, and the `prompt_resolve` change is dropped.
- **Improvements 2.** The owner decision is recorded at the top of Pass 3.
- **Improvements 3.** The `fix-security` slip is corrected.
- **Misalignment 1.** The marker is written with `atomic_write_text`.
- **Misalignment 2.** `read_version_file` gets a parse-from-text core.
- **Misalignment 3.** `run_apply_artefacts` is generalised and used for both calls.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Executed in four f- passes. Passes 3 and 4 were driven by review findings (resume
marker and preflight; tamper refusal with the fix-security exit 3/1 split).

## Lessons Learned
Plans for the update path should list each child exit code and its meaning; the
missing exit-code contract between install.bash and fix-security cost a pass.
