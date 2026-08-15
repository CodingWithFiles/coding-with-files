# Apply Anthropic token-efficiency recommendations - Rollout
**Task**: 238 (feature)

## Task Reference
- **Task ID**: internal-238
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/238-apply-anthropic-token-efficiency-recommendations
- **Template Version**: 2.1

## Goal
Get the token-efficiency changes onto main and into installed projects, and confirm the
two effects that cannot be measured from inside the session that made them.

## Deployment Strategy
### Release Type
- **Strategy**: single fast-forward to main, then tag. No phasing is available and none
  is needed — CwF ships as files, there is no running service, no traffic to split, and
  no population to hold back. The unit of release is a git ref.
- **Rationale**: every change here is either a documentation edit, a Perl helper, or a
  per-turn context artefact. Consumers pick them up in one of two ways: this repo at the
  next session start, other projects at the next `install.sh` run. Neither can be dialled
  from 5% to 100%, so a canary would be theatre.
- **Rollback Plan**: `git revert` the range, or reinstall the prior tag downstream. Both
  are covered under `## Rollback Plan` below.

### Two audiences, two clocks

The changeset splits cleanly by who sees it and when:

| Surface | Audience | Picked up |
|---|---|---|
| `CLAUDE.md`, `.claude/rules/cwf-workflow-files.md` | this repo only | next session start |
| `.cwf/lib/CWF/TaskPath.pm`, `task-workflow next-num` | this repo now, installed projects on update | immediately / next install |
| `.cwf/docs/conventions/*`, `.cwf/docs/glossary.md` | installed projects | next install |
| `.claude/skills/cwf-new-task/SKILL.md`, `COMMANDS.md` | this repo now, installed projects on update | next session start / next install |
| `BACKLOG.md`, `t/taskpath.t`, `.gitignore` | maintainers | immediately |

The distinction matters for rollback: reverting on main fixes this repo at once, but a
project that has already run `install.sh` against the bad tag keeps the bad copy until it
reinstalls. That asymmetry is the reason the integrity manifest is part of the checklist
below rather than an afterthought.

### Pre-Deployment Checklist
- [x] Code review completed — 7 reviewers across the two exec MAPs (5 implementation,
      2 testing); 19 findings applied. Two were defects in this task's own new code
      (`next_task_num` glob word-splitting; a vacuous gap-reuse test), both fixed and
      regression-covered rather than waived.
- [x] All tests passing — `prove -r t/`, 1,195 tests, no failures.
- [x] Integrity checks clean — `cwf-manage validate` OK. Covers the second-order case:
      `TaskPath.pm` and the new `task-workflow.d/next-num` are hash-recorded, the rules
      file also ships via `install-manifest.json`, and the manifest is itself
      hash-recorded, so three refreshes were needed, not one.
