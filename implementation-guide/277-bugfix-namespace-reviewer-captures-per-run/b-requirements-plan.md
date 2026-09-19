# Namespace reviewer captures per run - Requirements
**Task**: 277 (bugfix)

## Task Reference
- **Task ID**: internal-277
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/277-namespace-reviewer-captures-per-run
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for Namespace reviewer captures per run.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### Core Features
Each requirement below binds **both** families — `plan-mechanical-check` (plan) and
`security-review-changeset` (changeset) — which is achievable as one change because both
call the same `CWF::ArtefactHelpers::begin_review_run`.

- **FR1 — A second run must lose no report, in either direction.** After a review run has
  written one or more reports for a phase, beginning a new run for that same task and
  phase must leave every one of those reports readable — **and** every reviewer of the new
  run must still be captured. A boundary that preserves the old reports by refusing the
  new ones fails this requirement just as the current sweep does. *Acceptance*: for each
  family, a test writes a report through the capture path, begins a second run for the
  same task and phase, reads the first report's bytes back unchanged, and then captures a
  report for the same reviewer in the new run without refusal. The first half fails on the
  pre-change code.

  The second half is not hypothetical: the report path is per-phase, not per-run
  (`CWF::Common::review_report_path`), and the capture hook's monotonic gate refuses to
  overwrite an existing report except as an `error`→verdict upgrade. Simply gating the
  sweep therefore converts destruction of the old round into refusal of the new one.
- **FR2 — The discovery scan must be run-aware.** `security-review-classify` discovers
  reports by `readdir` and an anchored `-review-output-<phase>.out` match
  (`CWF::SecurityReview`), with no run dating; that scan must not present a previous run's
  report as this run's output, and `review-report-preserve` must not preserve one as this
  run's. *Acceptance*: a test places a report belonging to run A, begins run B, and shows
  the classify/preserve path for run B does not report it as run B's output.

  Scoped deliberately to the discovery scan: per-reviewer run attribution already exists
  in the launch ledger Task 273 added (`run_ledger_path` / `read_ledger_entry`, the
  `foreign-run` refusal). This requirement must not produce a second attribution
  mechanism alongside it.
- **FR3 — Absence stays detectable, and a resolution failure is not absence.** A reviewer
  of the current run that produced no report must still yield a `missing:` line from
  `security-review-classify`, unmasked by an older report. A failure to *resolve* which
  location holds the current run's reports must be reported as a distinct, non-zero,
  `[CWF] ERROR:`-shaped condition — never as a set of `missing:` lines, which would render
  a clean round as total absence. *Acceptance*: (a) a test with one report present and one
  absent for the current run yields exactly one `missing:` line, with a prior run's report
  for that reviewer present on disk; (b) a test with an unresolvable run location exits
  non-zero with a diagnostic naming the cause, and emits no `missing:` line.
- **FR4 — Producer and consumers agree on one location, and reuse the existing run
  vocabulary.** The capture hook (`subagentstop-changeset-review-capture`),
  `security-review-classify` and `review-report-preserve` must resolve the current run's
  report location by the same rule, spelled in one place
  (`CWF::Common::review_report_path` today). The run-identity component must reuse the
  existing exported grammar — `CWF::Common::run_key` and `$RUN_KEY_RE` / `$RUN_KEY_ATOM`,
  mirroring the run-keyed layout `preserved_report_path` already produces — rather than
  minting a second run-identity scheme or a fourth anchored pattern. Where `rev` is absent
  at the boundary (it is optional, and becomes a `no-rev` refusal at preserve time), the
  requirement is that the scratch-side key is still well-defined and stated.
  *Acceptance*: no second site constructs the path from parts and no new run-identity
  regex is introduced; a test drives a report from capture through classify to preserve
  with no caller passing a hand-built path.
- **FR5 — The location rule must state its TTL posture per party.** The run marker has a
  TTL (`RUN_MARKER_TTL`) and `review-report-preserve` deliberately exempts itself from it,
  because a slow round legitimately outlives the marker. Making the consumers
  marker-readers therefore requires each party's TTL posture to be stated, not inherited
  by accident. *Acceptance*: a report written before the marker expires is still located
  by classify and by preserve after expiry.
