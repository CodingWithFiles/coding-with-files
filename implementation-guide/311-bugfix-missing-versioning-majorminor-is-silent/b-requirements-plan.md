# Missing versioning major_minor is silent - Requirements
**Task**: 311 (bugfix)

## Task Reference
- **Tracker ID**: internal-311
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/311-missing-versioning-majorminor-is-silent
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for Missing versioning major_minor is silent.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Context (facts the requirements rest on)
- `CWF::Versioning::read_config` dies when `versioning.major_minor` is absent or
  malformed (`.cwf/lib/CWF/Versioning.pm:58-62`).
- These callers wrap it in `eval` and fall back to defaults with no message:
  - `security-review-changeset` `declared_rules` (the declared review and cap exclusions,
    `:2000`);
  - `security-review-changeset` `config_max_lines` (`security.review.max-lines`, `:2688`);
  - `CWF::Versioning::base_path_checked` (`:231`), which reaches `doc_pathspec` (`:2665`)
    and `CWF::ReportPreserve::_task_tree_name` (`:581`). Both call it without a config.
- Readers of the same file already exist that do not demand `major_minor`, each with its
  own copy of the absent / not-an-object / unreadable ladder:
  - `CWF::Versioning::trunk_ref` (`:103-114`);
  - `cwf-apply-artefacts` `derive_base_path` (`:460`);
  - `CWF::WorkflowFiles::load_config` (`.cwf/lib/CWF/WorkflowFiles.pm:843`), with
    `config_file_present` (`:813`) and `first_config_unparseable` (`:830`). It also
    searches cwd-relative and `.cwf/` paths, so as it stands it does not meet the
    committed-config rule (NFR4).
  `plan-round-resolve` and `CWF::TaskState` already emit a one-line
  "cwf-project.json could not be read; <key> ignored" warning through it. That is a
  precedent for FR3.
- `CWF-PROJECT-SPEC.md` (`:47`, `:49`, `:167`) documents `versioning` and `major_minor` as
  optional, and `.cwf/docs/workflow/versioning-standard.md` (`:45`) calls `major_minor`
  required only "if any version action runs".
- `CWF::Validate::Config::_validate_versioning_block` (`:174`) reports `major_minor` only
  when the key **exists** and is malformed. An absent key, or an absent `versioning`
  block, produces no report.
- `.cwf/templates/cwf-project.json.template` has no `versioning` block. On every fresh
  install, then, the template's own `security.review.max-lines-exclude-paths` defaults are
  inert today.
- The owner settled these in a- (2026-11-22): non-versioning callers use a reader that does
  not demand `major_minor` (OD1); an absent key is a validate violation (OD2); the
  template and `cwf-init` seed the key (OD3).
- The owner settled OD4 at b- review (2026-11-22). In round 1 (robustness-4) the owner
  chose to derive the seed from the repository's highest existing `vX.Y.Z` tag, else
  `v0.1`, and to print it. In round 2 (robustness-1) the owner chose to seed the **next**
  minor (`v3.2.7` → `v3.3`), so that no CwF-computed version can fall at or below an
  existing release.
- Nothing moves reports that are already preserved. `CWF::ReportPreserve` only writes new
  ones. So where FR2 makes a non-default `base-path` take effect for the first time,
  earlier reports stay under `implementation-guide/`. Noting that in the changelog is an
  f- deliverable.
- OD5 (how far the audit reaches) is settled by FR6: every read of the file, not only
  `eval { read_config() }`.

## Functional Requirements
### Core Features
- **FR1 — validate reports an absent key.** `cwf-manage validate` reports a violation
  when `versioning.major_minor` is absent. This includes an absent `versioning` block. The
  report names the key, the file, and the fix (set it to a value like `"v1.0"`). A
  malformed value is still reported, as it is today.
- **FR1a — the spec matches.** `CWF-PROJECT-SPEC.md` and
  `.cwf/docs/workflow/versioning-standard.md` say that `versioning.major_minor` is
  required, and give the reason: other settings must not depend on it being present by
  accident, and validate now reports it.
- **FR2 — settings that don't depend on versioning still apply.** With
  `versioning.major_minor` absent or malformed, or the `versioning` block not an object,
  and the rest of the config valid, each
  setting below takes effect in the helper that uses it, exactly as it would with the key
  present:
  - `security.review.exclude-paths.*` (and its deprecated alias) and
    `security.review.max-lines`, in `security-review-changeset`;
  - `directory-structure.base-path`, in `security-review-changeset` (preserved-review
    exclusions and the task-doc pathspec), in `review-report-preserve`, and in the
    review-capture hook. The last two decide the task tree they write into, and both reach
    the same `CWF::ReportPreserve` path, so they must agree.
