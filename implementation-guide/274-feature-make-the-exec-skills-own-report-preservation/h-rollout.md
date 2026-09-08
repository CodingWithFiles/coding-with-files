# Make the exec skills own report preservation - Rollout
**Task**: 274 (feature)

## Task Reference
- **Task ID**: internal-274
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/274-make-the-exec-skills-own-report-preservation
- **Template Version**: 2.1
- **Baseline Commit**: 6e4fa827de9e62aa5168148163e2591b1030f4c9
- **Review Anchor**: 0f1c6db559372857f36af610b02b96cdd01245ff

## Goal

Land the preserve helper, the closure gate that reads its output, and the docs that
replace the hand-written preservation prose — and record what a deployer must know.
This task is host-facing on the ordinary path: **every exec phase in every CwF-using
repository** runs the new step from the next `f-` onward, and the closure gate that
consumes it can silently decline to engage on a host whose task numbering differs
from CwF's.

## Deployment Strategy

### Release Type

- **Strategy**: Direct merge. Single-maintainer project, no staged rollout, no canary
  population.
- **Rationale**: CwF eats its own dog food, so this repository is the first deployment
  surface and has already run the feature twice — two `f-` passes and one `g-` round
  preserved reports under three run keys before this phase.
- **Rollback plan**: `git revert` the squash commit on main. See Rollback Plan — the
  revert is **not** fully symmetric, because preserved reports are committed repository
  content that the revert does not own.

### What actually ships

| area | what landed |
|---|---|
| `.cwf/scripts/command-helpers/review-report-preserve` | **New**, 784 lines, `0500`. Allocates the run directory, copies each lens report, verifies size, stages, and prints the `Report:` paths. Thirteen closed refusal causes; exits 0/1/3 |
| `.cwf/lib/CWF/Common.pm` | `@REVIEW_FAMILIES`, `$RUN_KEY_ATOM`/`$RUN_KEY_RE`, `run_key()`, `preserved_report_path()`; `$REV_RE` exported; run marker carries `rev=` |
| `.cwf/lib/CWF/SecurityReview.pm` | +327 lines: `classify_text`, `run_attribution`, `ledger_state`, `%VALID` and the discovery loop lifted out of `security-review-classify` (−271) so the preserve helper is a second consumer, not a second copy |
| `.cwf/lib/CWF/TaskState.pm` | The closure gate: `REVIEW_PRESERVE_CUTOVER`, `_preserve_cutover()`, `_lens_corroborated()`, `_tracked_set()` — a lens claiming a `Report:` must have the file tracked at the right path |
| `.cwf/scripts/command-helpers/security-review-changeset` | Built-in `review` exclusion for `<base-path>/**/{plan,changeset}-reviews/**`, **derived** from `directory-structure.base-path`; disclosed as class `builtin-review` |
| `.cwf/docs/skills/security-review.md`, `plan-review.md` | § "Preserving the reports" as the single source; the hand-written copy/stage prose retired (−376/+124 net across the two) |
| `.claude/skills/cwf-{implementation,testing}-exec/SKILL.md` | Step 8b — the helper invocation, replacing the prose the model used to follow by hand |
| `.cwf/templates/cwf-project.json.template` | Seeded `exclude-paths.review` literals **removed**, replaced by `_preserved-review-exclusion-note` |
| `.cwf/security/script-hashes.json` | Twelve digests refreshed; **one added** — `review-report-preserve` at `0500` |
| `t/` | `review-report-preserve.t` **new** (745 lines, 18 subtests); `checkpoint-anchor.t` +241; four other files extended |
| `BACKLOG.md` | Two entries (one High, one Medium) plus an update to the deterministic-vs-stochastic entry |

Ten commits from the baseline; four exec commits (`d45b47bb`, `0f1c6db5`, `62bba6e4`,
`f259f671`) because both exec phases ran a second pass.

## The host-facing half

### 1. The closure gate keys on CwF's task number, not the host's — and fails permissive

`.cwf/lib/` ships. `REVIEW_PRESERVE_CUTOVER` is **274**, CwF's own task number, and
task numbering is per-project. A project that adopts this version at its own task 40
reads `40 < 274`, treats every phase as pre-cutover, and **runs with the gate off**.
Nothing prints when the gate declines to engage.

The mitigation shipped is the config override `workflow.closure.preserve-cutover-task`,
which works but asks each project to know and record its own adoption point. **A
deployer adopting CwF into an existing task tree should set it**; a project starting
fresh at task 1 will cross 274 eventually and needs it too. The discriminator that
would remove the question — a CwF version stamped into each wf file at MAP launch, where
`cwf-record-reviewers` already writes from code — is filed **High** and deliberately not
done here: it is a workflow-file format addition with its own migration story.

