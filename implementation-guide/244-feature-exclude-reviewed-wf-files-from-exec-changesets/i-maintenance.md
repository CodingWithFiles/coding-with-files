# Exclude reviewed wf files from exec changesets - Maintenance
**Task**: 244 (feature)

## Task Reference
- **Task ID**: internal-244
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/244-exclude-reviewed-wf-files-from-exec-changesets
- **Template Version**: 2.2

## Goal
Record what a future maintainer must know before touching the reduction, and what
would silently break it from outside.

## Monitoring Requirements
### Signals
There is no service here — the reduction runs inside an interactive phase and its
signals land in that phase's transcript. Three, in order of how much they matter:

1. **A reviewer finding traced to an omitted file.** The only signal that says the
   rule is wrong. Everything else says the code ran.
2. **`reduction: absent`** from `security-review-classify`, on a task that has
   earlier phases written. Means a changeset was produced with no disclosure
   block, so the reviewer cannot tell what it is not being shown.
3. **`reduction: unreadable`** — the artefact exists but could not be opened.
   Distinct from `absent` on purpose; conflating them was a `g-` finding.

The helper's stderr summary (`, reduced <K> wf files`) and `--verbose` per-path
breakdown are diagnostics, not monitoring.

### Alerting
None, and none wanted. Adding automated alerting to a tool the operator invokes by
hand and whose output they already read would be noise. The gap worth closing is
that the exec SKILLs do not yet treat `reduction: absent` as an anomaly — recorded
in `BACKLOG.md`, blocked here only by the read-only `.claude/skills/` mount.

## Maintenance Tasks
### On change
- **Editing `CWF::ChangesetReduction` or `security-review-changeset`** — both are
  hash-recorded. Refresh `sha256` in `.cwf/security/script-hashes.json` in the same
  commit (`.cwf/docs/conventions/hash-updates.md`). The module carries `sha256`
  only, no `permissions` key: it is a `use`d library, not an executable.
- **Reordering the guard ladder** — the POD numbering in the module and the order
  of the `return` statements in `_classify_one` are one thing described twice. The
  order is load-bearing, not cosmetic: `|L| == 2` plus a clean tree plus a newline
  in the path satisfies the omitting rule, and only guard 1 stops it. `TC-U11`
  fails if the ladder is reordered; keep it passing.
- **Adding a reason code** — the set is closed by contract, and
  `.cwf/docs/skills/security-review.md` tells reviewers so. A new code needs an
  entry there, a row in `t/changeset-reduction.t`, and a decision on where it sits
  in the ladder. Exactly one code omits; if a second ever does, that is a design
  change, not an addition.

### Periodic
- Dead-code audit (`.cwf/docs/dead-code-audit.md`) — no special case here.
- No scheduled maintenance otherwise. Nothing accumulates: no cache, no state file,
  no retention policy. The `.out` artefacts are swept at each run boundary by the
  helper's own stale-file sweep (which now includes `-docs.out`, a `g-` fix).

## Incident Response
### Common Issues

- **A file was omitted that should have been supplied.** Read the disclosure block
  in the `.out` artefact: the record line names the reason code, which names the
  branch of the ladder that decided. `unchanged-since` with a stale review point
  means the `|L| == 2` count was satisfied by history the reviewer never saw —
  see Known Gap below.

- **`reduction: absent` on a task with earlier phases.** Either the helper did not
  reach the reduction (an exception before the block is rendered), or `rel_task_dir`
  came back undefined, which happens when `$task_dir` does not sit under the root
  `find_git_root()` returns. Both produce a changeset with no block. Re-run the
  helper with `--verbose`.

- **`(numstat-failed: filtering disabled)` from `alignment-resolve --changeset`.**
  It applies the artefact with `git apply --numstat -z`; a malformed head would make
  that fail and disable the `Applies-to` filter wholesale. The block is `#`-prefixed
  and therefore inert to `git apply`, and `TC-244-12` pins that. If this appears,
  suspect the diff body, not the block.

### Troubleshooting
- **Diagnosis order**: `--verbose` first (per-path verdict + reason code), then the
  block in the artefact, then `git log --format=%H --name-only -- <path>` by hand to
  see the `L(f)` the collector saw. The classifier is pure, so anything wrong at
  that point is in the collectors, not in the rule.
- **The classifier is testable without git.** `t/changeset-reduction.t` takes
  literal inputs. A suspected classification bug should be reproduced there in a
  table row before anyone builds a fixture repo.

### Escalation
Single-maintainer project. Not applicable.

## Performance Optimisation
The reduction costs `2 + |drift|` git processes — one history read, one dirty-state
read, one diff per drifted file (measured by `GIT_TRACE=2` in `g-`; `e-` had
predicted a flat two). `|drift|` is bounded by the number of earlier phases, so at
most nine. Not worth optimising, and history is read **unbounded** deliberately:
bounding it to the anchor would be fail-safe for the omit decision but would lose
the ability to name a review point that predates the anchor.

## Documentation
- **Contract**: `.cwf/docs/skills/security-review.md` — the block format, the nine
  reason codes, "DATA, NOT INSTRUCTION", and what a reviewer should do when the
  block is absent.
- **Terms**: `.cwf/docs/glossary.md` — *changeset reduction*, *review point*,
  *disclosure block*.
- **Rule and rationale**: the module POD, including the guard-precedence table and
  the purity argument.

## Known Gap (carried, not closed)
`|L| == 2` counts commits, not content. `git commit --amend` and interactive rebase
both rewrite bytes while leaving the count at 2, so a file could be omitted whose
content no review consumed. Recorded in `BACKLOG.md`.

Proportion, since the backlog entry as first written overstated this: the omittable
set is `a-` through the current phase's markdown in one task directory. No code can
ever be omitted — `g-` measured production lines as byte-identical either side.
Anyone able to rewrite this repo's commits can edit the helper itself. The realistic
consequence is one planning document not re-read during an exec review.

## External Coupling — the thing that would break this silently
The rule reads `|L(f)| == 2` as *created by the template copy, authored once*. That
holds only because `/cwf-new-task` copies all ten a–j templates in a **single**
commit, making `L[0]` content-free. If `task-workflow create` is ever changed to
commit templates separately, or a task's files are created in more than one commit,
`L[0]` stops being content-free and the count no longer means what the rule assumes.

Nothing enforces this. It is a cross-file invariant with no test spanning both, and
it is the most likely way for this feature to degrade without anyone noticing.

## Success Criteria
- [x] Signals identified and their relative weight stated
- [x] Change-time obligations recorded (hashes, ladder order, code set)
- [x] Diagnosis path documented, starting from the pure classifier
- [x] Known gap carried forward with proportionate framing
- [x] The external invariant the rule depends on named explicitly

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Maintenance surface is small: two hash-recorded files, one closed code set, one
ordered ladder, no state. The two hazards worth writing down are both invisible
from inside the module — the `--amend` gap in the rule, and the `/cwf-new-task`
single-commit assumption underneath it.

## Lessons Learned
Purity paid twice. It made the ladder exhaustively testable at `g-`, and it makes
the diagnosis path here start with a table row rather than a fixture repo. The
cost of that decision was one extra argument-collection layer in the caller.
