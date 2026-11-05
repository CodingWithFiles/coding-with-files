# Closure gate judges only the latest round chain - Design
**Task**: 303.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.5-closure-gate-judges-only-the-latest-round-chain
- **Template Version**: 2.2
- **Review Anchor**: a8165f0908ed1d8b5d8b31eee62c4bf49ed98e1e
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define architecture and design decisions for Closure gate judges only the latest round chain.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1: The rule lives in `latest_end`, the one pure decision both callers share
- **Decision**: Change only `CWF::TaskState::latest_end` and its tip helper. The two
  callers are `security-review-changeset`'s `resolve_anchor_end('mark')` (the next
  window's start) and `resolve_anchor_end('gate')` (the closure probe behind
  `cwf-checkpoint-commit`). They keep reading and probing, and pass the records in.
- **Rationale**: FR7 holds by construction when one function decides for both. The
  function is already pure and tested without git (`t/latest-end.t`).
- **Trade-offs**: The records need two more fields (D2); the helper's record builders
  change by one field each.

### D2: One shared selector; the builder flags what it picks
- **Decision**: Add a small pure function in `CWF::TaskState` beside `previous_round`,
  `latest_run(\@runs, \%migrated)`. It returns the latest run (`$runs->[-1]`), or
  undef when there are no runs or every run is migrated. `previous_round` and the
  helper's builders call it, so the rule is written once (misalignment and
  improvements, c- round 2).
  - `round_records` sets `latest => 1` on the round record of the run `latest_run`
    returns.
  - Only when `latest_run` names a run, a waiver gets `latest => 1` if it comes from the
    current disposition (not a superseded one) and either names that run (a round
    waiver) or is itself declined, so it cannot be read (an unverified disposition, or
    a round waiver whose run cannot be found). An over-cap waiver is never flagged. With
    no latest run, no waiver is flagged, so waiver-only and all-migrated letters stay
    under today's rule (robustness c- round 3).
  - `latest_end` reads the flags; it never sorts or parses keys.
- **Rationale**: FR3 forbids a second ordering. The rule now has one home, so the gate,
  the mark and the reviewers' prior-round input cannot drift apart. Folding "current"
  into the waiver's `latest` flag keeps the data model to two new fields.
- **Trade-off**: `latest_end` trusts the builder's flags; the builder is tested
  directly (Validation).

### D3: Phase-level checks in the builder, where the data is (FR4)
- **Decision**: `round_records` returns one phase-level decline record
  `{letter, kind => 'reviewed', phase => 1, decline => <reason>}` in place of its runs
  when any of these holds:
  - **Unreadable epoch (FR4):** a non-migrated run's key has no epoch. The builder
    calls `CWF::Common::run_key_epoch` itself, because `phase_round_records` stores
    `// 0`. Reason `record-field-invalid`. From the same check, the builder prints a
    `warning:` line. It names the run with the codebase's existing term, `unordered`
    (`review_runs_unaccounted`), and gives the gate's repair: restore the run directory
    from git history, or remove it. The retrospective's repair for an `unordered` run
    (name it in the phase file) is not enough here, because the gate cannot place a
    named run either; the warning says so. One check, so the refusal and the warning
    cannot disagree.
  - **Migrated-rounds record unreadable:** `migrated_run_keys` fails. Reason
    `record-unreadable`, as `previous_round` gives.
  - **No runs readable, or the wf unreadable:** the existing declines.
  
  These gain `phase => 1`. The existing gate-mode decline for a wf that names a
  non-latest key, or none, also gains `phase => 1`, but only when `latest_run` names a
  run. With no latest run it stays as today, skipped beside a usable waiver (FR8).
  
  Dropped:
  - The round 1 migration-order check (improvements c- round 2): the shared selector
    takes `$runs->[-1]` whatever its migrated status.
  - The round 2 gate check for a wf naming a migrated run (robustness c- round 3).
    It refused an all-migrated phase that closes today, against FR8's "exactly as
    today".
  
  **Accepted residual (security c- rounds 2–3):** a migrated-rounds record forged to
  list every run returns that letter to today's rule. That needs the same power as
  forging any round record: a git-tracked file sealed by an unkeyed digest, visible in
  review. FR8 keeps today's behaviour there by the owner's requirement.
- **Rationale**: Legacy v2.1 plan-review directories with epoch-less keys exist (462
  files, tasks 251 onwards). They are migrated runs, so they are exempt; only the
  builder knows which runs are migrated.
- **Mark mode** (robustness c- round 2): a phase-level decline on the current letter
  declines the credit with its reason, as any decline does today, so the window keeps
  the wider steps 1–3 start. It never silently starts from an earlier letter's tip.