### 2. The step reaches no exec phase until the next session

Skills are session-cached. Step 8b is proven present in both `SKILL.md` bodies and the
helper is proven by 18 subtests, but **nothing in the producing session confirms that a
live exec phase invokes it from the skill text** — this repository's own runs invoked it
from the same session that wrote it. Run one exec phase in a fresh session and read the
recorded `Report:` paths by hand.

The failure direction is quiet in the safe direction: a phase that skips 8b records
pointers into scratch, the gate finds no tracked file, and the phase reads **unreviewed**.
That stalls the anchor rather than forging evidence.

### 3. The permit is derived from the manifest, so the update path already carries it

`cwf-claude-settings-merge` walks `script-hashes.json` and merges a `Bash(<path>:*)`
entry for every registered helper, adding only. Because `review-report-preserve` is
registered, a host that runs the installer or `cwf-manage update` gets the permit with
no manual step. A host that updates `.cwf/` by hand and skips the merge gets a
permission prompt on the first 8b call — recoverable, not silent. This repository's own
`.claude/settings.json` line is that same derived entry, added ahead of the merge.

### 4. Preserved reports become committed repository content

This is the first CwF feature that writes **durable** artefacts into the task tree:
`<base-path>/<task-dir>/{changeset,plan}-reviews/<phase>/<run-key>/<lens>.md`. Three
consequences a deployer should expect rather than discover:

- **Task directories grow.** This task alone committed 22 report files, ~1.3k lines.
- **They are withheld from reviewers** by the built-in exclusion, so a growing corpus of
  past reports does not inflate the next changeset or leak a prior round's conclusions
  into a fresh one. That exclusion is **derived** from `base-path` — a project that
  moves its task tree keeps the protection; a seeded literal would not have, which is
  why the template no longer seeds one.
- **Nothing prunes them.** There is no retention policy and none is proposed; the
  reports are the evidence the gate reads.

### 5. Two refusal causes ship untested, by argument

`stage-unverified` and `not-staged` are annotated in `t/review-report-preserve.t` with
the levers tried and why none works: every break that fails the `ls-files` probe also
fails the `add`, and every break that spares the `add` also spares the probe. An earlier
draft shipped a test that always skipped, which is worse than none because it reports as
coverage. A host seeing either cause in the wild is seeing a transient — retry the
phase, and if it recurs, the annotation names what was ruled out.

### 6. Index-lock contention is handled once, narrowly

The helper's `git add` retries **once** after a one-second pause, and only when the
child's stderr matches a lock message. The child's locale is pinned to `C` because git
translates those strings. There is no pre-emptive sleep anywhere on the path. A host
running heavy concurrent git activity may still see `stage-failed`; the reports are on
disk and intact, and a re-run re-stages them.

### 7. A re-run is idempotent, which is what makes a second pass survivable

An identical occupant at the destination is re-staged and reported preserved; only
**different** bytes are refused as `destination-exists`. This is not a nicety — both `f-`
passes in this task relied on it, and the second pass ran after the first pass's reports
were already committed. That case is what proved `git status --porcelain` is the wrong
index oracle (a committed, unmodified file emits no record); the helper uses `git
ls-files -z`, the same call the gate makes.

## Pre-Deployment Checklist

- [x] `prove -r t/` — 109 files, **2104 tests, PASS** (re-run in this phase)
- [x] `.cwf/scripts/cwf-manage validate` — **OK** (five advisory off-set lines,
      pre-existing, `reported, not a violation`)
- [x] Every hash-recorded file edited in this task has its digest refreshed in the same
      commit; `review-report-preserve` added with `permissions: 0500`
- [x] No recorded mode raised — the new entry is owner-bits-only
- [x] Seven changeset reviewers across two `f-` passes and two across `g-`; every finding
      fixed or recorded in `BACKLOG.md` with a stated reason
- [x] Two BACKLOG entries recorded and committed
- [x] The feature exercised end-to-end by this task's own phases — three run keys, two
      families, no overwrite
- [ ] Fresh-session confirmation of item 2 — **gate on the merge, not on this phase**
- [ ] Merge to main — **maintainer action, not executed here**

## Rollout Actions

No code changed in this phase. The rollout work was establishing three things the
template's prompts do not ask about: that the permit reaches hosts through the manifest
rather than needing a seeded literal (item 3), that this is the first feature to write
durable content into the task tree and what that implies (item 4), and that the cutover
constant is the one genuine adoption hazard and has a lever (item 1).

Item 1 is stated as a **deployer action**, not merely a filed defect, because the filed
fix is a format change and the lever exists now. A project adopting this version below
task 274 that does not set `workflow.closure.preserve-cutover-task` gets a gate that is
present, correct, and off.

## Monitoring

Nothing here has a metric. Four things worth looking at on the first host round:

