# Review vendored CwF trees by manifest match - Design
**Task**: 309 (feature)

## Task Reference
- **Tracker ID**: internal-309
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/309-review-vendored-cwf-trees-by-manifest-match
- **Template Version**: 2.2
- **Review Anchor**: b834d69c853ea1ecf4a9f030bd5bdf5dbe27c66a
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define architecture and design decisions for Review vendored CwF trees by manifest match.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/phases/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Architecture Choice
- **Decision (D1) — a fourth exclusion class, `derived-upstream`, built per path.** After the private index has been staged (all of `git add`) and before the rules are assembled, `security-review-changeset` classifies the window's changed CwF-owned paths. Each upstream path becomes one rule of the shape `derived-stub` already uses: `{class => 'derived-upstream', rule => <path>, spec => ':(top,literal,exclude)<path>', count => 1, resolved => 1}`. The rules join `@rules`, and the existing machinery does the rest:
  - the floor check;
  - `@body_specs` and `@cap_specs` (FR2, and its agreement AC, by construction);
  - the reset of excluded paths to the anchor in E;
  - the `# excluded` disclosure;
  - the probe.
- **Rationale**: the Constraints require reuse of the exclusion classes and records. `derived-stub` is already a per-path, pre-resolved, literal-spec class, so this adds one producer and nothing downstream. FR8 needs no new code. The probe runs the same classification against the round end. An edited path no longer matches the release, so it stays in E and differs from the round end.
- **Trade-offs**:
  - The reset puts set-aside paths back at the anchor's content in E. Every later round in the phase therefore sees the laydown again and re-classifies it (FR1's fix-round AC).
  - `integrity_changed` is measured apart from exclusions, by design. At the round limit it counts the upgraded hashed scripts, so an upgrade task's agent close at the limit still goes to the owner. That is the safe direction and is left unchanged.
  - The alternative was to keep upstream content in E and exclude it from each diff by pathspec. It was rejected: it would be a second exclusion mechanism, and every diff site would have to remember the excludes.
- **Stated exception**: `security-review.md` says twice that the helper performs no path classification: in § Exclusions (line 282) and in the cap section (line 540). This class classifies, by comparing git object ids and modes that git computed. Both passages are amended to say so, and to say the comparison is by identity, not by name or glob.

- **Decision (D2) — classification compares trees, never the working tree.**
  1. Write `T_full = git write-tree` from the staged private index, before the reset. This is the true end tree.
  2. Run `git diff-tree -r -z --no-renames <anchor> T_full -- <CwF-owned specs>`. It gives each changed path with its old and new mode and object id. If it lists no path, `classify` returns `none` and the run is byte-identical to today, with no note and no further git call.
  3. Run `git ls-tree -r -z <release> -- <source prefixes>`. It gives what the new release lays down.

  Which paths are upstream:
  - **A present path** is upstream when its new `(mode, id)` equals the new release's entry at its mapped source path.
  - **A deleted path** is upstream only when three things hold: the new release has no entry there; the old release has an entry there; and that entry equals the path's old `(mode, id)` in the anchor. That is exactly "a file the release dropped".

  The **old release** is the `cwf_sha` of the install record in the Baseline Commit, the record the FR3 gate already parses. It is fixed for the whole task. In a fix round, the anchor's `.cwf/version` already names the new release, but the deleted paths there were reset to their content from the first anchor, which is the old release's. So a later round re-classifies the same deletions the same way.

  Any other deletion is reviewed. That covers a file an adopter added, a file committed earlier in the task, a file whose content was edited before it was deleted, and every deletion when the old release is not local.
- **Rationale**: at most four git calls a run, whatever the laydown size. Modes come from the index (`100644`, `100755`, `120000`), so the result is independent of umask. Content is the staged blob, which a clean filter cannot reach (`refuse_clean_filters` already refuses one), and `core.autocrlf` normalises it the same way the release was stored. This is NFR5.
- **Trade-offs**: one extra `write-tree`. A pre-309 install whose old release commit was pruned reviews its dropped files. That is fail-safe. From the second update with this release on, D6's `previous` ref keeps the old release.

