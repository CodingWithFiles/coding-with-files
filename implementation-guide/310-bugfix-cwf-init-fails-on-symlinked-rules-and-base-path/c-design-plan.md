# cwf-init fails on symlinked rules and base-path - Design
**Task**: 310 (bugfix)

## Task Reference
- **Tracker ID**: internal-310
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/310-cwf-init-fails-on-symlinked-rules-and-base-path
- **Template Version**: 2.2
- **Review Anchor**: badf51ff138ab00b49215857e35096092f83dc60
- **Reviewers launched**: security,improvements,robustness,misalignment,best-practice

## Goal
Decide how `cwf-apply-artefacts` meets `b-requirements-plan.md` FR1–FR6: the rules
bundle verifies on an installed layout without reading through links, every bad bundle
state is refused before anything is written, and the `.gitattributes` entry splits only
on "was the value rejected?".

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/phases/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1 — Verify the bundle in place; never read through a link
- **Decision**: on `--bootstrap-init`, for each file the manifest lists for
  `cwf-rules-bundle`, choose the bytes to check by `lstat` of
  `.claude/rules/<name>`, without following it:

  | `.claude/rules/<name>` | Bytes checked | Then |
  |---|---|---|
  | symlink (any target) | `.cwf-rules/<name>` | nothing to write; `claude-rules-symlinks` repairs an off-target or dangling link, as today |
  | absent | `.cwf-rules/<name>` | nothing to write; `claude-rules-symlinks` creates the link |
  | regular file | that file | copy into `.cwf-rules/` as today (CwF's own checkout, pre-link layouts); the file itself stays a regular file (D7/3e) |
  | anything else (directory, FIFO, socket) | — | refused: not a regular file |

  Every read is `CWF::IO::read_bytes` with its default no-follow open
  (`O_NOFOLLOW|O_NONBLOCK`), so a FIFO is refused with `not-regular` and never blocks.
- **Rationale**: the installed layout already holds the pinned bytes as regular files in
  `.cwf-rules/`; `.claude/rules/*` only point at them, so there is nothing to copy, only
  bytes to check. Task 303's no-follow rule stays intact, no `%IO_BYTES_EXEMPT` entry is
  added, and the check-then-open race the round-2 security note raised does not arise.
- **Trade-offs**: a symlinked `.claude/rules/<name>` is not examined for *where* it points;
  that is the link step's job, and it already replaces any link whose `readlink` is not
  `../../.cwf-rules/<name>`. Rejected alternative, read-through with an in-repo bound: a
  new link-following read, an exemption entry, a resolve-then-open window, and FR2's
  three read-through cases to implement and test. **FR2's read-through-only cases
  therefore do not apply.** An off-target link stays in place until `claude-rules-symlinks`
  runs; if an earlier step fails, the run exits non-zero with it still there, and a re-run
  repairs it. CwF did not create such a link.
- **Unlisted names**: only manifest-listed names are checked. Other `cwf-*.md` regular
  files in `.claude/rules/` are untouched (TC-RS-3 unchanged).

### D2 — Verify all, then write
- **Decision**: `apply_tree_replace` becomes two passes over `sort keys %$files`.
  Pass 1 checks every listed file and keeps `(rel, bytes)`. It also `lstat`s each
  destination `.cwf-rules/<rel>`: anything that exists and is neither a regular file nor
  a symlink (which `write_bytes` renames over) is refused, so pass 2 cannot fail part-way
  on a directory there. Any refusal, including D3's guard refusals, returns `$EXIT_PATH`
  before pass 2, never `$EXIT_ABORT`: the main loop stops only on the latter (:1498), so
  `claude-md-preamble` and `git-hooks` still run (NFR5) and D7's skip stays reachable. Pass 2 runs today's on-disk / baseline / bootstrap-overwrite
  / prompt logic over every item, writing **the bytes pass 1 hashed**. For D1's symlink
  and absent rows the bytes checked are the destination's own, so today's
  `next if $on_disk_sha eq $new_sha` skips them; no per-item kind is kept.
  `make_path` for `.cwf-rules/` moves into pass 2, just before the first write, and
  never runs on a dry run, so a refused bundle leaves no new directory behind.
- **Rationale**: FR2's "nothing in `.cwf-rules/` changes when any listed file is
  refused", and NFR4's one read per file. `_install_file` takes the bytes, not a path, so
  there is no second read between check and write.
- **`apply_replace` is deleted** with its `'replace'` entry in `%STRATEGY` (owner
  decision, design round 2): no `@INVENTORY` row or test reaches it, so migrating its
  three `_install_file` calls would be untested edits. A future single-file-replace row
  restores it from history. The conflict prompt's show-diff option
  is given `_temp_diff_files($on_disk_bytes, $bytes)`, as `apply_embedded_block` already
  does, so the diff shown is of the bytes that would be installed.
- **Update path**: pass 1 on a clone yields only `copy` items; a missing source there stays
  warn-and-skip (NFR5). The one visible change is that a mismatch on a later file no
  longer leaves earlier files already written: strictly fewer writes, and the existing
  update tests (AC3) do not exercise a partial bundle.

### D3 — Reuse the existing directory guard
- **Decision**: call `CWF::ArtefactHelpers::claude_targets_unwritable($git_root,
  qw(.claude .claude/rules .cwf-rules))` at the top of `apply_tree_replace` and of
  `apply_regenerate_symlinks`, both modes; each `[rel, reason]` pair it returns is a
  refusal in D4's one-line form. `claude_targets_message` is **not** used here: its block
  says "under .claude/" and "Nothing was changed", which are false for `.cwf-rules` and
  mid-run, and its text is bound to a twin in `install.bash`. Listing each directory covers every link in the chain (each
  is at most two levels below the git root). No new helper.
- **Missing directories, per caller**: the helper passes an absent directory that can be
  created, so absence keeps today's outcomes:
  - `apply_tree_replace`: an absent `.cwf-rules/` is created in pass 2 (D2). An absent
    `.claude/rules/` on bootstrap is FR2's "bundle directory missing": today's `-d
    $src_dir` warn-and-skip becomes a refusal there; on the update path (a clone's
    source) it stays warn-and-skip (NFR5).
  - `apply_regenerate_symlinks`: an absent `.claude/rules/` is created as today (:943);
    an absent `.cwf-rules/` is "no rules" as today (:957–965).
- **Rationale**: `write_bytes` renames over a final-component link rather than writing
  through it, but a symlinked parent (`.claude/`, `.claude/rules/`, `.cwf-rules/`) is
  followed by both `write_bytes` and `symlink`/`unlink`. That is writing a destination
  through a link, which NFR4 already forbids, so the guard applies on the update path too.
  `cwf-manage update` already runs this helper on `.claude` and `.claude/rules` (:598);
  this adds `.cwf-rules` and the bootstrap path.
- **Trade-offs**: an adopter who symlinks `.claude/` to a dotfiles repository is now
  refused at bootstrap too, with a message naming the directory. The helper's writability
  check also refuses a read-only `.cwf-rules/`, which an in-place-only run would not have
  needed to write; consistent with the update path. The hooks step keeps its own guard:
  there an absent `.githooks/` or `.d` is normal and must be skipped, not refused, and the
  helper's writability and "cannot be created" outcomes would change its tested
  behaviour. Adopting the helper there is out of scope.

### D4 — Refusal messages
- **Decision**: one line per refusal, through `log_error`:
  `cwf-rules-bundle/<rel>: refused <manifest path>: <cause>`, where `<manifest path>` is
  the path the manifest records (`.claude/rules/<rel>` or `.cwf-rules/<rel>`), never a
  link target or file content. Causes map from `CWF::IO`'s reason vocabulary:
  `absent` → `missing`, `not-regular` → `not a regular file`, `unreadable` →
  `not readable (<errno text>)`, `symlink` → `is a symlink` (bootstrap: a symlinked
  `.cwf-rules/<name>`; update: a link in the clone); a digest mismatch →
  `content does not match the manifest (manifest=<sha>, file=<sha>)`, printed only when
  the read succeeded, so neither digest is ever empty. Directory guard and destination
  kind: `<id>: refused <rel>: <reason>`, with the helper's own reasons (`is a symlink`,
  `is not a directory`, `not writable`, `cannot be created`) or, for a destination,
  `destination is not a regular file`.
