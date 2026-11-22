# Missing versioning major_minor is silent - Design
**Task**: 311 (bugfix)

## Task Reference
- **Tracker ID**: internal-311
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/311-missing-versioning-majorminor-is-silent
- **Template Version**: 2.2
- **Review Anchor**: 241e5eff00b0f2de3160c7b738bc2858f535109e
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for Missing versioning major_minor is silent.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/phases/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### D1 — Split the config read from the versioning demand, inside `CWF::Versioning`
- **Decision**: `CWF::Versioning` gains a layered reader, and `read_config` becomes a thin
  wrapper over it.
  - `project_config_at($path)` → `($cfg, $why)`. The one ladder over `CWF::IO::read_json`:
    - `absent` (ENOENT) → `({}, 'absent')`;
    - an object → `($cfg, undef)`;
    - anything else → `(undef, $why)`, where `$why` is read_json's token:
      `symlink`, `not-regular`, `unreadable`, `invalid-utf8`, `invalid-json`, or
      `not-object` (for an array or `not-container`).

    It prints nothing.
  - `project_config(%o)` is `project_config_at(config_path($o{root}))` → the same
    `($cfg, $why)` pair. With `prog => $p` and the config unusable, it emits the FR3 line
    once per process (D3). It is the reader for every setting that does not depend on
    versioning. **No config cache**: each call reads the file. Only the emit-once latch
    has process scope, so no caller can see another caller's in-place edits (`bump_to`
    mutates `$cfg`; the seed adds `versioning`). Robustness-2 and improvements-1, c- r1.
  - `read_config()` keeps its name and its callers (the versioning paths). It takes
    `($cfg, $why)` from `project_config()` and dies with one fixed line per case, before
    any key is read. It never prints read_json's detail, which quotes config bytes
    (security-1, robustness-1, c- r1):
    - absent: `implementation-guide/cwf-project.json not found`;
    - unusable: `implementation-guide/cwf-project.json <class phrase>` (D3's phrases);
    - otherwise, `major_minor_problem($cfg)`'s fixed-token line naming the key (D2).

    It never dies with a Perl error, because the `versioning` shape is checked before it
    is dereferenced. `t/versioning.t` TC-V1 and TC-V2 keep passing, with their expected
    messages updated.
  - **One return for absent, everywhere**: `({}, 'absent')`. Every consumer treats
    `$why eq 'absent'` as the silent "nothing configured" case (robustness-3).
  - **List context only.** Both readers croak unless `wantarray`, as `CWF::IO::read_json`
    does. A scalar assignment would otherwise yield `$why`, so a healthy config would
    read as `undef` and look like the built-in fallback, which is the very silence this
    task removes. Every D4 call site uses list assignment: `my ($cfg) =
    project_config(...)`. (Best-practice-1, robustness-1, c- r2.)
  - **The readers never die.** `project_config` catches `config_path`'s die outside a git
    repository and returns `({}, 'no-repo')`. It is silent for FR2 consumers like absent,
    since that is today's outcome for every one of them.
    - `read_config` gives `no-repo` its own case and keeps today's line: `not inside a git
      repository`.
    - `cwf-version-seed` exits 1 with the same line before listing tags or writing.
    - `no-repo` is not a `config_problem_phrase` token. The phrase table is for an
      unusable file, and the table test asserts that `no-repo` is excluded (robustness-1,
      c- r3). So converted call sites need no `eval` for
    the read, and NFR5 holds (robustness-3, c- r2).
- **Rationale**: `CWF::Versioning` already owns `config_path`, `read_config`,
  `trunk_ref`'s ladder and `base_path_checked`, and it is hash-registered. Putting the
  reader beside them consolidates two existing ladders (NFR3) instead of adding a third.
  Keeping `read_config`'s name and its die-on-missing contract leaves FR4 true with no
  change at the version helpers.
- **Alternative rejected** (improvements, b- round 1): drop the demand from `read_config`
  and check `major_minor` only in `next_version`. That leaves `bump_to` and `tag_at`
  needing their own check, and makes every caller's "does this die?" depend on which
  function it reached first. Two named readers state the contract in their names.
- **Trade-offs**: one more exported function pair. `read_config`'s callers are unchanged.

### D2 — One `major_minor` rule, shared by validate and the versioning helpers
- `major_minor_problem($cfg)` → `undef` when valid, else a fixed token:
  `versioning-absent`, `versioning-not-object`, `major-minor-absent` or
  `major-minor-malformed`.
  - The accepted value is a non-reference string matching `\Av[0-9]+\.[0-9]+\z`: ASCII
    digits, nothing after them. This closes the `$`/`\d` trailing-newline and non-ASCII
    holes (NFR3).
  - `read_config` dies on a token with one line naming `versioning` or
    `versioning.major_minor`, its fixed reason, and the fix (`set it to a value like
    "v1.0"`). A malformed value is shown only through `CWF::Common::printable` (NFR4).
- `CWF::Validate::Config::_validate_versioning_block` calls the same function, so the
  verdicts cannot drift (AC4a). It reports a violation for every token, including an
  absent `versioning` block (FR1). Its shown value goes through `printable` instead of the
  bare-quoting `_scalar_repr`.
  - `last_released` keeps its own check. Its `$` anchor is the same flaw, but it is out of
    this task's scope; d- records it as a backlog entry.

### D3 — The FR3 line: once per process, plain words, through `warn`
- `project_config(prog => $p)` is the only emitter. Per process, the first unusable read
  made **with `prog`** sets the latch and emits exactly one line through `warn`. A call
  without `prog` (`read_config`, validate) never touches the latch. A test-only
  `_reset_config_warning()` clears it, so each subtest can assert its own line:

  `<prog>: warning: implementation-guide/cwf-project.json <class>; review exclusions, the
  review line cap and directory-structure.base-path use their defaults`

  - `<class>` is a fixed phrase per token, from one table in `config_problem_phrase`:
    - `invalid-json` → "is not valid JSON";
    - `invalid-utf8` → "is not valid UTF-8";
    - `not-object` → "is not a JSON object";
    - `unreadable` → "cannot be read";
    - `symlink` → "is a symlink";
    - `not-regular` → "is not a regular file";
    - any other token → "cannot be used".

    It never contains config bytes or read_json's detail. A test pins the whole table,
    including the fallback (robustness-4, c- r2).
  - The setting list is the static FR2 set. Every FR2 setting falls back together, so the
    line is the same whichever reader saw the failure first. That is what makes "once per
    process" correct without per-consequence bookkeeping (improvements-3, b- round 1).
- **The review-capture hook** sets `local $SIG{__WARN__}` inside the existing `eval` in
  `CWF::ReviewCapture::_preserve_at_capture`. It sends every warning from the preserve path
  through `warn_nonwrite`, which writes to the capture log **and** to stderr. It does not
  use `diag`, which writes to the log alone.
  - A rejected `base-path` (`..`, an absolute path, `.claude`, `.git`, `.cwf`) is a
    tampering-shaped value for an unsandboxed writer. It must reach the session in the
    turn it happens, not only the log someone reads later. `warn_nonwrite` is the
    module's existing "the session must see it" channel (security-1, c- r3).
  - **This amends b- FR3/AC3.** Those said the hook writes the FR3 line to the capture
    log "instead" of stderr. It now goes to both. A broken config is rare, and one line
    per reviewer then is the intended loudness. "Surface security signals, never smooth
    them" outranks keeping stderr quiet. e- tests the amended behaviour, and the
    changelog states it.
  - **A rejected value is shown only through `printable`.** `base_path_status` builds
    `shown` with `CWF::Common::printable` (keeping its 60-character cap) instead of its
    narrower 0x00–0x1f/0x7f strip. Today's strip lets C1 controls (U+0080–U+009F,
    including U+009B) and bidi overrides (U+202E) through, and D3 now sends that value to
    the session. This meets NFR4's "no config byte reaches stderr unsanitised" on every
    path. The D3 test plants a base-path value holding U+009B and U+202E and asserts that
    only escaped ASCII reaches the log line and stderr (security-1, c- r4).
  - The handler first replaces
  `[\x00-\x1f\x7f]` with a space and drops the trailing newline, the scrub `:504` already
  applies to `$detail`, so an unplanned multi-line warning cannot forge log lines. A test
  sends a warning holding `\n` and `\e` and asserts that one log line results
  (security-1, robustness-5, c- r2). That covers the FR3 line and
  `base_path_checked`'s rejected-value warning, which leaks to hook stderr today. No API
  gains a sink parameter (improvements-2, c- r1). This repeats an established pattern
  (`review-report-preserve:108`, `cwf-record-reviewers:39`). `CWF::ReportPreserve` still
  prints nothing of its own. Because the handler is dynamically scoped, whichever caller
  reaches the latch first inside the hook, the line lands in the log (robustness-5).
- Absent stays silent. Validate does not use the sink; it reports through its own
  violation list.

### D4 — Callers move onto `project_config`
| Caller | Today | After |
|---|---|---|
| `security-review-changeset` `declared_rules` | `eval { read_config() }` | `my ($cfg) = project_config(prog => $PROG)` |
| `security-review-changeset` `config_max_lines` | `eval { read_config() }` | same |
| `base_path_checked` (→ `doc_pathspec`, `_builtin_review_excludes`, `_task_tree_name`) | `eval { read_config() }` when no `$cfg` | `($cfg) = project_config(prog => $prefix) unless $cfg`; signature unchanged |
| `cwf-apply-artefacts` `derive_base_path` | hand-rolled ladder + `log_warn` | `project_config_at(config_path($root))`; keeps its own `log_warn` line (its consequence is the `.gitattributes` entry); absent stays silent |
| `trunk_ref` | hand-rolled ladder, refuses on unusable | `project_config_at($path)`; keeps refusing (a guessed trunk is unsafe) |
| `CWF::WorkflowFiles::load_config` | multi-path search, cached | **unchanged**, with a reason in the audit and a backlog entry (D7) |
| `alignment-resolve` `resolve_project_docs_root` (`:687`) | `-f` probe, `.cwf/` fallback, `read_json`; silent `docs` fallback | **unchanged**: a multi-path reader of `alignment.project-docs-path`, not an FR2 setting. Same backlog entry as `load_config` (D7). |
| `cwf-claude-settings-merge` (`:133`, `:798`) | own Latin-1 JSON reader of the `sandbox` block | **unchanged**: it reads bytes it must round-trip exactly, which `read_json` does not, and it refuses rather than falls back. Recorded in the audit. |

**The existing single-reader pin is rewritten, not loosened** (robustness-2, c- r3).
`t/security-review-changeset.t:2957` asserts the set of config-reading subs, and `:2971`
asserts that `base_path_checked` calls `read_config()`. Both are rewritten:
- the set becomes `config_path`, `project_config_at`, `project_config`, `read_config`,
  `trunk_ref`, `base_path_checked`;
- `base_path_checked` is pinned to call `project_config`;
- `project_config` is pinned to resolve only through `config_path`.

That is the AC7 committed-config test. `.cwf/docs/skills/security-review.md:357`, which
says `base_path_checked` reads through `read_config()`, is corrected in D6.

The `eval` around `base_path_checked` in `_builtin_review_excludes`, `doc_pathspec` and
`_task_tree_name` stays: it guards `base_path_checked` itself. It no longer swallows a
config read.

### D5 — The seed is a helper, not prose: `cwf-version-seed`
- New `.cwf/scripts/command-helpers/cwf-version-seed`, in the `cwf-version-*` family.
  `/cwf-init` step 2 runs it after creating the config from the template.
  - It takes `--help`/`-h` (usage, exit 0) and refuses any other argument with a usage
    line on stderr and exit 1, before reading the config. This is the
    `cwf-version-next:31-33` interface (best-practice-1, c- r1).
  - It reads through `project_config()`. Absent → exit 1, `run /cwf-init first: no
    implementation-guide/cwf-project.json`, so it never creates a config holding only
    `versioning`. Unusable → exit 1 with D3's class phrase (robustness-4a, security-1).
  - With `versioning` already present in the config (any shape), it writes nothing and
    prints `versioning: kept existing` (FR5a).
  - It seeds **only with `--fresh`**, which `/cwf-init` passes only when step 2 created
    the config in this run. Without `--fresh` on a config with no `versioning` block, it
    writes nothing, prints `versioning: absent on an existing config; not seeding. Run
    cwf-version-seed --fresh to derive it (cwf-manage validate reports it)`, and exits 0.
    The line names the recovery, so a fresh install whose seed step failed or lost its flag
    can still reach the tag-derived value (robustness-1, c- r4). So a re-init over an old install changes nothing
    (FR5a, robustness-2, c- r2).
  - Otherwise it lists tags with `capture_git({ stderr => 'discard' }, 'for-each-ref',
    '--format=%(refname:strip=2)', 'refs/tags')` and splits on newlines (ref names cannot
    hold control characters). A failure is worded with `git_failed('for-each-ref', …)`.
    This follows `checkpoints-branch-manager:190-198`. `for-each-ref` has no `-z`, and
    the path-output convention covers path-emitting subcommands only (misalignment-1,
    c- r2).
  - Candidates match `\Av([0-9]{1,9})\.([0-9]{1,9})\.([0-9]{1,9})\z`. They are ordered
    with `CWF::Common::version_cmp`; components of at most 9 digits are exact integers.
  - The seed is `vX.(Y+1)` from the highest candidate, else `v0.1`. A git failure
    seeds `v0.1` with a stderr warning. The result is checked with
    `major_minor_problem` before it is written, and falls back to `v0.1` with the warning
    on failure (FR5).
  - It writes through `CWF::IO::write_json(config_path(), $cfg, mode => 'preserve')`, as
    `bump_to` already does. It prints one stdout line:
    `versioning.major_minor: <seed>` followed by one of three sources:
    - `(from tag <tag>)`;
    - `(no release tags found; check this if the clone is shallow)`;
    - `(tags could not be read; check this value)`, used for the git-failure fallback
      and for the check-failure fallback. The owner sees it in the relayed line, not only
      on stderr (robustness-4b).
- **Why a helper**: the derivation is deterministic, and a prose step cannot be tested by
  `prove` (robustness-2, b- round 2).
- **Why not seed in the template**: a template literal is wrong for any tagged repository,
  which is the case the owner's decision exists for.
- `CWF::Common::parse_semver` has the same `$` and `\d` looseness. It is not reused for
  candidates, and it is left unchanged (other callers); d- backlogs it with the
  `last_released` check.

### D6 — Documents
- `CWF-PROJECT-SPEC.md` (`:47`, `:49`, `:167`) and
  `.cwf/docs/workflow/versioning-standard.md` (`:45`): `versioning.major_minor` is
  required, validate reports it, and fresh init seeds it (FR1a).
  `versioning-standard.md`'s helper table (`:81-83`) gains a `cwf-version-seed` row
  (misalignment-3).
- `.claude/skills/cwf-init/SKILL.md` step 2: when it created the config in this run, run
  `cwf-version-seed --fresh` and relay its line. When the config already existed, run
  `cwf-version-seed` with no flag, which keeps or reports. A non-zero exit from the seed
  aborts `/cwf-init`, with its output relayed verbatim, as step 1a does for a failed check.
- `.claude/settings.json`: an allowlist entry for `cwf-version-seed`, beside its siblings
  (`:122-124`). Both `.claude/` edits go through the owner-applied patch route (see
  Constraints).
- `.cwf/docs/skills/security-review.md` (`:357`): `base_path_checked` reads through
  `project_config`.
- `CHANGELOG.md`: earlier reports stay under `implementation-guide/` when `base-path`
  newly takes effect, and the review-capture hook's config warnings now also reach
  stderr (D3).

### D7 — Audit and its record (FR6)
- f- records the searches and their results in a table, one row per reader of
  `cwf-project.json`, with what it reads and its outcome. The searches:
  - `git grep -n -e read_config -e load_config -e config_path -e 'cwf-project.json' -- .cwf .claude`;
  - `git grep -n -e read_json -- .cwf` (filtered to the config path).
- `load_config` stays as it is. Its search path (cwd-relative, root and `.cwf/` copies)
  is a different contract, and its callers (`CWF::TaskState`, `plan-round-resolve`,
  `alignment-resolve`) depend on it. Converging it on `project_config` changes which file
  those callers read, which is a behaviour change beyond this bugfix. d- adds one backlog
  entry covering both multi-path readers, this one and `alignment-resolve`'s. NFR3's "or
  record why" clause covers it.

## System Design
### Component Overview
- **`CWF::Versioning`**: owns the reader (`project_config_at`, `project_config`), the
  `major_minor` rule (`major_minor_problem`), the FR3 line, and `read_config` as the
  versioning-demanding wrapper.
- **`CWF::Validate::Config`**: reports `major_minor_problem` tokens as violations.
- **`security-review-changeset`, `CWF::ReportPreserve`, `CWF::ReviewCapture`,
  `cwf-apply-artefacts`**: consumers. Each reads through the reader and chooses its own
  sink or consequence.
- **`cwf-version-seed`** (new, hash-registered with an owner-bits-only mode): fresh-install
  seed.
- **`cwf-version-next`/`-bump`/`-tag`**: unchanged. They reach `read_config`.

### Data Flow
1. A consumer calls `project_config(prog => $p)`, and `project_config_at` reads the
   committed config.
2. If the config is unusable, the first such call in the process emits the D3 line
   through `warn` (in the hook, through `warn_nonwrite` to the log and stderr) and returns
   `(undef, $why)`. The
   consumer falls back to its default, as today. Absent returns `({}, 'absent')`
   silently.
3. A versioning helper calls `read_config`. It dies with the absent or unusable line, or
   else checks `major_minor_problem` and dies with that fixed-token line.
4. Validate calls `major_minor_problem` on the config it has already read.
5. `/cwf-init` writes the config from the template, then `cwf-version-seed` adds
   `versioning.major_minor` unless `versioning` exists.

## Interface Design
### Functions (`CWF::Versioning`, exported on request)
- `project_config_at($path)` → `($cfg, undef)` | `({}, 'absent')` | `(undef, $token)`.
  List context only (croaks otherwise); never dies.
- `project_config(root => $r, prog => $p)` → the same pair, plus `({}, 'no-repo')`.
  List context only; never dies.
- `config_problem_phrase($token)` → D3's fixed phrase (shared by the FR3 line,
  `read_config` and the seed).
- `major_minor_problem($cfg)` → `undef` or a token.
- `read_config()` → `$cfg`, or dies (unchanged signature).
- `_reset_config_warning()` → test-only; clears the latch.
- `base_path_checked`: unchanged signature.

### Helper CLI
- `cwf-version-seed [--fresh] [--help|-h]`: any other argument → usage on stderr, exit 1. Exit 0
  when it seeds or keeps. Exit 1 when the config is absent, unusable or unwritable. Stdout
  is the one line; warnings go to stderr.

### No data model change
`cwf-project.json` gains no key. The template is unchanged; the seed writes the key.

## Constraints
- **NFR4 — committed config only.** `project_config` resolves only
  `config_path($root)` = `<root>/implementation-guide/cwf-project.json`. There is no
  overlay, environment or local-file input, and AC7's test pins that.
- **Sandbox.** `.claude/skills/` is write-denied to the agent. The `cwf-init/SKILL.md`
  edit (`.claude/skills/cwf-init/SKILL.md`) is applied by the owner from a patch file that
  f- prepares, inside the task.
- **Hash registration**: every edited registered file is refreshed in the same commit,
  and `cwf-version-seed` is registered in the commit that creates it.
- Perl core only; `use utf8;`.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? Borderline: the reader,
  validate, and the seed. They share one rule (D2) and one fixture set, so they stay
  together.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? The seed (D5) could split out,
  but it depends on D2. One signal at most, so no decomposition.

## Validation
- [ ] Design review completed
- [ ] Integration points verified (every D4 row traced to its call site in d-)

## Review: design

Run key: `241e5eff00b0-1795352273`

### Improvements Review

**State**: no findings

Summary: round-4 changes reuse existing channels and patterns (warn_nonwrite, wantarray croak, local warn handler); the path-taking reader is needed by task-workflow delete's trunk_ref call; no smaller design found

### Misalignment Review

**State**: no findings

Summary: the new config reader, list-context guard, hook warn handler, phrase table and seed helper each reuse an existing library pattern or call site; readers left unchanged have their reason recorded

### Robustness Review

**State**: findings

Summary: once init has written the config, a failed or flag-less seed run leaves a fresh install permanently unseeded, with no message naming the --fresh recovery and no stated init behaviour when the seed exits non-zero

Report: `implementation-guide/311-bugfix-missing-versioning-majorminor-is-silent/plan-reviews/design/241e5eff00b0-1795352273/robustness.md`

### Security Review

**State**: findings

Summary: a rejected base-path value is shown with only ASCII control bytes stripped, so C1 controls and bidi overrides from a planted config reach the session's stderr unescaped, against the rule that no config byte reaches stderr unsanitised

Report: `implementation-guide/311-bugfix-missing-versioning-majorminor-is-silent/plan-reviews/design/241e5eff00b0-1795352273/security.md`

### Best-Practice Review

**State**: no findings

Summary: the design follows the Perl best-practice sources on return context, error signalling, anchored ASCII regexes and a consistent helper interface; no conflicts found

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See j-retrospective.md (Executive Summary, Variance Analysis).

## Lessons Learned
See j-retrospective.md (Key Learnings).

## Review: Owner Choice (Re-review)

**State**: re-review

Round 3 recorded robustness capture-absent (preserve ran early); re-review the security-1 and robustness-1/2 fixes in a 4th round.

```text
round da15668e2ee1-1795351740 digest-of-round 5d43f1e1e6cc
digest faea7c248ec6
```
