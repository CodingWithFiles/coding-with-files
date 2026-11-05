# Reviewer writes its own report - Requirements
**Task**: 243 (feature)

## Task Reference
- **Task ID**: internal-243
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/243-reviewer-writes-its-own-report
- **Template Version**: 2.2

## Goal
Specify what "the reviewer writes its own report" must do and how well, so that a
reviewer's full report never transits parent context, while the report itself remains
on disk, attributable, and — when it is missing or disagrees with the returned verdict
— impossible to mistake for a clean result.

## What already exists (scope-setting — read before the FRs)

The plan review established that most of the target state is already shipped for the
**changeset** family, and the requirements below are scoped to the gap rather than to a
greenfield build. Confirmed in-tree:

- **The two-line return shape is already specified and already consumed.**
  `.claude/skills/cwf-implementation-exec/SKILL.md:114-119` defines exactly
  `disposition: <no findings|findings|error>` + `report: <abs-path>`, with the
  exact-shape rule at line 129 and "never `no findings`" at 131/143/147.
- **Durable capture already exists.** `.cwf/scripts/hooks/subagentstop-changeset-review-capture`
  writes each changeset reviewer's full report to
  `<scratch>/<reviewer>-review-output-<phase>.out` on every stop, including re-emits.
- **The three-way reconciliation already exists.** `security-review-classify --dir
  --phase --expect` yields per-reviewer token / `missing:` → `capture-absent` /
  catch-all `error`, and the run-boundary sweep in `security-review-changeset:318`
  already handles staleness.

**The irreducible gap** is therefore narrow and specific: the SubagentStop hook captures
`last_assistant_message`. Once a reviewer's final message *is* the two lines, that hook
captures two lines, not a report — so the report must reach disk by some other means,
written by the reviewer itself. Everything else is extension of existing machinery to a
new writer and to the plan family, not new machinery.

## Functional Requirements

### Core Features
- **FR1 — Reviewer-owned report emission.** A reviewer must be able to write its full
  report to the existing report path itself, through a single sanctioned command, with
  no `Write` tool and no general filesystem reach. This exists to replace the capture
  that the two-line return breaks; it must not become a second capture mechanism beside
  the working one.
  - AC1.1: a reviewer can emit a report of arbitrary content (UTF-8, fenced blocks, diff
    text) and the stored bytes match what it emitted.
  - AC1.2: **no report byte ever appears inside a shell command string.** The body
    travels by a non-argv channel; the transport is named in the design. Report text is
    reviewer-authored and derived from an untrusted diff, so argv interpolation would be
    the `security-review.md` §(a) anti-pattern by construction.
  - AC1.3: the existing consumers — `review_report_path`, the run-boundary sweep, and
    `security-review-classify` — remain the consumers of what it writes. No new report
    location, no second discovery grammar.
  - AC1.4: emission failure (ENOSPC, symlink-guard refusal, unwritable scratch) has a
    defined fallback: the reviewer returns `error` with a bounded inline summary, and the
    reconciler reports emission-failed as an outcome distinct from FR3's three. A
    transient disk condition must not destroy the review work outright.
  - AC1.5: report size has a stated ceiling and a stated behaviour on exceeding it
    (truncate with an in-band marker, disposition preserved). "Arbitrary length" under
    `/tmp` is not a requirement anyone can honour.

- **FR2 — Adopt the existing return shape.** Reviewers adopt the return shape already
  specified at `SKILL.md:114-119`; this task does not define a new one.
  - AC2.1: the returned text is bounded by the hard limit in NFR1 regardless of report
    size.
  - AC2.2: the disposition is parsed by the existing `security-review-classify` token
    set and the existing exact-shape rule; no new tokens, no new parser.
  - AC2.3: **the returned disposition is cross-checked against the stored report.** The
    reconciler classifies the stored report and treats disagreement with the returned
    disposition as `error`. A reviewer that has ingested an untrusted diff must not be
    the sole authority on its own verdict — the verdict is derived from the artefact,
    not asserted by the agent.
  - AC2.4: a report that *quotes* one or more `cwf-review` blocks (this repo's reviewers
    routinely quote agent definitions and `plan-review.md`) classifies identically to the
    same report without them. Today's discovery-mode classifier returns `error` unless
    there is exactly one valid block, so this is a live hazard, not a hypothetical.

