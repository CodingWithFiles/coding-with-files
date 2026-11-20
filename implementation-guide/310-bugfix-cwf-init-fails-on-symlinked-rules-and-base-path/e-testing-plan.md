# cwf-init fails on symlinked rules and base-path - Testing Plan
**Task**: 310 (bugfix)

## Task Reference
- **Tracker ID**: internal-310
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/310-cwf-init-fails-on-symlinked-rules-and-base-path
- **Template Version**: 2.2
- **Review Anchor**: 08ba11469f12a951335cd4b5a7986d26da738fae

## Goal
Prove b- FR1–FR6 and AC1–AC3 hold for the d- plan. The tests also cover each case the
c-/d- reviews asked e- to carry.

## Test Strategy
### Test Levels
- **Unit**: `t/versioning.t` tests `CWF::Versioning::base_path_status`.
- **Integration**: the helper run as a subprocess on temp trees.
  - The bundle, link and `requires` cases go in `t/cwf-apply-artefacts.t`, using its
    `build_source`, `build_installed` and `run_helper` fixtures.
  - The base-path cases go in `t/gitattributes-entry.t`, using its `host_repo` and a real
    git.
- **Regression**: the full `prove -rQ t/` run. It includes the AC3 suites unchanged:
  - the existing `t/cwf-apply-artefacts.t` cases;
  - `t/security-review-changeset.t`;
  - the ReportPreserve tests;
  - `t/fence-converged-sites.t`.
- **Baseline proof (FR6)**: g- runs the FR1 and FR4 default-row tests against `aa981283`
  and records that they fail there.

### Test Coverage Targets
- Every FR2 refusal cause and every D4 cause has its own case. Each case asserts all of:
  - the exit code (`3`);
  - the one refusal line: the manifest path and the cause, and no empty digest;
  - `.cwf-rules/` byte-identical to before the run, or still absent.
- Every `derive_base_path` outcome and warning token has its own case.
- There is no line-coverage figure. The suite has no coverage tooling, and adding it is out
  of scope.