- **FR3 — an unusable config is named, not swallowed.** The config is **absent** only
  when nothing exists at its path (ENOENT). That case stays silent: it is the documented
  "nothing configured" case. Anything else that stops an FR2 reader using the file is
  **unusable**. The classes are: unreadable (including a dangling symlink or a
  non-regular file), invalid JSON, and not a JSON object. For an unusable config, each
  process that reads it writes one stderr line, once per run. The line names the class and
  lists the settings that fell back to their defaults. It never includes the file's
  contents. The review-capture hook is the exception: it runs once per reviewer and its
  stderr reaches the session, so it writes this line to the capture log
  (`.cwf/changeset-review-capture.log`) instead. That keeps `CWF::ReportPreserve`'s
  never-prints contract to its one existing exception.
- **FR3a — review settings fall back to the built-ins.** With an unusable config, the
  exclusions and the cap are the built-in defaults, so more is reviewed, never less.
- **FR3b — `base-path` falls back to `implementation-guide`.** With an unusable config,
  reports are preserved under `implementation-guide/`, and the `.gitattributes` entry names
  `implementation-guide/**`.
- **FR4 — the versioning helpers still demand the key.** `cwf-version-bump`,
  `cwf-version-tag`, `cwf-version-next`, and every other caller that computes a version
  from `major_minor`, refuse when the key is absent or malformed, or when `versioning`
  is not an object. The message names the key (`versioning` or
  `versioning.major_minor`) with a fixed reason. It never prints a Perl error or config
  text. Their behaviour is otherwise unchanged.
- **FR5 — fresh installs start with the key.** On a fresh `/cwf-init`, the config it
  writes has a valid `versioning.major_minor`, worked out by deterministic code rather than
  by the model:
  - Candidates are the repository's tags that match exactly `vX.Y.Z` (ASCII digits, no
    suffix, each component at most 9 digits). They are ordered numerically by X, then Y,
    then Z.
  - With at least one candidate, the seed is the next minor of the highest: `vX.(Y+1)`
    (`v3.2.7` → `v3.3`).
  - With none, the seed is `v0.1`.
  - If the tags cannot be listed, the seed is `v0.1`, and a stderr line says the tags
    could not be read and that the value should be checked.
  - The seed must pass the NFR3 accepted set before it is written. If it fails, the seed
    is `v0.1`, with the same warning.
  - `/cwf-init` prints the value it seeded and where it came from: "from tag `vX.Y.Z`", or
    "no release tags found; check this if the clone is shallow". `validate` on a fresh
    install reports no violation for it.
- **FR5a — existing installs.** `/cwf-init` re-run over an existing config leaves
  `versioning` untouched, whether `major_minor` is set or absent. An install without the
  key, upgraded or re-initialised, gets the FR1 violation and its fix, and nothing else
  fails or changes because of it.
- **FR6 — the audit is recorded and repeatable.** Every place in `.cwf/` that reads
  `cwf-project.json` is listed in the implementation-exec record, with:
  - the searches that found it, so a reviewer can re-run them;
  - what it reads;
  - its outcome: fixed under FR2/FR3, or left with a stated reason.
  The audit covers `eval { read_config() }` and every other read of the file, including
  `CWF::WorkflowFiles::load_config` and its callers, `trunk_ref`, `derive_base_path`, and
  the hooks.

### User Stories
- **As an** owner upgrading an old install, **I want** `validate` to tell me
  `versioning.major_minor` is missing **so that** I fix it before trusting my review
  settings.
- **As an** owner with declared review exclusions, **I want** them to apply whether or
  not I tag releases **so that** a key the review code does not need cannot switch them off.
- **As a** new CwF user, **I want** a fresh install to pass `validate` **so that** my first
  sight of CwF is not a violation I didn't cause.

## Non-Functional Requirements
### Performance (NFR1)
- None: config reads are not on a performance-sensitive path. This requirement is dropped
  rather than given an unmeasured threshold.

### Usability (NFR2)
- The FR3 line names the consequence in plain terms, the settings that fell back. It
  uses no CwF-internal jargon.

