# Install and upgrade release blockers - Design
**Task**: 292 (bugfix)

## Task Reference
- **Tracker ID**: internal-292
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/292-install-and-upgrade-release-blockers
- **Template Version**: 2.1
- **Review Anchor**: 11fd824be45eb255f97724f1950e54de9a992503
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Resolve OD1–OD6 and fix the shape of each of the six fixes against `b-requirements-plan.md`
FR1–FR8. **OD3 and OD6 are recommendations awaiting the owner** at the plan review the
owner asked for before exec; the rest follow from the requirements as tightened.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Architecture Choice
- **Decision**: six local fixes, each in the component that already owns the behaviour; no
  new helper, module or config key. One cross-cutting ordering change: `install.bash`
  refuses a non-replaceable `.claude/settings.json` **before** any destructive laydown.
- **Rationale**: the defects are independent and each owner already exists
  (`install.bash`, `cwf-manage`, `cwf-apply-artefacts`, `cwf-claude-settings-merge`,
  `template-copier-v2.1`, `context-manager.d/version`). R3: no part not needed.
- **Trade-offs**: the install gains a dependency on its own laid-down `cwf-manage`
  (D2) — accepted, it already depends on laid-down helpers (`:293`, `:314`).

### D1 — `.cwf/version` is staged by the read-tree method (OD1, FR1)
- Only `read-tree` has the defect: it `git rm --cached`s `.cwf/` (`install.bash:209`) and
  the source tree has no `.cwf/version`, so a previously committed copy becomes `D` in the
  index while the rewritten file is `??`. `copy` stages nothing and leaves a tracked file
  merely modified — consistent, unchanged.
- **Fix**: wherever the read-tree method writes `.cwf/version`, it stages it — the same
  rule it already applies to everything else it lays down ("staged, not committed").
  Two writers exist and both get it: `install.bash` `post_install` (after the write, when
  `CWF_METHOD=read-tree`) and `cwf-manage` `cmd_update` (after `write_version_file`, when
  `$laydown_method eq 'read-tree'`). The later write supersedes the earlier in the index.
- Staged with `git add -f -- .cwf/version`: after the `git rm --cached` the file is
  untracked, and a user who gitignored it (to silence the very `??` this fixes) would
  otherwise make plain `git add` refuse and kill the install under `set -e`. FR1 requires
  it tracked, so `-f` is the intent, not a workaround. A failed add is a `die` naming it.
- Untracked/ignored is ruled out by FR1 (the file carries `cwf_source` and the manifest
  tamper anchor).
- `INSTALL.md` states: read-tree stages the whole laydown including `.cwf/version`;
  copy leaves it for you to stage.

### D2 — Fresh install clamps with `cwf-manage fix-security` (OD2, FR2)
- `post_install` runs the laid-down `.cwf/scripts/cwf-manage fix-security` after the
  symlinks and settings merge (all recorded paths, `.claude/agents/*` included, exist by
  then) and before the `.cwf/version` write. Non-zero ⇒ `die` naming it: an unfixable
  entry on a fresh laydown is a missing file or sha mismatch, i.e. a corrupt install, and
  the version must not be recorded. The message names the recovery in full — run
  `cwf-manage fix-security` to see the unfixable entries, then reinstall with
  `CWF_FORCE=1` (without it `check_prerequisites` refuses because `.cwf/` exists).
- `fix-security` is the `clamp` mode — `actual & recorded`, sha-gated — so the install
  never raises a bit and `exact` keeps its single caller (`cmd_update`;
  `t/cwf-manage-update.t` call-site count unchanged).
- Task 268 measured that one `fix-security` makes a raw tree validate-clean under both
  umasks (BACKLOG entry 511, "New evidence").
- **`install.bash:270` (`chmod u+rx` on `.cwf/scripts`, copy method) is kept.** The two
  are not rival writers: `:270` *raises* `u+rx` so a script git checked out `100644` is
  executable at all; the clamp then *strips* everything above the recorded ceiling.
  Removing `:270` would leave such a file clamped to `0400`, not `0500`. Stated with a
  one-line comment at `:270`.
- On `cwf-manage update` the clamp is followed by `apply_exact_perms_or_die`; harmless.