- **Rationale**: FR3; the skill appends the next step.

### D5 — base-path: one ladder, one new question
- **Decision**:
  - `CWF::Versioning` gains `base_path_status($cfg)` → `('valid', $bp)`,
    `('rejected', $why, $shown)` or `('silent')`. It holds the ladder now in
    `base_path_checked`, which becomes a thin wrapper (warn on `rejected`, return `$bp` on
    `valid`). Its interface and output are unchanged, so ReportPreserve and
    security-review-changeset are untouched. **`$shown` is sanitised inside
    `base_path_status`** (control characters stripped, capped at 60, the code now at
    :272–276) and is the only form of the rejected value it returns, so no caller can
    print the raw value.
  - `derive_base_path($git_root)` (passed `$opts->{git_root}` by `substitute_entry_lines`,
    not the cwd's root) reads the config itself with
    `CWF::IO::read_json(config_path($git_root))` inside an `eval` (no `versioning`
    requirement). A die, a failed read or a non-object becomes `{}`; for any reason other
    than `absent` it first `log_warn`s `gitattributes-entries: cannot use
    cwf-project.json (<reason>); writing the implementation-guide entry`, so a project
    with a custom base-path learns why it got the default. The same warning covers a
    config that reads but has the wrong shape: `directory-structure` present and not an
    object, or `base-path` present and not a string. `<reason>` is only a fixed token:
    `read_json`'s reason, `unreadable` for a die, or `not an object`,
    `directory-structure is not an object`, `base-path is not a string`. Never
    `read_json`'s detail or `$@`, which can quote raw config bytes (JSON::PP's
    `(before "…")`) to the terminal. It then asks
    `base_path_status`: `valid` → the value; `rejected` → warn with the shared message and
    return undef (row dropped, as today); `silent` → `'implementation-guide'`.