- **FR6 — The boundary must not become a silent no-op, on either side.** The existing
  exit-1 posture on a boundary failure must survive the change: `t/artefacthelpers.t`
  TC-35 (marker write forced to fail → no run id, reason matching `cannot write run
  marker`) must still pass, and both callers must still exit 1 with a `[CWF] ERROR:`
  diagnostic. Separately, the capture hook stays fail-open — it must not die and trap the
  subagent — but fail-open is not fail-silent: on any failure to resolve the run location
  or write the report it must emit a `[CWF] WARNING:` naming the cause while still exiting
  0. *Acceptance*: TC-35 unchanged and passing; one new assertion pinning a caller's exit-1
  (today that is only a comment); a test that a hook-side failure exits 0 and produces the
  named warning.
- **FR7 — Retention must be stated, and no new deleter is introduced.** Nothing in the
  codebase reaps the scratch leaf today; the only TTL reaper is `_compact_ledger`, over
  ledger *entries*. This task must not add a directory-tree deleter to the very function
  whose deletions caused three data-loss incidents. The requirement is therefore that the
  design **states** the retention posture explicitly — including that run directories
  accumulate until the OS clears the scratch tree, if that is the answer — and that any
  reaping, if the owner later wants it, is a separately invoked helper, never the
  SubagentStop hook and never a recursive remove. *Acceptance*: the design records the
  retention posture in prose; no `rmtree`-style walk and no new directory-removal code
  appears in the changeset.

- **FR8 — Preservation must not depend on an advisory prose step.** A round's reports must
  reach the committed `<family>-reviews/<phase>/<run-key>/` tree as part of completing the
  run, not as a step an author or a compacted session can skip. `.cwf/docs/skills/plan-review.md`
  § "Stated limits" already records the gap in its own words — the copy is deterministic,
  but *invoking* it "stays advisory", and "a round that recorded nothing at all is still a
  round nobody ran". That gap is the window every observed loss fell into: in Task 276
  `review-report-preserve` did run, but only after the helper re-run had already destroyed
  the reports. *Acceptance*: a round that completes its MAP has its reports preserved
  without a separate author action; a test drives a completed round and finds the preserved
  files without invoking the preserve helper by hand.

  **Added by owner decision on 2026-09-19, after this file's requirements review round.**
  It therefore did not pass through that round's five lenses; the design review is its first
  review. Recorded here rather than folded in silently, so the record shows which round saw
  which requirement.

### User Stories
- **As a task author** I want to re-run `plan-mechanical-check` after fixing a path it
  flagged **so that** I can confirm the fix without destroying the reports of the review
  round I have just completed.
- **As a task author** I want to re-run `security-review-changeset` after adding a review
  exclusion **so that** I can confirm the exclusion took effect without losing a report I
  have not yet read.
- **As a reviewer of the archaeological record** I want every report that was written to
  still exist **so that** the evidence a review happened survives in the task's
  `plan-reviews/` and `changeset-reviews/` trees.

## Non-Functional Requirements
### Performance (NFR1)
- The run boundary stays a bounded, local filesystem operation: one directory read plus a
  small number of creates per invocation, and no recursive walk of the scratch parent at
  all (FR7 forbids the deleter that would need one). No measurable addition to helper
  start-up.

### Usability (NFR2)
- Re-running either helper mid-phase requires no new flag to be *safe*. If a flag is
  introduced, the flagless invocation must be the non-destructive one — the observed
  failures all came from the obvious invocation doing the destructive thing.
- Any refusal must say what it refused and what to do instead, in the existing
  `[CWF] ERROR:` / `[CWF] WARNING:` shape.

### Maintainability (NFR3)
- The boundary stays factored in one place (`CWF::ArtefactHelpers::begin_review_run`). No
  copy of it returns to either helper.
- The boundary remains testable under a localised `$CWF::Common::SCRATCH_BASE`. No test
  may invoke a live helper against the real task scratch (Task 272 destroyed five real
  reports that way).
- Any new directory level under the scratch leaf is created through the existing
  `CWF::Common::_scratch_levels` create-then-lstat-recheck ordering, not a fresh
  `mkdir`-and-check.

### Security (NFR4)
- Existing symlink discipline is preserved: never unlink through a symlink, never write
  through one — writes keep the same-dir temp + rename path that replaces a planted
  symlink rather than following it.