### D3 — "No CwF block" inserts; a lone marker stops (OD3 — recommendation, FR3)
- **Recommend insert.** When neither marker is present and no legacy block is found,
  `apply_embedded_block` writes the block without prompting, in **both** manifest
  branches — **only when the entry carries a non-empty `sha256` that matched** at
  `:694-701`. That check is skipped for an entry without a sha; with no sha the path falls
  back to `prompt_resolve` as today, so the removed prompt is never the only gate in front
  of an unverified write of agent instructions. Today the
  installed-entry branch (`:730-737`) prompts because `''` ≠ the recorded sha. There is
  nothing on disk to overwrite, which is the BACKLOG entry's argument, and the downstream
  user resolved it with `=new`.
- **Consent / opt-out**: an explicit `CWF_UPGRADE_RESOLVE=keep` leaves the container
  alone (the existing variable, existing meaning: keep on-disk). The insert logs one
  line: `<id>: no CwF block in CLAUDE.md; inserted (set CWF_UPGRADE_RESOLVE=keep to leave
  it out)`. This is the "say so" FR3 requires; no new mechanism.
- **Owner alternative**: "leave alone and report" in the installed-entry branch (treat
  absence as deliberate removal). Rejected as default: CwF has no other record that the
  user removed it, and the downstream case wanted the insert.
- `CWF_UPGRADE_RESOLVE=new` behaves as today (insert); `=abort` governs conflicts only,
  and an insert into an empty container is not one, so it proceeds.
- **Owner note (OD3)**: with insert, a deliberately removed block returns on every
  upgrade, and the only opt-out (`keep`) is per-run and also keeps on-disk for every other
  conflict. A persistent per-artefact opt-out would be a new mechanism; not proposed here.
- **Marker shape**: before splitting, count the markers. Anything other than **zero of
  each** (→ "no block") or **exactly one of each with start before end** (→ normal
  split) — a lone marker, two starts, two pairs, end before start — ⇒ `log_error` naming
  the counts and that the container must be repaired by hand; return the existing
  abort status. Applies to both branches (the no-entry branch at `:741` would otherwise
  write a second pair, and `_split_block`'s non-greedy match would silently take the first
  of two pairs).
- **Accepted limit**: this refusal fires after laydown, inside `run_apply_artefacts`. On
  `cwf-manage update` that leaves the partial state every existing post-laydown abort
  leaves (e.g. `CWF_UPGRADE_RESOLVE=abort`), and `die_msg`'s existing partial-state banner
  names the recovery (fresh install with `CWF_FORCE=1`). Moving the check into a pre-laydown
  `cmd_update` preflight would need a new check mode on `cwf-apply-artefacts`; not worth it
  for a hand-damaged file. The pre-existing wart that a mid-update failure leaves
  `cwf_source=file://<deleted clone>` in `.cwf/version` is recorded in BACKLOG (FR8), not
  fixed here.
- A missing `CLAUDE.md` is already `''` (`:705`) ⇒ "no block" ⇒ insert; covered by test.

### D4 — Settings merge: preflight refusal, never a bypass (OD4, FR4, FR5)
- **Measured in this session**: under the Bash-tool sandbox `.claude/settings.json` is a
  read-only bind mount (`/proc/self/mountinfo`: `ro`), `test -w` is false, and `st_dev`
  equals the parent directory's — so "is it a mountpoint" is not detectable by `st_dev`,
  but "is it writable" is. An absent deny-path may be presented as a non-regular file.
- **The install writes more than `settings.json` under `.claude/`** (security review):
  `post_install` creates symlinks in `.claude/skills`, `.claude/rules` and
  `.claude/agents` (`install.bash:281-283`), and this session's sandbox denies writes to
  `.claude/skills` too. A check on `settings.json` alone would still let the laydown clear
  `.cwf/` and then die at the symlink step.
- **Predicate** ("`.claude/` target not writable"), over the fixed list `.claude`,
  `.claude/settings.json`, `.claude/skills`, `.claude/rules`, `.claude/agents`:
  - an existing target is refused if it is not writable, or if it is not of the kind
    expected (`settings.json` a regular file; the others directories) — an absent
    deny-path may surface as a character device;
  - an absent target is refused if its parent is not writable (a rename into place, or
    a `mkdir`/symlink, needs the **directory** writable — the file's own mode does not
    decide a rename).
  It also catches a user-set read-only file or directory, which is correct — same remedy.