- **FR3 — Fail-closed on a missing, unreadable, or unverifiable report.** Extend the
  existing reconciliation; do not re-specify it.
  - AC3.1: the changeset family's existing `capture-absent` / catch-all-`error` rules
    continue to hold with the reviewer as writer.
  - AC3.2: staleness continues to be handled by the existing run-boundary sweep. The
    freshness token must be one the reviewer cannot choose — it comes from the run
    marker or a caller-generated run id passed *down*, never from the reviewer's
    argument.
  - AC3.3: the **plan family has no reconciler at all today** — no run marker, no sweep,
    no classifier, and `plan-review.md:167` explicitly proceeds to checkpoint commit when
    every subagent fails. A plan-family reconciler is a named deliverable of this task,
    and that fail-open Failure Handling section is rewritten in the same change.

- **FR4 — One contract across the reviewer roster.** Every reviewer follows the contract
  appropriate to its family, with none left on the old shape.
  - AC4.1: all ten definitions under `.claude/agents/cwf-*reviewer*.md` are converted,
    and a mechanical check asserts they agree on the contract wording.
  - AC4.2: **the plan family's inclusion is justified on its own terms in design.** The
    40–60k figure is a *changeset*-family measurement (Task 239 E3); plan-review reports
    are smaller, and `plan-review.md:157-160` has the REDUCE read every non-clean report
    in the same turn, so the context saving there is confined to clean reviewers.
    Uniformity, a single contract wording, and durable plan reports for audit are real
    but *different* benefits, and must be argued as such rather than borrowing the
    changeset family's justification. Deferring the plan family to a follow-up is an
    acceptable design outcome — **but it narrows a user-named deliverable, so it is an
    owner decision, not a design one** (see Open question O1).
  - AC4.3: the roster of reviewers extends the existing single owner in
    `CWF::Common` (`changeset_reviewers` / `is_changeset_reviewer` /
    `reviewer_from_agent_type`, currently anchored on `-reviewer-changeset`). No second
    list.

- **FR5 — Attribution, not concurrency.** Given a report, its reviewer, task, and phase
  are recoverable from its path — already true by construction.
  - **Concurrency is a stated non-goal.** Two overlapping MAPs for the same task and
    phase is a scenario `security-review-changeset:306-307` already declares out of
    support ("CWF runs one exec phase per checkout at a time"). Making filenames
    run-distinct would break both discovery grammars —
    `security-review-classify:232` (`\A(.+)-review-output-<phase>\.out\z`, which would
    absorb a run id into the reviewer capture) and the sweep at
    `security-review-changeset:318` (`\A[a-z-]+-...`, which would stop matching and let
    stale reports accumulate, defeating AC3.2). The backlog entry "Make the exec-review
    capture path unique per concurrent run" is therefore left standing with that reason
    under FR6; if the owner wants concurrency it is its own task that changes the naming
    scheme and every consumer together.
  - AC5.1: writer, sweep/deleter, and reader are asserted by test to share one filename
    grammar — the failure mode the classifier's own comment (lines 226-231) names.

- **FR6 — Documentation and backlog reconciliation.** Every shipped document that
  contradicts the delivered grants is amended in the same change, and the four related
  backlog entries are dispositioned.
  - AC6.1: three skill docs currently record a "no Bash — do not restore it" decision
    that this task reverses: `.cwf/docs/skills/alignment-review.md:285-290`,
    `.cwf/docs/skills/best-practice-review.md:61-66`, and the opposite posture recorded
    at `.cwf/docs/skills/security-review.md:12-14`. All three are amended.
    `.cwf/docs/conventions/subagent-tool-selection.md` is the governing convention for
    the new grant and is cited.
  - AC6.2: the four backlog entries are retired, amended, or explicitly left standing
    with a reason (including the gated `--dir` D2 question and the
    tool-grant-direction contradiction), and `backlog-manager validate` passes.
  - AC6.3: the `docs/conventions/design-alignment.md` audit checklist is run — this
    change adds a helper name and edits ten definitions, which is squarely "a name other
    artefacts refer to".

### User Stories
- **As a maintainer running an exec phase** I want the reviewers' reports kept out of my
  session context **so that** a review MAP does not cost 40–60k characters resident for
  the rest of the session, re-sent every turn.
- **As a maintainer reading a review result** I want the full report still on disk **so
  that** losing it from context is not losing it altogether.
- **As a maintainer whose reviewer failed to report** I want the phase to stop **so that**
  an absent review is never mistaken for a clean one.

## Non-Functional Requirements

### Performance (NFR1)
- The return to the parent is capped at a **hard 512 characters**, with a stated
  disposition on overrun (the reconciler records `error`; it does not silently truncate
  into a forged shape). "Roughly 200" is not testable; the cap is.
- **Bounded read-back.** Writing to disk only converts the cost from unconditional to
  conditional: a `findings` verdict — exactly when the parent *will* read — restores the
  full 40–60k. The report must therefore be structured so a bounded prefix (verdict plus
  finding headings) answers the common case, and the parent reads full detail only for
  the finding it acts on. Without this, the measured win is real at the reviewer
  boundary and unmeasured at the session level.
