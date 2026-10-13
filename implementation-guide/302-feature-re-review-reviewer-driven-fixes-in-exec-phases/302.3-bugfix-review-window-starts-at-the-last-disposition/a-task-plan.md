# Review window starts at the last disposition - Plan
**Task**: 302.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-302.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: bugfix/302.3-review-window-starts-at-the-last-disposition
- **Baseline Commit**: aeefe25d208245ec8af84b597868e8ea5ba98c6c
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Review window starts at the last disposition

**Why (intent):** every exec review today measures from the phase's first checkpoint anchor,
so each re-review re-reads everything since then. In 302.2 that made later `f-` rounds
expensive, pushed the window over the cap, and forced split reviews and a waiver. A waiver
taken after that checkpoint did not narrow the next window either. 302.2 now records, per
round, which end was disposed of and how. This subtask makes the next review start there.

302.2 also closed with two report directories untracked and phase files saying they were
"not preserved". The owner put the checks that would have caught this into this subtask
(2026-10-11), so a task's record is complete and its phase files agree with the disk.

**Explicit request:**
- The parent's row (parent `d-` § Subtasks): "302.3 — Review window starts at the last
  disposition", owning parent `b-` FR5, `c-` D-C and the NFR5 decline tokens. Test cases:
  parent `e-` § 302.3, TC-3.1–3.12.
- Parent `d-` § Files to Modify: in `security-review-changeset`, step 0 via `latest_end`,
  `# credited`, and decline reasons in `# anchor`; `latest_end` (accept `mark` / `gate`) in
  `CWF::TaskState`; the anchor-ladder caveat and `credited` in `security-review.md`.
- Parent `d-` Step 3:
  - A disposition recorded after the phase's first checkpoint narrows the next window: step 0
    reads the latest end at review time.
  - `cwf-record-code-review-disposition`'s `NON-NARROWING` exit-4 message is retired. A
    recorded disposition is a success: exit 0, on stdout, in plain words naming what the user
    will see. No internal terms such as "narrowing" or "anchor".
  - Task-record completeness, in code:
    - the squash is refused, and `checkpoints-branch-manager verify` fails, while the task
      directory has untracked files;
    - every `changeset-reviews/<phase>/<run-key>/` directory on disk is named by its phase
      file, and an unnamed one is reported;
    - the exec and retrospective skills say that a claim about what exists on disk or in git
      comes from a command run that turn, not from recollection.
- From 302.2 `d-` Open Decision 2 (owner, 2026-10-11): the waiver `reason <token>`. The token
  set is defined once and shared with its emitter, together with the grammar and the `--waive`
  copy.

**Departure from the parent plan (owner decision, 2026-10-11):** parent `d-` § Subtasks creates
every subtask as a `chore` with `b-` Skipped, because the parent `c-` holds the design. The
completeness checks have no requirement in the parent `b-` and no design in the parent `c-`, so
302.3 is a `bugfix`. Its own `b-` and `c-` own those checks only. The window work stays the
parent's design. A defect found in the parent `c-` goes back to the parent `c-`.

**Not in this subtask** (restated, because a dropped exclusion reads as permission):
- No `closure_refusal` clause, probe, `--re-review`, `--round`, finding-resolution flags or
  third-round stop (302.4).
- No sweep, audit or glossary terms (302.5).
- **No route writes a waiver automatically** (FR7a).
- The `# breach` grammar and its cross-check stay **unchanged** (owner decision, 302.1 `d-`).
- **Fail wide, never narrow** (NFR5): no unusable record ever narrows a window.

## Success Criteria
- [ ] Re-entering a phase after a terminal round, or after a waiver with an end, reviews only
      what changed since that end; the changeset says what was credited and on which kind of
      disposition (FR5, FR6, NFR2; TC-3.1, 3.4, 3.10).
- [ ] Every missing, unreadable, malformed, tampered, ambiguous or excluded-content case gives a
      wider window and names why in the changeset (NFR5, FR2, FR3; TC-3.2, 3.5–3.9, 3.12).
- [ ] Recording a disposition reports success in plain words naming what the next review will
      cover, and exits 0.
- [ ] A waiver taken after a degraded path records that path's reason, from the same token set
      the window producer emits (FR7).
- [ ] A task cannot be closed with files under its directory left out of git. A preserved
      review directory that its phase file does not name is reported.
- [ ] Live: this subtask's own `g-` round is narrowed by its `f-` round and shows what was
      credited (parent `d-` Step 3 exit).

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.25 h · b Requirements: 0.5 h · c Design: 1 h · d Implementation plan: 1 h
- e Testing plan: 0.25 h · f Implementation: 5 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 9 h
**Complexity**: Medium-High (the window producer's first narrowing path, plus three small
record checks)
**Dependencies**: 302.2 (round record, waiver `end`, `phase_round_records`,
`round_record_of_wf`), merged into the parent. 302.4 depends on this.