- **One Perl home, one bash copy, checked before any write**:
  1. `CWF::ArtefactHelpers::claude_targets_unwritable($git_root, @targets)` returns the
     offending relative paths. Called by `cwf-claude-settings-merge` at start (targets
     `.claude`, `.claude/settings.json`) — refuse, nothing written; the rename-time `die`
     in `atomic_write_text` stays as the TOCTOU backstop, no fallback write.
  2. Called by `cwf-manage cmd_update` (full list) next to `validate_settings_parseable`
     (`:494`), **before** `$update_in_progress = 1` (`:522`) — so the refusal is not
     wrapped in `die_msg`'s "partial state, reinstall" banner, which would contradict
     "nothing was changed".
  3. `install.bash` `check_prerequisites` (`:56`, before the clone): the same predicate in
     bash for the fresh-install path, where no CwF Perl exists yet. On the update path it
     re-checks harmlessly.
  This is what makes FR4's "re-run works from the state left" hold: the state left is the
  untouched pre-install tree.
- One Perl and one bash copy — the bash one must run before any CwF code is on disk; each
  carries a comment naming the other.
- **Message** (user-addressed, each path shell-quoted, fixed list so no injection):
  `[CWF] ERROR: cannot write '<path>'[, …] — read-only to this process (Claude Code's
  Bash-tool sandbox protects it, or its file mode forbids writing). Nothing was changed.
  Re-run this same command from your own terminal, outside Claude Code.` No advice to
  disable the sandbox or widen the allowlist.
- **FR5**: one bullet in `.cwf/docs/sandboxing.md` § "Limitations" stating that
  install, upgrade and any hook (de)registration rewrite `.claude/settings.json`, which
  the sandbox protects, so those steps run from the user's own terminal; `INSTALL.md`
  links to it from its install and update sections. `sandboxing.md` is hash-tracked ⇒
  refresh in-diff.