### Maintainability (NFR3)
- Reading the project config without requiring versioning happens in one place. The
  existing readers that already do this (`trunk_ref`, `derive_base_path`,
  `CWF::WorkflowFiles::load_config`) either share it or have the reason they do not
  recorded in the FR6 audit. The task adds no further parallel reader.
- Validate and the versioning helpers accept and reject exactly the same `major_minor`
  values. The accepted set is a whole string of `v`, ASCII digits, `.`, ASCII digits, with
  nothing after it. A trailing newline and non-ASCII digits are rejected; both are
  accepted today.

### Security (NFR4)
- The committed-config invariant holds for the shared reader as a whole, not one key. It
  reads only the committed `implementation-guide/cwf-project.json` and merges no local or
  overlay source, for any key. A test pins this. (`base-path` decides where the
  unsandboxed review-capture hook creates directories, so an overlay would move those
  writes without a diff that looks like a weakening; see
  `security-review-changeset:1980`.)
- No config byte reaches stderr unsanitised. This covers the FR1 (validate) and FR4
  (versioning helper) messages as well as FR3. Reasons are fixed tokens.
- Every exclusion that FR2 brings into effect is listed in the changeset context block,
  with its class. (Rationale: FR2 widens what a config with exclusions declared excludes,
  compared with today's accidental silence. That is intended, because the owner's
  declaration now takes effect, and disclosure is what offsets it.)

### Reliability (NFR5)
- No caller dies where it does not today, with one stated exception: the versioning
  helpers now refuse values that NFR3 newly rejects (a trailing newline, non-ASCII
  digits). Otherwise they keep refusing as they do.
- Malformed shapes inside the config keep their current handling. That handling is:
  - `security` or `security.review` not an object: the declared exclusions and the cap
    fall back to the built-ins, silently;
  - `security.review.max-lines` not a positive integer: the default, with a warning naming
    the key;
  - `directory-structure` not an object, or `base-path` not a string: the
    `implementation-guide` fallback, silently;
  - `base-path` present but rejected: the fallback, with the warning
    `base_path_checked` emits.

## Constraints
- Perl core modules only, with `use utf8;`.
- Every edited file listed in `.cwf/security/script-hashes.json` is refreshed through the
  project's own hash tooling in the same commit, never by hand. Expected examples:
  `.cwf/lib/CWF/Versioning.pm`, `.cwf/lib/CWF/Validate/Config.pm`,
  `.cwf/lib/CWF/ReportPreserve.pm`, `.cwf/lib/CWF/WorkflowFiles.pm`,
  `.cwf/scripts/command-helpers/security-review-changeset` and
  `.cwf/scripts/command-helpers/cwf-apply-artefacts`. The config template is not
  registered.
- Every **new** file under `.cwf/` or `.claude/` that runs, or that tells an agent what to
  do, is added to `.cwf/security/script-hashes.json` in the commit that creates it. Its
  recorded mode has owner bits only. This includes the FR5 seed helper and any new reader
  module.
- Out of scope: renaming the template's deprecated `max-lines-exclude-paths` to
  `exclude-paths.cap`. It belongs to the upgrade-runbook entry, "Upgrade has no runbook:
  each install rediscovers the post-update steps".

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No. It is one config-read
  contract, seen from three sides (validate, readers, seed).
- [ ] **Risk**: Are there high-risk components that need isolation? No. The review-boundary
  change is covered by NFR4.
- [ ] **Independence**: Can parts be worked on separately? Not usefully, because the audit
  feeds every part.

## Acceptance Criteria
- [ ] AC1 (FR1): in a fixture repo whose config has no `versioning` block, and in one whose
  block lacks `major_minor`, `cwf-manage validate` reports a violation naming
  `versioning.major_minor` and exits non-zero. A malformed value still reports. A value
  holding an escape byte, or ending in a trailing newline, is rejected and shown sanitised.
- [ ] AC1a (FR1a): both documents state that the key is required, and why.
- [ ] AC2 (FR2): with `major_minor` absent, then malformed, then with `versioning` set to a
  string, these take effect, with the same result as when the key is present:
  - a declared review exclusion and a declared `max-lines`, in `security-review-changeset`.
    The exclusion is also listed in the changeset context block's excluded lines (NFR4).
  - a non-default `base-path`, in `security-review-changeset`, in `review-report-preserve`
    and in the review-capture hook's run directory, which equals the helper's.