## Major Milestones
1. **Requirements and design** for the completeness checks and the waiver reason (own `b-`/`c-`).
2. **`latest_end`**: a pure tip function over constructed records, both acceptance sets.
3. **Window narrows**: the producer's step 0 credits the latest end, or declines with a named
   reason.
4. **Disposition message and waiver reason**: a plain exit-0 message; `reason` grammar shared
   with the producer.
5. **Record completeness**: untracked-file refusal, run-directory naming check, skill text.
6. **Live**: this subtask's own `g-` is narrowed by its `f-`.

## Risk Assessment
### High Priority Risks
- **Risk 1 — A window narrows over content no reviewer saw.** A bad record, a wrong tip or
  excluded content credited would hide changes from review.
  - **Mitigation**: one owner of the tip rule (`latest_end`); every decline widens and is named;
    the positive case (TC-3.8) is tested alongside every negative so "always declines" cannot
    pass for safe; TC-3.9/3.12 for exclusion and commit state.
- **Risk 2 — The completeness checks block legitimate states.** A task directory can hold run
  directories with no `round` file (302.2's split reviews), or files the sandbox creates.
  - **Mitigation**: settle in `c-` what counts as "named" and which paths are in scope; start
    as a report where a refusal would trap the owner (guide, don't hamstring); integrity signals
    still stop.

### Medium Priority Risks
- **Risk 3 — Two spellings of the reason tokens.** The waiver grammar and the producer could
  each define the set.
  - **Mitigation**: defined once, imported by both (302.2 `d-` Open Decision 2).
- **Risk 4 — Skill text is session-cached.** The new skill instruction and any changed step
  are not live in this session.
  - **Mitigation**: follow the new text by hand, or run the live exit in a fresh session
    (parent `d-`, "Applies to every step").
- **Risk 5 — Review volume.** 302.2's `f-` took seven rounds.
  - **Mitigation**: this subtask's own narrowing is live from its `g-` onwards; keep
    commits small so split reviews are not needed.

## Dependencies
- 302.2: round record, waiver `end`/`kind`, `phase_round_records`, `round_record_of_wf`.
- Parent `b-` FR2, FR3, FR5–FR7, NFR1–NFR5; parent `c-` D-C, D-D; parent `e-` § 302.3.

## Constraints
- Perl core only; `git … -z`; scratch via `CWF::Common::scratch_dir`.
- `latest_end` is pure: no git, no worktree (NFR3); at most one record per wf file (NFR1).
- Forward-only: no migration of existing records; unusable ones widen.
- Hash-recorded files refresh in the commit that changes them.
- No new always-run route; the allowlist seed is unchanged.

## Open Decisions
For `b-`/`c-` to resolve:
1. Where does the untracked-file refusal live, given the squash is a `git reset --soft` the
   retrospective runs and `checkpoints-branch-manager` has only `create`, `show-history` and
   `verify`?
2. Which paths are in scope for "untracked": the task directory only, or also files the task
   changed elsewhere (e.g. `BACKLOG.md`)?
3. What counts as a phase file "naming" a run directory: its `Run key:` line, a `Report:`
   pointer, or any mention of the run key? Is the check a refusal or a report, and where does it
   run (`cwf-manage validate`, `verify`, the closure gate)?
4. Do plan-review run directories (`plan-reviews/`) fall under the same naming check?
5. Which tokens may a waiver's `reason` carry: every NFR5 decline token, or only those a waiver
   can follow?
6. What exact message does the disposition helper print for each route?

**All six resolved (2026-10-11):**
1. `checkpoints-branch-manager create` and `verify` (`c-` D3).
2. The task directory and its subtasks only (`b-` FR3).
3. The owner chose: `Run key:`, `Report:` or a backticked key. It is a report, run from the
   same guard (`b-` FR4, `c-` D4).
4. The owner chose: yes, both families (`b-` FR4).
5. The reason the artefact's `# credited none` line records, from the producer's single set
   (`c-` D2).
6. One sentence per route (`c-` D1).

## Decomposition Check
- [ ] **Time**: no — about a day and a half.
- [ ] **People**: no.
- [x] **Complexity**: borderline — window narrowing, the disposition message and waiver
      reason, and record completeness. The first two share the token set and the producer; the
      third is small and was folded in by the owner.
- [ ] **Risk**: no — narrowing fails wide by design.
- [ ] **Independence**: partly — the completeness checks could stand alone, but the owner put
      them here (2026-10-11).

One borderline signal: no further decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All six success criteria met; see `j-retrospective.md`. 2.1 active hours against 9 h.

## Lessons Learned
A subtask that builds on a sibling's records is cheaper than it looks; this estimate was 4× over.
