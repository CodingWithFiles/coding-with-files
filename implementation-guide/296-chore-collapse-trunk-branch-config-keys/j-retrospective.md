# collapse trunk branch config keys - Retrospective
**Task**: 296 (chore)

## Task Reference
- **Tracker ID**: internal-296
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/296-collapse-trunk-branch-config-keys
- **Template Version**: 2.1
- **Retrospective Date**: 2026-10-05
- **Review Anchor**: 3a85f786379cbf5b0880e0083b4a740066b3c0ad

## Executive Summary
- **Duration**: see Time and Effort.
- **Scope**: The original scope was delivered: `versioning.main_branch` is the only trunk
  key, and validate reports the retired `trunk` key. This also meant:
  - dropping the `origin/HEAD` tier, as decided in requirements;
  - moving `git_failed` to `CWF::Common` along with `printable`.
- **Outcome**: Both trunk readers share one resolver. The changeset-review fallback no
  longer defaults silently when the config is broken.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 296` on 2026-10-05 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.0 | −0.3 |
| b Requirements | 0.4 | 0.1 | −0.3 |
| c Design | n/a | – | – |
| d Implementation plan | 0.4 | 0.1 | −0.3 |
| e Testing plan | 0.3 | 0.0 | −0.3 |
| f Implementation | 1 | 0.3 | −0.7 |
| g Testing | 0.5 | 0.1 | −0.4 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.3 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 3.2 | 0.6 (open) | −2.6 |

- **Variance**: Every phase came in under its estimate. Active hours count only time with
  user interaction, and the plan and exec phases each ran as one unprompted chain, so the
  low figures partly reflect that measurement rather than less work. The estimate also
  assumed three readers. In fact `tag_at` already used `main_branch`, which left only two
  to change.

### Scope Changes
- **Additions**:
  - `git_failed` moved to `CWF::Common`. `trunk_ref` needs it, and a second copy is what
    this task removes.
  - `printable` also escapes `'` and `\`. This was a security-review fix: a quote in the
    config value could close the quotes in a refusal message.
  - The structural guard TC23 now admits `trunk_ref`. It also checks that `trunk_ref` is
    given `config_path()`, so the guarantee it protects is unchanged.
- **Removals**: None.
- **Impact**: Small. The extra review fixes cost one re-hash of three files.

### Quality Metrics
- **Test Coverage**: All 29 planned cases pass, plus the quote case. Every refusal path in
  `trunk_ref` is exercised. The full suite passes (153 files, 3128 tests).
- **Defect Rate**: The review rounds found the quote-escape defect, two code-style issues
  and a duplicated test fixture before merge. No test failures remain on the branch.
- **Performance**: Not applicable.

## What Went Well
- **Plan review paid off.** It caught that delete and the changeset fallback each had
  their own trunk check. The single `trunk_ref` came from that finding.
- **Fail-first was shown, not assumed.** The new tests were run against the anchor tree.
  The run identified the one case (TC-28) that does not detect this change, and it is
  recorded as a regression guard only.
- **The security reviewer found a real defect** in moved code: the `printable` quote
  escaping.
- **The best-practice gap was closed directly.** The retired-key message was checked end
  to end on the live config, which was then restored, rather than the gap being recorded
  as accepted.

## What Could Be Improved
- **Tests were written after the code, not before.** Fail-first had to be shown after the
  fact against an archived tree. Writing each test before its code step would have shown
  it directly.
- **An Edit broke the module's export list.** It dropped the space in
  `qw(... pinned_git check_perl5opt)`. The compile failure surfaced only when the test
  for delete ran.
- **Validate's line-model rule (no `split /\n/` in lib code) was caught only after
  hashing**, so the hashes had to be recorded again.

## Key Learnings
### Technical Insights
- **Read a config only when it is missing (ENOENT), not when the open fails.** Any other
  failure (permissions, a dangling link, a directory in its place) must refuse. Treating
  it as "no config" silently picks `main`.
- **A git exit other than 0 or 1 from `show-ref` is a failure, not "no such branch".**
  Reading it as "no such branch" misreports a broken repository as a missing branch.
- **Moving a helper out of a module means checking its callers' quoting.**
  `printable`'s output appeared inside `'…'` in new messages where it had not before.

### Process Learnings
- **Check the BACKLOG entry's reader count against the code before estimating.** One of
  the "three readers" was already compliant.
- **Running new tests against `git archive <anchor>` is a cheap fail-first check.** It
  works even after the code is written.

### Risk Mitigation Strategies
- **Risk 1 (the two readers' default chains differ)** was settled in requirements:
  `main` only, with no `origin/HEAD`. The behaviour change is called out in CHANGELOG.

## Recommendations
### Process Improvements
- **Write tests before code in exec**, especially for refusal paths, so fail-first needs
  no archive step.
- **Run `cwf-manage validate` before recording hashes** on lib edits, so a
  line-model-rule violation costs no extra re-hash.

### Tool and Technique Recommendations
- **The `git archive` + `prove` fail-first check** is worth reusing when tests trail the
  code.

### Future Work
- **None.** The misalignment reviewer noted that the `central-template-pool` alignment
  entry has truncated `applies-when` text. That gap is outside this task and was not
  checked for an existing BACKLOG entry.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-05
**Sign-off**: Opus 5.5 (claude-opus-5-5), for the maintainer's review

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Plans: a-, b-, d- and e- files in this directory.
- Exec records: `f-implementation-exec.md` and `g-testing-exec.md`.
- Review reports: `changeset-reviews/`.
- Checkpoint commits are preserved on the checkpoints branch.
