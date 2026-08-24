# Define what belongs in a reviewer changeset - Rollout
**Task**: 252 (feature)

## Task Reference
- **Task ID**: internal-252
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/252-define-what-belongs-in-a-reviewer-changeset
- **Template Version**: 2.1
- **Review Anchor**: f2b150e54f44cd4ab51bb6ebc3b3f6c7d7988780

## Goal
Define how this change reaches installed CwF projects, what to watch once it does, and how to
withdraw it if the watch goes badly.

## Deployment Strategy

### Release Type

**Strategy**: single release — merge to `main`, tag, and installed projects take it on their
next `cwf-manage update`. As at Task 251, the template's Blue-green / Rolling / Canary
options are **not applicable rather than merely unchosen**: all three presuppose a running
service with live traffic to split. CwF ships instruction documents, helper scripts and a
hash manifest into a checkout. There is no fleet and no dial.

**Rationale — and it is a weaker argument than Task 251's, which is worth saying.** Task 251
shipped two halves of one contract that would have manufactured a mixed-shape state if
split. This change would not. The two new mechanisms degrade cleanly in both directions:

| Mix | What happens | Verdict |
|---|---|---|
| New reader, old writer (no `Review Anchor` recorded yet) | Step 1 of the fallback chain finds nothing, step 2 uses `**Baseline Commit**` | **The pre-task behaviour.** Correct, just wide |
| New writer, old reader | The anchor line is written into the next phase's `## Task Reference` and ignored | Inert |

So this is shipped as one release because there is no reason to split it, not because
splitting it would break. Stating that distinction matters: an argument reused from the
previous task's rollout without re-deriving it is exactly the restatement drift this task
filed a backlog entry about.

**What actually ships**:

| Artefact | Change |
|---|---|
| `.cwf/docs/skills/security-review.md` | § "Changeset coverage" replaced by §§ "The rule" / "The anchor" / "Exclusions" / "The changeset context block" / "When the block is absent" |
| `.cwf/scripts/command-helpers/security-review-changeset` | the anchor chain, the two-part freshness guard, the floor, the always-emitted context block |
| `.cwf/scripts/command-helpers/cwf-checkpoint-commit` | writes `- **Review Anchor**: <sha>` into the *next* phase's file after committing |
| `.cwf/lib/CWF/TaskState.pm` | `anchor_get` / `anchor_set` / `review_complete` |
| `.cwf/lib/CWF/ChangesetReduction.pm` | **deleted** |
| `.cwf/scripts/command-helpers/security-review-classify` | `reduction_state` → `context_state`; emits `changeset-context: present\|absent\|unreadable` |
| `.cwf/scripts/command-helpers/alignment-resolve` | `zero-paths` defect no longer fires on a block-only changeset |
| `.cwf/docs/glossary.md`, `cwf-agent-shared-rules.md`, `plan-review.md` | terminology aligned to `changeset context` |
| `.claude/skills/cwf-implementation-exec`, `cwf-testing-exec` | `<N>` is the diff body; the third classifier line shape |
| `implementation-guide/cwf-project.json` | `max-lines-exclude-paths` → `exclude-paths.cap` |
| `.cwf/security/script-hashes.json` | digests refreshed; `ChangesetReduction.pm` and `t/changeset-reduction.t` entries removed |
| `t/checkpoint-anchor.t` | new, 14 subtests |
| `t/security-review-changeset.t`, `t/security-review-classify.t`, `t/alignment-resolve.t` | reworked for the new contract |

**Config compatibility**: `security.review.max-lines-exclude-paths` is honoured as a
deprecated alias for `.cap` and emits a `warning:` line naming the rename. An installed
project that has not migrated keeps working and is told to. There is no silent break and no
migration step.

### Pre-Deployment Checklist
- [x] `prove -r t/` **green — 1,423 of 1,423.** See § "What this checklist actually caught" below
- [x] `cwf-manage validate` OK on the committed tree
- [x] Digests refreshed in the same commit as the content edits; two entries removed with the files
- [x] Permissions at the recorded ceiling; `validate` clean
- [x] Documentation updated — `security-review.md` § "The anchor" is the normative surface and carries the corrected two-part guard
- [x] Rollback plan stated and cheap to execute (§ Rollback Plan)
- [x] Monitoring defined, and stated as manual (§ Monitoring)
- [ ] **This task's own code reviewed by its own phases** — **NOT MET.** Both exec phases went
  over cap, so `## Changeset Review — Code (Deferred)` is recorded at `f-` and `g-` and no
  reviewer read the ~345 new lines of executable code. This is the self-perpetuating deferral
  carried from `g-` § Status, and it is a `High` backlog entry with four options weighed
- [ ] **Merged to `main`** — human-only, not performed by this phase
- [ ] **Tagged `v1.1.252`** — human-only, not performed by this phase