- **Every path component the run namespace introduces is lstat-rejected as a symlink by
  the producer and by *both* consumers.** `O_NOFOLLOW` on a final component says nothing
  about a symlinked parent, and today no such parent exists below the scratch leaf; adding
  one is not confined to scratch, because `review-report-preserve` copies what it reads
  into `plan-reviews/` / `changeset-reviews/`, where it is staged and committed.
  *Acceptance*: a symlink planted at the run-directory position yields a refusal, not a
  preserved report — asserted for the producer, for `security-review-classify --dir`, and
  for `review-report-preserve`.
- The new directory is created `0700`; retained reports stay `0600`; an existing directory
  found at that path is refused, not chmod-clamped (matching the existing posture of not
  clamping a directory the helper did not create).
- The boundary can only touch the task scratch. It must remain unable to reach
  `plan-reviews/`, `changeset-reviews/`, or any committed artefact under any invocation
  order or argument.
- The run-identity path component is validated against the **existing** anchored
  recogniser (`CWF::Common::$RUN_KEY_RE` / `$RUN_KEY_ATOM`) before use, so no caller can
  traverse outside the scratch leaf. A second anchored pattern is out of bounds (FR4).
- *Observation, not a verified requirement*: the capture path should not become readable
  to a sibling reviewer in a way it is not today. Recorded alongside the cross-reviewer
  carve-out in Constraints; nothing here asserts it.

### Reliability (NFR5)
- Fail-open discipline of the SubagentStop hook is unchanged: the hook must not die and
  trap the subagent it was letting through.
- Partial state must not be observable: a marker appears whole or not at all, and a
  report is either fully present or absent.
- Loss is the failure this task exists to remove — where the design must choose, retaining
  a report that may be stale beats deleting one that may be needed, provided FR2 holds.

## Constraints
- Perl core modules only; `use utf8;` in every `.cwf` Perl file; `#!/usr/bin/env perl`
  with `PERL5OPT=-CDSLA`.
- Files recorded in `.cwf/security/script-hashes.json` need hashes updated; recorded
  permissions are a ceiling and must be restored to the recorded value after editing.
- The sweep's two existing bounds must survive: scratch-only reach, and no loss under one
  invocation per phase.
- This task's own review phases invoke the helpers being changed — behaviour must land
  before it is relied upon.
- **The relocation is a documented path, so the design-alignment rename/relocate audit
  applies.** The `<reviewer>-review-output-<phase>.out` location is spelled in prose in at
  least `.claude/skills/cwf-implementation-exec/SKILL.md`,
  `.claude/skills/cwf-testing-exec/SKILL.md`, `.cwf/docs/workflow/stop-hooks-framework.md`,
  `.cwf/docs/skills/plan-review.md`, `.cwf/docs/skills/security-review.md` and
  `.cwf/docs/skills/best-practice-review.md`, plus header comments in both helpers. Two of
  those are agent-steering skill files. They are updated in this task, not left to drift.
- If the scratch layout deepens by a level, `.cwf/docs/conventions/tmp-paths.md` is updated
  in the same task (it is hash-recorded, so the hash-update constraint above covers the
  mechanics).
- Out of scope, recorded: a reviewer reading a *sibling's* report from the same run (the
  hook writes on each SubagentStop while siblings still run). Namespacing does not address
  it and neither does the sweep; it is its own entry if pursued.
- Out of scope, with reasoning: the helpers' **own** output files —
  `plan-mechanical-check-<plan-type>.out` and the `extra_sweep` entries — are also
  overwritten by a re-run. They are excluded because they are deterministically
  re-derived by the very invocation that overwrites them, so the re-run reproduces them;
  a reviewer report cannot be reproduced without re-running the reviewer. Raised by the
  robustness reviewer as an owner decision and recorded here rather than left to design.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No — one boundary, one producer, two consumers.
- [ ] **Risk**: high-risk components needing isolation? No.
- [ ] **Independence**: separable parts? No — producer and consumers must change together.

**Verdict**: 0 of 5 signals triggered — no decomposition.