- [ ] AC3 (FR3): for each unusable class (invalid JSON, `[]`, unreadable, dangling
  symlink, a directory at the path), one run of `security-review-changeset` and one run of
  `review-report-preserve` each print exactly one line naming the class and the settings
  that fell back. This holds even when the run reaches the config more than once. The line
  holds no config byte. With nothing at the path, they print none. The review-capture hook
  writes the line to the capture log, not to stderr, and preserves under
  `implementation-guide/`.
- [ ] AC3a (FR3a/FR3b): with an unusable config, the changeset context block shows only the
  built-in exclusions and the default cap, and a preserved report lands under
  `implementation-guide/`.
- [ ] AC4 (FR4): `cwf-version-next` (and `-bump` and `-tag`) refuse in each of these
  cases, and the message names the key with no config byte:
  - the key absent;
  - the key malformed;
  - a trailing-newline value;
  - a value with an escape byte;
  - `versioning` set to a string.
- [ ] AC4a (NFR3): one fixed list of `major_minor` values (valid, a trailing newline,
  non-ASCII digits, an escape byte, empty, a number) gets the same accept/reject verdict
  from validate and from `cwf-version-next`.
- [ ] AC5 (FR5): the seed helper gives these results:
  - tags `v3.2.7`, `v3.10.0`, `v3.9.4` and `v3.2.7-rc1` seed `v3.11` (numeric order, and
    the suffixed tag is ignored);
  - no matching tag seeds `v0.1`;
  - an unlistable tag set seeds `v0.1` with the warning line;
  - a tag with a component over 9 digits is not a candidate;
  - a repository with no tags fetched seeds `v0.1`, and the printed line says no release
    tags were found.
  `/cwf-init` prints the value and its source, validate's versioning check passes, and
  `cwf-manage validate` covers the seed helper's hash entry.
- [ ] AC5a (FR5a): re-running init leaves `versioning` byte-identical, both with the key set
  and with it absent. Without the key, validate reports only the FR1 violation for it.
- [ ] AC5b (NFR5): each malformed shape listed under NFR5 produces, after the change, the
  outcome listed there.
- [ ] AC6 (FR6): f- holds the audit table and the searches that produced it. Re-running
  those searches finds no reader missing from the table, and every row has an outcome.
- [ ] AC7 (NFR4): a test shows that the shared reader ignores a local or overlay config
  placed beside the committed one.
- [ ] AC8: `prove -rQ t/` passes. Each FR and NFR has a test, or a named check for the
  document requirements FR1a and NFR2, which are judged at review.

## Review: requirements

Run key: `8aafa49b3fe3-1795350775`

### Improvements Review

**State**: findings

Summary: the requirement that already-preserved reports stay put, and its test, guard against a report migration nobody proposes; no code moves preserved reports, so state it as context and drop the test

Report: `implementation-guide/311-bugfix-missing-versioning-majorminor-is-silent/plan-reviews/requirements/8aafa49b3fe3-1795350775/improvements.md`

### Misalignment Review

**State**: no findings

Summary: prior finding resolved - the hash-refresh constraint now covers every edited registered file including the config readers to be shared; no reinvented reader or tag helper found

### Robustness Review

**State**: findings

Summary: the unsandboxed review-capture hook derives the task tree through the changed base-path reader but no fallback or warning criterion covers it; tag-derived seed is silently v0.1 on a tagless shallow clone and can overflow into a value validate rejects; reliability rule of no new failures contradicts the tightened major_minor value set

Report: `implementation-guide/311-bugfix-missing-versioning-majorminor-is-silent/plan-reviews/requirements/8aafa49b3fe3-1795350775/robustness.md`

### Security Review

**State**: findings

Summary: the hash-refresh rule covers only files already in the manifest, so the new init seed helper could ship with no tamper detection from validate

Report: `implementation-guide/311-bugfix-missing-versioning-majorminor-is-silent/plan-reviews/requirements/8aafa49b3fe3-1795350775/security.md`

### Best-Practice Review

**State**: findings

Summary: the requirement that every newly-effective review exclusion stays listed in the changeset context block has no acceptance check and is bundled with a non-testable rationale

Report: `implementation-guide/311-bugfix-missing-versioning-majorminor-is-silent/plan-reviews/requirements/8aafa49b3fe3-1795350775/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See j-retrospective.md (Executive Summary, Variance Analysis).

## Lessons Learned
See j-retrospective.md (Key Learnings).