## Test Cases
Fixture shapes:
- **"Installed layout"**: one root, used as both `<root> <root>`. It holds the manifest's
  files as regular files in `.cwf-rules/`, and `.claude/rules/<name>` symlinks to
  `../../.cwf-rules/<name>` (`install.bash`'s shape).
- **"Own checkout"**: `.claude/rules/<name>` is a regular file and there is no
  `.cwf-rules/`.
- **Refused**: means all of: exit 3, the refusal line, and `.cwf-rules/` unchanged.

### Rules bundle: bootstrap (`t/cwf-apply-artefacts.t`)
- **TC-B1 (FR1, FR5, FR6)**
  - **Given**: an installed layout with the manifest's digests.
  - **When**: `--bootstrap-init` runs three times.
  - **Then**:
    - Run 1 exits 0, and there is no `mismatch` text on stderr.
    - Every listed `.cwf-rules/<name>` is a regular file with the manifest digest.
    - Every `.claude/rules/<name>` is a link whose `readlink` is
      `../../.cwf-rules/<name>`.
    - Runs 2 and 3 exit 0, with no `bootstrap-init overwrote` line.
    - After runs 2 and 3, `.gitignore`, `.gitattributes`, `CLAUDE.md`, `.cwf-rules/` and
      `.claude/rules/` are byte-identical to how run 1 left them. In `.gitattributes` the
      entry appears exactly once.
    - Also byte-identical: `.githooks/` and `core.hooksPath`, wherever the fixture has
      git.
- **TC-B2 (FR2 accepting case)**
  - **Given**: an own-checkout tree whose listed file matches the manifest.
  - **Then**:
    - exit 0;
    - `.claude/rules/<name>` is still a regular file with unchanged bytes;
    - `.cwf-rules/<name>` holds the same bytes.
- **TC-B3: refusals.** Each case below is refused, with the given manifest path and cause:

  | # | Fixture | Path named | Cause |
  |---|---|---|---|
  | a | installed layout, `.cwf-rules/<name>` tampered | `.cwf-rules/<name>` | `content does not match the manifest (manifest=<m>, file=<f>)`, both 64-hex |
  | b | own checkout, `.claude/rules/<name>` tampered | `.claude/rules/<name>` | content mismatch |
  | c | link present, `.cwf-rules/<name>` absent | `.cwf-rules/<name>` | `missing` |
  | d | directory at `.claude/rules/<name>` | `.claude/rules/<name>` | `not a regular file` |
  | e | FIFO at `.claude/rules/<name>` (`POSIX::mkfifo`), run under `alarm` | `.claude/rules/<name>` | `not a regular file`; the run does not hang |
  | f | `.claude/rules/<name>` mode 0000 (skipped when euid 0) | `.claude/rules/<name>` | `not readable (…)` |
  | g | no `.claude/rules/` | `.claude/rules/` | `missing` |
  | h | `.cwf-rules` is a symlink to a directory | `.cwf-rules` | `is a symlink` |
  | i | `.claude/rules` is a symlink | `.claude/rules` | `is a symlink` |
  | j | `.claude` is a symlink | `.claude` | `is a symlink` |
  | k | `.claude/rules/<name>` is a link, and `.cwf-rules/<name>` is itself a symlink | `.cwf-rules/<name>` | `is a symlink` |
  | l | directory at `.cwf-rules/<name>` | `.cwf-rules/<name>` | `destination is not a regular file` |
  | m | two listed files: the first (sorting first) is a good regular file that needs writing, the second is tampered; `.cwf-rules/` absent | the second | mismatch, and `.cwf-rules/` still absent (no `make_path`) |
  | n | manifest `files` key `sub/x.md` | `.claude/rules/sub/x.md` | `not a plain file name` |

  The refusal lines in (h–j) use the guard's form, `cwf-rules-bundle: refused <rel>:
  <reason>`. Every other case uses `cwf-rules-bundle/<rel>: refused <path>: <cause>`.
- **TC-B4 (separate roots)**
  - **Given**: `--bootstrap-init` with `source_root` ≠ `git_root`. The source
    `.claude/rules/<name>` is a symlink, and the destination `.cwf-rules/<name>` is absent.
  - **Then**: refused, `missing`, naming `.cwf-rules/<name>`. It does not pass silently.
- **TC-B5 (D7 skip; later rows still run)**
  - **Given**: case TC-B3a.
  - **Then**:
    - stderr has `claude-rules-symlinks: skipped: cwf-rules-bundle was refused`;
    - the tampered target's link is not created or changed;
    - the `claude-md-preamble` block was still written to `CLAUDE.md`;
    - exit 3.
- **TC-B6 (D7 with no recorded result)**
  - **Given**: a source manifest with no `cwf-rules-bundle` entry, and `.cwf-rules/`
    holding rules.
  - **Then**: the "not found in source manifest" warning, and the link step still creates
    the links.
  - The no-manifest branch is covered by the existing exit-2 case, unchanged.
- **TC-B7 (dry run)**: an own-checkout bootstrap with `--dry-run` creates no
  `.cwf-rules/`, logs `would install`, and exits 0.

### Rules bundle: update path (`t/cwf-apply-artefacts.t`)
- **TC-U1 (NFR5, missing clone file)**
  - **Given**: a clone source missing one listed file, and a directory at that name's
    `.cwf-rules/<name>`.
  - **Then**: the file is warned about and skipped, the directory is not refused, and
    the run exits 0.
- **TC-U2 (TC-FR5-KEEP)**
  - **Given**: an update where on-disk ≠ installed baseline ≠ new, run with
    `CWF_UPGRADE_RESOLVE=keep`.
  - **Then**: `.cwf-rules/<name>` is unchanged, and the run exits 0.
- **TC-U3 (TC-FR5-NEW)**: as TC-U2, with `new`. `.cwf-rules/<name>` equals the source
  bytes, and the run exits 0. These two cases close the BACKLOG item "Restore
  CWF_UPGRADE_RESOLVE keep/new coverage without rules-inject".
- **TC-U4 (D3 on update)**
  - **Given**: an update path where `.claude/rules` is a symlink.
  - **Then**: the bundle and link steps are both refused with `is a symlink`, and the run
    exits 3.
  - The existing TC-RS-1 to TC-RS-3 pass unchanged.

### Base-path (`t/gitattributes-entry.t`)
- **TC-G1 (FR4 row 3, FR6)**
  - **Given**: a config copied from `.cwf/templates/cwf-project.json.template`, with no
    `versioning` and no `directory-structure`.
  - **Then**: `.gitattributes` gains exactly `implementation-guide/** text=auto eol=lf`,
    with no warning.
- **TC-G2 (FR4 row 1)**: the template config plus `"directory-structure": {"base-path":
  "tasks"}` writes `tasks/** text=auto eol=lf` and no default entry.
- **TC-G3**: with no `cwf-project.json`, the default entry is written and there is no
  warning (`absent`).
- **TC-G4**: shape and read warnings. Each case writes the default entry, and its stderr
  warning carries exactly this token:

  | Config | Token |
  |---|---|
  | `base-path` is `["x"]` | `base-path is not a string` |
  | `directory-structure` is `"x"` | `directory-structure is not an object` |
  | top-level `[]` | `not an object` |
  | top-level `null` | `not an object` |
  | invalid JSON containing a raw ESC byte | `invalid-json` |

  For the invalid-JSON case, the whole stderr contains no byte in `[\x00-\x08\x0b-\x1f\x7f]`.
- **TC-G5 (rejected value with a newline)**
  - **Given**: a `base-path` of `"a\nb"`.
  - **Then**:
    - no entry is written;
    - exactly one warning line, which contains no raw newline from the value;
    - exit 0.
  - The existing five rejected-value cases pass unchanged.
- **TC-G6 (config read from `git_root`)**: the helper runs with a cwd outside the host
  repo and still writes the host's base-path.
- **TC-G7 (NFR3 divergence)**
  - **Given**: a config with no base-path.
  - **Then**: the entry's prefix written by the helper equals
    `CWF::ReportPreserve::_task_tree_name` run in that repo.

### `base_path_status` (`t/versioning.t`)
- **TC-V1**: one case per state. Each result is a hashref with the documented keys:
  - `silent`, with `why` undef: absent, null or empty;
  - `silent`, with each shape token;
  - `rejected`, with `shown` sanitised;
  - `valid`.
- **TC-V2**: in scalar context, `my $r = base_path_status($rejected_cfg)` gives a hashref,
  never the string value.
- **TC-V3**: `base_path_checked`'s existing cases pass unchanged.

### Non-Functional Test Cases
- **Performance**: none (NFR1).
- **Security (NFR4)**:
  - TC-B3e (no hang), h–k and n (no link followed) and TC-G4 (no raw bytes echoed) are the
    executable part.
  - "One read per file, the written bytes are the hashed bytes" is checked at the f-
    changeset review, because a test cannot reliably race it.
- **Usability (FR3)**: every TC-B3 row asserts the full refusal line.
- **Reliability (NFR5)**: TC-U1 to TC-U4 and the unchanged existing suites.

## Test Environment
### Setup Requirements
- Core Perl only (`File::Temp`, `POSIX::mkfifo`, `JSON::PP`, `Digest::SHA`). git is needed
  for `t/gitattributes-entry.t`, which already skips without it.
- TC-B3f is skipped when euid is 0.

### Automation
- `prove -rQ t/`, run in the background in g-.
- For the FR6 baseline proof, g- runs the new test files against `aa981283`'s
  `cwf-apply-artefacts` and `Versioning.pm` in an isolated worktree, and records the
  failing output.
- The `SKILL.md:72` owner edit (D6) is checked in g- by grepping for the new wording.

## Validation Criteria
- [ ] Every TC above passes in `prove -rQ t/`, and the full suite is green (AC1).
- [ ] FR6: TC-B1 and TC-G1 fail against `aa981283`, and the output is recorded in g-.
- [ ] `cwf-manage validate` is OK (AC2).
- [ ] The AC3 suites pass unchanged.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
Captured in `j-retrospective.md` § Key Learnings.
