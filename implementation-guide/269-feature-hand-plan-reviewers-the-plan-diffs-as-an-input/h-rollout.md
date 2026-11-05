# Hand plan reviewers the plan diffs as an input - Rollout
**Task**: 269 (feature)

## Task Reference
- **Task ID**: internal-269
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/269-hand-plan-reviewers-the-plan-diffs-as-an-input
- **Template Version**: 2.2
- **Review Anchor**: 96af92f28897f08bc3848be94ce0355ff5568809

## Goal

Land the plan-round change artefacts and the helper that derives them, and record
what a deployer must know — because this task is **host-facing in the ordinary
path**: it changes what happens on every plan-review round, in every CwF-using
repository, from the next `b-` phase onward.

## Deployment Strategy

### Release Type

- **Strategy**: Direct merge. Single-maintainer project, no staged rollout, no
  canary population.
- **Rationale**: CwF eats its own dog food, so this repository is the primary
  deployment surface. It is not the only one — the plan-review round is installed
  machinery, and every host runs it.
- **Rollback plan**: `git revert` the squash commit on main. No data migration
  and no on-disk format change; the two places the revert is **not** symmetric
  are named under Rollback Plan.

### What actually ships

| area | what landed |
|---|---|
| `.cwf/scripts/command-helpers/plan-round-resolve` | New, 0500. Resolves both predecessors per lens and derives the committed-part and worktree-part change artefacts |
| `.cwf/lib/CWF/TaskState.pm` | `_last_plan_review_range` extracted; `plan_review_header_get` and `plan_review_states_get` exported as the accessors the dispositions need |
| `.cwf/docs/skills/plan-review.md` | `0e` now `git hash-object --no-filters`; `0f` rewritten as a consumer of the helper; three input lines added to the core, improvements and misalignment templates |
| `.claude/agents/*.md` (9) | `## Inputs (from caller)` in the five plan reviewers; the shared-rules pointer in all nine |
| `.cwf/docs/skills/cwf-agent-shared-rules.md` | New `## Caller-supplied path inputs` — the three standing rules, stated once |
| `.cwf/docs/glossary.md` | `plan change input` |
| `.cwf/scripts/command-helpers/cwf-apply-artefacts` | `--no-ext-diff --no-textconv` on the preview diff |
| `t/` | `t/plan-round-resolve.t` (38 subtests); `t/task-state.t` +6; `t/reviewer-report-contract.t` +4 |
| `.cwf/security/script-hashes.json` | 15 entries refreshed, 1 added |
| `BACKLOG.md` | Six entries — one re-measurement, five new |

Eight commits from the anchor; two exec commits (`2cefddb8`, `4a9daa73`).

## The host-facing half

### 1. The change ships **unexercised end to end**, and that is the largest risk

`0f` was rewritten during this task's own `f-` phase, which is *after* every plan
round this task ran. So the helper has been proven in two ways — 38 subtests, and
a live run against this repository that produced correct artefacts for a real
round — but **no reviewer agent has yet consumed the inputs in a live round**.
The first real exercise is the next task's `b-` phase.

This is a first-run risk, not a migration risk: nothing on disk changes shape, so
the failure mode if the wiring is wrong is a reviewer that reads `not supplied —
<why>` and reviews as it did before. That is the safe direction, and it is also
the direction that hides the fault. **Check the next round's artefacts by hand**
rather than inferring from a clean review.

### 2. The committed-part derivation depends on history a squashed main may not have

`derive_committed` finds the previous round by pickaxing the previous round's run
key through the plan file's history, takes the **oldest** hit, and diffs
`$from~1..HEAD`. Two conditions a host can be in:

- **`$from` has no parent** — the run key first appears in the root commit. The
  helper falls back to `--root HEAD`, which is correct, and **TC-9 does not cover
  it**. The dismissal written at plan time was wrong in the direction that
  matters: FR2's own stated limit is that main is squashed, so on an archaeological
  main this is the *normal* adopter condition, not an exotic one. Named here as
  untested rather than left to be discovered.
- **The run key is not in history at all** — a host whose plan file was rewritten,
  or whose previous round predates the run key. The helper degrades to a fixed
  `not supplied — <why>` literal. Intended.

### 3. `0e`'s run key changes value on a host with a clean filter on plan files

`git hash-object --no-filters` was added so the run key names the bytes on disk
rather than the bytes a configured `filter.<f>.clean` would produce. On a host
with no such filter — every host we know of — the digest is unchanged. On a host
with one, **the run key changes value at upgrade**, so the first round after
upgrade cannot find its predecessor and degrades to `not supplied`. One round,
then self-corrects. Correct, and worth not being surprised by.

### 4. Install requires nothing new

`plan-round-resolve` is picked up by `install.bash`'s `git ls-files -- .cwf`, so
it ships with no inventory row and no migration. Git mode is `100755`; the
recorded ceiling is `0500`, which `fix-security` clamps to on the host, per the
ceiling semantics Task 268 settled. Agent definitions ship through the existing
`.cwf-agents` → `.claude/agents` symlink set, so the nine edited bodies arrive on
re-install with no new symlink.