### D4: Which rule applies (FR8)
- **Decision**: Within one letter, in order:
  1. A `phase => 1` decline refuses with its reason (robustness c- round 1: today a
     waiver beside unreadable rounds would close the phase). Every such decline means
     the selector could not answer, so it is neither FR8 case.
  2. **No `reviewed` record flagged `latest`** (waivers only, or all runs migrated):
     today's `_letter_tip` rule, unchanged.
  3. **Otherwise**: the latest-chain rule (D5).
- **Rationale**: This covers FR8's `none` and `migrated`. The existing tests build
  unflagged records, so they still pin today's rule, TC-3.5 included. New tests set
  `latest`.

### D5: The latest-chain rule
Given the letter's records `@r`, its marks, and `L` the `reviewed` record flagged
`latest`:
1. *(Phase-level declines are D4 step 1.)*
2. *(The unreadable epoch is D3.)*
3. **The latest round must be usable (FR6).**
   - `L` declined: refuse with `L`'s reason.
   - `L` not accepted under the mode (`_end_accepted`): it is accepted, with kind
     `waived`, only by a `waived` record flagged `latest`. When that record is declined,
     refuse with its reason. With no such record, refuse `no-terminal-round`.
   - A superseded waiver never accepts `L`; it may still serve as a link in a walk.
   - Every other declined record is ignored, aborted rounds included.
4. **Walk back (FR1, FR2).** Search from `L.start` through accepted records whose end is
   the current start, skipping records whose start equals their end. Keep a visited set
   of trees, so a cycle ends the search. The chain reaches the mark if any visited
   start, `L.start` included, is one of the marks. Otherwise refuse
   `start-not-the-mark`, or the previous letter's refusal when no mark was available
   (D6). Visited records form the back set, and visited trees (`L.start` included) the
   back trees.
5. **Walk forward (FR1, FR2).** From `L.end`, take accepted records that are not `L`,
   not in the back set, and whose start equals the current end, end differs from start,
   and start is not one of the back trees:
   - none: the tip is the current end;
   - all sharing one end: advance;
   - two distinct ends: refuse `end-ambiguous`;
   - revisiting an end already walked: refuse `end-ambiguous`.
   
   The tip's kind is that of the last record reached.
6. Return `($tip, $kind, $letter)` as today.

`L` is always on the chain, even when `L.start eq L.end` (FR2). The back-trees rule
keeps the forward walk off older work that a revert has returned to:
- round 1 X→Y, then `L` Y→X: round 1 starts at X, a back tree;
- an older partial M→B beside `L` M→M: it starts at M, which is `L.start` (robustness c-
  round 2).

A newer round reached through a waiver, as in the skew case in b- FR1 (A, then waiver
W, then B), starts at W's end. That is not a back tree, so the walk still reaches it.

### D6: The mark (FR7)
- **Decision**: `latest_end` in mark mode walks the earlier letters with D4/D5 per
  letter. When a letter declines, its reason is kept as `$prev_why`. Gate mode then:
  - passes the earlier tip (if any) and the ladder as marks;
  - if the walk back reaches the ladder, proceeds, whatever the earlier letter said;
  - if the walk back reaches no mark, refuses with `$prev_why` when the earlier letter
    declined, else `start-not-the-mark`.
- **Rationale**: Today `my ($mark) = latest_end(...)` drops the reason and falls back
  silently (robustness b- round 1). FR7 limits a refusal to the chains that need it.

### D7: Vocabulary and documentation
- **Decision**: No new decline token (NFR2): `record-field-invalid`, `end-ambiguous`,
  `start-not-the-mark` and the existing reasons cover every refusal. The `latest_end`
  POD gains the latest-chain rule and states that it supersedes Task 276 D6's tip rule
  for phases with keyed rounds (NFR3).

### Technology Stack
- Perl, core modules only (`List::Util` is already imported by `TaskState.pm`).
- The helper needs `migrated_run_keys` from `CWF::TaskState` (exported today).

## System Design
### Component Overview
- **`CWF::TaskState::latest_end`** (pure): chooses the tip or the refusal for both modes.
- **`CWF::TaskState::latest_run`** (new, pure): the one latest-run rule, called by
  `previous_round` and the builders.
- **`security-review-changeset` record builders** (`round_records`, `waiver_records`,
  `round_waiver_record`): set `latest` and `phase`; run D3's phase-level checks; print
  the unreadable-epoch warning.
- **`cwf-checkpoint-commit`**: unchanged. It reads the probe's `end-unusable <reason>`.

