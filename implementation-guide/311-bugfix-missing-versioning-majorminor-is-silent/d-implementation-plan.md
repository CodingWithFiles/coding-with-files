# Missing versioning major_minor is silent - Implementation Plan
**Task**: 311 (bugfix)

## Task Reference
- **Tracker ID**: internal-311
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/311-missing-versioning-majorminor-is-silent
- **Template Version**: 2.2
- **Review Anchor**: 10399f49f4262f2d344ac14f7afd0672e3d80bbb
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement Missing versioning major_minor is silent following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
The design is c-design-plan.md D1–D7. Each row names the decision it implements.

### Primary Changes
- `.cwf/lib/CWF/Versioning.pm` (hashed):
  - add `project_config_at`, `project_config`, `config_problem_phrase`,
    `major_minor_problem` and `_reset_config_warning` (D1–D3);
  - rewrite `read_config` as the demanding wrapper, with `no-repo`, absent and unusable
    lines (D1);
  - `base_path_checked` reads through `project_config` (D4);
  - `base_path_status` builds `shown` with `printable` (D3);
  - `trunk_ref` reads through `project_config_at` (D4).
- `.cwf/lib/CWF/Validate/Config.pm` (hashed): `_validate_versioning_block` reports every
  `major_minor_problem` token, including an absent block, and shows values through
  `printable` (D2).
- `.cwf/scripts/command-helpers/security-review-changeset` (hashed): `declared_rules` and
  `config_max_lines` call `my ($cfg) = project_config(prog => $PROG)` (D4).
- `.cwf/lib/CWF/ReviewCapture.pm` (hashed): inside `_preserve_at_capture`'s `eval`,
  `local $SIG{__WARN__}` scrubs `[\x00-\x1f\x7f]`, chomps, and calls `warn_nonwrite`
  (D3).
- `.cwf/scripts/command-helpers/cwf-apply-artefacts` (hashed): `derive_base_path` reads
  through `project_config_at(config_path($root))`. Its `log_warn` line is unchanged (D4).
- `.cwf/scripts/command-helpers/cwf-version-seed` (**new**, registered with mode `0500`,
  like `cwf-version-next`) (D5).

### Supporting Changes
- `.cwf/security/script-hashes.json`: refresh the six hashed entries above, and add a
  `cwf-version-seed` entry (`permissions` `0500`, `sha256`), all in the commit that
  makes the edit.
- `.cwf/docs/workflow/versioning-standard.md`: `:45` now says the key is required, and
  the helper table at `:81-83` gains a `cwf-version-seed` row (D6, FR1a).
- `CWF-PROJECT-SPEC.md` `:47`, `:49`, `:167`: `versioning` and `major_minor` are required
  (D6, FR1a).
- `.cwf/docs/skills/security-review.md` (hashed) `:357`: `base_path_checked` reads
  through `project_config` (D6).
- `CHANGELOG.md`: the task entry, through `backlog-manager changelog` at j-. It covers
  the D3 stderr change and the reports already preserved under `implementation-guide/`.
- `BACKLOG.md`, through `backlog-manager add`, in f-. The entries:
  - "Converge the multi-path config readers (`load_config`, `alignment-resolve`) on
    `project_config`" (D7);
  - "`versioning.last_released` and `CWF::Common::parse_semver` accept a trailing
    newline and non-ASCII digits" (D2, D5).
- **Owner-applied patch** (`.claude/` is write-denied to the agent):
  `.claude/skills/cwf-init/SKILL.md` step 2 (run the seed, `--fresh` on creation, abort on
  a non-zero exit) and a `.claude/settings.json` allowlist entry for `cwf-version-seed`
  beside `cwf-version-next`'s. f- writes the patch to
  `<scratch>/task-311/claude-dir.patch` and the owner applies it with `git apply` inside
  the task, before g-. Neither file is hash-registered.
  - The patch touches exactly those two files. Its `settings.json` hunk is one added
    line, `Bash(.cwf/scripts/command-helpers/cwf-version-seed:*)`, and nothing else.
  - An agent wrote it, and it edits the Bash allowlist, so the owner checks it before
    applying: `git apply --stat --check <patch>`, then reads the diff. f- records the
    owner's confirmation of that check (security-2, d- r1).
- Test fixtures whose config lacks `versioning` and whose validate verdict changes under
  FR1 (robustness-1, d- r1):
  - `t/lib/CWFTest/Fixtures.pm` `create_config` (`:892`): add
    `"versioning": {"major_minor": "v0.1"}`. Many suites build on it, including
    `t/cwf-manage-update.t`, `t/installmanifest-integrity.t`, `t/tool-check-seed.t` and
    `t/cwf-manage-phase-baseline.t`.
  - `t/lib/CWFTest/ValidateTree.pm` `$CONFIG` (`:25`): add the same block, so
    `t/data/validate-walker/golden.json` stays byte-identical. A changed golden is a
    signal to read, not to regenerate.
  - `t/cwf-project-template.t` TC-3 (`:41`): the template still has no `versioning`,
    because the seed supplies it. TC-3 now asserts exactly one violation, the absent
    `versioning` block, and nothing else.
  - Any other suite that writes its own config and runs validate is fixed the same way:
    add the block, unless absence is the case under test. f- lists each one in its
    Actual Results.