- **Rationale**: FR4's two-way split. The shared check already separates rejection (it
  warns) from silence (it does not); `base_path_status` exposes that line instead of
  copying the ladder. `read_config`'s `versioning` requirement stays for its other callers.
- **Default value**: a named constant in `cwf-apply-artefacts`. NFR3's divergence test
  calls `CWF::ReportPreserve::_task_tree_name` on a config with no base-path and compares.

### D7 — A refused bundle stops the link step
- **Decision**: the `claude-rules-symlinks` row gains `requires => 'cwf-rules-bundle'`.
  The main loop records each row's exit code. Only a **recorded non-zero** exit code of
  the `requires` row skips the dependent row, with `log_warn("claude-rules-symlinks:
  skipped: cwf-rules-bundle was refused")`, and the run still exits with the bundle's
  code. A `requires` row with no recorded result (skipped as "not found in source
  manifest") runs the dependent row as today. The no-manifest branch (`main:1465–1474`),
  which runs only derived rows, is unaffected.
- **Rationale**: the loop stops only on `$EXIT_ABORT` (:1498). Without this, the link
  step after a refused bundle would keep or create a link to the file the pin just
  refused, which Claude then loads.
- **Trade-offs**: on the update path, a bundle refusal now also leaves links unrepaired
  on that run; the run already exits non-zero.

### D6 — Docs
- `.claude/skills/cwf-init/SKILL.md:72` is reworded to the split. It is not
  hash-registered. The agent sandbox denies writes under `.claude/skills/`, so the edit
  is an owner step in f-.

## System Design

### Component Overview
- **`apply_tree_replace`** (`cwf-apply-artefacts`): guard → pass 1 verify → pass 2 apply.
- **`claude_targets_unwritable`** (existing, `CWF::ArtefactHelpers`): the directory guard.
- **`_install_file`**: takes the verified bytes.
- **`apply_regenerate_symlinks`**: gains the directory guard; skipped after a refused
  bundle (D7).
- **Main loop**: honours `requires`.
- **`derive_base_path`**: reads the config without `read_config`; three outcomes.
- **`CWF::Versioning::base_path_status`** (new): the ladder; `base_path_checked` wraps it.

### Data Flow (bootstrap)
1. `/cwf-init` → `cwf-apply-artefacts <root> <root> --bootstrap-init`.
2. `gitattributes-entries`: `substitute_entry_lines` → `derive_base_path` →
   `base_path_status` → value, default, or drop.
3. `cwf-rules-bundle`: guard → pass 1 per D1 → refuse, or pass 2 writes what differs.
4. `claude-rules-symlinks`: skipped if step 3 refused; else guard → repair links to
   `.cwf-rules/<name>`; regular files left.

## Interface Design
- `base_path_status($cfg)` — `$cfg` a hashref (required; no `read_config` fallback).
  Returns `('valid', $bp)` | `('rejected', $why, $shown)` (`$shown` sanitised) |
  `('silent')`. Exported alongside `base_path_checked`.
- `derive_base_path($git_root)` — value, the default, or undef (row dropped).
- `_install_file($opts, $id, $dest, $dest_rel, bytes => $bytes)` — today it is
  `($opts, $id, $src, $dest, $dest_rel, $old_sha, $new_sha)`; the two SHA arguments are
  unused and go. The bytes are a **named** argument, and a call without `bytes` croaks,
  so an unmigrated positional caller fails loudly instead of writing a path as content.
  With `apply_replace` deleted, three call sites remain, all in `apply_tree_replace`.
- `@INVENTORY` row key `requires => '<id>'` (D7).

## Constraints
- Perl core modules only; `use utf8;`. No new link-following read, so no
  `CWF::Validate::PerlConventions` exemption.
- Hashed files changed: `cwf-apply-artefacts`, `CWF::Versioning`; re-registered with
  owner-only modes.
- NFR5: the update path's observable behaviour changes only where D2, D3 and D7 say.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No: the bundle check and the base-path default.
- [ ] **Risk**: high-risk components needing isolation? No.
- [ ] **Independence**: separable? Yes; the owner asked for one task. 1 signal; no
      decomposition.

## Validation
- [ ] Design review completed
- [ ] Integration points verified

## Review: design

Run key: `843e6961d884-1795020199`

### Security Review

**State**: findings

Summary: the new warning for an unreadable project config may echo the JSON parser's error text, which quotes raw bytes from a committed file unsanitised to the terminal; print only the reason token or sanitise it like the rejected base-path value

Report: `implementation-guide/310-bugfix-cwf-init-fails-on-symlinked-rules-and-base-path/plan-reviews/design/843e6961d884-1795020199/security.md`

### Improvements Review

**State**: no findings

Summary: the dead replace strategy is now deleted, so the install-helper change touches three tested call sites; the round's additions (destination kind check, one-line guard refusals, config-read warning) are each a single check on an existing path

### Robustness Review

**State**: findings

Summary: a config that reads fine but has the wrong shape still silently writes the default gitattributes entry; the exit code for a refused rules bundle is unstated, and the abort code would also skip the later preamble and hooks steps

Report: `implementation-guide/310-bugfix-cwf-init-fails-on-symlinked-rules-and-base-path/plan-reviews/design/843e6961d884-1795020199/robustness.md`

### Misalignment Review

**State**: no findings

Summary: the design reuses the existing directory guard's reasons, the bytes-based diff helper and the single base-path ladder; deleting the unreachable single-file replace strategy removes dead code and adds no duplicate

### Best-Practice Review

**State**: no findings

Summary: the rules-bundle and base-path design follows the Perl and requirements best practices: the install helper takes the verified bytes as a required named argument, the base-path check returns tagged outcomes rather than special values, and an unreadable config is logged before falling back to the default

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
Captured in `j-retrospective.md` § Key Learnings.

## Review: Owner Choice (Re-review)

**State**: re-review

```text
round 7c065d27a6a8-1794990656 digest-of-round fe83f119ab67
digest 30af9e836d96
```
