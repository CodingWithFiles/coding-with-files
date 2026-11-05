# Shared review rounds for every reviewed phase - Plan
**Task**: 302.6 (feature)

## Task Reference
- **Tracker ID**: internal-302.6
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: feature/302.6-shared-review-rounds-for-every-reviewed-phase
- **Baseline Commit**: 95bfa0527f1aec960d5590535ce1d3b905ae4d15
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Shared review rounds for every reviewed phase

**Why (intent):** Review rounds are recorded, stored and gated differently by phase, and none
of the differences was decided — each came from the subtask that built that piece:

| Phase | Round record | Previous version kept | Closure rules |
|---|---|---|---|
| `b-`, `c-` (plan review) | none | none | none |
| `d-` (plan review) | yes (302.2, `implementation` only) | none | post-round edit, finding flags, round stop |
| `f-` (changeset review) | yes | tree, by a `refs/cwf/` ref | post-round edit |
| `g-` (changeset review) | yes | tree, by a `refs/cwf/` ref | post-round edit, finding flags, round stop |

So a `b-`/`c-`/`d-` fix round cannot see its previous round: until the plan's first checkpoint
commit, `plan-round-resolve` reports every fix round as `none — first round on this plan file`.
302.5's `d-` ran 21 rounds this way, and 15–18% of its tagged findings reversed an earlier fix
(302.5 `j-`). The first 302.6 (a chore, deleted 2026-10-13) fixed this for `d-` alone with a
plan-only mechanism; reviewing it showed the scope had never been decided. A plan is a
changeset of one file: the one real difference is that a plan's verdict is written into the
reviewed file, so its identity must leave that block out.

**Explicit request** (owner, 2026-10-12/13):
- "review round records should be recorded for all review rounds regardless of the phase; a
  shared implementation."
- The stored previous version sticking around until `git gc` culls it "is fine, that's not
  intrusive".
- A unified changeset / ephemeral ref / unified record method across plan and changeset rounds.
- "the same rules for all phase reviews": every finding flagged before the phase can close, and
  an edit after the last round blocking closure.
- "a configurable number of rounds; 1) unified number of rounds across all phases, or 2) a
  phase by phase override. these should be kept in the cwf settings file with a built in
  default of 3 rounds if not configured".
- "all should use the same start / end and round mechanics; all review types should get the
  same diff (so no more type specific handling)" (2026-10-13, during `c-`).
- "i would prefer the same review recording / reporting mechanism" for plan and exec reviews,
  and a new wf-file format version: v2.2 for the unified mechanics and one review-block
  format, with v2.1 tasks keeping today's rules (2026-10-13, during `c-`).
- A mechanical v2.1 → v2.2 migration, in this task ("for now part of 302.6 and if 302.6 gets
  too big and it needs decomposition we can do it in a subtask 302.6.X"). History never
  recorded is not fabricated: the gap is marked with "self documenting" "fixed text" fields —
  "this record intentionally blank" and the reason "v2.2 migration backfill".
- The migration's intent (owner, 2026-10-13, correcting "owner-run"): "during a CwF upgrade old
  task phase files can be either 1) fully mechanically migrated (by you), or 2) mostly
  mechanically migrated (by you). and hence all the deterministic parts of the phase file
  migrations should be in code and that only the judgetment parts should be done by you;
  focused, limited, explainable, and lastly the migration tracked in git" — committed "in
  steps so that it's easier to separate out the deterministic from the stochastic".
- "the default should be every task, our strongest preference should be to give us a path out
  from having to be backward compatible for ever"; the v2.1 path: "deprecate it and we'll drop
  it completely in the next large release". The migration re-seals owner records and old round
  records in code, each listed with its old and new digest.
- "302 lays the ground work with the new code, unified reviewers, v2.2 file format, etc and
  then 303 does the CwF upgrade / migration on itself": this task builds and tests the
  migration; top-level task 303 (`BACKLOG.md` UID `O7ezr1E_MNIJkfVYvw1klQ`) runs it on this
  repo and decides whether v1.0/v2.0 tasks are migrated.
- Format upgrades happen between top-level tasks: only the latest templates are generated, and
  a subtask takes its parent's version.
- Parent `b-` FR16 (delivered here): a plan fix round receives its previous round's per-lens
  report and the change since the revision that round reviewed, whether or not the plan file
  is committed; `none — first round` only with no preserved round, any other shortfall
  `not supplied — <why>`.
- The old chore's plan is kept at `refs/archive/302.6-chore` as source material; this task
  deletes that ref in `i-` and confirms it is gone.

**Restated from the parent, because each is a decision the reader executes** (parent `c-` D-K,
D-J):
- A run key is constructed from a verified round record, **never taken from a wf file's text**.
- A shortfall is `not supplied — <why>`, **never a silent first round**.
- The gate reads recorded flags; a judgement's only output is the flag it sets. The owner's
  answers (waive, re-review) stay on the unseeded, prompting route.

## Success Criteria
- [ ] Every review round in `b-`, `c-`, `d-`, `f-` and `g-` leaves a verifiable round record
      and keeps the version it reviewed, through one shared implementation.
- [ ] A fix round in any reviewed phase receives its previous round's reports and the change
      since the version that round reviewed, committed or not; `none — first round` only when
      the phase has no preserved round.
- [ ] Every reviewed phase applies the same closure rules: an edit after the last round
      refuses closure until a round reviews it, and every finding carries a resolution before
      the phase closes.
