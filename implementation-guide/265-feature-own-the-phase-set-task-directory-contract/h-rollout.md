# Own the phase-set/task-directory contract - Rollout
**Task**: 265 (feature)

## Task Reference
- **Task ID**: internal-265
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/265-own-the-phase-set-task-directory-contract
- **Template Version**: 2.1

## Goal

Land `CWF::TaskLayout` as the owner of the pair *(task directory, phase set)*,
close the documentation defects this task introduced, and record — rather than
quietly carry — what three exec passes left open.

## Deployment Strategy

### Release Type
- **Strategy**: Direct merge. Single-maintainer project, no staged rollout,
  no downstream consumers to canary against.
- **Rationale**: CwF eats its own dog food, so the only deployment surface is
  this repository. The change is already exercised by every phase of this task.
- **Rollback plan**: `git revert` the squash commit on main. Self-contained —
  no data migration, no on-disk format change, no state written by this task.

### What actually ships

Nine consumers stopped deriving the phase set themselves and now ask the owner.
Three exec passes, each opened by a review finding rather than by plan:

| pass | what it landed |
|---|---|
| 1 (`ee2e9f74`…`d57ba5a2`) | The owner, the stem-keyed iterator, the completion answer, C4 |
| 2 (`d871a14a`) | Presence classified on `lstat` + `-f _` at every consumer, not a bare `-f` |
| 3 (`bd08d25f`, `bf5172e8`) | The agent-read maps encoded, not interpolated; `files_seen` reads `missing` |

### Behaviour changes a deployer must know about

`f-implementation-exec.md` Step 4 recorded four inputs for this phase. All four
are behaviour changes rather than defects, and each is a thing that will look
like a regression to someone who was not told.

1. **C4 changes availability for a project with an unsupported task type.**
   Before: it worked, silently measuring that type against the `feature` phase
   set. After: the phase set is **undeterminable**, and `CWF::SubtaskGate` fails
   closed on it. This is the intended direction — a confident wrong answer
   replaced by a refusal — but it is a capability a project could have been
   relying on without knowing.
   **Pre-migration check**: scan the tree for task types outside
   `@SUPPORTED_TYPES`. **This repository is clean**; an installing project may
   not be.

2. **There is no default to `feature` for an unparseable directory name.**
   Deliberate, and the single most load-bearing removal in the task: every
   previous copy of the task-type sniff ended `||= 'feature'`, which is precisely
   how a directory name that does not parse got measured against somebody else's
   phase set. A directory CwF cannot name the type of is now undeterminable
   rather than assumed.

3. **The router default moved from v2.0 to v2.1**, so every no-argument
   `/cwf-status` and `context-manager inheritance` now runs the v2.1 helper. It
   has a measured cost, and it is the one user-visible cost of this task:

   | helper, whole tree, N=11 warm | median |
   |---|---|
   | `status-aggregator-v2.0` (old default) | 0.1593s |
   | `status-aggregator-v2.1` (new default) | 0.2571s |

   **+61%, or +0.10s absolute on a 264-task tree.** v2.0 was faster because it
   does less — it applies one literal name table to every directory. The new
   default pays 0.1s for per-directory format resolution, without which a sweep
   cannot be right about a mixed-format tree at all. Accepted: correctness over
   0.1s on a command a person runs interactively.

   (Separately, and not to be confused with the above: `status-aggregator-v2.1`
   *itself* moved +4.9% against its own baseline, inside NFR1's 10% threshold.
   Routing `_get_all_statuses` through `compare()` made it **faster** than the
   mid-task figure, because one comparison replaced a `resolve` plus a per-file
   `-f` loop.)

4. **Off-set detection is advisory only.** It sets no exit code. It is found by
   *reading* `cwf-manage validate`'s output, not by a gate failing — so a CI job
   that checks only the exit status will never see it. Five such lines are
   expected on this repository.

### Pre-Deployment Checklist
- [x] Four `f-` inputs above folded in — C4 availability, no `feature` default,
      router default and its cost, off-set advisory-only
- [x] `prove -r t/` — 96 files, 1726 tests, PASS
- [x] `.cwf/scripts/cwf-manage validate` — OK (five advisory off-set lines,
      pre-existing, `reported, not a violation`)
- [x] Five hash-recorded files edited across Pass 3, five digests refreshed in
      the same commit; two more refreshed here (see *Rollout Actions*)