- No perceptible added latency: one write per reviewer, no polling, no retry loop in the
  common case.

### Usability (NFR2)
- A reviewer author reads one contract statement. The realisation already exists —
  `.cwf/docs/skills/cwf-agent-shared-rules.md` is the "one statement, N definitions point
  here" pattern; extend it rather than inventing a second mechanism. Cross-references
  follow `docs/conventions/cross-doc-references.md`.
- A failure to emit names the reviewer, the phase, and the next action.
- **Terminology**: use the shipped words. The contract line is `report:`, not a
  "locator"; task+phase carried to a later process is the **run marker**
  (`.cwf/docs/glossary.md:196-206`). A third name for an existing thing is how ten
  definitions drift.

### Maintainability (NFR3)
- Reuse the named facilities rather than re-deriving them:
  `CWF::ArtefactHelpers::atomic_write_text` (same-dir temp + rename),
  `CWF::Common::review_report_path`, and `scratch_dir` / `scratch_parent` under
  `.cwf/docs/conventions/tmp-paths.md`.
- The helper is unit-testable without launching a subagent; so is the fail-closed
  reconciliation.
- **Blast radius includes two changeset-scoped validators**: `review_report_path` gates
  on `is_changeset_reviewer`, and the run-marker validator accepts only
  `implementation-exec|testing-exec`. Extending to the plan family widens both.

### Security (NFR4)
- **Least privilege, absolutely stated.** After this task no reviewer can mutate anything
  under the repo under review, and each reviewer's Bash allowlist admits exactly the
  emission invocation — proven by a positive test and a denial test for an arbitrary
  other command. The ceiling is the read-only reviewer role, not "no wider than the
  widest reviewer today"; ratcheting to the current worst case is the "overly permissive
  allow list" anti-pattern by comparison rather than by construction.
- **The enforcement precondition must be stated, and its absence detectable.**
  `pretooluse-bash-tool-check` is fail-open by construction (it must never brick Bash;
  the guaranteed bound is a 5s SIGKILL, and a killed hook does not block the call), and
  `AgentScope` additionally abstains without a well-formed `agent_type`. So the honest
  claim is: *when the hook runs and agent identity resolves*, five reviewers are
  narrower; otherwise five reviewers that have no Bash today have unrestricted Bash. A
  granted reviewer's Bash call arriving with no resolvable agent identity must emit a
  diagnostic. Fail-open enforcement that leaves no trace is the version of this that
  rots.
- **Path components are validated, not merely "constructed".** Task and phase come from
  the run marker / harness state, never from a reviewer argument; any component the
  reviewer does supply is checked against an anchored allowlist charset and **rejected,
  not sanitised**, on mismatch. The in-tree precedent is `read_run_marker`, which
  validates every field with anchored patterns and treats a CWF-written marker under
  `/tmp` as untrusted anyway.
- **File mode and read path**: reports are written `0600`; the new read path uses
  `O_NOFOLLOW` on the read as well as the write — a `-l` test then `open` is
  check-then-use, as the existing hook states explicitly.
- **The parent reads a path it constructs.** The returned `report:` line is used to
  cross-check the constructed path; a mismatch is an error state, not a redirect.
  Nothing a reviewer emits may steer where the report is written or what the parent
  subsequently reads.
- **Why a helper and not a path-scoped `Write` grant.** A PreToolUse deny rule over
  `Write` (the mechanism `pretooluse-planning-write-guard` already demonstrates, now
  composable under Task 241) would avoid a new Perl helper, a new `script-hashes.json`
  entry, and a new grant through the currently-`EBUSY` `cwf-claude-settings-merge`. It
  still loses: `Write` takes the path as a model-supplied argument, so a guard can only
  *validate* a path the reviewer chose, whereas a helper *constructs* it. A reviewer that
  has just ingested an untrusted diff should not name its own write target. Recorded here
  so the design need not re-litigate it.
- **The injection surface moves rather than disappears.** The report quotes the diff and
  is a file the parent later reads. The gain is deliberate, selective reading — not
  removal of the surface, and it must not be claimed as such.

### Reliability (NFR5)
- **The backstop question is not the one the plan first posed.** Once the final message
  is two lines, retaining the SubagentStop capture backs up *the two lines*, not the
  report — it cannot reconstruct what the helper failed to write. The real questions are:
  does the stop hook keep its *capture* job at all, and — separately — how is its **block**
  job preserved? That block path is Task 162's security-reviewer re-emit
  (`subagentstop-changeset-review-capture:179-193`) and must not be removed by accident.