- **Decision (D3) — the trust inputs, in fail-closed order.**
  - **Gate (FR3).** Two conditions must hold, or `classify` returns `none`: nothing set aside, nothing added.
    - The Baseline Commit is read from `a-task-plan.md` as it stands in the window's anchor tree, not the working tree, so a Baseline edited in this window has no effect until a reviewed window has carried it. It is parsed by `CWF::TaskState`'s own reader, not a new regex. `baseline_get` (TaskState.pm:916) is split into a core that takes lines, `baseline_from_lines(\@lines)`, scoped to `## Task Reference` through `task_reference_locate`. The path form and `classify` both call that core. Only a full 40-hex sha is accepted. Any other reason fails the gate (`none`): `absent`, `malformed`, a section cut short, a symbolic value such as `HEAD` or a branch, or an option-shaped value. The sha reaches git only as `<sha>^{commit}`, and it must be an ancestor of HEAD.
    - Its `.cwf/version` parses with `parse_install_record` and holds a 40-hex `cwf_sha`. A historical non-install file, such as this repository's `8afb7c81` (`cwf_version=v0.2.1`), therefore fails the gate.
  - **Causes (FR7).** Past the gate, each failure below sets nothing aside and adds one `# note upstream-unavailable <cause>` record:
    - `record-absent`: no `.cwf/version` in `T_full`.
    - `record-unreadable`: no parseable `cwf_sha=` line.
    - `sha-malformed`: `cwf_sha` is not 40 lowercase hex.
    - `partial-clone`: `extensions.partialClone` or `remote.*.promisor` is set. It is detected the way `CWF::PhaseSetHistory` does, by reading the exit code of `config --get-regexp` directly: 0 with output means a partial clone, 1 means not, and anything else is `git-failed-config`.
  - **Call order.** One order, so that FR3's "nothing added" and NFR1 both hold:
    1. `diff-tree <anchor> T_full`. This reads trees only, the same trees the helper already diffs. If no CwF-owned path is listed, the result is `none`.
    2. The partial-clone check (config only, no object read).
    3. The gate. On a partial clone, its Baseline blob reads run with `GIT_NO_LAZY_FETCH=1`, and a missing object fails the gate silently (`none`). A partial-clone source repository or first install therefore stays byte-identical.
    4. If the gate passes on a partial clone: `partial-clone`, with no release read.
    5. Otherwise, the remaining causes and the release reads.

    Residual: on a git older than `GIT_NO_LAZY_FETCH`, step 3 on a partial clone can fetch the Baseline's two blobs. d- checks that the variable survives `CWF::IO`'s environment scrub.
    - `commit-absent`: `git cat-file -t <sha>` is not `commit`.
    - `release-unreadable`: `ls-tree` of the release fails or lists nothing under the source prefixes. An empty listing is never read as "the release ships nothing".
    - `git-failed-<step>`: any other git call fails, where `<step>` is the subcommand (`diff-tree`, `cat-file` and so on).
  - **Git calls.** Every git call inside `classify` goes through `CWF::Common::pinned_git($git_root, '-c', 'core.hooksPath=/dev/null', …)`, which returns `($out, $code)`. `pinned_git` already applies `--no-replace-objects`, sets `GIT_GRAFT_FILE=/dev/null` and removes `GIT_SHALLOW_FILE`. So a `git replace` of the release commit or of the Baseline Commit, or a graft, cannot change the trees, blobs or ancestry that `classify` reads. Each call's code is checked, and a non-zero code becomes a cause, never an exit 1. `classify` never calls the helper's private `capture_git_soft`. Paths reach git as literal prefixes, because `pinned_git` adds `--literal-pathspecs`.
  - **The helper's part.** The helper writes `T_full` itself, with its own `capture_git`, exactly as it writes E today, and passes the tree in. `T_full` depends on the private index, which `classify` never touches.
- **Rationale**: every check is local (NFR1), and each cause is one token in the existing `note` grammar.
- **Remedies (NFR2)**: § Exclusions gives each cause one remedy line. For `record-*`, `sha-malformed`, `commit-absent` and `release-unreadable`, it is re-run `cwf-manage update`. For `partial-clone`, it is fetch the release commit in full, or accept a full review. For `git-failed-<step>`, it is re-run the named git step by hand to see its error, because `pinned_git` discards stderr. The note itself carries only the token, as notes do today.

