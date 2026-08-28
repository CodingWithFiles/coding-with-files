# Correct Task 256 post-finish artefacts - Rollout
**Task**: 257 (hotfix)

## Task Reference
- **Task ID**: internal-257
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/257-correct-task-256-post-finish-artefacts
- **Template Version**: 2.1
- **Review Anchor**: ef24dac1ebfb45b5e1d2117d5faf72793577acb2

## Goal
Get the corrected agent-scope measurement onto `main`, and state plainly what is
still open at the moment it lands.

## Deployment Strategy
### Release Type
- **Strategy**: Single fast-forward merge to `main`. No phasing.
- **Rationale**: Phased rollout presumes a runtime surface that can degrade for
  some users before others. This task has none. TC-9 held throughout: **no file
  under `.cwf/` was modified**, so nothing CwF executes changed. What ships is
  four record corrections (`CHANGELOG.md`, `BACKLOG.md`, and Task 256's `g-` and
  `h-`/`i-`) plus a new, inert `evidence/` directory under this task. A staged
  release of a correction to a wrong number would mean deliberately leaving the
  wrong number standing for part of the audience.
- **Rollback Plan**: `git revert` the squashed commit. There is no state to
  unwind, no migration, no cache, and no installed artefact — the change is
  entirely text in tracked files.

### Coupling: this merge carries Task 256
`hotfix/257` is a strict descendant of both `main` and
`feature/256-arm-agent-scope-with-a-seeded-permitted-set` (verified with
`git merge-base --is-ancestor`). A fast-forward of `main` to 257 therefore lands
**both** tasks. That is deliberate — 257 exists to correct 256's artefacts, and
shipping the artefacts without their correction is the situation this task was
opened to end — but it means Task 256's open **AC9/FR8 gate reaches `main` in the
open state**. It is recorded as unmet in 256's own files and in `BACKLOG.md`; it is
not closed, waived, or hidden by this merge. The owner is merging a task with a
declared acceptance criterion outstanding, knowingly.

### Pre-Deployment Checklist
- [x] Changeset reviewed — security + best-practice reviewers, three passes;
      all nine Pass 3 findings dispositioned in `g-testing-exec.md`
- [x] Test suite executed — 10 test cases + 2 security properties; **9 pass, TC-2
      FAILS AS SPECIFIED** (see Known-Open below)
- [x] `cwf-manage validate`: OK (integrity + permissions clean at `b8f326f4`)
- [x] Evidence reproducible — `evidence/classification.txt` regenerates
      byte-identically from the committed corpus
- [x] No `.cwf/` runtime file touched (TC-9)
- [x] `payload-capture` OFF throughout and still off
- [ ] `e-testing-plan.md` corrections applied — **deliberately not done**
- [ ] Seven `f-` code/record items applied — **deliberately not done**

The two unchecked boxes are not oversights; they are the outstanding work named
below, deferred on the owner's instruction to close the task.

## Rollout Plan
Not applicable in the phased sense, per Release Type. The sequence is:

1. **Merge**: fast-forward `main` to `hotfix/257` (command in `j-retrospective.md`;
   human-only, never executed by a model).
2. **Effective immediately on merge**: anyone reading `CHANGELOG.md` or the Very
   High `BACKLOG.md` entry gets the measured figures rather than the falsified
   ones. There is no propagation delay because there is nothing to propagate.
3. **No install step, no version-gated behaviour.** Adopters who pull do not need
   to re-run the installer; nothing under `.cwf/` differs.

## Monitoring
### Key Metrics
This is a text correction, so the meaningful signals are about the *claim* staying
true, not about a service staying up:

- **Figure staleness**: the corrected figures (14 Bash calls, 0 allowed, 14 denied,
  12 refused at `verdict()`'s shell-composition pre-filter, exactly 1 demonstrated
  allowlist-width miss) describe the permit and pre-filter **as they stand at
  `b8f326f4`**. Any change to `verdict()`'s composition pre-filter or to the seeded
  permitted set invalidates them. That is the thing to watch.
- **Evidence reproducibility**: `evidence/classify.pl` over the committed corpus
  must keep producing `classification.txt` byte-for-byte. A drift means either the
  corpus or the classifier moved.
- **Outstanding-gate visibility**: Task 256's AC9/FR8 must remain legible as open
  on `main`. It being quietly dropped from `BACKLOG.md` is the failure mode.

### Alerting
No automated alerting, and none is warranted for tracked text. The manual triggers:

- A future task touching agent-scope's permit or pre-filter **must** re-run
  `evidence/classify.pl` and update the figures rather than inheriting them. The
  `BACKLOG.md` entry carries this instruction; that entry is the alert.