- [ ] The number of rounds before the owner is asked is configurable — one value for all
      phases with optional per-phase overrides — and is 3 when not configured.
- [ ] New tasks are created in a format version whose plan and exec phases record and report
      their reviews the same way; the earlier format's path still works but warns that it is
      deprecated.
- [ ] Every task in the earlier format can be migrated by an upgrade: deterministically by
      code, with any remaining judgement items listed for the agent, history never recorded
      marked as such, and re-sealed records listed; shown on fixtures and on a copy of this
      repo.
- [ ] Rounds recorded before this task still read correctly or fail closed with a named
      reason; `prove -rQ t/` passes and `cwf-manage validate` is clean.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`):
- a Planning: 0.5 h · b Requirements: 1.0 h · c Design: 2.0 h · d Implementation plan: 2.0 h
- e Testing plan: 1.0 h · f Implementation: 6.0 h · g Testing: 1.5 h · h Rollout: 0.25 h
- i Maintenance: 0.25 h · j Retrospective: 0.5 h · **Total**: 15.0 h
**Complexity**: High (one record and storage path replacing two, gates widened to five phases,
three skills gaining the resolution step, a new setting)
**Dependencies**: 302.1–302.5, merged into the parent. The parent's `f-`/`g-`/`j-` follow this.

## Major Milestones
1. **Format v2.2**: new tasks are created in v2.2; v2.1 tasks are detected and keep the v2.1
   path.
2. **One producer and record**: every v2.2 review round — plan or exec — has the same start/end
   trees, keepalive, run directory, round record and diff.
3. **One rule set and one review block**: post-round edit, finding resolution and the round
   limit apply in every reviewed phase; plan and exec phase files record reviews in one block
   format.
4. **Skills and docs**: every reviewed phase's skill runs the same Step 8 sequence; glossary
   and review docs describe one mechanism.
5. **Migration tool**: code migrates every v2.1 task to v2.2 and lists judgement items; dry run
   on a copy of this repo. Running it on this repo is task 303. Split to a 302.6.X subtask if
   302.6 grows too big — before the template pool switches to v2.2, since a v2.1 parent cannot
   take subtasks afterwards.

## Risk Assessment
### High Priority Risks
- **Risk 1 — A v2.1 task changes behaviour.** In-flight and finished v2.1 tasks (302 and 302.6
  among them) must close, resume and audit exactly as today.
  - **Mitigation**: dispatch on the task's format version; the v2.1 path is kept, not edited;
    a replay on 302.2–302.5's rounds and the parent's phases.
- **Risk 2 — A new path falls through to "first round" or to "clean".** Widening the gates to
  five phases multiplies the paths that could read a damaged record as benign.
  - **Mitigation**: every new path names its shortfall; tests drive each per family.
- **Risk 3 — The current round is taken as its own predecessor.** If the run being prepared is
  already preserved or marked when the resolver looks, a fix round sees itself.
  - **Mitigation**: marker-identified current run, fail closed on a stale marker; a test with
    the current run present.

### Medium Priority Risks
- **Risk 4 — `b-`/`c-` become heavier.** Finding flags and the round stop add steps to phases
  that had none.
  - **Mitigation**: the configurable limit; the owner accepted the cost (2026-10-13).
- **Risk 5 — Two versions to maintain.** The v2.1 path stays beside v2.2.
  - **Mitigation**: v2.1 is read and gated only, never extended; the dispatch sits at the few
    points that read a review block or apply a gate.

## Dependencies
- 302.1 (end trees, `refs/cwf/` keepalive refs), 302.2 (round record, `phase_round_records`,
  masked plan identity), 302.3 (review window), 302.4 (finding flags, owner route, round stop),
  302.5 (sweep of a task's refs at `j-`).
- The format-version detection (`CWF::TaskLayout`) and the v2.1 templates.
- Parent `b-` FR14–FR16, parent `c-` D-I, D-J, D-K: amended by this task's `c-`.
- `refs/archive/302.6-chore` — the deleted chore's `d-` plan and its six review rounds.

## Constraints
- Perl core only; `git … -z`; arguments to git in list form.
- Hash-recorded files refresh in the commit that changes them.
- Never merge, tag or release; whether v2.2 makes the release a major one is the owner's call
  at tagging (`CLAUDE.md` § Versioning).
- A design change to the parent's D-series is recorded in this task's `c-` and amended in the
  parent `c-` through its skill.

## Open Decisions
Resolved with the owner (2026-10-13): one producer, start/end and diff for every review (D0);
the round limit in `cwf-project.json`, default 3, asked before the fourth; the same rules for
every reviewed phase, `f-` included; format v2.2 with one review-block format, v2.1 tasks on
today's rules. For `c-` to settle: how v2.1 and v2.2 are told apart and where the dispatch sits.

## Decomposition Check
- [ ] **Time**: no — about two days of active work.
- [ ] **People**: no.
- [x] **Complexity**: yes — record/storage, previous-round inputs, closure gates, the settings
      value, and skill changes are distinct concerns.
- [ ] **Risk**: no separate high-risk component; the old-record risk spans all of it.
- [ ] **Independence**: no — the gates and the inputs both read the one shared record, so
      splitting them would build the record twice or leave a phase half-migrated. The round
      limit setting is the only separable piece, and it is small.

One signal. No decomposition; revisit at `c-` if the design splits cleanly.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Milestones 1–5 delivered; running the migration on this repository is Task 303, as planned.

## Lessons Learned
The mid-c- re-scope (chore to feature) restarted planning; archiving the old plan under a ref kept it recoverable.