- A `Report:` pointer that names a path with no file behind it, or a phase that reads
  **unreviewed** with reports plainly on disk — either is the gate and the helper
  disagreeing about a path.
- Any refusal cause other than `destination-exists` appearing more than once. The
  vocabulary is closed for exactly this reason: a recurring cause is a defect, a single
  one is usually the environment.
- `stage-failed` under normal load — the single retry is calibrated for background git,
  not for a busy CI checkout.
- The changeset context block: `builtin-review` must appear with a non-zero count once a
  task has preserved anything. A zero count on a task tree that holds reports means the
  derived prefix is not matching, and reviewers are being handed prior rounds' verdicts.

## Rollback Plan

### Triggers

- The gate refuses closure on a phase whose reports are tracked at the recorded paths —
  a false negative in `_lens_corroborated` stalls every anchor.
- The built-in exclusion fails to match on a configured `base-path`, feeding preserved
  reports back to reviewers as changeset content.
- A preserved report is overwritten rather than refused — the one invariant the
  idempotent re-run was allowed to relax, and only for byte-identical content.

### Procedure

1. `git revert` the squash commit on main — the whole task is one commit there.
2. **The revert is asymmetric, and this is the note that matters.** Reverting removes
   the helper, the gate and the derived exclusion, but preserved reports committed by
   phases run *after* the merge are ordinary repository content in other commits. They
   remain, now unreferenced and — with the exclusion gone — **visible to reviewers as
   changeset content**. If the revert is for the exclusion trigger above, delete or
   re-exclude them explicitly; do not assume the revert did it.
3. Wf files carrying `Report:` pointers are unaffected: with the gate gone, the pointer
   is inert prose and the phase reads as it did pre-cutover.
4. The per-phase checkpoints branch retains the full reasoning if the revert needs to be
   partial.

## Open on Merge

Recorded so that merging does not read as closing them. None is blocking.

### Needing the maintainer's decision

1. **The fresh-session confirmation is outstanding** (item 2). The helper is proven; the
   skill text invoking it is not proven live.
2. **The cutover default is CwF's own number** (item 1). Whether to ship the config
   override as the answer, or to hold the release for the version-stamp discriminator,
   is the maintainer's call. This phase recommends shipping — the override works, and
   the discriminator is a format change that should not be rushed onto the end of this
   task.

### Carried forward as work

3. **The preserved-evidence gate keys on CwF's task number but is tested against the
   consumer's.** High — the version-stamp discriminator.
4. **Three second spellings around the preserve helper**: a shared tracked-path
   predicate, `docs_artefact_path`, and `O_CREAT|O_EXCL` write-once by construction.
   Medium.
5. **`stage-unverified` and `not-staged` have no test** (item 5). Not filed — the
   annotation is the record, and filing a backlog entry for "find a lever that does not
   exist" would be work with no stated end.

## Success Criteria
- [x] Deployment surface identified — every exec phase on every host, from the next
      session onward
- [x] The cutover hazard named as a deployer action with a working lever, not only as a
      filed defect
- [x] The permit path traced to the manifest, establishing that no seeding step is needed
- [x] The new durable-artefact class named, with its growth, its withholding and its
      absent retention policy
- [x] Rollback plan documented, **including that it is asymmetric and why**
- [x] Every open item recorded, owner decisions separated from work
- [ ] Merge — maintainer action

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance 274
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Suite re-run green (109 files / 2104 tests); `validate` OK. The feature was exercised by
this task's own phases before this one — five reports at run key
`1443fb00d701-1788860542`, five more at `-1788863462` after `f-`'s second pass, and two
at `d45b47bb5653-1788862135` from `g-` — three run keys, no overwrite, both families.
Install path confirmed to need no new inventory row: the helper travels on the existing
`.cwf/scripts/command-helpers/` laydown and its permit is derived from the manifest.
Ready for merge after maintenance and retrospective. **The merge is the maintainer's to
run** — this phase does not execute it and does not tag.

## Lessons Learned

- **A constant that names a task number is a coupling to the project that wrote it.**
  `REVIEW_PRESERVE_CUTOVER => 274` reads as a fact about the feature and is actually a
  fact about CwF's history. The reviewers caught it; the design did not, because inside
  the producing repository the two are the same number.
- **"Never overwrite" and "a re-run works" pull against each other, and deleting the
  file trades one for the other.** The first cut refused *and* deleted the reports, which
  satisfied neither. Making an identical occupant a success satisfies both — the
  invariant that matters is that no *different* bytes are lost, not that no write repeats.
- **A revert is only symmetric while the feature writes nothing durable.** Every prior
  task's rollback note could say "nothing to unwind" because artefacts lived in scratch.
  This one cannot, and the note has to say so rather than inherit the phrasing.