The unmet code-review box is the honest state and is the one thing about this release worth
arguing over. It is not a rollout blocker: the five-lens MAP did run at `f-` on the **docs**
portion and found the fail-open defect in the freshness guard, the test suite covers the
mechanism at 109 subtests across two files including red-before-green evidence for the two
guard defects, and the failure direction on every untested path is *wide*, which is the safe
one. But "no reviewer read the code" is a real gap and ticking the box would be the
smoothing this task exists to refuse.

### What this checklist actually caught

`prove -r t/` was **red** when this phase ran it, on `t/backlog-roundtrip-live.t` — and the
cause was this task's own backlog entry, not the code. `backlog-manager add --body-file`
writes a supplied body through verbatim; a `### Subsection` heading followed by a blank line
is the ordinary way to write Markdown but is not what `CWF::Backlog::serialize_tree` emits,
so the live file stopped round-tripping. Four blank lines. Fixed here, and the underlying
accept-then-fail-elsewhere gap is filed as a `Medium` bugfix entry.

Two things are worth recording about it. First, the gate that rejects the entry runs at the
next full `prove`, names `byte-identical round-trip`, and points at neither the entry nor the
command that added it — so the diagnosis cost more than the fix. Second, the red gate Task
251 carried into its release (`t/cwf-manage-fix-security.t` TC-8, the permissions
floor-vs-ceiling contradiction) is **green now**; the suite is clean end to end.

## Rollout Plan

**One phase**, for the reason given above. What follows replaces the template's three-phase
percentage split, which has no referent here.

### Release
1. **Merge to `main`** — human-only. The maintainer runs it; models suggest the command and
   never execute it.
2. **Tag** `v1.1.252` — human-only, on `main`, per the versioning convention.
3. **Installed projects pick it up** on their next `cwf-manage update`.

### What an installed project sees on its first task after updating

- **`- **Review Anchor**: <sha>` appears in `## Task Reference`** from the first checkpoint
  commit onward, written by the *previous* phase into the *next* phase's file. A commit
  cannot contain its own sha, which is why it is written forward rather than into itself.
- **Every changeset artefact now opens with a `# changeset-context: v1` block**, even an
  empty one. This is why the skills' `<N>` is the **diff body** count: `count 0` on a
  non-empty file is still the empty-changeset signal. A skill reading file size instead of
  the confirmation line will now be wrong where it used to be right.
- **Reviewer windows narrow.** Measured on this task: 559,527 → 319,589 bytes, 7,783 → 5,824
  lines, 51 → 30 files — **−42.9%**. Standing cost of the new instruction text is 16,429
  bytes per 5-reviewer MAP, so roughly 14.6:1 in favour. The bytes-per-token constant used in
  the token framing is an **assumption, not a measurement**, and is labelled as such at `g-`.
- **A task already in flight at update time** has phases whose files predate the change and
  carry no anchor. It falls back to `**Baseline Commit**` and reviews the full task window —
  the old behaviour. Expected, not a regression.

### No data migration
Nothing on disk is rewritten or converted. Task files gain a line going forward; existing
ones are untouched. A rollback therefore cannot lose anything, because nothing was
transformed.

## Monitoring

**Manual, and stated as manual.** CwF has no telemetry and this task adds none. The
template's response times, throughput and conversion rates have no referent. What follows is
what a maintainer actually checks over the next few tasks.

### What to watch, and where

| Signal | Where it shows | What a bad reading means |
|---|---|---|
| The anchor advances each phase | `- **Review Anchor**:` in each new wf file | Frozen across phases → `review_complete` is returning false every time, or `anchor_set` is failing silently |
| `changeset-context: present` | the `security-review-classify` output line | `absent` on a run where the helper reported a write means the block was not emitted — the artefact reached reviewers with no record of what it excluded |
| The window is narrower than the task baseline | `# window` record in the artefact's context block | Equal to the baseline every phase → the anchor is being rejected and the fallback chain is silently doing all the work. **This is the defect that shipped-and-was-caught during implementation** |
| The window is *not* too narrow | `# excluded` and `# dropped-rule` records | A wf file of this task at or after the current step appearing outside the window means the freshness guard let a too-new anchor through |
| Over-cap frequency | `security-review-changeset` exit 2 | Should fall. If it does not, the reduction is not reaching the production count |
| `cwf-manage validate` | any run | A `sha256` violation is drift or tampering — surface it, never recompute |

### The signal that matters most, and why it is weak

**"The window equals the task baseline every phase."** That reading means the anchor chain is
dead and every reviewer is seeing the full task — which is precisely the defect measurement
caught during implementation, when the first guard phrasing rejected every carried-forward
anchor and the first D7 measurement came back **20.2% worse** than before the change.

It is weak as a signal because it is **fail-safe**: a reviewer given too much still reviews
the real diff. Nothing errors, nothing warns, and the only way to see it is to compare the
`# window` record against `**Baseline Commit**` on purpose. That is why it is in this table
and why a maintainer should check it deliberately on the first two tasks rather than waiting
for something to go wrong. Nothing will go wrong. It will just quietly not work.

