# Exclude reviewed wf files from exec changesets - Rollout
**Task**: 244 (feature)

## Task Reference
- **Task ID**: internal-244
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/244-exclude-reviewed-wf-files-from-exec-changesets
- **Template Version**: 2.1

## Goal
Get the changeset reduction into the exec-phase review path for this repo and for
installed copies, with a rollback that is one revert.

## Deployment Strategy
### Release Type
- **Strategy**: Single-step release. Merge to main; installed copies pick it up on
  their next `install.sh` run.
- **Rationale**: There is no runtime to phase. The change is a helper script, a
  library module and two docs — either the helper reduces the changeset or it does
  not, and every consumer already runs the same code path. A canary would mean
  running two versions of one helper against one repo, which buys nothing that
  `t/changeset-reduction.t` and `t/security-review-changeset.t` do not already
  cover deterministically.
- **Rollback Plan**: `git revert` the squashed commit. The reduction has no state:
  no config key, no cache, no on-disk artefact that outlives a phase. Reverting
  restores the full changeset on the next helper run, and the disclosure block
  simply stops being emitted. Nothing needs migrating back.

### Pre-Deployment Checklist
- [x] Code review completed — five changeset reviewers at `f-`, two at `g-`; all
      findings actioned or recorded (`f-` § Changeset Reviews, `g-` § Step 8)
- [x] All tests passing — `prove -r t/`, 1375 tests. Three files red, identically
      before and after this change, from ten pre-existing `.claude/agents`
      permission violations this sandbox cannot clamp (see Known Issues below)
- [x] Security scan — `cwf-manage validate` clean of everything this task touched;
      the ten violations it does report all predate the branch
- [x] Performance validated — NFR1 measured by `GIT_TRACE=2`: the reduction costs
      `2 + |drift|` git processes. `g-` records the corrected figure (`e-` had
      claimed a flat two)
- [x] Documentation updated — `.cwf/docs/skills/security-review.md` (the block
      contract, the reason codes, the one narrowing of the "no filtering"
      invariant), `.cwf/docs/glossary.md` (three entries)
- [x] Monitoring configured — the `reduction:` line from
      `security-review-classify`; see Monitoring below
- [x] Rollback tested — the pre-change helper was fetched from git and run against
      the same repo state during `g-` (TC-244-3), which is the revert path executed

## Rollout Plan
### Phase 1: This repo, on merge
- **Scope**: every `/cwf-implementation-exec` and `/cwf-testing-exec` run on main.
- **Duration**: the next two or three tasks.
- **Success Metrics**: the disclosure block appears at the head of each exec
  changeset; `security-review-classify` reports `reduction: present`; no reviewer
  raises a finding that turns out to have been in an omitted file.

### Phase 2: Installed copies
- **Scope**: any project that re-runs `install.sh` after the release tag.
- **Duration**: no monitoring window — consumers adopt on their own schedule.
- **Success Metrics**: as Phase 1. A consumer repo with a different history shape
  (merges, rebases) exercises the paths this repo's linear history does not; the
  `--diff-merges=first-parent` fix exists for exactly that case.

### Phase 3: Full release
Same as Phase 2 — there is no partial-population mechanism to graduate through.

## Monitoring
### Key Metrics
- **Reduction ran**: `security-review-classify` emits `reduction: present |
  absent | unreadable` alongside the reviewer verdicts. `absent` on a task with
  earlier phases written means the helper produced a changeset without a block —
  investigate rather than accept.
- **Reduction size**: the helper's stderr summary carries `, reduced <K> wf
  files`; `--verbose` breaks it down per path with verdict and reason code.
- **Correctness**: a reviewer finding that traces to an omitted file. This is the
  metric that matters; the other two are liveness.

### Alerting
No automated alerting — this is a developer tool invoked interactively, and the
signals above land in the phase transcript where the operator already reads them.
The one thing that must not pass silently is `reduction: absent`, and the exec
SKILLs' catch-all rule ("a reviewer in neither list is `error`") does not yet
cover it — see the backlog entry in Known Issues.

## Rollback Plan
### Triggers
- A reviewer finding traced to a file the block recorded as `omitted` — i.e. the
  `|L| == 2` rule omitted something that had in fact changed.
- `reduction: absent` on runs where earlier phases exist, and the cause is not a
  fixable helper bug.
- Any exec changeset that fails to apply (`alignment-resolve --changeset` reports
  `numstat-failed: filtering disabled`) traced to the disclosure block.

### Procedure
1. **Immediate**: note the task and phase; keep the `.out` artefact — it is the
   only record of what was omitted.
2. **Rollback**: `git revert` the commit. No state to unwind.
3. **Communication**: none needed beyond this repo's owner.
4. **Analysis**: the reason code on the offending record names the branch of the
   guard ladder that was wrong, which is where the fix goes.

## Success Criteria
- [x] Merge command surfaced to the owner (not executed — human-only action)
- [ ] First post-merge exec phase emits a disclosure block
- [ ] `security-review-classify` reports `reduction: present` on that run
- [ ] No reviewer finding traced to an omitted file over the next two tasks

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

The branch is at `c571c1f`, seven commits on `cd403cb`. Measured like-for-like
(both helper versions over the same repo state, per `g-`):

| | before | after |
|---|---|---|
| changeset lines | 4424 | 2283 (−48.4%) |
| changeset bytes | 235K | 110K (−53.3%) |
| production lines | 855 | 855 (unchanged — the NFR5 proof) |
| earlier-phase wf prose | 1802 | 19 (−98.9%, bar was 60%) |

The production figure is the point of the whole change: what a reviewer sees of
the *code* is byte-identical either side. The reduction cannot improve or degrade
code review; it only makes review cheaper.

**Merge** (owner action — not executed here):

```
git checkout main && git merge --ff-only feature/244-exclude-reviewed-wf-files-from-exec-changesets
```

### Known Issues at release
- **Ten `.claude/agents/*.md` permission violations** (`0600` on disk, `0444`
  recorded). Pre-existing, unrelated to this task, and the sole cause of three red
  test files. `cwf-manage fix-security` clamps them, but must be run outside this
  sandbox — `.claude/agents/` is a read-only mount here.
- **Both exec SKILLs still assert the classifier emits two line shapes.** It now
  emits three. `.claude/skills/` is likewise read-only in this sandbox; recorded
  in `BACKLOG.md`.

## Lessons Learned

Rollout was cheap because the change is stateless and the classifier is pure. The
pre-change helper being retrievable from git and deterministic is what let `g-`
measure the bar the strong way — and it is the same property that makes rollback a
plain revert. Worth preferring in future work: a change whose "before" can be
re-run is a change whose effect can be measured and whose removal is one command.