- A known trap, found by this task's own testing and still live: **the reconcile
  guard in `classify.pl` prints its rows to stdout before it `die`s**, so
  `classify.pl > classification.txt` on a failing reconcile leaves an *undercounted*
  file on disk with the failure banner only on the terminal. Anyone regenerating
  the evidence must read the exit code, not just the file.

## Rollback Plan
### Triggers
- The corrected 12/1 split is itself shown wrong — the same defect class this task
  was opened to fix, and the only trigger that would justify undoing it.
- `evidence/classification.txt` proves not to reproduce from the committed corpus,
  making the correction unverifiable.
- `BACKLOG.md`'s respecified entries are found to specify work that the evidence
  does not in fact support.

Not triggers: TC-2's recorded failure (it is a failure of the specification, which
is why the correction stands), or the outstanding items below (they are additive).

### Procedure
1. **Assess**: re-run `evidence/classify.pl` against the committed corpus and
   compare to `classification.txt`. This is the whole diagnosis for the first two
   triggers.
2. **Revert**: `git revert` the squashed commit. **Do not** revert 256 along with
   it — they are separate commits on `main` and 256's own correctness is not in
   question here.
3. **Re-open**: restore the `BACKLOG.md` entry to its pre-257 wording only if the
   pre-257 wording is the accurate one, which on trigger 1 it will not be. Prefer
   a follow-up correction to a revert; a revert reinstates a claim already known
   to be false in at least one respect.
4. **Record**: whatever the outcome, the figures and their derivation go back into
   `CHANGELOG.md` together. Never one without the other — that separation is what
   produced the original defect.

## Known-Open at Merge
Recorded here so the merge is made with them in view, not discovered afterwards:

1. **TC-2 FAILS AS SPECIFIED.** The artefacts are correct and agree; the *pass
   condition* at `e-testing-plan.md:84` still names the falsified split. Three
   further `e-` defects sit alongside it (TC-2 vs TC-4 on the caveat clause; TC-1's
   over-narrow survivor enumeration; property (ii)'s `grep -c` defeated by a line
   break at two conforming sites). Enumerated in `g-testing-exec.md`.
2. **Seven `f-` items** — the reconcile-guard stdout ordering above being the one
   with teeth; the rest are hygiene. Enumerated in `g-testing-exec.md`.
3. **Two accepted findings out of scope, not declined** — both need an extraction
   under `.cwf/`, which TC-9 forbade here. They belong on the `tool-check-attribute`
   BACKLOG entry: centralising the `load()`+`verdict()` decision path on its second
   use (per `modules.md` §220's correctness-critical carve-out), and single-sourcing
   the `DATA, NOT INSTRUCTION` literal across its two producers.
4. **Task 256's AC9/FR8 gate**, per Coupling above.

## Success Criteria
- [x] Release type chosen with a stated rationale, and the phased-rollout template
      rejected explicitly rather than filled in with invented percentages
- [x] The 256 coupling surfaced before the merge, not after
- [x] Rollback procedure states the one case where reverting is *worse* than
      correcting forward
- [x] Everything still open is named at the point of merge
- [ ] Merged to `main` — human action, deliberately outside this file

## Status
**Status**: Finished
**Next Action**: `/cwf-retrospective 257`
**Blockers**: None for this phase. The four Known-Open items travel to the
retrospective and to `BACKLOG.md`; none of them blocks the merge, and none of them
is closed by it.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
No deployment activity to record: the rollout of a docs-only correction is the
merge itself, which is a human action taken after this file is written. What this
phase produced is the decision record above — specifically the finding that a
fast-forward to 257 carries 256 and its open gate with it, which was not visible
from either task's own files and only surfaced on checking ancestry.

## Lessons Learned
- **Check ancestry before writing the rollout, not at merge time.** The coupling
  between 257 and 256 changes what the merge means, and it took one
  `git merge-base --is-ancestor` call to find. A rollout phase that only restates
  the task's own changes would have missed it entirely.
- **The template's phased-rollout scaffolding invites fiction.** "X% of users,
  X days monitoring" has no referent for a docs correction in a repo with no
  release channel. Naming it not-applicable and saying why is the honest fill;
  inventing percentages to satisfy the headings is how a rollout file becomes
  unreadable boilerplate that nobody checks against reality.
- **A monitoring section for text is about the claim, not the service.** The right
  question was not "what could go down" but "what would make this text stop being
  true" — which produced a genuinely useful trigger (any change to the permit or
  the pre-filter invalidates the figures) that a uptime-shaped reading would not.
