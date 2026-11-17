# Review vendored CwF trees by manifest match - Testing Plan
**Task**: 309 (feature)

## Task Reference
- **Tracker ID**: internal-309
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/309-review-vendored-cwf-trees-by-manifest-match
- **Template Version**: 2.2
- **Review Anchor**: ddf5081c250834b05087ed1feb9a371fd5c520e1

## Goal
Define test strategy and validation approach for Review vendored CwF trees by manifest match.

## Test Strategy
### Test Levels
- **Unit** (`t/upstream-classify.t`, `t/upstream-pins.t`): `CWF::Upstream` against fixture repositories built in a temp dir. Each fixture has a release commit, an install laid down from it at the mapped paths, a Baseline, and a window.
- **Integration** (`t/security-review-changeset.t`, `t/install-bash-read-tree.t`): the changeset helper run end to end through the existing `run_helper_binary` / fixture builders; `install.bash` run against a local `file://` source.
- **Regression**: `prove -rQ t/`, which includes the existing exclusion tests, unchanged (FR10).
- **Acceptance (g-, one-off)**: the FR3 AC1 old-versus-new diff (d- Step 5), and a real v2.0.308-sized laydown that stays under the default cap with no exclusion (AC11).

### Test Coverage Targets
- Every `classify` state and every cause token has at least one test that reaches it.
- Every AC in `b-requirements-plan.md` maps to a TC below.
- Every security-relevant rule has a negative case, where the input that must not be set aside is shown to stay in review: the fixed path set, never-set-aside, the gate, deletions, replace/graft, charset and partial clone.

## Test Cases
### Functional Test Cases
- **TC-1 Clean laydown (FR1, FR2)**
  - Given an install at release R1, upgraded in the window to R2 in the real source layout (`.cwf/` and all three bundle trees).
  - When the helper builds the changeset.
  - Then every laid-down path is set aside as `derived-upstream`, and the cap count has zero files and zero lines from them. Non-CwF-owned changes (`.claude/settings.json`, `.gitignore`, `CLAUDE.md`, `.githooks/`) are reviewed and counted, and the paths missing from the diff equal the paths missing from the cap count.
- **TC-2 Not upstream (FR1)**
  - Given TC-1, plus one of the following in turn: an added file; an edited file; a mode-only change; a file swapped for a symlink; the deletion of a file R2 still ships.
  - Then that path is in the diff and counted.
- **TC-3 Dropped file (FR1, c- D2)**
  - Given R2 drops a file that R1 shipped, and the install deletes it unedited.
  - Then the deletion is set aside. The deletion of an adopter-added file stays reviewed, as does the deletion of a file edited before it was deleted. With R1 absent from the object store, every deletion stays reviewed.
- **TC-4 Fix round (FR1, c- D2)**
  - Given a reviewed end E from round 1 of TC-1 and TC-3.
  - When round 2 runs from E.
  - Then the same laydown, dropped-file deletions included, is set aside again with no configuration change.
- **TC-5 Mismatch, downgrade, stray (FR1)**
  - Given each of: the record names a release other than the laydown's; a downgrade to R0; a stray record whose `cwf_sha` lays down none of the window's files.
  - Then nothing set aside differs from the named release, and a stray record sets nothing aside.
- **TC-6 Gate (FR3, c- D3)**
  - Given each of: this repository (no install record); a record added in the window; a record committed in an earlier phase; a Baseline pointing at a historical non-install `.cwf/version` (a fixture modelled on `8afb7c81`, `cwf_version=v0.2.1` only); a Baseline of `HEAD`, a branch name, or a leading `-`.
  - Then there is no `derived-upstream` rule and no `upstream-*` note.
- **TC-7 Reporting (FR4, NFR2)**
  - On `ok`: the `# excluded … derived-upstream` lines list exactly the upstream paths, in both directions. The output has `note upstream-ref`, `note upstream-release` and `note upstream-residual`, no more than three lines beyond the path list. A malformed ref (`-x`, `a..b`) omits `upstream-ref` only.
- **TC-8 Release records (FR5)**
  - `.cwf/version`, `.cwf/security/script-hashes.json` and `.cwf/install-manifest.json` are always in the diff, even when they equal the release.
- **TC-9 Residual (FR6)**
  - Given a crafted local commit that lays down a planted `.cwf/` file, `.githooks/pre-commit` and `.claude/settings.json`, with the record pointed at it.
  - Then the planted `.cwf/` file is set aside and the residual note is printed, and the hook file and the settings file are both reviewed.
