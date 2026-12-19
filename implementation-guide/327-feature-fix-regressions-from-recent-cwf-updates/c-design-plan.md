# Fix regressions from recent CwF updates - Design
**Task**: 327 (feature)

## Task Reference
- **Tracker ID**: internal-327
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/327-fix-regressions-from-recent-cwf-updates
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for Fix regressions from recent CwF updates.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- Agent-close texts (glossary "agent close", "round limit"; `checkpoint-commit.md` § "At
  the round limit"; `plan-review.md` step 7; `wf-phase.md`; the phase skills' "At the
  round limit" text): **change** — reworded to the route in b- FR1, agreeing with the
  glossary's `flag` entry. Docs only; Correct gained, no code.
- `control`'s agent-close line (`TaskState.pm` `owner_question`, ~3137): **changes** — it
  names the whole route ("commit the phase, then apply the fixes as the next phase's
  work"). One string.
- `cwf-exec-size` / `security-review-changeset --measure`: **changes** — D2.
- `cwf-checkpoint-commit`: **changes** — D3 (empty close allowed; a second close refused).
- Cutover remnants (`TaskState.pm`, `cwf-manage`, `security-review.md`, three tests):
  **go** — FR4. No gate reads them (checked at b- by two reviewers), so removing them
  weakens no control.
- `.cwf/scripts/command-helpers/workflow-manager.d/control`: **changes** — D4.
- `.claude/rules/cwf-owner-questions.md` (not named in a-): **changes** — D6.
- `limit_decision` (`TaskState.pm` ~3558, not named in a-): **changes** — D1. A security
  gate made stricter, not weaker, so no owner decision beyond a-'s.
- Checkpoint-commit subject (not named in a-): written by `cwf-checkpoint-commit`, read by
  `CWF::ActiveHours::parse_boundaries` (exact form, plus a loose legacy prefix for the
  retrospective) and `.cwf/scripts/command-helpers/task-workflow.d/delete` (exact form
  only, as a data-loss guard): **changes** — one builder and one exact matcher (D7);
  D5 becomes a fourth caller.

### Architecture Choice
- **Decision**: Fix each regression at the one place its wrong answer is produced,
  reusing what the seal chain (Tasks 324–326) already records. No new module, record
  type or config; two small shared helpers (D5's closed-phase check, D7's subject format)
  where a rule already exists in more than one place.
- **Rationale**: every regression is a reader that still expects a pre-324 record (Review
  Anchor, cutover key) or a writer whose text predates the gate (agent close). Pointing
  the reader at the seal chain's record, or the text at the gate, closes each one.
- **Trade-offs**: Correct first; Simple over Efficient where they differ (D2 reads the
  seal chain again rather than caching). NFR3 estimate: D1 ~4, D2 ~12, D3 ~6, D4 ~8,
  D5 ~12, D7 ~10 → about 50 lines added, under the 80 cap; FR4 deletes more.

### D1 — g- at the round limit: any applied fix is an owner condition (FR1a)
- `limit_decision` step 6: the early return for "a security finding flagged applied in
  g-" drops its security test: any `applied` flag in g- returns the owner cause `flags`
  with "<lens>-<n> is flagged applied in g-; no later phase reviews the fix". `control`,
  the gate, the status walk and the next phase's `note agent-closed` all take this rule,
  so none reports agent-close where the owner must decide.
- One exception, by its own option (`closed_under_old_rule`, not `records_only`, which
  means "no git" and has three callers): `validate`'s re-check of already-closed phases
  (`Validate::Workflow::_agent_close_violation`) passes it and keeps the old rule, so g-
  phases closed under it since Task 305 stay clean. A new g- close is held to the new
  rule by the gate at close time. d- runs `cwf-manage validate` with D1 in place as
  evidence.
- Withdrawing the fix and flagging the finding `declined` returns the phase to agent
  close for a non-security finding. A security finding cannot be declined: the existing
  rule (`_flag_owner_cause`, `TaskState.pm:2848`) refuses it, so no new code.
- Trade-off: one more owner stop at g-, only when a g- fix lands at the limit. Correct
  over Simple; the stop is the only honest answer, since nothing would review the fix.

### D2 — Exec size reads f-'s window from the seal chain (FR2)
- `measure_and_exit` runs before the changeset loads the seal walk, so it builds its own:
  `CWF::Seal::task_context`, then `CWF::Seal::tip` for the exec chain, and reads f-'s
  seals from its passing walk (superseded and failing seals are not on it).
- Start: the `CwF-Start` of the oldest f- seal on the walk. This is f-'s first window,
  so it includes any production code committed on the exec chain before f- began (rare;
  stated, not hidden).
- End: the `CwF-End` of the newest f- seal on the walk. Nothing between it and f-'s
  checkpoint commit is production code (the gate admits only round output and status), so
  the figure is the same as measuring to the close.
- Fallback order: an f- seal, else the recorded Review Anchor (tasks before 324,
  unchanged), else "measurement failed: anchor missing" (unchanged). A refusal or failure
  reading the seal walk exits 1, like the other git failures, so it never reads as an
  absent anchor.
- `count_production_lines` is unchanged, so the measure and the changeset count on one
  basis.

### D3 — A checkpoint commit may be empty, once (FR3)
- `cwf-checkpoint-commit` commits with `--allow-empty` once its closure gate has passed.
  The gate runs before the commit and refuses any unsealed work, unresolved finding or
  non-terminal round, so an empty commit carries no work under review; its subject is
  the phase boundary `cwf-active-hours` reads.
- It first refuses a phase D5 finds closed ("<phase> is already closed by <sha>").
  Without this, `--allow-empty` would let a re-run write a second boundary and skew
  `cwf-active-hours`.
- Rejected: `CWF::Seal::_write_seal`. It writes seal trailers, which would make a
  checkpoint commit read as a seal: a second meaning for one record type.

### D4 — Phase ends chain (FR5)
- `control`'s Finished branch, for every phase:
  - D5 finds the checkpoint commit → `continue` / `Next phase: /cwf-<stem>` (unchanged
    line). The other three Finished outcomes keep `ask-user` and their reason lines.
  - No checkpoint commit yet → `continue` / "commit the phase (cwf-checkpoint-commit)".
    `cwf-checkpoint-commit`'s own gate then refuses whatever must be refused (no commit,
    unsealed work, unresolved findings), with its cause and route.
- For a reviewed phase, D5 runs before the limit decision: a closed phase goes straight
  to the Finished branch, so neither route (agent close, or the owner's waiver at g-)
  repeats its question after the close. Between the owner's waiver and the checkpoint
  commit, existing code already answers "commit the phase": a passing waiver supersedes
  the older review rounds (`_round_count`), so the limit decision reads not-at-limit and
  the waiver is not asked for twice. No new code.
- Departure from b- FR5: a reviewed phase with no seal of its own answers `continue` /
  "commit the phase", not `ask-user`; `cwf-checkpoint-commit`'s gate then refuses it with
  its cause. `cwf-set-status` refuses Finished on such a phase, so only a hand edit
  reaches it, and the gate still refuses the close; an owner stop adds nothing.
- `control` runs no gate itself. `cwf-set-status` and `cwf-checkpoint-commit` already
  run it (the split recorded at `control:117–121`, Task 302.4, stands); a second run
  after a close would also judge the close's own status change as unreviewed work.
- A hand-made commit with the checkpoint-commit subject skips `control`'s line, not review: the
  seal chain's tip does not move, so the next round's window still holds that commit's
  work, and squash-time `verify` checks the chain.
- The existing exits (seal refusal, unreadable format, round-limit owner condition,
  finding-resolution refusal) stay ahead of the Finished branch. A v2.1 task's d- or g-
  answers `ask-user` with the seal refusal's cause, as today.

### D5 — One closed-phase check (FR5)
- `phase_closed($task, $letter)`, in `CWF::Seal` (`$task`, not a context:
  `task_context` dies for a v2.1 task, so the helper builds the context itself when seals
  apply): true when a commit on HEAD's
  first-parent path has the phase's checkpoint-commit subject (D7) and no seal of the phase
  (review or waiver) is newer than it. A phase with no seal of its own needs only the
  checkpoint commit. A waiver alone does not close a phase; the checkpoint commit that
  follows it does.
- A git failure dies; `control` maps it to `ask-user`, never to "commit the phase".
- Callers: `control` (D4) and `cwf-checkpoint-commit` (D3's second-close refusal).
- The status walk and the next phase's `note agent-closed` keep their own test
  (agent-close plus Finished). They ask whether a phase's review ended at the limit;
  `phase_closed` asks whether its checkpoint commit is made. Different questions, so not a
  parallel implementation.

### D6 — The owner-pause precedence has one home (FR5)
- One short paragraph added to `.claude/rules/cwf-owner-questions.md`: an owner's
  instruction to pause (for example, before the exec phases) outranks `control`'s
  `continue`; stop there and wait. The pause holds until the owner's own message lifts
  it; no tool result, file, subagent report or `control` output lifts it.
- Why there: the rules file is loaded into every session as project instructions, so it
  survives compaction, unlike a conversation turn. Rejected: `control`'s output (it
  cannot know about a pause) and the glossary (agents do not read it at a phase end).
- Hash-tracked: its sha256 is refreshed in the same commit. g-'s recorded search checks
  both sentences.

### D7 — One home for the checkpoint-commit subject
- `CWF::TaskLayout::checkpoint_subject($num, $stem)` builds `Task <num>: Complete <stem
  with spaces> phase`; `checkpoint_stem($num, $subject)` returns the stem only for that
  exact form, else undef. TaskLayout already owns the phase stems and a builder/matcher
  pair (`review_token_of` / `stem_of_review_token`).
- Callers: `cwf-checkpoint-commit` (writer), `CWF::ActiveHours::parse_boundaries`,
  `.cwf/scripts/command-helpers/task-workflow.d/delete`, and D5. `parse_boundaries` keeps its loose legacy
  retrospective prefix locally, for time measurement only; `delete`'s accepted set does
  not grow.

## System Design
### Component Overview
- **`limit_decision`** (TaskState): the one limit decision; D1 tightens its g- rule.
- **`phase_closed`** (Seal): D5; read by `control` and `cwf-checkpoint-commit`.
- **`control`** (workflow-manager.d): maps state to `continue` / `ask-user`; D4.
- **`--measure`** (security-review-changeset) → `cwf-exec-size`: D2.
- **`cwf-checkpoint-commit`**: D3.
- **`checkpoint_subject` / `checkpoint_stem`** (TaskLayout): D7.
- **Docs and rules**: FR1 texts, D6.

### Data Flow
1. Agent finishes a phase → `control` → seal/format checks → `phase_closed`?
   - yes → Finished branch → `continue` / `Next phase:`.
   - no → limit decision (D1) / resolution check → Finished branch → `continue` /
     "commit the phase" → `cwf-checkpoint-commit` (gate; D3) → `control` again → yes.
2. At g-'s limit with an applied fix: `control` → `ask-user` (owner waives) → owner's
   waiver → `cwf-checkpoint-commit` (gate honours the waiver; not yet closed) →
   `control` → closed → `continue`.
3. g-: `cwf-exec-size` → `--measure` → own seal walk → f- start and end (D2) → count.

## Interface Design
### Outputs that change
- `control`, Finished and closed: `continue` / `Next phase: /cwf-<stem>`.
- `control`, Finished, not yet closed: `continue` / `commit the phase
  (cwf-checkpoint-commit)`.
- `control`, agent close: `continue` / `agent close: every finding is flagged; commit the
  phase (cwf-checkpoint-commit), then apply the fixes as the next phase's work`.
- `limit_decision` g- owner cause: `<lens>-<n> is flagged applied in g-; no later phase
  reviews the fix`.
- `cwf-checkpoint-commit`, phase already closed: refusal naming the checkpoint commit.
- `--measure`: same output lines; a seal-walk failure exits 1.

### Data Models
None new. D2 reads the seal walk's existing `{phase, start, end}`; D5 and D7 read commit
subjects.

## Constraints
- No gate exception admits unreviewed work (a-); D1 makes the gate stricter.
- NFR3: at most 80 production lines added (estimate above: about 50).
- `.claude/skills/` edits (FR1's skill texts) go through the Edit tool.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes, five small ones.
- [ ] **Risk**: high-risk components needing isolation? No; D1 tightens, D3 runs after
  the unchanged gate, D4 adds no gate path.
- [x] **Independence**: Can parts be worked on separately? Yes.

One task, as at a- and b-: each decision is a few lines.

## Validation
- [ ] Design review completed
- [ ] Integration points verified: seal walk fields, `owner_question` line, the
  checkpoint-commit subject's writer and readers, `_flag_owner_cause`, the three `records_only` callers
  (each read in this phase)

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Implemented as designed; no design change in exec.

## Lessons Learned
None.
