# Make reviewer reports recoverable - Requirements
**Task**: 281 (bugfix)

## Task Reference
- **Task ID**: internal-281
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/281-make-reviewer-reports-recoverable
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for Make reviewer reports recoverable.

Task goal (restated from `a-task-plan.md` § Goal): a reviewer's report, once handed back,
cannot be lost or substituted before it is committed as review evidence — in either
review family. Scope is the owner's "Residual hardening" decision recorded there.
**Excluded, restated because an exclusion cited is read as permission:** no automatic
retry or re-emit of a lost or verdict-less report, in either family — recovery from a
lost report is a human re-run (Task 279 owner decision).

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

Terms are the glossary's (`.cwf/docs/glossary.md`): a **preserved report** is the per-lens
file under `implementation-guide/<task-dir>/{plan,changeset}-reviews/…` that a `Report:`
pointer names; the **report path** is the scratch location `CWF::Common::review_report_path`
produces and the capture hooks write; the **launch ledger** and **run marker** are the
existing per-run attribution records. Both families (plan, changeset) are in scope for
every FR unless stated. **Which states are preserved is unchanged**: `findings` and
`error` are, `no findings` is not (`plan-review.md` § "Preserving the reports"). Nothing
here widens that.

### Core Features
- **FR1 — Plan-family hand-back capture is proven, not assumed.** A plan-family reviewer
  that hands back a full report and then ends its turn with a summary or acknowledgement
  has the full report at its report path.
  - AC1a (binding): an automated case drives the hand-back capture with a plan-family agent
    type and a full report, then the stop capture with a verdict-less final message; the
    report path holds the report and classifies to its verdict. There is no plan-family
    hand-back case today (`t/pretooluse-changeset-review-capture.t` uses only a changeset
    agent type).
  - AC1b (observational): this task's own plan rounds are recorded with any `error` lens
    and its cause. A round in which no reviewer summarises exercises nothing, so AC1b
    cannot pass FR1 on its own; it can only fail it.

- **FR2 — A verdict-less capture is never presented as a report.** A capture the verdict
  authority classifies `error` (acknowledgement, placeholder, truncated body) is never
  preserved in a form that reads as a report.
  - AC2a: preserving a round in which a lens classifies `error` yields nothing that a
    reader following a `Report:` pointer, a classify or preserve path, or a later
    reviewer's `prior_lens_review` input would take for a report; the lens's recorded State
    is `error` with a named cause.
  - AC2b: the capture bytes of such a lens stay inspectable after scratch is reaped, and
    their location is named in the helper output.
  - AC2c: a `findings` lens is preserved exactly as today (byte-for-byte body, same header
    fields); no regression.
  - AC2d: the verdict decision is the existing verdict authority's; no second parser of
    report shape is introduced.

- **FR3 — Preservation does not depend on a skippable later step or on scratch surviving
  the round.** Once a report the round would preserve is captured, it becomes a preserved
  report attributed to its run without the session running a further step for that lens.
  Placing the file is required; staging it is a design decision (Task 277 DD0 bars only the
  `SubagentStop` hook from mutating the index).
  - AC3a: after a hand-back capture of a `findings` report, and before any REDUCE step
    runs, the preserved report exists for the current run.
  - AC3b: deleting the task's scratch directory after capture and before the REDUCE does not
    lose that report; the REDUCE still records its State as its verdict (not `error`).
  - AC3c: the REDUCE's existing preserve invocation is idempotent over a lens already
    preserved at capture time: no `destination-exists` refusal, no second write.
  - AC3d: capture-time preservation never blocks or fails the reviewer's hand-back; a
    failure is logged with a named cause and leaves the REDUCE-time path to preserve it.
    If that path cannot either (scratch gone too), the lens ends `error` with a named
    cause — never silently missing.
  - AC3e: a later verdict-less capture from the same reviewer (the hand-back-then-
    acknowledgement sequence) leaves the preserved report byte-identical and creates no
    second artefact.
  - AC3f: a human re-run of one lens in the same phase — the only permitted recovery —
    yields a preserved, attributable report with no manual delete, whether or not the
    original was preserved at capture time.
  - AC3g: capture-time and REDUCE-time preservation derive the destination from the same
    source; a disagreement (changed task stack, stale marker, parallel round) is refused
    with a named cause, never written to the wrong run.
  - AC3h: up to five reviewers preserving concurrently into one run directory all succeed.
  - AC3i: whether this makes the Medium entries *Stop-hook backstop for reviewer-report
    preservation* and *Enforce the plan-review record with a Stop hook* redundant is
    decided in design and recorded; neither is silently left stale.