- [x] Alignment clean — `alignment-resolve` reports `defects: 0` (it reported 2 mid-task,
      both caused by this task's own over-long Index Entry; fixed, not suppressed).
- [x] Backlog well-formed — `backlog-manager validate` OK. Seven entries added.
- [x] Documentation updated — `COMMANDS.md` and the `cwf-new-task` skill both record the
      now-optional `<num>`; `glossary.md` records that `paths:` is the scoping key.
- [ ] Monitoring configured — **not applicable in the conventional sense.** There is no
      telemetry. What stands in for it is named under `## Monitoring` below, and one item
      is genuinely outstanding.
- [x] Rollback plan tested — the range is a linear series of nine commits with no merge
      commits, so `git revert` applies cleanly; the file-level restore path is a plain
      `git checkout <tag> -- <path>`.

## Rollout Plan

### Phase 1: this repo, at the next session start
- **Scope**: the maintainer's own sessions.
- **Trigger**: fast-forward to main and start a fresh session.
- **What changes**: the per-turn unconditional surface drops from 8,788 B to 7,358 B
  (−16.3%), or to 8,261 B if the `paths:` scoping does not activate. Both figures are
  net negative, which was deliberate — the byte result was made independent of the one
  claim that could not be verified from inside a running session.
- **Success metric**: a fresh session's `CLAUDE.md` load is the trimmed 7,027 B version
  and `/cwf-new-task "description"` allocates a number without the model doing arithmetic.

### Phase 2: installed projects, at the next update
- **Scope**: any project that runs `install.sh` against the new tag.
- **What changes**: the two rewritten conventions, the glossary entry, `TaskPath.pm`, and
  the new `next-num` sub-helper.
- **Behaviour change worth calling out**: `resolve_any` now returns the complete
  `resolve_num` record rather than the thinner `enumerate_tasks` one. Seven call sites
  consume it, and at least one was emitting invalid JSON (`"depth": ,`) before the fix.
  Downstream consumers get *more* correct fields, never fewer, so this is additive — but
  a project that had worked around the empty fields will now see them populated.
- **Success metric**: `cwf-manage validate` OK immediately after install, with no
  permission or sha256 drift introduced by the copy.

### Phase 3: the two effects that need a second session
- **Scope**: TC-9 (does `paths:` scoping actually bind?) and TC-11 (does the trimmed
  `CLAUDE.md` survive `/compact`?).
- **Status**: **not exercised.** Both are recorded NOT EXERCISED in `g-testing-exec.md`
  rather than presumed, and AR10 lands Partial as a result.
- **Why rollout is the exercise**: neither can be tested from inside the session that
  wrote them. Rules load at session start; compaction behaviour needs a compaction. The
  first fresh session after this merge *is* the test, which is why it sits here in the
  rollout rather than pending in testing.

## Monitoring

There is no runtime to monitor. What replaces it:

### Signals that would tell us something went wrong
- **`cwf-manage validate` turning red** — the integrity gate. The most likely regression
  from this changeset is a missed hash refresh, and it is the check that catches it.
- **A wrong task number** — `next_task_num` feeds a branch name and a release-tag
  component. A collision with an existing tag is loud and immediate. The fail-closed
  behaviour added during exec means a scan that recognises nothing returns undef and
  exits 2 rather than confidently returning 1.
- **A `paths:` pattern that matches nothing** — silent by construction. The rule simply
  never loads, and the only symptom is a workflow file edited directly. This is the weak
  signal in the set and the reason TC-9 is owed.
- **Per-turn byte count drifting back up** — the measurement method is recorded in
  `session-hygiene.md`, so it is repeatable rather than a one-off number.

### What is NOT monitored, honestly
No telemetry, no error rates, no adoption metrics. Claiming otherwise for a
documentation-and-scripts system would be filling in a template rather than describing
reality. The checks above are run on demand by a human or by the workflow's own gates.

## Rollback Plan

### Triggers
- `cwf-manage validate` reports a sha256 or permission violation traceable to this range.
- `prove -r t/` fails on main after the fast-forward.
- `next_task_num` allocates a number that collides with an existing task or tag.
- The `paths:`-scoped rule is found not to load AND a workflow file gets edited directly
  as a result — the failure mode the rule exists to prevent.
- Any consumer of `resolve_any` breaks on the newly-populated fields.

### Procedure
1. **Assess scope first** — determine whether the fault is in the Perl (affects installed
   projects), the per-turn artefacts (affects this repo only), or the docs (affects
   neither until read). The three have different blast radii and different urgency.
2. **Partial revert preferred** — the changeset is deliberately separable. Restoring one
   file is `git checkout v1.1.237 -- <path>`; there is no need to unwind the whole range
   for a single bad edit.
3. **Full revert if the Perl is at fault** — `git revert` the range on a branch, run
   `prove -r t/` and `cwf-manage validate`, then propose the merge. Do not revert
   directly on main.
4. **Refresh hashes after ANY revert** — reverting a hash-recorded file restores its old
   content but leaves the new sha256 recorded, so validate goes red for a second reason.
   Refresh in the same commit, per `hash-updates.md`.
5. **Downstream** — a project that installed the bad tag must reinstall; a revert on main
   does not reach it. There is no push mechanism.

### What rollback does NOT need
No data migration, no state to unwind, no in-flight requests to drain. The task tree
created under the new numbering scheme stays valid either way — `next_task_num` never
reuses gaps, so a rollback cannot cause a collision with numbers already handed out.

## Success Criteria
- [x] Full test suite green on the task branch (1,195 tests)
- [x] `cwf-manage validate`, `backlog-manager validate`, `alignment-resolve` all clean
- [x] Per-turn surface measurably reduced, with the figure stated for both outcomes of
      the one unverified claim
- [ ] Fast-forward to main and tag — **human-only action, not performed here**
- [ ] TC-9 and TC-11 exercised in the first fresh session after merge

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None. Two success criteria are open by design — the merge is the
maintainer's to run, and the two owed test cases need a session that does not yet exist.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Nine commits on `feature/238-apply-anthropic-token-efficiency-recommendations`, from
`1e1b34e` (task plan) through `3011cb7` (testing exec), linear with no merge commits.
Currently `v1.1.234-12-g3011cb7`.

The rollout itself has not been executed — merging to main and tagging are human-only
actions. The suggested command is:

```
git checkout main && git merge --ff-only feature/238-apply-anthropic-token-efficiency-recommendations
```

Everything a merge depends on is verified: the suite is green, all three validators are
clean, and the changeset was reviewed by seven independent reviewers with every finding
either applied or explicitly recorded.

## Lessons Learned

**Rollout is where the unverifiable claims come due.** Two of this task's changes —
`paths:` scoping and `/compact` survival — cannot be observed from inside the session
that makes them. The honest handling was to record them NOT EXERCISED in testing, let
AR10 land Partial, and carry them here as a phase, rather than let a plausible-sounding
assumption pass as a result. The alternative, marking them passed because they *should*
work, would have produced a green testing phase that meant nothing.

**Making the outcome independent of the unverified claim was worth the effort.** The byte
reduction is stated twice — 7,358 B if scoping binds, 8,261 B if it does not — and both
are improvements. That turned a blocking unknown into a footnote, and it is a pattern
worth reusing whenever a change rests on vendor behaviour that cannot be tested locally.

**Second-order integrity is easy to miss.** Refreshing the hash for an edited script is
routine. Noticing that the file also ships via `install-manifest.json`, and that the
manifest is itself hash-recorded, took a failing test to discover. Three refreshes, one
edit. Worth remembering next time a `.claude/rules/` file changes.
