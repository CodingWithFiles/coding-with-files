# Reviewer writes its own report - Maintenance
**Task**: 243 (feature)

## Task Reference
- **Task ID**: internal-243
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/243-reviewer-writes-its-own-report
- **Template Version**: 2.1

## Goal
Record what a maintainer must watch, must not break, and must know how to diagnose in the
reviewer report-capture path.

## Monitoring Requirements
The template's uptime/CPU/SLA framing does not apply — this runs on a developer's machine,
synchronously, with a human reading the result. There is exactly one monitoring surface.

### `.cwf/changeset-review-capture.log`
One line per skipped, refused or failed capture, naming the cause. It is the **only**
record of why a capture did not happen; a degraded run and a quiet run are otherwise
indistinguishable. Currently 441 lines in this repo, gitignored, and **never rotated** —
the hook only ever appends. Not urgent (a line is ~100 bytes) but unbounded; see Known
Gaps.

Line classes and what they mean:
| Line | Healthy? | Meaning |
|---|---|---|
| `capture refused` (report already stored) | **Yes** | Monotonic capture rejecting a re-emit. Expected on every successful review — 110 such lines in this task's own runs. |
| `capture refused` on a *first* write | **No** | A report is being lost. Investigate immediately. |
| `no run marker` | Usually | A reviewer ran outside a review MAP. Only a problem if a MAP was in fact running. |
| `unusable scratch` | **No** | Scratch dir absent or not writable — no report will be captured this phase. |
| `symlinked target` / `unwritable target` | **No** | Treat as a tampering signal, not a glitch. `O_NOFOLLOW` is doing its job. |

### The reconcile is the alert
`security-review-classify --expect <launched reviewers>` fails the phase rather than
passing quietly. That property — absence of evidence never reads as a clean review — is
the one worth protecting through any future change.

## Maintenance Tasks
### On every change to this path
- **Refresh hashes in the same commit.** The hook, `CWF::Common`, the classifier and the
  ten agent definitions are all in `.cwf/security/script-hashes.json`. Deferring the
  refresh defeats the integrity check. See `.cwf/docs/conventions/hash-updates.md`.
- **Restore recorded permissions, not bumped ones.** Recorded modes are a *ceiling* as of
  Task 170; chmod back to 0500 (not 0700) after editing the hook, or `validate` fails.
- **Re-run `prove -r t/` and `cwf-manage validate`.** Both were green at handover
  (85 files / 1326 tests; validate OK).

### Periodic
- Dead-code audit (`.cwf/docs/dead-code-audit.md`) — the deleted PostToolUse hook path
  left no orphans, but the two run-marker writers are the kind of thing that outlives its
  reader.
- Log rotation — manual, when it gets annoying. See Known Gaps.

## Invariants a maintainer must not break
These are the load-bearing couplings. Each is cheap to violate by local reasoning and
expensive to detect afterwards.

1. **Loop safety is two guarantees, coupled.** Termination depends on `stop_hook_active`
   **and** monotonic capture together — the block only fires behind a write that actually
   happened. Reverting to "last stop wins" while keeping block-on-capture-success makes
   the re-emit chain unbounded. The hook header documents this; do not treat the two as
   independent.
2. **The verdict block stays last.** `c-design-plan.md:206` wanted verdict-first; the
   contract at `cwf-agent-shared-rules.md:95` requires verdict-last, because Task 162's
   classifier takes the *last* block. Making the report verdict-first silently changes
   which verdict wins. This is why D8's bounded read-back is un-implementable as designed,
   not merely untested.
3. **Three-state `read_existing`, never two.** present / definitely-absent (ENOENT) /
   could-not-tell. Only ENOENT licenses a write. A symlinked target (`ELOOP` under
   `O_NOFOLLOW`) must never collapse into "absent" — that collapse is exactly the
   overwrite the design exists to prevent.