- **TC-10 Fail closed (FR7)**
  - One case per cause, on the TC-1 fixture: `record-absent`, `record-unreadable`, `sha-malformed`, `commit-absent`, `release-unreadable` (a commit present with its tree missing, and an empty listing), and `git-failed-<step>` (an injected `diff-tree` failure).
  - Then each gives a full review and exactly one `note upstream-unavailable <cause>`, with `paths` empty.
- **TC-11 Partial clone (c- D3)**
  - (a) Config set, no record → silent `none`.
  - (b) Config set, with a record → `partial-clone`.
  - (c) A real `--filter=blob:none` clone with the Baseline blob missing → silent, and no fetch is attempted (no network: `file://` source removed after cloning). If (c) cannot be built reliably, g- records it as a known gap.
- **TC-12 Post-round edit (FR8)**
  - Given a round over TC-1.
  - When a set-aside path is edited afterwards.
  - Then the probe counts it and closure refuses `post-round-change`.
- **TC-13 Keepalive refs (FR9)**
  - A first install writes `release` and no `previous`, with no log line.
  - An update to a new release moves the old one to `previous`.
  - A same-release re-run keeps `previous`.
  - A rejecting `reference-transaction` hook still completes the install with no ref.
  - Each of these holds for both `read-tree` and `copy`.
  - After `git gc --prune=now`, both commits survive, and a checkpoints sweep leaves both refs.
- **TC-14 Pre-309 upgrade (FR9)**
  - Given a fixture install laid down by the pre-task `install.bash`.
  - When it is upgraded to this release by each method.
  - Then the release commit is kept and the upgrade's changeset sets the laydown aside. For copy, files whose mode survived are set aside.
- **TC-15 Linked worktree and undef task dir (d- robustness-1)**
  - TC-1 run from a linked worktree gives the same result. With no resolvable task dir, `classify` is not called.
- **TC-16 Charset (d- security-1)**
  - An upstream path with a character outside `$SAFE_RULE` stays in the diff with no `# excluded` line.
- **TC-17 Replace and graft (c- D3)**
  - A `refs/replace/<release-sha>` pointing at a planted commit sets nothing extra aside. A replace on the Baseline commit in a source fixture leaves it silent. A grafts file has no effect.
- **TC-18 Pins (`t/upstream-pins.t`, `t/validate-security-coverage.t`)**
  - `source_pairs()` equals `CWF_PAIRS`, and each destination appears in the `cwf-manage` clean-tree pathspec.
  - `parse_install_record` and `ref_ok` handle their fixture cases.
  - `baseline_from_lines` agrees with `baseline_get`.
  - Every recorded owner-execute bit equals its git mode bit.

### Non-Functional Test Cases
- **Performance (NFR1)**: no network. TC-11(c) asserts no fetch. Classification makes a bounded number of git calls, which a test asserts through a git wrapper on `PATH` that counts calls. There is no timing budget.
- **Security (NFR4)**: TC-3, TC-6, TC-8, TC-9, TC-16 and TC-17 are the negative cases.
- **Usability (NFR2)**: TC-7's line bound. Each TC-10 cause appears in the doc with a remedy, checked by a grep of `security-review.md` for every cause token.
- **Reliability (NFR5)**: the TC-1 fixture classifies identically under umask 0077 and 0022, and with `core.autocrlf=true`.

## Test Environment
### Setup Requirements
- Temp-dir git repositories only. No real adopter repository (NFR3) and no network.
- Fixtures commit with fixed author and committer dates (`CWFTest::Fixtures::commit_all`) where a test compares ids across runs.
- TC-14 extracts the pre-task `install.bash` with `git show dee4e704:scripts/install.bash`. g-'s FR3 AC1 diff extracts the pre-task helper with `git archive dee4e704 .cwf`.

### Automation
- `prove -rQ t/`, run in the background in g-, with the other g- checks run meanwhile.
- One-off g- checks, recorded in `g-testing-exec.md`: FR3 AC1 old-versus-new diff (d- Step 5), and a real v2.0.308-sized laydown (AC11) under the default cap with no exclusion.

## Validation Criteria
- [ ] TC-1 to TC-18 pass under `prove -rQ t/`, including the existing exclusion tests (FR10).
- [ ] FR3 AC1 diff is empty for both fixtures.
- [ ] AC11 real-sized laydown stays under the default cap.
- [ ] `cwf-manage validate` is clean.
- [ ] Docs name every note token and cause (FR11), and the backlog entry is retired (FR12).

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All TC-1–TC-18 pass (g-). One variant replaced: the forced pre-gate git failure, which cannot be forced from outside the helper.

## Lessons Learned
TC-14 needed an older release than first planned: v2.0.308 differs from this branch by only 7 CwF files, too few to exercise the cap.
