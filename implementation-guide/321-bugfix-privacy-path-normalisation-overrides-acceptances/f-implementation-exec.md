# privacy path normalisation overrides acceptances - Implementation Execution
**Task**: 321 (bugfix)

## Task Reference
- **Tracker ID**: internal-321
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/321-privacy-path-normalisation-overrides-acceptances
- **Template Version**: 2.2
- **Review Anchor**: 5149898fafc09b90f2ee1096330303b08f347ac3
- **Reviewers launched**: best-practice,improvements,misalignment,privacy,robustness,security

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Tests first
- **Actual**: `t/cwf-source-home-form.t` (new) covers TC-1 to TC-12 and TC-14 to TC-17
  of e-, plus `source_form`, `home_locations` and `source-record` usage; 17 subtests
  pass. TC-13 is the existing `t/report-preserve.t`, unmodified; TC-18 is checked at g-
  (its CHANGELOG half is written at j-).
- **Deviations**: written alongside the code rather than run red first. A child's home
  is pinned with `CWFTEST_PRIVACY_HOME`, not the `PrivacyHome=<home>` import argument
  e- names: `CWFTest::Fixtures` sets that variable for every test, and it wins.

### Step 2: `CWF::ReportPreserve`
- **Actual**: placeholder constants; `user_home`, private `home_entries`,
  `home_locations`, `source_form` (exported). `private_locations` refuses only on
  `location-undetermined` at the old point and keeps the `/` warning and the realpath
  refusal at the old point, with the old `$detail` text.

### Step 3: `cwf-manage` reader
- **Actual**: `resolve_home_form` as planned (bytes; dash, placeholder and no-home
  stops with the FR5 message). `display` on the source in all seven messages; `--`
  before it in `ls-remote` and `clone`.

### Step 4: `source-record`
- **Actual**: as planned; dispatch and help entries added. A `/` home prints the
  source as given with a NOTE on stderr.

### Step 5: `install.bash`
- **Actual**: pre-clone `case` refusing the four home forms, `-*` and a newline;
  `git clone --quiet --`; the `source-record` call with fallback NOTE before the
  version write.

### Step 6: Hashes, suite, validate
- **Actual**: `cwf-manage` and `CWF::ReportPreserve` sha256 entries edited by hand;
  `cwf-manage validate` OK. `COMMANDS.md` row added. Full suite: see g-.

### Review round 1 fixes
- `_real` shared by the scratch parent and `_home_entries` (renamed private); the `/`
  home branch tests `home-is-root` itself.
- `-~` counts as a placeholder only where the normaliser writes it.
- `source-record` records the source as given when the value holds a second home.
- `keep_source_readable`: an update or rollback to a release without `source-record`
  records the resolved source, with a NOTE.
- Tests: TC-12 asserts unconditionally, checked `mkdir`s, a byte-named non-ASCII
  directory, `same_dir` requires both to exist; new cases for the above.

### Review round 2 fixes
- Security: `keep_source_readable` expands the recorded `cwf_source`, never the run's
  source, so a `CWF_SOURCE` override cannot reach the record; it expands inline, so an
  unknown home takes the NOTE rather than stopping the update part-way.
  `write_version_file` refuses a value holding a line break.
- `$DASHED_LEAD`: one rule for where `-~` is written, shared by the normaliser and
  `source_form`.
- Tests: `CWF_SOURCE` set during the fallback, an undecodable expansion, and the
  version writer's refusal.

### Review round 3 fixes (round limit; g-'s review covers them)
- `expand_home_form` in `CWF::ReportPreserve`, built from `$HOME_FORM`: the one
  expansion, used by `resolve_home_form` and `keep_source_readable`.
- `write_version_file` refuses only `\n`, the byte the readers split on, so a record
  holding a CR cannot strand a resume.
- Tests: unknown home in the old-release fallback; CR written, newline refused.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval (the CHANGELOG note is j-'s, by plan)
- [x] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `5d1fb63205c8-1796822123`

### Best-Practice Review

**State**: findings

Summary: last round's best-practice fixes are in; expanding a ~ source is now hand-written twice with a literal ~ rather than the shared constant, so the old-release fallback can drift, and its unknown-home case, the stated reason for that copy, is untested

Report: `implementation-guide/321-bugfix-privacy-path-normalisation-overrides-acceptances/changeset-reviews/implementation-exec/5d1fb63205c8-1796822123/best-practice.md`

### Improvements Review

**State**: findings

Summary: the rollback fallback copies the installer's ~-to-home substitution line instead of sharing it, so the path written for an older release could drift from the one the update used; the shared -~ rule and the other new code reuse existing helpers

Report: `implementation-guide/321-bugfix-privacy-path-normalisation-overrides-acceptances/changeset-reviews/implementation-exec/5d1fb63205c8-1796822123/improvements.md`

### Misalignment Review

**State**: findings

Summary: the old-release fallback copies the installer's ~-to-home expansion into a second place instead of sharing it, so the two readers of a recorded ~ source can drift apart; last round's shared -~ rule is in place

Report: `implementation-guide/321-bugfix-privacy-path-normalisation-overrides-acceptances/changeset-reviews/implementation-exec/5d1fb63205c8-1796822123/misalignment.md`

### Privacy Review

**State**: no findings

Summary: the round-2 changeset names only public CwF modules and functions, placeholder source forms, commit hashes, repo-relative report paths and synthetic test homes and sources; nothing about the owner's machine, people or organisation

### Robustness Review

**State**: findings

Summary: the new line-break refusal for the version file fires only after the release is laid down, so a stray carriage return in the saved source (with CWF_SOURCE set) stops the update part-way and every resume, which rereads HEAD's copy, stops again

Report: `implementation-guide/321-bugfix-privacy-path-normalisation-overrides-acceptances/changeset-reviews/implementation-exec/5d1fb63205c8-1796822123/robustness.md`

### Security Review

**State**: no findings

Summary: the rollback fallback now expands the recorded source rather than the CWF_SOURCE env value, the version writer refuses a line break in any value, and the inline home expansion only runs on a checked leading-tilde form with no placeholder

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during retrospective*

## Review: Owner Choice (Waived)

**State**: waived

Round 3 fixes after the limit: shared ~ expansion helper, newline-only version-write refusal, 3 tests. Security clean; g- reviews them.

```text
round 5d1fb63205c8-1796822123 digest-of-round cd87036f5904
path dialog session f33ff01f-2078-44e9-be08-b00a525688f7 call toolu_013wmWekGqc5ciUBpVi6wQDZ
digest 2d772f708ad9
```