- **FR4 — Evidence comes only from bytes the capture path received.** A file at a report
  path or preserved-report path that the capture path did not itself write is not
  classified as a verdict, not preserved as a report, and is surfaced as a tampering signal.
  - AC4a: a well-formed report with a valid `no findings` verdict planted at the report
    path **before** the reviewer hands back is refused: the genuine report still lands and
    is preserved, and the plant is reported.
  - AC4b: a file substituted at the report path **after** a genuine capture is refused as
    evidence at classify/preserve time, and reported.
  - AC4c: the monotonic upgrade still holds: an `error` capture followed by a verdict-
    carrying capture from the same reviewer in the same run is accepted; the Task 279
    two-write bound tests stay green.
  - AC4d: the tampering signal names the path and the reason, in the capture log and in the
    helper output the REDUCE reads; the lens's State is `error` — never `no findings`, never
    `findings` taken from the plant.
  - AC4e: whatever provenance FR4 relies on survives scratch deletion as well as AC3b does,
    so a genuine preserved report is not failed closed by a reap.
  - AC4f: a refused plant's bytes, like FR2's, are never placed where AC2a's readers would
    take them for a report.

- **FR5 — Close-out of the backlog entries.** The three named entries and the folded
  /tmp-window entry are retired to this task with `backlog-manager retire`, each with a note
  naming what closed each part (this task, or Task 243/251/277/279). The /tmp-window
  entry's second item — `.cwf/changeset-review-capture.log` has no timestamps or rotation —
  is not in scope; it is split into its own entry before the retire so it is not lost.

- **FR6 — The glossary stays true.** The glossary entries this task changes the meaning of
  (preserved report — its producer and the moment it is written; acknowledgement; launch
  ledger, if FR4 extends it) are updated in the same change.

### User Stories
- **As the** owner auditing a past round **I want** every preserved report to be the
  reviewer's actual report **so that** a `Report:` pointer never leads to an
  acknowledgement or a plant.
- **As the** owner running a phase **I want** a round's reports to survive a compacted
  session or a reaped `/tmp` **so that** a completed review is never lost to a missed step.

## Non-Functional Requirements
### Performance (NFR1)
- A capture hook invocation, including any preservation it now does, completes within the
  hook's existing timeout with no new network or subprocess-per-byte cost; report bodies
  are still never read into the parent's context.

### Usability (NFR2)
- Every new refusal or tampering signal adds a named cause to an **existing** closed
  vocabulary — the preserve helper's cause list, the classifier's tokens, the capture log's
  causes — in their existing line shapes; no new vocabulary.
- The REDUCE procedure an author follows does not gain a step.

### Maintainability (NFR3)
- One writer: capture-time and REDUCE-time preservation share one implementation; no second
  copy of the preserve logic or of the header format.
- Hashed scripts and libraries are refreshed in `.cwf/security/script-hashes.json` in the
  same commit, perms clamped to recorded.

### Security (NFR4)
- Fails closed: any doubt about a report's provenance yields `error`, never a verdict.
- **The boundary, stated rather than overstated.** FR4 detects a single-file plant or
  substitution by a writer that does not know how provenance is established. It does not
  defend against an informed same-uid writer, which can forge whatever the hook can write.
  Writers inside the model: the prompt-injected reviewer being captured, the parent
  session, and any same-uid process. Design records where any provenance record sits
  relative to the Bash-tool sandbox write allowlist, and assesses the existing launch ledger
  and run marker before adding a record.
