# Persist plan-review output and register contracts - Rollout
**Task**: 251 (feature)

## Task Reference
- **Task ID**: internal-251
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/251-persist-plan-review-output-and-register-contracts
- **Template Version**: 2.2

## Goal
Define how this change reaches installed CwF projects, what to watch once it does, and how
to withdraw it if the watch goes badly.

## Deployment Strategy

### Release Type

**Strategy**: single atomic release — merge to `main`, tag, and installed projects take it
on their next `cwf-manage update`. **There are no phases**, and the template's
Blue-green / Rolling / Canary options are not applicable rather than merely unchosen: all
three presuppose a running service with live traffic that can be split. CwF ships
instruction documents and a hash manifest to a checkout. There is no fleet, no percentage of
users, and no dial to turn.

**Rationale**: the change is indivisible in the way that matters. `plan-review.md`'s § 0f
(the read side) and § 3 (the write side) are two halves of one contract — a project running
the new 0f against records written by the old § 3 finds no run directories, and one running
the new § 3 against the old 0f writes files nothing reads. Splitting the release across
those halves would manufacture exactly the mixed-shape state the design spent a pass
eliminating.

**What actually ships**:

| Artefact | Change |
|---|---|
| `.cwf/docs/skills/plan-review.md` | §§ 0e, 0f, 1, 3 rewritten for the per-lens run-scoped container |
| `.cwf/docs/skills/best-practice-review.md` | planning prompt template's `prior_lens_review` |
| `.cwf/docs/glossary.md` | `preserved report` redefined; `run key` added |
| `.cwf/docs/skills/cwf-agent-shared-rules.md` | reader usage detail in tier 2 |
| `.cwf/docs/conventions/session-hygiene.md` | compaction preservation bullet |
| `.cwf/security/script-hashes.json` | five digests refreshed; **no** entries added (the four landed in pass 1) |
| `.claude/settings.json` | `cwf-markdown-reader` allow-list entry |

**Rollback**: `git revert` of the range, then `cwf-manage validate`. Cheap, because nothing
executable changed and no state was migrated — see § Rollback Plan.

### Pre-Deployment Checklist
- [x] Changeset reviewed — five reviewers on `f-`, two on `g-`, all captured and classified
- [x] `cwf-manage validate` OK on the committed tree
- [x] Digests refreshed in the same commit as the content edits (AC1d)
- [x] Permissions clamped to the recorded ceiling; `fix-security` named no path outside the edited set
- [x] Security review completed — findings applied or recorded with a disposition
- [ ] **`prove -r t/` green** — **NOT MET.** 1,425 of 1,426. See § Rollback Plan → Known red gate.
- [x] Documentation updated — the changed docs *are* the deliverable
- [x] Monitoring defined (§ Monitoring below; it is manual and says so)
- [x] Rollback plan stated and cheap to execute

The unmet box is deliberate and is the honest state. It is not a rollout blocker — the
failure is pre-existing, unrelated in cause, and covered by a Very High BACKLOG entry — but
it must not be ticked to make the list look clean. That is the smoothing this task exists to
refuse.

## Rollout Plan

**One phase, and the reason there is only one is stated above.** What follows replaces the
template's three-phase percentage split, which has no referent here.

### Release
1. **Merge to `main`** — human-only. The maintainer runs it; models suggest the command and
   never execute it.
2. **Tag** `v1.1.251` — human-only, on `main`, per the versioning convention.
3. **Installed projects pick it up** on their next `cwf-manage update`. There is no push, no
   staged fleet, and no way to reach a project that does not run it.

### What an installed project sees on first plan review after updating

This is the closest thing to a rollout risk, and it is worth stating precisely because it
looks like a defect:

- **A `plan-reviews/` subtree appears in the task directory.** First task subdirectory in
  CwF. Verified against `workflow-manager status --workflow`, `cwf-manage validate`,
  `context-manager inheritance` and `task-context-inference` (TC22) — none is confused by it.
- **Existing tasks' `*-review-reports.md` files are not migrated and do not resolve.** A
  `design` review whose predecessor is one of them reports `predecessor state unknown`, which
  is **correct, not broken**: the v3 record it would need genuinely does not exist. Converting
  them would fabricate run keys no run allocated. Anyone who reads that state as a regression
  should be pointed at this paragraph.
- **The first run in any task allocates `<rev12>`, not a suffix.** A suffix appearing on a
  first run means the allocator read a non-`EEXIST` errno as a collision — that is a defect,
  and a rollback trigger.

### No data migration, and that is a deliberate choice
Nothing on disk is rewritten, moved, or converted. The old records stay where they are, in
the shape they are in, as evidence. The cost is two shapes coexisting; the benefit is that
a rollback cannot lose anything, because nothing was transformed.

## Monitoring

**Manual, and stated as manual.** There is no telemetry in CwF and this task adds none. The
"key metrics" the template asks for — response times, throughput, error rates, conversion —
have no referent. What follows is what a maintainer actually checks, on the next few tasks.

### What to watch, and where

| Signal | Where it shows | What a bad reading means |
|---|---|---|
| A run directory is allocated and populated | `implementation-guide/<task>/plan-reviews/<type>/<key>/` after any plan phase | Absent → the advisory write was skipped; this is D3's known failure mode, not a surprise |
| Every `**State**:` with a pointer resolves | the `## Plan Review —` block in the plan file | A dangling pointer means the omit-the-pointer rule was not applied |
| `Run key:` line present in the block | same | Absent → 0f has no source and the next phase resolves `predecessor state unknown` on every lens |
| FR5 actually delivers | the next phase's reviewers reporting prior findings as landed | Every lens reporting `predecessor state unknown` on a task that *has* a v3 record is the run-key defect returning |
| `cwf-manage validate` | any run | A `sha256` violation on one of the five is drift or tampering — surface it, never recompute |
| Changeset size | `security-review-changeset` exit code | Over-cap runs are already common here; preserved reports are excluded from the production count but reach the doc-scoped reviewers |

