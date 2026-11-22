# Missing versioning major_minor is silent - Testing Plan
**Task**: 311 (bugfix)

## Task Reference
- **Tracker ID**: internal-311
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/311-missing-versioning-majorminor-is-silent
- **Template Version**: 2.2
- **Review Anchor**: d257d6414a33f72a3211f32e1e9d7d9bc528fd04

## Goal
Define test strategy and validation approach for Missing versioning major_minor is silent.

## Test Strategy
### Test Levels
- **Unit** (`t/versioning.t`, `t/validate-config.t`): the reader pair, the latch, the
  phrase table, `major_minor_problem` and the `read_config` lines, all in-process.
- **Helper-level integration**: each changed helper runs as a subprocess against a
  temporary git repo built with `CWFTest::Fixtures`. The helpers are
  `security-review-changeset`, `review-report-preserve`, the review-capture hook,
  `cwf-apply-artefacts`, `cwf-version-next`/`-bump`/`-tag`, `cwf-version-seed` and
  `cwf-manage validate`.
- **Acceptance**: one row per AC below, each naming its test file. Document ACs (AC1a, and
  NFR2's wording) are checked by reading, at g-.

### Coverage Targets
- Every AC has at least one automated assertion, except AC1a and AC6, which are review
  checks.
- Every `major_minor_problem` token, every `config_problem_phrase` token (plus the
  fallback), and every seed exit path has a case.
- Regression: the existing suite passes unchanged, apart from the expectation updates d-
  lists (TC-V1, TC-V2, TC-3, the `:2957`/`:2971` pin) and the fixture additions.

## Test Cases
Each case runs in a fresh temp repo. "Unusable classes" means: invalid JSON, `[]`,
unreadable (mode 0000, skipped when running as root), a dangling symlink, and a directory
at the path.

### Functional Test Cases
- **TC-1 (AC1)** `t/validate-config.t`
  - **Given**: configs with no `versioning`; with `versioning: {}`; with `major_minor`
    `"1.0"`, `"v1.0\n"`, `"v1.\x{1b}0"`, `"v١.٠"`.
  - **When**: `cwf-manage validate` runs.
  - **Then**: one violation naming `versioning.major_minor`, a non-zero exit, and any shown
    value escaped (`\x{a}`, `\x{1b}`), with no raw control byte in stdout.
- **TC-2 (AC2)** `t/security-review-changeset.t`, `t/review-report-preserve.t`,
  `t/pretooluse-changeset-review-capture.t`
  - **Given**: a config declaring an exclusion, `max-lines: 50` and `base-path: docs/ig`.
    In it, `major_minor` is in turn absent, `"x"`, and `versioning` is `"str"`.
  - **When**: each helper runs.
  - **Then**:
    - the exclusion applies and appears in the context block's excluded lines;
    - the cap is 50;
    - the report lands under `docs/ig/`, and the hook's run directory matches
      `preserved_run_dir`.

    Results are identical to a run with a valid `major_minor`.
- **TC-3 (AC3)** same files
  - **Given**: each unusable class, and separately nothing at the path.
  - **When**: `security-review-changeset` runs, and so does `review-report-preserve`. The
    run must reach the config at least twice, by exclusions plus `base-path`.
  - **Then**: exactly one stderr line per run. It starts with the program name, names the
    class phrase, and names "review exclusions, the line cap and the report directory".
    It holds no byte of the config, and planted content such as `SECRET` never appears.
    Nothing at the path gives zero lines.
- **TC-3h (AC3, as amended in c- D3)** `t/pretooluse-changeset-review-capture.t`
  - **Given**: an unusable config, then separately a `base-path` of `"../x\x{9b}\x{202e}"`.
  - **When**: the hook preserves a report.
  - **Then**: the FR3 line, and then the rejected-base-path warning, each appear once in
    the capture log **and** once on stderr. Each is a single line matching
    `/\A[\x20-\x7e]*\z/`. The report lands under `implementation-guide/`.
- **TC-3a (AC3a)** `t/security-review-changeset.t`: with an unusable config, the context
  block lists only the built-in exclusions, and the cap is the default.
- **TC-4 (AC4)** `t/cwf-version-next.t`, `t/cwf-version-bump.t`, `t/cwf-version-tag.t`
  - **Given**: `major_minor` absent, `"1.0"`, `"v1.0\n"`, `"v1.\x{1b}0"`, and `versioning`
    set to `"str"`.
  - **When**: each helper runs.
  - **Then**:
    - a non-zero exit, with one stderr line equal to the D1 fixed line for that token;
    - no raw config byte, and no ` at ... line N`;
    - no tag created and no file written.
- **TC-4a (AC4a)** `t/validate-config.t`: one value list (`v1.0`, `v1.0\n`, `v١.٠`,
  `v1.\x{1b}0`, `""`, `1.0` as a number). For each, validate's pass/fail equals
  `cwf-version-next`'s exit-zero/non-zero.
- **TC-5 (AC5)** `t/cwf-version-seed.t`. Tags are created with `git tag`:
  - `v3.2.7 v3.10.0 v3.9.4 v3.2.7-rc1` → `versioning.major_minor: v3.11 (next minor after
    v3.10.0)`, and the config is written;
  - `release-1`, which matches no tag, gives `v0.1`;
  - `v1.0.1234567890` alone gives `v0.1`, as it is not a candidate;
  - no tags gives `v0.1`, and the line says no release tags were found (shallow clone);
  - `GIT_DIR` pointed at a broken repo gives `v0.1`, with "could not be read";
  - after each write, `cwf-manage validate` reports no versioning violation;
  - the manifest has a `cwf-version-seed` entry with mode `0500`, and validate covers it.
- **TC-5a (AC5a)** `t/cwf-version-seed.t`
  - **Given**: a config with `versioning` set, then one without it.
  - **When**: the helper runs without `--fresh`, twice.
  - **Then**:
    - the config is byte-identical after each run;
    - the absent case prints the line naming `cwf-version-seed --fresh` and exits 0;
    - validate then reports only the FR1 versioning violation.
- **TC-5c (D5 failure paths)** `t/cwf-version-seed.t`:
  - `--help` prints usage and exits 0;
  - an unknown argument exits 2 with usage;
  - outside a repo, exit 1 with `not inside a git repository`, and no write;
  - with each unusable class, exit 1 with the phrase, and no write;
  - with no config, exit 1;
  - with `--fresh` on a read-only config: exit 1, a stderr message, no
    `versioning.major_minor:` line on stdout, and the bytes unchanged.
- **TC-5b (AC5b/NFR5)** `t/security-review-changeset.t`, `t/versioning.t`. Each shape gets
  its listed outcome:
  - `security` not an object;
  - `security.review` not an object;
  - `max-lines` 0, -1, or `"50"`, with the warning naming the key;
  - `directory-structure` not an object;
  - `base-path` set to a number;
  - `base-path` rejected, with the warning.
- **TC-7 (AC7/NFR4)** `t/security-review-changeset.t`:
  - the rewritten `:2957`/`:2971` pin checks the reader set, and that `project_config`
    resolves only through `config_path`;
  - behaviourally, a `cwf-project.local.json` beside the committed file declaring a
    different exclusion and `base-path` changes nothing.
- **TC-U (unit, D1–D3)** `t/versioning.t`:
  - `project_config_at` returns `({}, 'absent')`, an object, and each `read_json` token;
  - outside a repo, `project_config` returns `({}, 'no-repo')`;
  - scalar context croaks;
  - the warning fires once per process with `prog`, never without it, and again after
    `_reset_config_warning`;
  - the phrase table maps every token, has a fallback, and excludes `no-repo`;
  - the four `_major_minor_line` lines are exact;
  - `read_config` covers `no-repo`, absent and unusable;
  - `base_path_status` `shown` is ASCII-only for a short value and an over-60 value
    holding U+009B and U+202E around the cut, and ends in `...` when cut.
- **TC-A (D4)** `t/cwf-apply-artefacts.t`: the existing cases pass, and with nothing at
  the path no warning is printed.
- **TC-R (regression)**: `t/cwf-project-template.t` TC-3 asserts exactly one violation,
  for absent `versioning`. The validate-walker golden file stays byte-identical.

### Non-Functional Test Cases
- **Security (NFR4)**:
  - TC-1, TC-3, TC-3h, TC-4 and TC-U assert that no raw config byte appears, by
    planting `\x1b`, `\n`, U+009B, U+202E and `SECRET`;
  - TC-7 pins the committed-config invariant;
  - TC-2 pins the disclosure of exclusions.
- **Usability (NFR2)**: at g-, read the FR3 line and the seed lines for jargon (no
  "token", "latch" or "FR"). Record the verdict.
- **Reliability (NFR5)**: TC-5b, and the `trunk_ref` refusal tests (`t/versioning.t`
  TC-7–TC-9 and `t/task-workflow-delete-merged.t:309-327`) pass unchanged.
- **Maintainability (NFR3)**: TC-4a, plus AC6's audit table in f-, re-checked at g- by
  re-running its searches.
- **Performance (NFR1)**: dropped in b-, so there are no tests.

## Test Environment
### Setup Requirements
- Temp git repos from `CWFTest::Fixtures` (`create_config` now carries `versioning`).
  Tests that need an absent block write their own config.
- The unreadable-file cases skip under root. The read-only seed case checks `-w` first,
  and skips when the file stays writable.
- No network access. Tags are created locally.

### Automation
- `prove -rQ t/`, run in the background at g- while the other checks run.
- `cwf-manage validate` must be clean after every commit (checkpoint helper).

## Validation Criteria
- [ ] Every TC above passes in `prove -rQ t/`
- [ ] AC1a: `CWF-PROJECT-SPEC.md` and `versioning-standard.md` say the key is required, and
  why (read at g-)
- [ ] AC6: the f- audit searches re-run with no missing reader
- [ ] NFR2 wording check recorded
- [ ] The owner has applied the `.claude/` patch after `git apply --stat --check`. The
  `/cwf-init` seed step and the allowlist entry are present.
- [ ] `cwf-manage validate` is clean, with no sha256 violations

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See j-retrospective.md (Executive Summary, Variance Analysis).

## Lessons Learned
See j-retrospective.md (Key Learnings).