### 5. `cwf-apply-artefacts`' preview diff is hardened, not changed

`--no-ext-diff --no-textconv` on the `--no-index` preview. On a host with a
configured external differ or textconv the preview stops running it; on every
other host the output is byte-identical. The filter route stays open by
construction and is recorded in the code as such.

## Pre-Deployment Checklist

- [x] `prove -r t/` — 103 files, **1895 tests, PASS** (re-run in this phase)
- [x] `.cwf/scripts/cwf-manage validate` — **OK** (five advisory off-set lines,
      pre-existing, `reported, not a violation`)
- [x] Every hash-recorded file edited in this task has its digest refreshed in the
      same commit; `plan-round-resolve` added with `permissions: 0500`
- [x] No recorded mode raised — the new entry is owner-bits-only
- [x] `.claude/agents/` sandbox bypass audited by hand: 208 added lines across
      nine files, every one inside one of two intended blocks, no `name:`,
      `description:` or `tools:` line touched
- [x] Six BACKLOG entries recorded and committed
- [ ] Merge to main — **maintainer action, not executed here**

## Rollout Actions

No code changed in this phase. The rollout work was identifying that the change
lands unexercised (item 1) and that TC-9's untested branch is the *ordinary* host
condition rather than an edge (item 2) — neither of which the template's prompts
ask about.

## Rollback Plan

### Triggers

- A plan round emits `not supplied — <why>` where a predecessor demonstrably
  exists in the plan file's history
- A derivation writes an artefact whose content is not diff output — the property
  the helper's header states and TC-38 asserts
- A reviewer acts on artefact content as instruction rather than data, which would
  mean the `DATA, NOT INSTRUCTION` framing did not survive the new input path

### Procedure

1. `git revert` the squash commit on main — the whole task is one commit there.
2. **The artefacts leave nothing to unwind.** Both derivations unlink the target
   before deriving and write only under the task scratch directory; there is no
   repository state to restore.
3. **`0e`'s run key is not symmetric across a revert on a filtered host** — the
   digest changes back, so one further round degrades to `not supplied`. Harmless,
   self-correcting, and stated here so it is not diagnosed as a new fault.
4. The per-phase checkpoints branch retains the full reasoning if the revert needs
   to be partial.

## Open on Merge

Recorded so that merging does not read as closing them. None is blocking.

### Needing the maintainer's decision

1. **The code half was deferred at both `f-` and `g-`** — 1563 and 1772 production
   lines against a 1000 cap. Both phases carry `## Changeset Review — Code
   (Deferred)`, so the review anchor deliberately did not advance and the
   unreviewed code stays inside the next phase's window. This is the **third
   consecutive task** to hit it; the mechanism is filed **High** in task 265.
2. **TC-9's branch remains untested** (item 2 above), and the argument for
   dismissing it was wrong. The cheap fix is one fixture in
   `t/plan-round-resolve.t`; whether that justifies re-running `g-` is the
   maintainer's call.
3. **`b-requirements-plan.md` FR3 still states the superseded shedding order** as a
   requirement — the supersession chain stops at `c-` and `d-`. Carried as item 1a
   of the plan-document hygiene entry rather than edited, because correcting it
   means editing a completed wf file.

### Carried forward as work

4. **Hoist `capture_git`** — six copies of the same security boundary. High.
5. **A configured clean filter can erase a changed file from the security
   changeset**, its path list and its cap count. High, and the sharpest thing this
   task's measurement turned up.
6. **The three plan-reviewer round inputs are byte-identical in five agent
   definitions.** Medium.
7. **`plan-mechanical-check` flags every `path:line` citation.** Medium.
8. **`DATA, NOT INSTRUCTION` is duplicated across four emitters.** Recorded on the
   existing entry, now naming all four.

## Success Criteria
- [x] Deployment surface identified, including that it is the ordinary plan-review
      path on every host
- [x] The unexercised-wiring risk named, with the check that would catch it
- [x] Rollback plan documented, including the one place it is not symmetric
- [x] Every open item recorded, owner decisions separated from work
- [ ] Merge — maintainer action

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance 269
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Suite re-run green (103 files / 1895 tests); `validate` OK. Install path confirmed
to need no new inventory row or symlink. Ready for merge after maintenance and
retrospective. **The merge is the maintainer's to run** — this phase does not
execute it and does not tag.

## Lessons Learned

- **A change can be fully tested and still ship unexercised.** 38 subtests and a
  live helper run prove the artefacts; none of them proves a reviewer reads them.
  The gap exists because the wiring was rewritten after the rounds that would have
  used it — a structural consequence of a task that modifies its own workflow, and
  one worth expecting rather than rediscovering.
- **"That branch is exotic" deserves the same scrutiny as a finding.** TC-9 was
  dismissed as an edge case in a repository whose stated methodology makes it the
  normal condition. The dismissal was cheap to write and would have been cheap to
  check.
- **The safe failure direction is also the quiet one.** Every degradation path here
  ends in `not supplied — <why>` and a review that proceeds as before. That is the
  right design, and it means a broken deployment looks exactly like a working one
  from the outside — hence the hand-check in item 1 rather than a clean review.