- **The hook's write into the tree is contained.** A capture-time destination is derived
  only from trusted state (the fixed layout and the euid-derived scratch derivation — never
  `$TMPDIR`, never a free-text payload field); stays inside the task directory; follows no
  symlink, in a parent or at the destination; and is created atomically, so the hook/REDUCE
  race cannot be used to swap the file. Acceptance: a symlinked reviews directory or
  destination planted before hand-back is refused and nothing outside the tree is written.
- Hooks stay fail-open towards the reviewer and emit nothing on PreToolUse stdout.

### Reliability (NFR5)
- No change may turn a round that closes today into one that cannot close, except where the
  round's evidence is verdict-less or unattributable (FR2, FR4).
- Tests never reach the live scratch directory (Task 243 isolation default).

## Constraints
- Core Perl only; POSIX; no new CPAN dependency.
- No automatic retry or re-emit of a lost or verdict-less report (restated exclusion above).
- Any `.claude/settings.json` registration change needs the owner and a fresh-session live
  proof; prefer changes that need none.
- Task 277 DD0 stands: the per-reviewer `SubagentStop` hook is not made index-mutating.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — FR2–FR4 are properties
      of one path (report path → preserved report) with one writer.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? Partly (FR2 alone); FR3 and FR4
      change the same writer.

0–1 signals: no decomposition.

## Acceptance Criteria
- [ ] AC1: FR1–FR4 acceptance cases pass as automated tests in `prove -r t/`. Every FR2–FR4
      case is first shown to **fail against the pre-change code**, and that failure is
      recorded in `g-testing-exec.md`. FR1's cases are exempt by name: they prove current
      behaviour, so they are expected to pass before any change.
- [ ] AC2: This task's f/g changeset rounds, and any plan round run after `f`, classify
      and preserve under the changed path with no evidence-free round and no laundered
      report. (The b/c/d rounds precede the change and are covered by AC1b only.)
- [ ] AC3: `cwf-manage validate` OK; existing capture, classify and preserve suites green.
- [ ] AC4: FR5 retirements recorded in `CHANGELOG.md`.

## Plan Review — requirements

Plan revision reviewed: `f49fa7ddf6839a1c8f88438692c53043de486d5b`
Run key: `f49fa7ddf683-1790149810`

### Security Review

**State**: findings

Summary: capture-time preservation adds an unsandboxed hook write into the repo tree with no symlink/containment/atomic-create requirement; provenance-record detection is overstated against an informed same-uid writer or injected reviewer; refused plant bytes lack a quarantine rule keeping them out of every verdict parse

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/requirements/f49fa7ddf683-1790149810/security.md`

### Best-Practice Review

**State**: findings

Summary: bugfix acceptance criteria require the new tests to pass but never to fail on the pre-fix code first, so a refusal test that passes on HEAD would show neither the bug nor the fix

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/requirements/f49fa7ddf683-1790149810/best-practice.md`

### Improvements Review

**State**: findings

Summary: capture-time preserve as worded also commits clean reports, widening scope; the second provenance record may be redundant once evidence is written from the hook's own bytes; a state field in the header would stop laundering

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/requirements/f49fa7ddf683-1790149810/improvements.md`

### Robustness Review

**State**: findings

Summary: round-level AC cannot apply to pre-implementation plan rounds; scratch-held provenance would fail-close genuine reports after scratch reaping; no-findings preservation, same-phase re-run recovery, and post-preserve verdict-less captures lack criteria

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/requirements/f49fa7ddf683-1790149810/robustness.md`

### Misalignment Review

**State**: findings

Summary: capture-time preservation silently widens to no-findings reports that are deliberately not preserved today; plan coins "committed evidence" instead of the glossary's "preserved report" and needs a glossary update; the provenance requirement ignores the launch ledger; retiring the folded /tmp entry would drop its capture-log timestamp item

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/requirements/f49fa7ddf683-1790149810/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every FR and AC was met and has a named test (TC-1 to TC-21, plus TC-9b). The TC-11 append-failure AC was reversed in `f` round 3, with the owner's approval: the report is written and reads untrusted, rather than the capture being aborted.

## Lessons Learned
An AC that aborts on a failed write can turn a real `findings` verdict into a silent `capture-absent`. For evidence paths, write the output and mark it untrusted rather than dropping it.