- [x] Recorded permissions unchanged — no mode was raised at any point
- [x] Five fixes revert-checked red by restoring source from `d871a14a`
- [x] Changeset reviews run at every planning phase and at `f-`; every verdict
      recorded, none inferred
- [ ] **Documentation complete** — see *Rollout Actions*, done in this phase
- [ ] Merge to main — **maintainer action, not executed here**

## Rollout Actions

Two documentation defects were carried to `h-` by Pass 2's misalignment reviewer
on the explicit grounds that they are defects *this task introduced* and belong
in a doc phase rather than a code pass. Both are now fixed.

| site | defect | fix |
|---|---|---|
| `.cwf/docs/glossary.md` | The `phase set` entry's `**See**:` line was orphaned — `layout`, `off-set` and `phase stem` were inserted between the entry and its See line, leaving `phase stem` holding a pointer to "the contract and its condition space", which is the phase set's condition space, not the stem's. | `phase set` gets its own `**See**:` line carrying the `central-template-pool.md` pointer back; `phase stem` gets a See line that is actually about stems. |
| `.cwf/docs/abstractions/central-template-pool.md` | "Where it is realised" still named `CWF::WorkflowFiles::template_phase_entries` as "the reader every consumer of the phase set goes through". That was true before this task and is now false: consumers go through `CWF::TaskLayout`. The abstraction named the layer below its own owner. | `CWF::TaskLayout` added as the owner bullet; `template_phase_entries` re-described as the layer *below* it — what `resolve` calls, not what consumers call. |

Both files are hash-recorded; both digests refreshed in this phase's commit.
`validate` re-run after: OK.

### The third carried item: `detect_version`'s second caller

Pass 2's robustness reviewer noted that the flipped no-task default (v2.0 → v2.1)
was argued for the status path only, and that `context-manager.d/inheritance`
routes on the same default with nobody having derived the argument for it. It was
carried here as an input. Derived now, empirically rather than by inference:

`context-manager.d/inheritance:17` passes `$ARGV[0]` to `detect_version`, which
detects a real format **only** when the argument matches `^\d+(\.\d+)*$` — a bare
task number. So there are three argument shapes:

- **A number** (`inheritance 265`): matches, routes by that task's real on-disk
  format. Identical to the status path, and the flip cannot reach it.
- **A path**: does not match, so it takes the default — but the helper then
  rejects it outright (`Error: Invalid task path format: …`), before any
  format-sensitive code runs. The default is never consulted for an answer.
- **Absent**: takes the default, and the helper prints usage and exits.

**Verdict: safe, and for a stronger reason than the status path.** There, the
argument reasons about a format; here, every argument shape that reaches the
default is one the helper refuses to act on. Where the flip *does* bite — a
number naming a v2.0 directory — routing is by real format, unchanged.

Confirmed by execution, not by reading:

```
$ context-manager inheritance 265
Error: No parent tasks found (this is a top-level task)      # resolved fine
$ context-manager inheritance implementation-guide/265-feature-…
Error: Invalid task path format: 265-feature-…               # refused
```

The derivation exposed a separate live defect on the way, recorded rather than
folded in: **four documented call sites instruct the caller to pass a path**
(`cwf-new-subtask/SKILL.md:24,74`, `workflow-preamble.md:35`,
`context/tools.md:33`) **and the helper accepts only a number**. One site has it
right (`plan-review.md:105`). `workflow-preamble.md` Step 3 runs at the top of
every phase, so the failure mode is a phase whose parent context silently loads
as nothing and reads as a genuinely top-level task. Filed **High**:
*"context-manager inheritance is documented as taking a path and accepts only a
number"*. Not this task's defect and not this task's remit.

### A second defect, found by filing the first

Filing that entry turned the suite red. `backlog-manager add` copied the body
file verbatim, `backlog-manager validate` returned OK, and
`t/backlog-roundtrip-live.t` failed on `parse → serialize byte-identical` — four
lines, one per `###` prose subsection, because the canonical serialisation puts
no blank line between a subsection heading and its first body line and nothing on
the `add` path normalises to it.

Corrected in place (the four blank lines removed), round-trip verified
line-by-line, suite re-run green. The underlying gap is filed **High**:
*"backlog-manager validate passes on a BACKLOG.md that fails the round-trip
test"*. The sharp point is not the blank lines — it is that the cheap check a
person runs before committing and the expensive check CI runs afterwards
disagree, and the cheap one is the one that is wrong.

**This is why the phase re-ran the suite for a documentation-only change.** The
edits were four prose files and two digests; the failure came from none of them.