### The signal that matters most, and why it is weak
**Every lens resolving to `predecessor state unknown`** is the one reading that would mean
the shipped contract is broken in the way pass 2 nearly shipped. It is weak as a signal
because that state is *also* the correct answer for every task whose predecessor predates
this change — which is every task in flight at rollout. So for the first task or two after
merge it carries no information at all. The first task to run **two** reviewed plan phases
entirely under the new contract is the first real reading. Note that explicitly rather than
reading early silence as success.

## Rollback Plan

### Triggers
Rollback is warranted if any of these is observed:
1. **FR5 resolves `predecessor state unknown` on a task with a valid v3 predecessor record** —
   the delivery path is broken and the chain is silently dead.
2. **A run key collides** — a second run over unchanged plan bytes overwrites the first
   directory rather than allocating a suffix.
3. **The allocation loop spins or hangs** — a non-`EEXIST` errno being read as a collision,
   with the cap not holding.
4. **A preserved report lands outside the run directory**, or a path is constructed from
   classifier output or report content.
5. **`cwf-manage validate` cannot be brought clean** on the five registered docs.

Note what is *not* a trigger: `predecessor state unknown` on a pre-existing task (expected),
an over-cap changeset (pre-existing), or `prove -r t/` red on TC-8 (pre-existing, below).

### Procedure
1. **Assess** — establish which trigger fired and on which task. All five are visible from
   the task directory and the plan file; none needs instrumentation.
2. **Revert** — `git revert` the Task 251 commit range on a branch, `cwf-manage validate`,
   and merge as a normal change. The manifest digests revert with the content in the same
   commits, so `validate` is clean on either side of the boundary.
3. **What a revert leaves behind**: the `plan-reviews/` directories already written stay in
   the tree as orphaned files. They are inert — nothing reads them once 0f is reverted — and
   they are evidence. Do not sweep them as part of the rollback.
4. **What a revert does *not* need to undo**: no schema, no state, no installed hook. That
   is the whole reason this rollback is cheap.
5. **Record** — the trigger, the reading, and the task it fired on, so the re-attempt has a
   test case rather than a description.

### Known red gate — carried, not fixed, not hidden
`prove -r t/` is **red at rollout**: `t/cwf-manage-fix-security.t` TC-8 asserts a permissions
**floor** against a system that implements a **ceiling**. Five `.claude/agents/*.md` files at
`0400` against a recorded `0444` fail it; `0400` is the correct converged state and
`validate` reports OK on it.

This is pre-existing, unrelated in cause to this task, and covered by a Very High BACKLOG
entry filed here. It is recorded in this section rather than the checklist because a red
gate at release is a fact the release must carry, not a box to tick.

**Two things must not happen in its name**: it must not be resolved by `chmod`-ing those
files up to `0444` (git tracks only the exec bit, so a checkout under any restrictive umask
undoes it, and raising permissions to satisfy a stale assertion is the wrong direction), and
it must not be resolved by requiring a umask. Both fix a symptom by loosening the
environment.

**Open delta**: pass 1 of `g-` recorded three failing files; pass 2 measures five. The
mechanism is not established. Whoever takes the BACKLOG entry starts by measuring the set —
if it grows on each legitimate clamp, the entry's closure condition (`prove -r t/` green)
recedes on its own.

## Success Criteria
- [x] Deployment strategy defined, with the template's inapplicable options argued rather than left blank
- [x] Pre-deployment checklist completed — including the one box honestly left unticked
- [x] Release plan specified (one phase, with the reason there is only one)
- [x] Monitoring defined, stated as manual, with the strongest signal's weakness named
- [x] Rollback plan documented with triggers, non-triggers, and what a revert leaves behind
- [ ] **Merged to `main`** — human-only action, not performed by this phase
- [ ] **Tagged `v1.1.251`** — human-only action, not performed by this phase

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None. `prove -r t/` is red on the pre-existing TC-8 defect — carried into the
release deliberately and recorded above; not a blocker, and not to be read as green.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**Planned, not executed.** Merge and tag are human-only actions and this phase does not
perform them. What this phase produced is the plan above, the checklist result, and the
honest carry of one red gate into the release.

The suggested merge command is output at the retrospective, per the workflow. Nothing in
this task merges to `main` or creates a tag.

## Lessons Learned

**Arguing the template's inapplicable sections out is more useful than filling them in.**
Blue-green, rolling and canary all presuppose a running service with traffic to split; CwF
ships documents to a checkout. Naming one would have been a template artefact, not a plan.
The Task 248 precedent held.

**The strongest monitoring signal here is worthless for the first task or two, and saying so
is the point.** Every lens resolving `predecessor state unknown` would mean the contract is
broken — and it is also the correct answer for every task whose predecessor predates this
change. Reading early silence as success is the mistake that section exists to prevent.

**Naming non-triggers is as valuable as naming triggers.** Three of the readings a
maintainer will see after this ships look like faults and are not: a `predecessor state
unknown` on a pre-existing task, an over-cap changeset, and `prove -r t/` red on TC-8. Without
the non-trigger list, someone spends a task fixing one of them.

**A checklist box left unticked is worth more than a red gate quietly omitted.** `prove -r t/`
is red at release, and the checklist says so rather than dropping the row.