- Hooks are deterministic; agent instructions are advisory. A reviewer voluntarily
  calling a helper is the advisory class, so any *automatic* guarantee that is dropped
  must be replaced by a fail-closed check, not by trust.
- A partially-written report must never be readable as a complete one (atomic
  replacement, as the existing writers do).
- The emission helper's own failure is loud to the reviewer and recorded — deliberately
  the opposite disposition from the hooks' fail-open invariant. A hook must never trap a
  subagent; an emission that silently no-ops is the exact failure this task exists to
  prevent.

## Constraints
- Perl, core modules only, `use utf8;`; recorded in `script-hashes.json` with recorded
  permissions as an upper bound.
- The grant belongs in `.claude/settings.json` written via `cwf-claude-settings-merge`,
  which currently fails under the Bash-tool sandbox (`EBUSY` on rename onto a bind mount
  — open High-priority backlog bugfix). Work with that friction; do not fix it here and
  do not reach for disabling the sandbox as the remedy.
- **Why not the harness's own output spill.** Claude Code already spills Bash output past
  `BASH_MAX_OUTPUT_LENGTH` (30,000 characters) to a file, leaving a preview and a path —
  nearly this mechanism. It does not apply here: that covers *Bash tool output*, not a
  subagent's return text. Stated so a later maintainer does not remove this contract as
  redundant. It also supports the tight cap in NFR1: anything under 30k gets no help from
  the harness anyway.
- Agent definitions and settings hook registrations are session-cached: behavioural
  verification requires a fresh session, and cached old behaviour must not be read as a
  defect.
- `agent_id`/`agent_type` are undocumented harness surface. Task 241 discharged the
  dependency by probe, but the allowlist fails **open** if a future build drops them.
  This task inherits that limitation and must not obscure it.
- Blast radius: ten agent definitions, `.claude/settings.json`, the two exec SKILLs,
  `plan-review.md`'s Failure Handling section, three skill docs recording the old no-Bash
  decision, and two changeset-scoped validators in `CWF::Common`. No reviewer may be left
  straddling two contracts at any commit that could be run.

## Open Question for the Owner
- **O1 — Does the plan family ship in this task?** The backlog entry names "ten
  definitions under `.claude/agents/cwf-*reviewer*.md`", so all ten is the request as
  written. The plan review argues the plan family gains little context saving (its REDUCE
  reads every non-clean report in the same turn) while requiring a marker, a sweep, a
  classifier, and a rewrite of `plan-review.md`'s fail-open Failure Handling that the
  changeset family does not need. Deferring it would be a **narrowing of a user-named
  deliverable**, so it is surfaced rather than decided. Default if unanswered: ship all
  ten, per the request.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

Unchanged from the plan phase: one signal, and the three concerns are not independently
shippable. No decomposition. (If O1 resolves to "changeset family only", the plan family
becomes a clean follow-up task rather than a subtask.)

## Acceptance Criteria
Each carries its verification means; none may be discharged by inspection.
- [ ] AC1: A reviewer's return is ≤512 characters while its full report is readable at
      the constructed path — measured before and after against the E3 baseline.
- [ ] AC2: An absent, unreadable, or stale report blocks the phase — asserted by a test
      that removes/ages a report and observes the phase not closing.
- [ ] AC3: A returned disposition that disagrees with the stored report classifies as
      `error` — asserted by a test with a mismatched pair; and a report quoting
      `cwf-review` blocks classifies identically to one without them.
- [ ] AC4: Each granted reviewer's Bash allowlist admits the emission invocation and
      denies an arbitrary other command — a positive test and a denial test. A regression
      check fails loudly when `agent_type` is absent, so the fail-open case is detected
      rather than silently passing.
- [ ] AC5: Writer, sweep, and reader share one filename grammar — asserted by test, not
      inspection.
- [ ] AC6: All converted reviewer definitions follow the contract, asserted mechanically;
      the three no-Bash skill docs are amended.
- [ ] AC7: The stop hook's capture job is explicitly retained or removed with a stated
      cost, **and** its Task 162 block job is demonstrably preserved either way.
- [ ] AC8: The four named backlog entries are dispositioned and `backlog-manager validate`
      passes.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 243
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All requirements were met, but two were met by a mechanism other than the one they were
written against. The requirements that constrained the *reviewer's* write path
(confinement, no broader filesystem reach) were satisfied vacuously: the reviewer writes
nothing. The fail-closed absence requirement was met as written, via the mandatory
`--expect` reconcile.

The one requirement whose satisfaction is **not** demonstrated is the context-saving
outcome: the mechanism is in place, the measurement came back net ≈ zero and confounded.

## Lessons Learned
*To be captured during implementation*