The mirror-image reading — the window too *narrow* — is the dangerous one and has no passive
signal at all. It is covered by the second half of the two-part guard, which was added only
after two reviewers independently found the corrected guard was fail-open, and by TC13b /
TC13c, both of which fail against the two superseded implementations.

## Rollback Plan

### Triggers
1. **The window equals the task baseline on every phase of a task whose earlier phases
   recorded anchors** — the chain is dead and the feature is doing nothing.
2. **A wf file lettered at or after the current step falls outside the review window** — the
   freshness guard admitted a too-new anchor and reviewers are being shown less than the
   phase's own work.
3. **`# changeset-context:` absent from a non-empty artefact** — reviewers are reading a
   changeset with no disclosure of what it left out.
4. **The `--wf-step` file or `cwf-project.json` is excludable** — the floor has been breached
   by an exclusion rule.
5. **`cwf-manage validate` cannot be brought clean** on the registered scripts and docs.

Not triggers: a full-width window on a task that predates the change (expected); an over-cap
breach (pre-existing, and reduced rather than eliminated); a deprecation `warning:` for
`max-lines-exclude-paths` (that is the alias working as designed).

### Procedure
1. **Assess** — establish which trigger fired and on which task. All five are visible from
   the artefact's context block and the task directory; none needs instrumentation.
2. **Revert** — `git revert` the Task 252 commit range on a branch, `cwf-manage validate`,
   merge as a normal change. Manifest digests revert with their content in the same commits,
   so `validate` is clean either side of the boundary.
3. **What a revert restores**: `CWF::ChangesetReduction.pm` and `t/changeset-reduction.t`
   come back with it. The revert is not lossy in either direction.
4. **What a revert leaves behind**: `- **Review Anchor**:` lines already written into task
   files stay there, inert — nothing reads them once the helper is reverted. They are
   evidence. Do not sweep them.
5. **Config**: a project that migrated its key to `exclude-paths.cap` must move it back, or
   the reverted helper will not see a cap. This is the one manual step in the rollback and
   the only reason it is not free.
6. **Record** — the trigger, the reading, and the task it fired on, so the re-attempt has a
   test case rather than a description.

## Success Criteria
- [x] Deployment strategy defined, with the template's inapplicable options argued out rather than left blank
- [x] The single-release rationale re-derived for this change rather than inherited from Task 251
- [x] Pre-deployment checklist completed — including the box honestly left unticked
- [x] Release plan specified, with what an installed project actually sees
- [x] Monitoring defined, stated as manual, with the strongest signal's weakness named
- [x] Rollback plan documented with triggers, non-triggers, and the one manual step
- [ ] **Merged to `main`** — human-only action, not performed by this phase
- [ ] **Tagged `v1.1.252`** — human-only action, not performed by this phase

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None. One checklist box is unticked — this task's code was never read by a
reviewer, because both exec phases deferred over cap. That is recorded here and filed as a
`High` backlog entry; it is not to be read as reviewed.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**Planned, not executed.** Merge and tag are human-only and this phase does not perform them.
What this phase produced is the plan above, the checklist result, and one thing the checklist
was not expected to produce: a **real red gate, caught and fixed**.

`prove -r t/` failed on `t/backlog-roundtrip-live.t`, caused by the backlog entry this task
added two commits earlier. Four stray blank lines. The pre-deployment checklist is usually a
formality that confirms what the exec phases already established; here it was the only thing
standing between a broken live file and `main`. It also confirmed that Task 251's carried red
gate has since gone green.

The suggested merge command is output at the retrospective, per the workflow. Nothing in this
task merges to `main` or creates a tag.

## Lessons Learned

**Re-derive an inherited argument or drop it.** Task 251's "single release because the change
is indivisible" reads like it should apply here, and it does not — this change degrades
cleanly in both directions, and the honest answer is "one release because there is no reason
to split it". Copying the stronger claim would have been the same restatement drift this task
filed a backlog entry about, in the same task that filed it.

**Run the gate even when you are sure of the answer.** `prove -r t/` had been green through
both exec phases and there was no reason to expect otherwise. It was red, on this task's own
backlog entry, from a commit that touched no code. A checklist that only ever confirms is
not a checklist.

**A tool that accepts input and fails somewhere else later is worse than one that refuses.**
`backlog-manager add` took the body, wrote it, exited 0. The rejection arrived at the next
full test run, named `byte-identical round-trip`, and pointed at neither the entry nor the
command. The fix is four characters of whitespace; the diagnosis was most of the cost.

**The most important monitoring signal here is one that never raises an alarm.** If the
anchor chain dies, every reviewer sees a wider window and reviews correctly. Nothing fails.
That is precisely what happened during implementation, where the first measurement came back
20.2% worse and only measurement revealed it. A feature whose failure mode is "silently does
nothing" has to be checked on purpose, and the monitoring section says so rather than listing
alerts that would never fire.
