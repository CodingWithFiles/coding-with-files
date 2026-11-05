# Normalise copier phase filter, unique letters - Rollout
**Task**: 263 (hotfix)

## Task Reference
- **Task ID**: internal-263
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/263-normalise-copier-phase-filter-unique-letters
- **Template Version**: 2.2

## Goal
Squash to a single commit, hand the merge and tag to the maintainer, and record the
one upgrade behaviour that changes for an existing installation.

## Deployment Strategy
- **Strategy**: FF-merge to main, tag `v1.1.263`. Both are the maintainer's to run
  (`CLAUDE.md` § Versioning — tagging and merging are human-only).
- **Blast radius**: `.cwf/lib/CWF/WorkflowFiles.pm`, `.cwf/lib/CWF/Validate/Templates.pm`,
  `template-copier-v2.1`, one abstraction doc, four test files. No installed-file layout
  change, no template-pool change, no config key added — an existing install picks this
  up by the ordinary `.cwf/` update path with nothing to migrate.
- **Rollback**: `git revert <squash-sha>`. Self-contained: the new predicate has three
  callers, all added in this changeset, and nothing outside `.cwf/` reads it.

## Upgrade Behaviour — one case gets stricter

**A template directory with two entries claiming the same phase letter stops creating
tasks on upgrade.** Before: the copier silently picked whichever `readdir` returned last
for that letter and created the task anyway. After: `exit 2`, no task directory, two
`[CWF] ERROR:` lines naming the colliding entries and what to do about them.

This is the point of the task and not a regression, but it is a behaviour change in the
creation path rather than a new warning, so it is called out here rather than left to be
discovered. Three things bound it:

- **No shipped tree can trip it.** `.cwf/templates/<type>/` has one symlink per letter
  for all five types, asserted by TC-V15 against the real tree. Only a locally-added or
  locally-renamed entry can collide.
- **It fails before it writes.** The check is pass one of a two-pass `discover_templates`,
  so a collision leaves no half-populated task directory to clean up.
- **`cwf-manage validate` reports the same condition non-fatally**, so an operator can
  find it without attempting a task creation.

What did **not** get stricter, and is worth stating because the two are easy to conflate:
an individually invalid *entry* (stray file, well-named regular file, wrong symlink
target) is still **refused**, not fatal — one `[CWF] WARNING:`, the entry omitted, the
task created. That is Task 262's disposition and this task preserved it.

## Pre-Deployment Checklist
- [x] `prove -r t/` — Files=94, Tests=1657, **PASS** (run at `3157775c`)
- [x] `.cwf/scripts/cwf-manage validate` — **OK** (sha256, permissions, section-refs)
- [x] AC-C: five-type task creation diff against pre-change output — **empty**
- [x] Five-reviewer MAP on `f-`, two-reviewer MAP on `g-`; all findings answered in the
      exec files, the substantive one (the `croak`) fixed in `3157775c`
- [x] Hash manifest refreshed in the same commits as the sources it covers
- [x] `BACKLOG.md` entries recorded and committed (4 across the task)
- [x] Working tree clean apart from the known sandbox `/dev/null` bind-mount dotfiles

## Rollout Plan
1. `/cwf-retrospective 263`, checkpoint-commit `j-retrospective.md`
2. Cherry-pick the per-phase checkpoints onto the checkpoints branch
3. Squash the task branch: `git reset --soft 9aec5ec7^` (the six task commits' base,
   i.e. `main`), then commit from the prepared message file
4. **Maintainer**: `git checkout main && git merge --ff-only hotfix/263-…`
5. **Maintainer**: tag `v1.1.263`, push main and the tag

Steps 4–5 are stated as commands for the maintainer to run. This session does not run them.

## Monitoring
Nothing to instrument — a local CLI helper with no service surface. The signals that
would show a problem are the ones already in the tree: a `cwf-manage validate`
`phase-letter` violation, an `exit 2` from task creation, or the enumerator's
duplicate-letter `carp` during a status run.

## Rollback Plan
- **Trigger**: task creation fails on a tree the operator believes is well-formed, and
  the two ERROR lines do not name a real collision.
- **Procedure**: `git revert <squash-sha>`, re-run `prove -r t/` and
  `.cwf/scripts/cwf-manage validate`. Reverting restores the pre-263 copier, which
  silently resolves a collision — acceptable as a temporary state, not as an endpoint.
- Reverting does **not** restore Task 262's prefilter behaviour beyond what 262 shipped;
  this changeset only removed the copier's *second* pattern, which 262 had left behind.

## Success Criteria
- [x] Rollout strategy and rollback recorded
- [x] The one upgrade behaviour change named, bounded, and distinguished from the
      refusal path it is easily confused with
- [x] Pre-deployment gates all green and evidenced
- [ ] Merged and tagged by the maintainer (out of this session's hands)

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 263
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Gates re-run on the current tree at rollout time, not taken from the exec records:
`prove -r t/` PASS (94 files, 1657 tests), `cwf-manage validate` OK. Merge and tag not
executed — handed to the maintainer per the versioning convention.

## Lessons Learned
The rollout note that mattered here was not the deployment mechanics — for a
documentation-and-helper system those are two git commands — but the **asymmetry**
between the two failure dispositions this changeset now has. An operator reading only
"the copier is stricter about templates" would reasonably expect their stray `README` to
start blocking task creation. It does not. Writing the refuse-vs-abort boundary into the
rollout note, rather than leaving it in a source comment, is what makes the change
legible to someone who did not read the diff.