### D5 — Task base path: refuse a non-default value (OD6 — recommendation, FR6)
- **Recommend refuse.** `template-copier-v2.1` `construct_destination` stops using the
  snake_case key and decides from the already-loaded config, passed to
  `base_path_checked` as `$cfg` (no second read, no copy of the ladder). Presence is the
  copier's own test, because the helper returns an empty list both for absent and for
  rejected:
  - `directory-structure.base-path` absent, JSON-null or `''`, or equal to
    `implementation-guide` ⇒ today's behaviour;
  - present but non-scalar (array/object) ⇒ refuse, exit 2, naming the key;
  - present, scalar, and `base_path_checked` returns empty (it has printed the sanitised
    reason; the caller's `$consequence` clause reads "task not created") ⇒ refuse, exit 2;
  - valid but ≠ `implementation-guide` ⇒ refuse, exit 2: `directory-structure.base-path
    '<value>' is not supported: every task reader looks in implementation-guide; remove
    the key or set it to implementation-guide; task not created`. (The value passed the
    character allowlist, so echoing it is safe.)
  - the legacy snake_case `directory_structure.base_path` present with a value ≠
    `implementation-guide` ⇒ refuse, exit 2, naming the hyphenated key — today that key is
    honoured, so silently dropping it would relocate a project's new tasks without a word.
- **Why not honour end-to-end**: `CWF::TaskPath::find_base_dir` (`:53-74`) hardcodes the
  tree, and `cwf-project.json` itself lives at `implementation-guide/cwf-project.json`
  (`Versioning.pm:104-107`) — honouring the key means moving the config's own location
  and every reader; a feature, not a release bugfix. The residue becomes a BACKLOG entry.
- `CWF-PROJECT-SPEC.md:82` updated to say the task tree is fixed at
  `implementation-guide` for now.
- **The other three `base_path_checked` callers** (`CWF::ReportPreserve`,
  `cwf-apply-artefacts:409`, `security-review-changeset`) keep honouring the key,
  deliberately: each acts in the safe direction on a tree that cannot now be created
  there — a `.gitattributes` entry for an empty path, a markdown discount over nothing, a
  report directory never reached because no task lives there. Changing them buys nothing
  for this release. The divergence is named in the residue BACKLOG entry ("honour
  `directory-structure.base-path` end-to-end"), so it is recorded, not a side effect.
- The `Versioning.pm:109-113` comment naming the copier's latent bug is updated.

### D6 — Template version: derive one, retire the other (OD5, FR7)
- `context-manager.d/version`: replace both pinned constants with one `$CURRENT`, read
  from the pool's `a-task-plan.md.template` (path resolved from `$FindBin::Bin`, like its
  `use lib`) with `CWF::WorkflowFiles::template_version`, which returns undef on an
  unreadable file or a missing field — **not** `get_template_version`, which defaults to
  `"1.0"` and would make every task read as mismatched. Undef ⇒ exit 1 naming the pool
  path. The task file keeps `get_template_version`, as today.
- The required-fields check (`:70-79`) drops its `eq "2.0"` gate and runs on every file:
  those three fields are required in v2.1 too, and the gate is the last pinned literal.
- JSON output: the two fields that would both carry `$CURRENT` collapse to one,
  `expected_version` (`cig_software_version` dropped; a repo-wide grep finds no reader of
  any of this helper's JSON fields — its one user is `cwf-extract` SKILL.md:44 prose).
  v2.0 files keep warning/exit 3 — now correctly advising 2.1.
- `validate-migration.sh`: **retire**. Its only reference is a comment in
  `migrate-v1-to-v2.sh:320-327` ("would call … in production"); it validates a v1→v2
  migration and requires `2.0`, which is false of every task since. Delete it and its
  `script-hashes.json` entry; reword the two `migrate-v1-to-v2.sh` comment/echo lines;
  refresh that file's hash.
- Completeness is a **one-off g-phase check, not a shipped test** (a standing grep gate
  would need an exemption list and misfire on legitimate literals): `git grep -nE
  '"2\.[0-9]"' -- .cwf/scripts`, each hit adjudicated in `g-testing-exec.md`. Known
  legitimate hits: the v1→v2 migration scripts (`migrate-v1-to-v2.sh`,
  `rollback-migration.sh`), whose literals name the migration's *target* format. Helper
  *names* containing `v2.0` (`context-inheritance-v2.0`, `status-aggregator-v2.0`) are not
  template-version checks. The behavioural tests (v2.1 clean, 2.2 fixture unchanged)
  are what catch a re-pinned literal.

### Security disposition (FR4 a–e)
- **(a) path/command injection**: every path in a new message or command is from a fixed
  list or has passed `base_path_checked`'s allowlist; bash predicate quotes every path.
- **(b) git command surface**: one literal `git add -f -- .cwf/version`, no interpolation.
- **(c) prompt-injection surface**: the CLAUDE.md insert writes only sha-verified
  shipped bytes (D3, no-sha ⇒ prompt); the D4 message is addressed to the user and
  carries no sandbox-disable advice.
- **(d) env vars**: `CWF_UPGRADE_RESOLVE` reused with its existing validation; none added.
- **(e) safe-here-risky-elsewhere**: install clamps with `clamp` only; `exact` keeps its
  single caller; no write route around a sandbox denial.

## System Design
### Component Overview
- **`scripts/install.bash`**: `.claude/` target predicate in `check_prerequisites` (D4);
  stage `.cwf/version` on read-tree (D1); `fix-security` clamp before the version write
  (D2); comment at `:270`.
- **`.cwf/lib/CWF/ArtefactHelpers.pm`**: `claude_targets_unwritable` (D4).
- **`.cwf/scripts/cwf-manage`**: predicate before `$update_in_progress` (D4); stage
  `.cwf/version` after `cmd_update`'s write on read-tree (D1).
- **`cwf-claude-settings-merge`**: start-of-run predicate + message (D4).
- **`cwf-apply-artefacts`**: marker-shape refusal; sha-gated no-block insert in both
  branches with the `keep` opt-out and log line (D3).
- **`template-copier-v2.1`**: base-path refusal via `base_path_checked` (D5).
- **`context-manager.d/version`**: pool-derived version (D6); **`validate-migration.sh`**
  deleted.
- **Docs**: `INSTALL.md`, `.cwf/docs/sandboxing.md`, `CWF-PROJECT-SPEC.md`,
  `Versioning.pm` comment; BACKLOG (FR8).

### Data Flow (install / upgrade, after the change)
0. `cwf-manage update` only: lock → settings parseable → **`.claude/` predicate** →
   manifest sha → clean tree → clone → `$update_in_progress` → `install.bash`.
1. `install.bash` preflight: … existing checks … → `.claude/` predicate (refuse ⇒ nothing
   touched).
2. Laydown (read-tree: clear + read-tree + checkout-index; copy: cp).
3. `post_install`: symlinks → settings merge → agent-scope seed → **`fix-security`** →
   write `.cwf/version` → **stage it (read-tree)**.
4. `cwf-manage update` only: artefacts (D3 behaviour) → settings merge → exact perms →
   write `.cwf/version` → **stage it (read-tree)**.

## Interface Design
- No new commands, flags, config keys or exit codes. One new library sub
  (`claude_targets_unwritable`, two Perl callers). New stderr messages: D3 marker-shape,
  D3 insert line, D4 refusal, D5 refusals, D6 unreadable pool.
- `context-manager version --format=json` drops `cig_software_version` (no reader).
- `CWF_UPGRADE_RESOLVE=keep` gains one documented effect: it also keeps a marker-less
  container marker-less.

## Constraints
- Perl core only; bash portable to macOS bash 3.2 (no `[[ -v ]]`, no mapfile).
- Every edited hash-tracked file refreshed in-diff: `ArtefactHelpers.pm`, `cwf-manage`,
  `cwf-claude-settings-merge`, `cwf-apply-artefacts`, `template-copier-v2.1`,
  `context-manager.d/version`, `migrate-v1-to-v2.sh`, `Versioning.pm`, `sandboxing.md`;
  `validate-migration.sh` entry removed. (`scripts/install.bash` is outside the manifest.)

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes (six).
- [ ] **Risk**: isolation needed? No.
- [x] **Independence**: separable? Yes.

Unchanged recommendation: one task (each fix is a few lines in its owner).

## Validation
- [ ] Design review completed
- [ ] Owner decision on OD3 (insert vs leave alone) and OD6 (refuse vs honour end-to-end)
- [ ] Integration points verified

## Plan Review — design

Plan revision reviewed: `ce29b0382a475a80c2f1e49a9af2fdabb44d0ea9`
Run key: `ce29b0382a47-1791029904`

Mechanical check: two `path-high` — `context-manager.d/version` (a shorthand for
`.cwf/scripts/command-helpers/context-manager.d/version`) and `.cwf/version` (a
consumer-side runtime file, absent from the source tree by design). Both rejected.

### Security Review

**State**: findings

Summary: the now-unprompted CLAUDE.md insert relies on a sha check that is skipped when the manifest entry lacks a sha; the sandbox preflight checks only settings.json, so an install inside the sandbox still clears .cwf/ and then dies writing .claude/skills, leaving a half-installed tree with no hooks registered

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/plan-reviews/design/ce29b0382a47-1791029904/security.md`

### Best-Practice Review

**State**: no findings

Summary: design matches the curated Claude Code security and Perl IO/error-handling guidance: settings refusal happens before any write with no non-atomic fallback, the remedy keeps the sandbox on, and every refusal is loud and names its fix

### Improvements Review

**State**: findings

Summary: design is minimal overall; cut the shipped grep-for-literals test (and drop the v2.0-gated literal it would trip), collapse two identical version output fields nobody reads, and recount the base-path validator callers (three, not two)

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/plan-reviews/design/ce29b0382a47-1791029904/improvements.md`

### Robustness Review

**State**: findings

Summary: on upgrade the settings-not-writable refusal gets a contradictory "partial state, reinstall" banner, the writable check looks at the file rather than its directory, the pool-version read defaults to "1.0" instead of failing, staging an ignored .cwf/version aborts the install, and a lone-marker refusal after laydown leaves an update that cannot be re-run

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/plan-reviews/design/ce29b0382a47-1791029904/robustness.md`

### Misalignment Review

**State**: findings

Summary: the template-version design reads the pool with the reader that silently defaults to 1.0, so its no-silent-default promise fails; base_path_checked cannot tell a rejected value from an absent one as the refusal needs; and making base-path unsupported only in task creation leaves the .gitattributes writer and the changeset classifier still honouring it

Report: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/plan-reviews/design/ce29b0382a47-1791029904/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
OD1-OD6 settled as designed (OD3: insert when sha-verified, `keep` opts out; OD6:
tree name fixed). Retiring base-path entirely is left undecided for the owner.

## Lessons Learned
The design treated an integrity failure during update as an ordinary failure; it is
a tamper signal and needs its own outcome (no re-run offer). Classify failures by
what a retry would execute.