- **Decision (D4) — the fixed sets live in one new module, `CWF::Upstream`.**
  - `source_pairs()` returns the source→install map as a list of pairs: `.cwf` → `.cwf`, `.claude/skills` → `.cwf-skills`, `.claude/rules` → `.cwf-rules`, `.claude/agents` → `.cwf-agents`.
  - The CwF-owned paths are its destinations.
  - `NEVER_SET_ASIDE` lists `.cwf/version`, `.cwf/security/script-hashes.json` and `.cwf/install-manifest.json` (FR5).

  None of these is read from the release, the config or the install record. The values sit in lexicals behind subs, with no package variable in the interface. One test pins `source_pairs()` to `CWF_PAIRS` in `scripts/install.bash`, and checks that each destination appears in `cwf-manage`'s clean-tree pathspec (cwf-manage:207). The `%MAP` copy in `t/install-bash-read-tree.t:122` is replaced by `source_pairs()`, so the pairs have one Perl copy and one bash copy, pinned together.
- **Rationale**: testability. Classification is unit-testable from fixture repos without running the whole helper.
- **Trade-offs**: a new top-level `.cwf-*/` tree is not CwF-owned until the map gains it, so it is reviewed in full. That is fail-safe.

- **Decision (D5) — the module has its own install-record parser and ref predicate; `cwf-manage` is unchanged.** `parse_install_record` and `ref_ok` (a boolean form of `validate_ref_lexical`'s grammar, without `latest`) live in `CWF::Upstream` for the changeset helper.
  - `cwf-manage` keeps `parse_version_text` and `validate_ref_lexical`, and `CWF::Validate::Security` keeps its own reader (Security.pm:529–539). Moving them would add a load-time dependency to the hashed upgrade tool, against its deferred-`require` pattern (cwf-manage:37–42), to share about ten lines.
  - Three readers of one key=value file can drift, but every drift is fail-safe. A stricter parser gives `record-unreadable`, so the files get a full review. A stricter `ref_ok` only omits the echoed ref.
  - A test pins the three parsers to the same fixtures, and pins `ref_ok` to accept what `validate_ref_lexical` accepts, apart from `latest`.

- **Decision (D6) — the keepalive ref is written by the target's `install.bash`.** It is one fixed ref, `refs/cwf/install/release`.
  - `install_copy` gains the same `git fetch --no-tags "$clone_dir" HEAD` that `install_read_tree` runs. For copy it is soft: `|| log`, saying upgrade reviews will review CwF files in full.
  - After writing `.cwf/version`, `post_install` first copies an existing `refs/cwf/install/release` to `refs/cwf/install/previous`, so that the release this update replaces stays reachable for the task that reviews the update (D2's old release). It then runs `git -c core.hooksPath=/dev/null update-ref refs/cwf/install/release "$resolved_sha" || log …`. It runs only when `$resolved_sha` is 40 hex and `git cat-file -t` says `commit`; otherwise it logs and writes nothing. The ref is a keepalive, so no failure of it stops the install under `set -euo pipefail`, and no hook runs. That is the form the other `update-ref` callers use.
  - The name is a literal. Its first segment, `install`, never matches `CWF::TaskPath::ref_in_task`, so neither the per-task sweep nor the status walk counts it. `update-ref` replaces the previous values, so there are exactly two refs per install, `release` and `previous` (FR9's "one such ref naming the release", plus the one it superseded). The copy is soft, hook-free and literal-named, like the write.
- **Rationale**: `cwf-manage update` runs the old `cwf-manage`, but it delegates the laydown to the target's `install.bash` (cwf-manage:667–705). The upgrade from a pre-309 install to this release therefore already keeps its commit (FR9). `cwf_sha`, written afterwards, is the same `$sha` passed as `CWF_REF` (cwf-manage:698, 755). Writing the ref after the laydown means a laydown that dies leaves no ref naming an unlaid release.
- **Trade-offs**:
  - A first install writes the ref too. That is harmless, because FR3 still sets nothing aside for that task.
  - Modes can drift on both methods. `post_install`'s `fix-security` and `cwf-manage`'s `apply_exact_perms_or_die` re-mode hashed files, and a copy on a host with `core.fileMode=false` stages every file as `100644`. Any file whose staged mode differs from the release is reviewed. That fails safe, but it could quietly undo the set-aside. Two guards:
    - a test in this repository pins every `script-hashes.json` entry's recorded owner-execute bit to its git mode bit, so a release cannot ship that drift;
    - e- measures the set-aside for read-tree, copy, and copy with `core.fileMode=false`.

### Technology Stack
- Perl, core modules only (Constraints), via `CWF::Common::pinned_git` (D3). Bash for the `install.bash` change. No new runtime dependency.

## System Design
### Component Overview
- **`CWF::Upstream`** (new, `.cwf/lib/CWF/Upstream.pm`): holds the fixed sets (D4), the install-record parser and ref predicate (D5), and `classify`.
- **`security-review-changeset`** (changed): calls `classify` once after staging, appends the `derived-upstream` rules, and renders the notes. Nothing else changes in it.
- **`CWF::TaskState`** (changed): `baseline_get` is split into a core that takes lines, `baseline_from_lines`; behaviour is unchanged for existing callers.
- **`scripts/install.bash`** (changed): soft fetch for copy, and the soft, hook-free keepalive ref (D6).
- **Tests (pins)**:
  - `source_pairs()` ↔ `CWF_PAIRS` ↔ the `cwf-manage` pathspec;
  - the three install-record parsers;
  - `ref_ok` ↔ `validate_ref_lexical`;
  - recorded execute bits ↔ git modes.
- **Docs**:
  - `.cwf/docs/skills/security-review.md`: § Exclusions (the new class, the stated exception, the residual, and the fail-closed causes with their remedies); the cap section's no-classification sentence; the context-block example.
  - `.cwf/docs/glossary.md`: cwfref (the install-scoped ref).
  - `INSTALL.md`: the update section (FR11).

### Data Flow
1. The helper stages the private index (unchanged) and writes `T_full`.
2. It calls `classify(anchor, T_full, baseline)`. There are four outcomes:
   - the gate fails → `none`;
   - no changed CwF-owned path → `none`;
   - a cause → `unavailable`;
   - otherwise → `ok`, carrying the upstream paths and the release ref and sha.
3. Each upstream path becomes a `derived-upstream` rule in `@rules`. The floor check, specs, reset, write-tree of E, cap and probe run unchanged.
4. The context block on `ok` renders:
   - one `# excluded 1 files (<pct>%) <path> derived-upstream` line per path (the existing record, which serves as FR4's path list);
   - `# note upstream-release <ref> <sha>`, with the ref left out when `ref_ok` fails;
   - `# note upstream-residual forged-local-commit-undetected`.

   On `unavailable`, the block carries only `# note upstream-unavailable <cause>`. Either way that is at most two lines beyond the path list (NFR2).

## Interface Design
### API Endpoints
No CLI change. `security-review-changeset`'s options, exits and `.out` grammar are unchanged, apart from one new class token and three new note tokens.

`CWF::Upstream`:
- `classify(git_root => $dir, anchor => $tree_ish, end => $tree, task_plan => $repo_rel_a_plan)` → `{ state => 'none' | 'unavailable' | 'ok', cause => $token, ref => $ref_or_undef, sha => $sha, paths => [...] }`. It reads the Baseline Commit from `<anchor>:<task_plan>` itself, and never dies on a git failure. `paths` is `[]` and `ref`/`sha` are undef unless `state` is `ok`, and `cause` is undef unless `state` is `unavailable`.
- `parse_install_record($text)` → `%record`
- `ref_ok($ref)` → bool
- `source_pairs()` → list of `[$source, $install]`
- `cwf_owned($path)` → bool
- `source_of($install_path)` → `$source_path` or undef
- `never_set_aside($path)` → bool

### Data Models
New `.out` records, all in existing record types:
```
# excluded 1 files (0%) .cwf/scripts/command-helpers/foo derived-upstream
# note upstream-release v2.0.309 <40-hex>
# note upstream-residual forged-local-commit-undetected
# note upstream-unavailable record-absent|record-unreadable|sha-malformed|partial-clone|commit-absent|release-unreadable|git-failed-<step>
```
New refs: `refs/cwf/install/release` (the release commit) and `refs/cwf/install/previous` (the one it replaced).

## Constraints
- The `# excluded` lines grow with the laydown: about 250 for a v2.0.308 upgrade, against the thousands of diff lines they replace. The per-path literal specs reach the `reset` call in `argv_batches` batches, and reach the probe's `diff` as one exclude list. That list is bounded by the laydown size and stays well under `ARG_MAX` at today's ~253 files.
- `cwf_sha` must be SHA-1 (40 hex). A SHA-256 install fails the gate or reports `sha-malformed`. Both are safe.
- No change to the round record, the closure gate, the over-cap routes, the two declared lists (FR10), or `cwf-manage`.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: 3+ distinct concerns? No: one classifier, one producer hook, one installer change.
- [x] **Risk**: High-risk components that need isolation? The classifier decides what reviewers do not see. It is isolated in `CWF::Upstream` and tested on its own.
- [ ] **Independence**: Can parts be worked on separately? The installer change could be, but it is small and shares the fixtures.

One signal; no decomposition.

## Validation
- [ ] Design review completed
- [ ] Integration points verified. These are:
  - `security-review-changeset`: the reset and floor (lines 686–815), `derived_stub_rules` (2037–2068) and `probe_measure`/`integrity_changed` (1745–1827);
  - `install.bash`: `install_read_tree`, `install_copy` and `post_install` (212–409);
  - `cwf-manage`: the update delegation (667–758) and the clean-tree pathspec (207);
  - `ref_in_task` (TaskPath.pm:157);
  - the partial-clone check in `CWF::PhaseSetHistory` (205–210).

## Review: design

Run key: `3c7a6d15c111-1794828599`

### Security Review

**State**: findings

Summary: the classifier re-reads the task's baseline commit with a new parser whose accepted form is unstated, so a symbolic value such as HEAD would pass the predates-the-task gate and let records committed in-task set CwF edits aside; require a strict 40-hex sha matching the existing baseline parser

Report: `implementation-guide/309-feature-review-vendored-cwf-trees-by-manifest-match/plan-reviews/design/3c7a6d15c111-1794828599/security.md`

### Best-Practice Review

**State**: no findings

Summary: both earlier fixes hold: the upstream classifier runs every git call through the shared pinned wrapper and checks each exit code, and its result carries no paths unless classification succeeded; the module layout and the error-return style match the Perl guidance

### Improvements Review

**State**: no findings

Summary: the added previous-release ref is the cheapest way to keep the old release available for the dropped-file check, and the shared pinned git wrapper is reuse; the design is still one exclusion producer, one module and two installer steps

### Robustness Review

**State**: findings

Summary: the partial-clone check is ordered before the install-record gate and the no-change short-circuit, so a partial-clone source repo or first install gets an upstream-unavailable note every round, against the rule that nothing is added without a pre-task install

Report: `implementation-guide/309-feature-review-vendored-cwf-trees-by-manifest-match/plan-reviews/design/3c7a6d15c111-1794828599/robustness.md`

### Misalignment Review

**State**: findings

Summary: the new classifier reads the task's baseline commit from a committed blob but names no parser for it, so it will likely gain a fifth ad-hoc regex without the section scoping of the existing TaskState baseline reader; split that reader into a lines-taking core and reuse it

Report: `implementation-guide/309-feature-review-vendored-cwf-trees-by-manifest-match/plan-reviews/design/3c7a6d15c111-1794828599/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed: `CWF::Upstream` with one `classify` entry point, the per-path and deletion rules, notes only when a rule survives. Added in f-: the `release-in-history` cause and `--no-lazy-fetch` on the gate reads.

## Lessons Learned
The design took "a release is a commit the repo did not make" as given; f-'s security review showed an ordinary local commit passes unless ancestry is checked.
