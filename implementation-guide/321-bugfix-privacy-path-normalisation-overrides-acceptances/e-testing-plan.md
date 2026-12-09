# privacy path normalisation overrides acceptances - Testing Plan
**Task**: 321 (bugfix)

## Task Reference
- **Tracker ID**: internal-321
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/321-privacy-path-normalisation-overrides-acceptances
- **Template Version**: 2.2
- **Review Anchor**: 5149898fafc09b90f2ee1096330303b08f347ac3

## Goal
Prove b- AC1–AC6: a home-free `cwf_source` is written by a fresh install, read back to
the same directory, refused with the FR5 message when it cannot be, and the privacy step
is unchanged.

## Test Strategy
### Test Levels
- **Unit** (`t/cwf-source-home-form.t`, new): `source_form`, `user_home`,
  `home_locations`, `private_locations` order, `resolve_home_form`/`resolve_source`,
  `cmd_source_record`. In-process: load `cwf-manage` with `do` and `die_msg` overridden
  (the `t/cwf-manage-resolve-source.t` pattern); pin the home with
  `local $CWF::ReportPreserve::HOME_OF`.
- **Integration** (same file, or a subtest in the `t/install-bash-*.t` harness): run
  `install.bash` against a local upstream (`build_upstream`/`fresh_consumer` pattern in
  `t/install-bash-read-tree.t`), with the laid-down `cwf-manage` given a temp home via
  `PERL5OPT=-MCWFTest::PrivacyHome=<home>` (`t/lib/CWFTest/PrivacyHome.pm`).
- **Regression**: the privacy tests (`t/privacy*.t`, `t/report-preserve.t`) unmodified,
  and the full suite.

### Coverage Targets
Every TC below passes; every `source_form` branch, every `resolve_home_form` branch and
every `source-record` exit path is hit at least once.

## Test Cases
Home `H` is a temp directory; paths below are relative to it.

### Writer→reader agreement (the core property, c- Validation)
- **TC-1** (AC1, AC2): for each source — `H/cwf`, `H` itself, `realpath(H)/cwf` where `H`
  is a symlink, a non-ASCII `H/cwf-ü`, `file://H/cwf` — **Given** `HOME_OF` returns `H`,
  **When** `source-record` writes it and `resolve_source` reads the record back, **Then**
  the record is a home form and resolves to a path naming the same directory.
- **TC-2** (AC1): **Given** a source `Hx/cwf` (home glued to more name), **then** it is
  recorded as given (`other`).
- **TC-3** (AC1, AC4): **Given** a dashed-home source and an scp-style `host:H/cwf`,
  **then** both are recorded as given.
- **TC-4** (AC1): **Given** `HOME_OF` returns `/`, **then** `source-record` prints the
  source unchanged, exits 0, and notes on stderr.
- **TC-5** (AC3): a URL, an absolute path outside `H`, a relative path, and a URL with `~`
  mid-string are recorded and resolved byte-for-byte unchanged.
- **TC-6** (AC1): a non-UTF-8, non-home source is printed by `source-record` byte-for-byte
  (no double encoding).

### Reader
- **TC-7** (AC2): `file://~/cwf`, `~/cwf` and `file://~` resolve to `H/…`, from the record
  and from `CWF_SOURCE`; the env case also with a non-ASCII tail.
- **TC-8** (AC4): each of `{homedir}/x`, `<repo>/x`, `<scratch>/x`, `-~/x`,
  `/tmp/claude-{uid}/x`, and `~/x-~` (home form holding a placeholder) stops with the FR5
  message naming `CWF_SOURCE` and the origin.
- **TC-9** (AC4): a home form with `HOME_OF` returning empty, relative, or `/` stops with
  FR5.
- **TC-10** (security): a source starting with `-` stops with FR5 before any git call.
- **TC-11** (security): a record holding an ESC byte appears escaped in the FR5 message
  and in `cwf-manage status` output.

### Privacy step unchanged
- **TC-12** (AC5): `private_locations` with `HOME_OF` returning `/` warns, does not
  refuse, and returns the repo and scratch entries; with an unresolvable scratch parent
  and a good home, the refusal `$detail` is today's.
- **TC-13** (AC5): `normalise_paths` output for a fixed sample is identical before and
  after (the existing `t/report-preserve.t` cases, unmodified).

### Installer (integration)
- **TC-14** (AC1): fresh install from `file://H/upstream` records
  `cwf_source=file://~/upstream`; the same with `HOME` set elsewhere.
- **TC-15** (AC1): `source-record` unavailable (laid-down `cwf-manage` without it, or
  forced non-zero) → install completes, records the source as given, prints the NOTE.
- **TC-16** (AC4, security): `CWF_SOURCE` of `~/x`, `file://~/x`, `-x`, or holding a
  newline → the installer dies before cloning with the FR5 wording.
- **TC-17** (AC2): one `cwf-manage update` from a record of `file://~/upstream` succeeds,
  names the absolute source, and leaves the record as `file://~/upstream`.

### Documentation
- **TC-18** (AC6): the Task 321 CHANGELOG entry's Notable carries the one-off
  `CWF_SOURCE` instruction; `COMMANDS.md` lists `source-record`.

## Test Environment
- Temp dirs only (`File::Temp`), never the owner's home; the home is pinned through
  `$HOME_OF`, never `$HOME`.
- bash 4+ for the installer cases (skip otherwise, as the existing harness does).
- Core Perl modules only.

## Validation Criteria
- [ ] TC-1 to TC-18 pass
- [ ] Privacy tests pass unmodified (AC5)
- [ ] `prove -rQ -j16 t/` green
- [ ] `cwf-manage validate` OK after the hash refresh

## Decomposition Check
0 of 5 signals.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