- Tests: `t/versioning.t`, `t/validate-config.t`, `t/security-review-changeset.t`,
  `t/review-report-preserve.t`, `t/pretooluse-changeset-review-capture.t`,
  `t/cwf-apply-artefacts.t`, `t/cwf-version-next.t`, `t/cwf-version-bump.t`,
  `t/cwf-project-template.t`, `t/lib/CWFTest/Fixtures.pm`, `t/lib/CWFTest/ValidateTree.pm`
  and the new `t/cwf-version-seed.t`.
  Cases are listed in e-.

## Implementation Steps
Each step is one commit, each passes `prove -rQ t/`, and each refreshes the hash of every
registered file it edits.

### Step 1: The reader and the rule (D1, D2, D3), test first
- [ ] In `t/versioning.t`, add failing cases:
  - `project_config_at` for absent, an object, and each read_json token;
  - `project_config` outside a repo (`no-repo`);
  - the scalar-context croak;
  - the emit-once latch, with and without `prog`, and `_reset_config_warning`;
  - the `config_problem_phrase` table, including the fallback and the excluded `no-repo`;
  - `major_minor_problem` over the fixed value list;
  - `read_config`'s absent, `no-repo`, unusable and malformed lines, none carrying config
    bytes. TC-V1 and TC-V2 get their expected text updated.
- [ ] Implement them in `Versioning.pm`. `read_config` keeps its signature.
- [ ] `_major_minor_line` returns one of four fixed lines, keyed by the
  `major_minor_problem` token. Each starts with `implementation-guide/cwf-project.json: `
  and ends in `\n`, so Perl appends no `at ... line N.`:
  - `versioning-absent`: `versioning.major_minor missing (no versioning block); set it to
    a value like "v1.0"`
  - `versioning-not-object`: `versioning is not an object; set versioning.major_minor to a
    value like "v1.0"`
  - `major-minor-absent`: `versioning.major_minor missing; set it to a value like "v1.0"`
  - `major-minor-malformed`: `versioning.major_minor malformed: '<printable value>' is not
    vMAJOR.MINOR; set it to a value like "v1.0"`

  Both absent forms keep today's `versioning.major_minor missing` phrase and the file
  path. The malformed form keeps `versioning.major_minor malformed`, so TC-V4
  (`t/versioning.t:78`, `:83`) passes unchanged (improvements-1, d- r3). As a result, `t/cwf-version-next.t:84-87` and `t/cwf-version-bump.t:76-80` pass
  unchanged, and they stay as the regression for the empty-config case (robustness-1,
  d- r2). `t/versioning.t` asserts all four lines exactly, plus `/\n\z/` and no
  ` at .* line \d+`.
- [ ] Update `base_path_status`'s `shown`: cap the raw value at 60 characters, then apply
  `printable`, and mark a cut with ASCII `...`, not `…`. The cap comes first, so no
  `\x{...}` escape is cut in half, and the line is ASCII only (security-1, d- r1). Tests
  cover a short value holding U+009B and U+202E, and a value over 60 characters holding
  both before, around and after the cut. Each asserts `/\A[\x20-\x7e]*\z/` on the
  warning line.
- [ ] Refresh `Versioning.pm`'s hash.

### Step 2: Validate (D2)
- [ ] `t/validate-config.t`: absent block, block without the key, malformed, trailing
  newline, an escape byte shown escaped.
- [ ] `_validate_versioning_block` calls `CWF::Versioning::major_minor_problem`; the
  module is already loaded (`use CWF::Versioning ()`). Refresh the hash.
- [ ] AC4a joint test: one value list through validate and through `cwf-version-next`.
- [ ] Fixtures in the same commit: `create_config`, `ValidateTree` `$CONFIG`, and TC-3,
  as listed under Supporting Changes. Then `prove -rQ t/` shows the rest, each fixed by
  the same rule.

### Step 3: Move the callers (D4)
- [ ] `security-review-changeset`: `declared_rules`, `config_max_lines`. Rewrite the
  single-reader pin in `t/security-review-changeset.t:2957` and `:2971` to the new set,
  with `project_config` pinned to `config_path` (AC7).
- [ ] `base_path_checked`: `($cfg) = project_config(prog => $prefix) unless $cfg`.
- [ ] `trunk_ref` and `derive_base_path` onto `project_config_at`. Existing
  `t/cwf-apply-artefacts.t` cases still pass. Add the "nothing at the path prints
  nothing" case.