4. **Tests must not reach the real scratch dir.** `run_hook` defaults to an isolated
   marker-less repo. Removing that default reintroduces the contamination that Task 241
   logged as a security incident (see Known Issues below).
5. **The two families are separate.** `changeset-review-run` and `plan-review-run` have
   distinct markers and distinct phase enums. Only the changeset family blocks
   (`$BLOCK_FAMILY`).

## Incident Response
### Known issue 1 — the Task 241 "forgery" was our own test suite
**Symptom**: an unattributed, well-formed report appears in the live scratch dir, sometimes
before any reviewer has finished.
**Diagnosis**: hash it. The Task 241 artefact was 91 bytes, sha256 `a1b2371f…dce934` —
byte-identical to `t/subagentstop-changeset-review-capture.t` TC-H7's fixture literal.
`run_hook` with no `$cwd` inherited the harness cwd inside the repo, so `find_git_root()`
resolved the *real* scratch path.
**Resolution**: fixed structurally in this task (`isolated_repo()` default). Verified:
one `prove` run made three capture attempts against real report paths before the fix
(55 → 58 log lines), none after (55 → 55). `probe-isolation.pl` reproduces the check by
planting a live marker and asserting the suite writes nothing.
**Lesson for the next incident**: attribute before hardening. This was carried as a High
priority security finding across two tasks; one hash comparison settled it.

### Known issue 2 — `capture-absent` on a reviewer that clearly ran
**Diagnosis**: read the last few lines of the capture log — it names the cause. Do not
re-run blind.
**Most common cause**: `--expect` named a reviewer that Prep never launched (no bp agent
on a zero-count resolve; no lens agents on an over-cap breach with no docs). That produces
a spurious `missing:` line over a section already correctly recorded.

### Known issue 3 — a reviewer returns its full report instead of an acknowledgement
**This is not a failure.** It degrades to the pre-Task-243 behaviour and changes nothing
downstream; the classifier still reads from disk. Do not "fix" it by blocking harder.

### Escalation
Single-maintainer tool; no tiers. The escalation is: stop, read the log, and do not run
anything that makes the signal disappear. Never propose `recompute-hashes` or
`validate --fix` as a response to an integrity warning — the friction is the feature.

## Known Gaps (carried forward, not resolved)
- **Capture log is unrotated and unbounded.** Append-only, gitignored. Harmless now,
  worth a size cap eventually.
- **Plan family has never run live.** Its matcher is in session-cached
  `.claude/settings.json`. Needs a fresh session to verify (h-rollout Phase 2).
- **Deferred code review independence.** Both exec phases breached the review cap; the
  code was self-reviewed, not agent-reviewed. Owner decision outstanding.
- **The context saving is unmeasured.** Net ≈ zero and confounded at n=1. The next few
  tasks that run a review MAP are the real measurement; a run where some reviewers return
  `no findings` is the case worth capturing.

## Success Criteria
- [x] The single monitoring surface identified, with healthy/unhealthy line classes
- [x] Load-bearing invariants written down where a maintainer will look
- [x] Known issues documented with diagnosis, not just symptoms
- [x] Known gaps carried forward explicitly rather than closed by assertion
- [ ] Plan-family monitoring validated live — deferred with the rollout phase

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The useful output of this phase was not a maintenance schedule — a developer-machine tool
has no on-call rota — but the **invariants list**. Four of the five couplings recorded
there were discovered during implementation and exist nowhere in the code as an enforced
constraint; they are only comments and tests. Writing them down is the maintenance
artefact.

## Lessons Learned
- **Coupled invariants need a named home.** "Loop safety is two guarantees" is obvious
  while building and invisible six months later, when each half looks independently
  removable. The hook header carries it; this file carries the rest.
- **A monitoring surface that logs healthy events too is worth more than one that only
  logs failures.** The 110 `capture refused` lines are what made it possible to prove
  monotonic capture had been absorbing the test contamination all along. A failure-only
  log would have shown nothing and looked fine.