## Acceptance Criteria
- [ ] AC1: FR1 regression test exists for both families, fails on the pre-change code, and
      covers both directions (old report survives; new run's report is still captured).
      The pre-change failure is evidenced in `f-implementation-exec.md`, since it cannot be
      re-verified once the change lands.
- [ ] AC2: FR2 and FR3 hold — no prior-run report is attributed to the current run, a
      genuinely absent report still produces `missing:`, and an unresolvable run location
      exits non-zero rather than producing `missing:` lines.
- [ ] AC3: A report travels capture → classify → preserve end to end with no caller
      building a path by hand, reusing `run_key` / `$RUN_KEY_RE` with no new run-identity
      pattern (FR4), and each party's TTL posture is stated and tested (FR5).
- [ ] AC4: FR6 holds — TC-35 still passes, a caller's exit-1 is pinned by an assertion,
      and a hook-side failure exits 0 with a `[CWF] WARNING:`.
- [ ] AC5: FR7 holds — the retention posture is recorded in the design, and the changeset
      contains no `rmtree`-style walk and no new directory-removal code.
- [ ] AC6: NFR4's symlink acceptance holds for producer and both consumers.
- [ ] AC7: FR8 holds — a completed round's reports are preserved without a separate author
      action, demonstrated by a test that does not invoke the preserve helper by hand.
- [ ] AC8: `prove -r t/` green and `cwf-manage validate` clean.
- [ ] AC9: Both backlog entries retired against task 277, the CHANGELOG updated, and every
      documented spelling of the report location named in Constraints updated.

## Plan Review — requirements

Plan revision reviewed: `89f68d6bd528b9184eea0dd52d75ceeab5bac413`
Run key: `89f68d6bd528-1789820599`

### Security Review

**State**: findings

Summary: adding a per-run directory under the scratch leaf creates a symlinkable parent that the preserve step would copy through into the committed reviews tree, and the new reaper deletes directories with no stated symlink or pattern bound

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/requirements/89f68d6bd528-1789820599/security.md`

### Best-Practice Review

**State**: error

error: capture degraded (report returned via subagent hand-back; the captured `.out` held only a placeholder, so the preserved file carries the adjudication, not the reviewer's text)

Summary: fail-open capture hook may still swallow a boundary failure with no diagnostic, and the unassigned retention reaper could land in that same hook as unreviewed deletion

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/requirements/89f68d6bd528-1789820599/best-practice.md`

### Improvements Review

**State**: error

error: capture degraded (report returned via subagent hand-back; the captured `.out` held only a placeholder, so the preserved file carries the adjudication, not the reviewer's text)

Summary: three of the eight functional requirements restate scope, existing test cover or task housekeeping and can be cut; the mandated reaping rule adds a new deleter to the code path the task exists to de-fang; and an existing run-key helper plus its anchored validator should be reused rather than a new run-identity component minted

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/requirements/89f68d6bd528-1789820599/improvements.md`

### Robustness Review

**State**: findings

Summary: per-run report locations give the classifier a run identity it lacks today, and a marker-expiry or ledger-compaction failure to resolve that location is indistinguishable from a reviewer that never ran; the retention bound and the new directory deleter are also under-specified

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/requirements/89f68d6bd528-1789820599/robustness.md`

### Misalignment Review

**State**: findings

Summary: requirements treat run identity, per-run namespacing and TTL reaping as new when the library already exports run ids, run keys, a namespaced preserved-report layout and a TTL reaper; and the "path spelled in one place" claim omits six documentation sites that also spell it

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/requirements/89f68d6bd528-1789820599/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR7 met and evidenced in `g-testing-exec.md`. **FR8 is partially met**: the ordering
defect it targets is fixed (preservation now runs before the classify, at the start of
REDUCE, in both exec SKILLs and both skill docs), but preservation remains a step a
session can skip. Only a `Stop` hook removes that, and it is deferred to its own backlog
entry. AC7 is met in its restated form — one invocation site per skill, checked by grep.
This is recorded as partial rather than met.

## Lessons Learned
FR1's second half ("every reviewer of the new run must still be captured") was the
requirement that did the most work. Without it, gating the sweep would have satisfied a
naive reading of the task while converting destruction of the old round into refusal of
the new one — the same loss by another route. Writing the requirement to bind *both*
directions is what closed that off before any code was written.

FR8 was added mid-phase after the plan review, and the honest outcome is partial. Adding
a requirement late and then meeting half of it is better than not adding it, but the
partial state must be carried forward visibly rather than rounded up.