- [ ] Tests for AC2 (absent, malformed, and `versioning` as a string, with exclusions,
  `max-lines` and `base-path` all effective) and AC3 (one line per unusable class, none
  for absent). Refresh hashes.

### Step 4: The hook (D3)
- [ ] `ReviewCapture.pm` `_preserve_at_capture`: the scrubbing `local $SIG{__WARN__}` →
  `warn_nonwrite`.
- [ ] `t/pretooluse-changeset-review-capture.t`: the FR3 line and a rejected base-path
  reach both the log and stderr, as one scrubbed line each (`\n`, `\e`, U+009B, U+202E).
  Refresh the hash.

### Step 5: The seed (D5)
- [ ] `t/cwf-version-seed.t` first. Cases:
  - `--help`; an unknown argument;
  - absent config; `no-repo`; an unusable config;
  - `versioning` present → kept;
  - no `--fresh` on an old config → the recovery line, no write;
  - `--fresh` with tags `v3.2.7`, `v3.10.0`, `v3.9.4`, `v3.2.7-rc1` → `v3.11`;
  - no tags → `v0.1` with the shallow-clone line;
  - a git failure → `v0.1` with the "could not be read" line;
  - a 10-digit component is not a candidate;
  - `--fresh` with the config read-only: exit 1, a message on stderr, no
    `versioning.major_minor:` line on stdout, and the config bytes unchanged
    (robustness-2, d- r1).
- [ ] Write the helper, following `cwf-version-next`'s argument handling and
  `checkpoints-branch-manager:190`'s tag listing. `chmod 0500`, and add the manifest
  entry.

### Step 6: Documents and owner patch (D6, D7)
- [ ] `versioning-standard.md`, `CWF-PROJECT-SPEC.md`, `security-review.md:357` (refresh
  its hash).
- [ ] Write `claude-dir.patch`. Ask the owner to run `git apply --stat --check`, read the
  diff, then apply it. Stop until they confirm, and record that confirmation.
- [ ] `backlog-manager add` for the two D7/D2 entries.
- [ ] f- records the FR6 audit table and the two D7 searches.

## Code Changes
### Before (`Versioning.pm:48-65`)
```perl
sub read_config {
    my $path = config_path();
    -f $path or die "cwf-project.json not found at $path\n";
    my ($cfg, $why, undef, $detail) = read_json($path);
    die 'Invalid JSON in ' . display($path) . ": $detail\n" if ...;   # leaks $detail
    my $mm = $cfg->{versioning}{major_minor};                          # Perl error if not a hash
    die "versioning.major_minor missing ..." unless defined $mm;
    ...
}
```

### After
```perl
sub read_config {
    my ($cfg, $why) = project_config();
    die "not inside a git repository\n"                         if ($why // '') eq 'no-repo';
    die "implementation-guide/cwf-project.json not found\n"     if ($why // '') eq 'absent';
    die 'implementation-guide/cwf-project.json ' . config_problem_phrase($why) . "\n"
        unless $cfg;
    if (my $p = major_minor_problem($cfg)) { die _major_minor_line($p, $cfg) }
    return $cfg;
}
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

## Review: implementation

Run key: `44ef2b602ca4-1795353057`

### Improvements Review

**State**: findings

Summary: the new malformed-major_minor error drops the existing "malformed" wording, so an existing versioning test fails; keeping the phrase, as the plan already does for the missing-key case, leaves that test passing unchanged

Report: `implementation-guide/311-bugfix-missing-versioning-majorminor-is-silent/plan-reviews/implementation/44ef2b602ca4-1795353057/improvements.md`

### Misalignment Review

**State**: no findings

Summary: the new fixed error lines for a missing or malformed versioning key reuse the printable helper and the validate rule's fix wording, and keep the text the version-next and version-bump tests already check

### Robustness Review

**State**: no findings

Summary: the prior round's fix is in place: the new read_config failure lines keep the old "versioning.major_minor missing" phrase and the file path, so the version-next and version-bump tests pass unchanged, and no other test depends on the old wording

### Security Review

**State**: no findings

Summary: the rejected base-path warning is ASCII-only through printable, the read_config failure lines no longer carry config bytes, the trunk lookup still refuses an unusable config, and the agent-written allowlist patch is owner-checked before applying

### Best-Practice Review

**State**: no findings

Summary: implementation plan still follows Perl throw-not-return, user-facing error-message, consistent-CLI, safe-write and test-first practice; the four fixed error lines ending in a newline are a proportionate string-exception choice; Go and Postgres sources do not apply

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See j-retrospective.md (Executive Summary, Variance Analysis).

## Lessons Learned
See j-retrospective.md (Key Learnings).