## Rollback Plan

### Triggers
- A consumer reports a phase set that disagrees with the task type's symlinks
- The subtask-closure gate opens on a task it cannot assess (the D3 row-2/row-3
  conflation this task exists to remove, returning)
- A structural map or status map fails to parse in an agent's hands

### Procedure
1. `git revert` the squash commit on main — the whole task is one commit there.
2. No de-migration step: consumers revert to their own derivations along with it,
   and nothing this task wrote persists on disk.
3. The per-phase checkpoints branch retains full reasoning if the revert needs
   to be partial rather than wholesale.

## Open on Merge

Recorded here so that merging does not read as closing them. **None is a
demonstrated live exploit; none is blocking.**

### Needing the maintainer's decision

1. **The markdown branch of both `context-inheritance` backends still
   interpolates** — and it is the branch the only skill caller actually uses.
   The Pass 3 reviewer *verified* rather than asserted why it is safe today:
   `extract_headers` matches `(.+)` so a title cannot contain a newline, and a
   parent directory named with one fails the dirname parse. **Re-audit if**
   `extract_headers` gains multi-line titles, or an unscreened parent-name source
   appears.
2. **`template-copier-v2.0:361` / `-v2.1:762`** interpolate `$params->{destination}`
   into a JSON document — the same shape as the emitters Pass 3 replaced, with a
   materially different reachability argument (a caller-supplied path, not a name
   a repository can carry on disk).
3. **Was the Pass 3 scope-widening the right line?** It widened three times
   (`-v2.0`'s emitter, `-v2.0`'s own bare `-f` loop, then both aggregator
   emitters), each time on the same argument: not leaving a demonstrated
   fail-open in a sibling of a file already being fixed. Flagged at the time;
   still the maintainer's to endorse.

### Carried forward as work

4. **Pass 2 findings 3 and 4** — `status-aggregator-v2.1`'s third advisory site
   still names one cause for two; `PlanningGuard::_strip_phase` widened a
   security predicate's domain (latent, not live, billed as behaviour-preserving).
5. **Interface tidying, deliberately not done in a security pass**: `compare()`
   lists a directory for an `off_set` three of its four callers discard; every
   consumer computes the comparison twice; `wantarray` over the scalar-context
   regex row; seven `@EXPORT_OK` names with no importer and two dead
   `use File::Basename`. All correct findings; each changes an interface nine
   consumers just migrated onto, so each is a task, not a pass.
6. **Off-set detection is top-level only.**

### Structural, and larger than this task

7. **The review anchor is still at `4e5278a` (step 1)** and nothing in this task
   moved it. A phase whose code review is `deferred` must not advance the anchor,
   so the next window re-includes everything and is never smaller — which is how
   the code review was deferred over cap at every exec phase.
   `security-review-changeset` takes `--max-lines=N` but no anchor override, so
   there is no way out from inside a task. Already filed **High**. Pass 2's
   manual round did read the deferred core (`TaskLayout`, the `state_done`
   reshaping, C4, the router default), so the *coverage* gap is closed for this
   task; the *mechanism* is not.
8. **Only one lens saw the Pass 3 diff**, by instruction — security, scoped to
   the diff back to `d871a14a`. The four advisory lenses never reviewed it. Worth
   naming because in Pass 2 it was robustness and misalignment that found the two
   defects Pass 3 was opened to fix, and security found neither.

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance 265
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Both carried documentation defects fixed and their digests refreshed. The third
carried item derived, cleanly, and the separate defect it exposed filed rather
than folded in. `validate` OK, suite unchanged at 96 files / 1726 tests.

Ready for merge after maintenance and retrospective. **The merge is the
maintainer's to run** — this phase does not execute it and does not tag.

## Lessons Learned

- **"Carried to `h-`" only works if `h-` actually reads the carry list.** Three
  items were carried from Pass 2 by name. Had this phase written a rollout plan
  from the template's prompts alone, all three would have merged unaddressed and
  the record would have shown a clean rollout — the carry would have functioned
  as a deferral with better manners.
- **Deriving an argument that comes out safe is not wasted work.** The
  `detect_version` second-caller derivation confirmed the flip was fine and, in
  the process, found a live documentation/behaviour mismatch on an instruction
  executed at the top of every phase. The finding was on the path to the answer,
  not in the answer.
- **The open list belongs in the rollout file, not in the merge message.** Eight
  items are open at merge and none is blocking; a merge that records nothing is
  indistinguishable from a merge that closed them.