### Data Flow
1. `cwf-checkpoint-commit` runs the changeset helper's probe (gate mode), or a review
   round runs the producer (mark mode).
2. `resolve_anchor_end` builds every record for this letter and the earlier ones (with
   `latest`/`phase`), probes ends, and computes ladders.
3. `latest_end` applies D4/D5/D6 and returns the tip or the reason.
4. Gate: the probe measures change from the tip. Mark: the window starts at the tip.

## Interface Design
### Functions
- `latest_end(\@records, phase => $x, accept => 'mark'|'gate', ladder => \%tree)`:
  signature and return shape unchanged.

### Data Models
```
record {
  letter, kind => 'reviewed'|'waived', start, end, round, decline   # existing
  latest   => 1   # new, optional: the selector's latest round, or the current disposition's
                  #   waiver of it (or that waiver's decline)
  phase    => 1   # new, optional: a phase-level decline, standing for the whole letter
}
```

## Constraints
- Hash-tracked: `TaskState.pm` and `security-review-changeset`; refresh both sha256
  entries in the same commit.
- No record file is written or rewritten.
- 303 g- shape, worked through: `L` = `46182627866a-…` (D→E); back to `5ea8fdcbc223-…`
  (C→D), and C is f-'s tip (the mark); forward from E there is nothing, since the round
  waiver of `L` starts at D; tip E. The Pass 1 round (A→B) is never visited.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one function, one builder
- [ ] **Risk**: Are there high-risk components that need isolation? No: already a subtask
- [ ] **Independence**: Can parts be worked on separately? No

## Validation
- [ ] Design review completed (plan review rounds below)
- [ ] Integration points verified: both `resolve_anchor_end` modes and
  `cwf-checkpoint-commit`'s probe
- [ ] The builders are tested through the helper's probe with on-disk fixture rounds
  (`t/closure-gate.t` / `t/security-review-changeset.t`), not only `latest_end` with
  hand-set flags. Cases (best-practice c- round 2):
  - which run gets `latest`;
  - nothing flagged when every run is migrated;
  - a current waiver versus a superseded one;
  - an unverified or not-found current waiver is flagged `latest`, and the probe reports
    that waiver's reason (best-practice c- round 3);
  - a waiver-only letter with a not-found current round waiver stays under today's
    rule (robustness c- round 3);
  - each D3 decline, the unreadable-epoch one with its `unordered` warning line.
- [ ] Mark mode is tested through the producer: a phase-level decline on the current
  letter declines the credit, and the window keeps the steps 1–3 start.

## Review: design

Run key: `ac5f2cf52290-1793496110`

### Security Review

**State**: no findings

Summary: the gate now refuses when the wf file names a migrated run as the latest, closing the all-migrated fallback; the latest-run rule lives in one shared selector, superseded waivers cannot rescue an unusable round, and no new attack surface is added

### Best-Practice Review

**State**: findings

Summary: the builder now flags an unverified or not-found current waiver as the latest record so its reason reaches the gate, but no test case covers that rejecting path; the earlier builder-testing gap is otherwise closed

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.5-bugfix-closure-gate-judges-only-the-latest-round-chain/plan-reviews/design/ac5f2cf52290-1793496110/best-practice.md`

### Improvements Review

**State**: no findings

Summary: last round's simplifications are applied (migration-order refusal dropped, waiver currency folded into the latest flag, one shared latest-run function); the remaining parts, a phase-level flag, back-set walk and carried earlier-letter reason, are each the least the requirements need

### Robustness Review

**State**: findings

Summary: the new phase-level refusals and the latest flag on unreadable waivers change how all-migrated and waiver-only phases close, against the requirement that they behave exactly as today, and a waiver-only letter can enter the latest-chain rule with no latest round to judge

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.5-bugfix-closure-gate-judges-only-the-latest-round-chain/plan-reviews/design/ac5f2cf52290-1793496110/robustness.md`

### Misalignment Review

**State**: findings

Summary: the closure gate's new warning for a round key with no timestamp names and repairs that condition differently from the retrospective report, which already calls it unordered and gives another repair, so the owner gets two names and two fixes for one directory

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.5-bugfix-closure-gate-judges-only-the-latest-round-chain/plan-reviews/design/ac5f2cf52290-1793496110/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
D2–D6 are built as designed. Added: `_mark_walk`, which makes gate and mark share one walk
(FR7).

## Lessons Learned
See j-retrospective.md.

## Review: Owner Choice (Waived)

**State**: waived

round 3 fixes keep FR8 exact and add tests; security clean; residual forged-migration risk accepted

```text
round ac5f2cf52290-1793496110 digest-of-round bcf420f72f2f
digest e83c58e2522f
```
