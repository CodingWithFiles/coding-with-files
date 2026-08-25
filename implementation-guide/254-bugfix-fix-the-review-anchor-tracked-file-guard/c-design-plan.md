# Fix the Review Anchor tracked-file guard - Design
**Task**: 254 (bugfix)

## Task Reference
- **Task ID**: internal-254
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/254-fix-the-review-anchor-tracked-file-guard
- **Template Version**: 2.1

## Goal
Make `cwf-checkpoint-commit`'s refusal to advance a review anchor rest on a condition that
is *checked* rather than *assumed*, and make a phase that records no anchor observable at
the moment it happens.

Carried from [Goal](a-task-plan.md#goal): the mechanism has never fired on any host; the
prohibition it defends — never move an anchor forward onto a phase that has already been
reviewed against it — must survive the fix.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1: The guard tests the field and the successor's own status, not the file
- **Decision**: Replace the `git ls-files` trackedness probe in `record_review_anchor`
  with two terms, either of which refuses:
  1. `anchor_get($next)` is defined — the target already carries a well-formed anchor.
  2. `status_is_terminal(status_get($next))` — the target's own phase has already ended
     (`Finished`, `Skipped`, `Cancelled`).

  Both accessors are already exported by `CWF::TaskState` (`.cwf/lib/CWF/TaskState.pm:13-23`);
  no new primitive.
- **Rationale**: This is BACKLOG option (2), corrected. Trackedness was a proxy for **two**
  distinct facts, and the first draft of this design replaced it with a test for only one
  of them. The code's own comment (`.cwf/scripts/command-helpers/cwf-checkpoint-commit:105-109`)
  states the second: *"Re-checkpointing phase N after N+1 is already committed would
  overwrite a TRACKED file with a LATER sha, anchoring N+1's re-review after its own
  content."* An anchor-presence test alone does not cover it — see row 3b of the
  [Guard truth table](#guard-truth-table) — and the read side does not catch it either:
  a re-checkpoint of phase N touches only N's file, so
  `.cwf/scripts/command-helpers/security-review-changeset:869-885`'s too-new and
  is-a-checkpoint validators both pass it and it classifies as a clean `recorded-field`
  anchor. Term 2 restores the invariant while still fixing the bug, because a
  bulk-committed template stub carries `**Status**: Backlog`, which is not terminal.
- **Trade-offs**:
  - **Corrected**: an earlier draft claimed the change "loses nothing the old guard had".
    That was true only of the anchor-presence half. Term 2 is what makes it true of the
    guard as a whole.
  - **A same-phase re-run no longer refreshes the successor's anchor.** Today,
    re-checkpointing phase N while N+1 is untracked rewrites N+1's anchor with the newer
    sha — a *narrowing* that is desirable, since N+1 has not been reviewed yet. Under D1
    that becomes a refusal and N+1 keeps the older, wider value. This is the safe
    direction, and it is not free: the compound predicate that would preserve the refresh
    reintroduces the trackedness probe as a third term and doubles the reasoning surface
    on a function whose entire defect was a proxy nobody could check. Recorded rather than
    fixed. `t/checkpoint-anchor.t:411-417` simulates exactly this shape.
  - **A malformed anchor line in `$next` is overwritten, not protected.** `anchor_get`
    requires 40 hex digits (`.cwf/lib/CWF/TaskState.pm:339`), so a truncated or
    comment-suffixed line reads as absent and `anchor_set`'s loose replacement
    (`.cwf/lib/CWF/TaskState.pm:378-385`) rewrites it. This is deliberate, and it is the
    one place the two reviewers disagreed. Guarding on a loose *presence* regex instead
    would make a malformed line permanently unrepairable, and an unparseable anchor
    protects nothing today: the read side scores it `anchor-malformed` and falls back to
    the baseline — the widest window there is. Term 2 bounds the residual risk, since the
    overwrite can only reach a successor whose own phase has not ended. TC4b already pins
    the loose replacement.
  - **A hand-planted anchor in an untracked successor now wins**, where today the chain
    overwrites it. The bound on that moves entirely to the read side: a planted
    later-phase sha trips `anchor-too-new`, a planted code-only sha trips
    `anchor-not-a-checkpoint`. Small residual, stated so it is not rediscovered.
- **Rejected — option (1), drop the guard entirely**: `anchor_set` is single-key
  replacement, so idempotence does not need the guard; but nothing then stops a re-run of
  phase N overwriting phase N+1's anchor with a *later* sha, anchoring N+1's re-review
  after its own content. Silent, and worse than the bug being fixed.
- **Rejected — option (3), constrain a-phase staging**: fights the standing "stage
  untracked files so new ones are not missed" guidance, leaves nine files uncommitted, and
  leaves the false premise in the code for the next person to trip over.

### D2: The checkpoint states its anchor outcome on every run that reaches the decision
- **Decision**: `cwf-checkpoint-commit` emits one line stating what it did with the
  anchor, **on STDERR via `warn` with the existing `$PROG: ` prefix**. Not STDOUT.
- **Stream, decided explicitly**: the helper has no progress stream of its own — all
  thirteen of its emissions are `warn`
  (`.cwf/scripts/command-helpers/cwf-checkpoint-commit:16,26,35,44,51,58,63,69,75,114,133`),
  and its STDOUT carries only the output of `git commit` and `cwf-manage validate`. An
  earlier draft said "the same stream the helper's other progress output uses", which named
  an artefact that does not exist — the same class of unchecked premise this task exists to
  fix. STDOUT is additionally wrong here because `t/checkpoint-anchor.t:349-362` captures
  STDOUT, returns only `$err`, and unlinks the rest: a STDOUT line would be unassertable
  by every existing subtest, and `t/checkpoint-anchor.t:393` would start passing
  *vacuously* — a green assertion over an unobserved mechanism, which is precisely the
  failure being fixed.
- **The no-successor path stays silent.** `record_review_anchor` returns at
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit:103` when the type's file set has no
  successor; that is not an anchor decision and it emits nothing. This preserves
  `t/checkpoint-anchor.t:385-394` (TC2) unchanged, and it is why the heading says "every
  run that reaches the decision" rather than "every checkpoint".
- **Distinguish the anomalous exits from the routine ones.** Three of the current exits
  merge a normal case with a real defect, and reporting a defect as a normal silence is
  this task's own failure mode:
  - `next_wf_file` returns `undef` both for a genuine end-of-set and for a *missing or
    ambiguous* successor file (`.cwf/scripts/command-helpers/cwf-checkpoint-commit:158-164`).
    It must distinguish the two; the first is silent, the second says so.
  - `return unless defined $sha` (`:130`) fires both when `rev-parse HEAD` failed or
    returned a non-sha immediately after a *successful* commit (an anomaly) and when an
    incomplete phase has nothing to inherit (routine for the first phase).
  - `anchor_set` dies on a missing `## Task Reference` section
    (`.cwf/lib/CWF/TaskState.pm:388`). The "recorded" line is conditional on `anchor_set`
    returning; the die path gets its own line. This is the one anchor failure that is a
    defect rather than a degradation.
- **Rationale**: today the *only* diagnostic is a `warn` on refusal. Silence and success
  are indistinguishable, which is how a dead mechanism survived a whole task. The path that
  is silently wrong today is `:130`, and covering it is what earns this decision its keep;
  the positive per-run confirmation is the weaker half, kept because it is three lines in a
  function already being edited and the incident it answers cost a whole task.
- **What D2 is not**: it does **not** satisfy
  [Success criterion 4](a-task-plan.md#success-criteria) ("visible to a reader of the
  artefact that consumes it, not only on a stderr stream nobody reads"). D2 lands on
  exactly that stream. Criterion 4 is satisfied by D3 — the changeset context block —
  and D2 is a build-time diagnostic for whoever is watching the checkpoint. Stated so the
  criterion is attributed to a decision rather than to neither.

### D3: The read-side diagnostic already exists — no new code there
- **Decision**: Do **not** add anchor-absence reporting to `security-review-changeset`.
  It already emits `# anchor <sha12> step <n> <reason>...` in the changeset context block
  (`.cwf/scripts/command-helpers/security-review-changeset:1184`), with
  `no-recorded-anchor` pushed at `.cwf/scripts/command-helpers/security-review-changeset:827`
  and the block emitted unconditionally
  (`.cwf/scripts/command-helpers/security-review-changeset:550-558`).
- **Rationale**: The BACKLOG entry asks that a missing anchor "be visible where the anchor
  is consumed — the changeset context block already reports the window and is read". It
  does. The gap is not that the read side is silent; it is that `step 2` is *also* the
  legitimate state for a pre-anchor in-flight task, so it does not distinguish "this task
  predates the mechanism" from "the mechanism is broken". D2 closes that at the write
  side, where the distinction is knowable. Adding a second read-side record would restate
  a fact already published.
- **Trade-offs**: A reviewer reading only the changeset still cannot tell the two apart.
  Accepted: they are not the audience for that distinction, and the write-side line is.

### D4: The absence of an anchor stays non-fatal
- **Decision**: No new exit path. Every anchor failure remains a warning or a no-op.
- **Rationale**: Restated in full rather than cited, because it is a prohibition: the
  phase has already been committed by the time `record_review_anchor` runs, so a non-zero
  exit would report failure for work that succeeded. A missing anchor degrades to the
  wider pre-anchor window, which is correct-but-wide, never wrong.

## System Design

### Component Overview
- **`.cwf/scripts/command-helpers/cwf-checkpoint-commit`** — the only component whose
  behaviour changes. `record_review_anchor`
  (`.cwf/scripts/command-helpers/cwf-checkpoint-commit:99-134`) loses the
  `capture_git('ls-files' …)` probe and gains the two-term guard plus the D2 outcome
  lines; `next_wf_file`
  (`.cwf/scripts/command-helpers/cwf-checkpoint-commit:151-165`) stops collapsing
  "no successor by design" and "successor unresolvable" into one `undef`. `capture_git`
  remains — `rev-parse HEAD` still uses it.
- **`.cwf/lib/CWF/TaskState.pm`** — unchanged. `anchor_get`, `anchor_set`,
  `review_complete`, `status_get` and `status_is_terminal` are all already exported and
  provide everything the new guard needs.
- **`.cwf/scripts/command-helpers/security-review-changeset`** — unchanged, per D3.
- **`t/checkpoint-anchor.t`** — gains the reproduction; TC3 is amended, not rewritten
  (see below).

### Guard truth table
Trackedness stood in for two facts. Splitting them shows which cell is the bug and which
cell an anchor-presence test alone would have silently regressed.

| # | `$next` tracked | `$next` has well-formed anchor | `$next` status terminal | old guard | new guard |
|---|---|---|---|---|---|
| 1  | no  | no  | no  | write | write |
| 2  | no  | yes | no  | write *(clobbers)* | **refuse** |
| 3a | yes | no  | no  | **refuse** *(the bug)* | **write** |
| 3b | yes | no  | **yes** | refuse | **refuse** *(term 2)* |
| 4  | yes | yes | any | refuse | refuse |

- **Row 2** is a second, smaller correction the change makes: an untracked file that
  already carries an anchor is currently overwritten. Reachable when a phase is
  re-checkpointed before its successor has been committed. No subtest covers it today.
- **Row 3b** is the case an anchor-presence test alone would let through, and it is the
  forbidden direction. `$next` has already been checkpointed but carries no anchor —
  reachable when phase N was incomplete and had nothing to inherit, so
  `record_review_anchor` returned at
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit:130`. Re-running N's checkpoint once
  its reviews are recorded makes `review_complete` true and would write a sha *later than
  `$next`'s own checkpoint* into `$next`, starting its re-review window after its own
  committed content. Term 2 refuses it. No subtest covers it today either.

### Data flow
1. `cwf-checkpoint-commit <task> <letter>` sets status, `git add`s the wf file, commits.
2. `record_review_anchor` resolves `$next` via `expected_files` (unchanged).
3. **New**: refuse if `anchor_get($next)` is defined, or if `$next`'s own status is
   terminal — one outcome line naming which term fired.
4. `review_complete($wf_file, $root)` → `HEAD` sha, else `anchor_get($wf_file)` (unchanged).
5. `anchor_set($next, $sha)` — the "recorded" line only on a successful return; the `eval`
   failure path gets its own line.

### Interface design
No CLI surface changes: same three positional arguments, same exit codes (`0`, `1`, `3`).
The only interface delta is one line of human-readable output per invocation.

## Constraints
- Perl core modules only; `use utf8;` in every `.cwf/` Perl file.
- `cwf-checkpoint-commit` is registered in `.cwf/security/script-hashes.json`: the hash
  must be updated and the recorded permissions (`0500`) restored after editing.
- The helper is `chdir`-sensitive in tests (`t/checkpoint-anchor.t:345-363` forks and
  `chdir`s into the synthetic repo); the new tests must follow that existing harness, not
  invent one. `run_checkpoint` returns only STDERR, which D2's stream choice keeps
  workable.
- Not in scope, stated so it is not read as an omission: the standing checkpoint guidance
  ("`git status` first, stage untracked files") is **not** amended. D1 makes the ten-file
  commit harmless, so the conflict the BACKLOG entry names dissolves rather than needing a
  ruling. If the guidance is to change, that is a separate decision with its own task.

## Test design implications (for `e-`, not resolved here)
- **Every new subtest must be observed failing against the unfixed helper before D1
  lands.** Stated as a gate, not an intention: this plan records that fourteen subtests
  passed over a dead mechanism, and a reproduction whose red state is never demonstrated
  would join them — structurally right and evidentially worthless.
- The reproduction must commit **the whole template set before the first checkpoint**.
  `make_repo` (`t/checkpoint-anchor.t:313-343`) creates the wf files but never commits
  them, which is why the existing suite never exercised the real shape. Do **not** add a
  `commit_task_dir` option to `make_repo`: it is shared by five subtests, and changing a
  common fixture to serve one caller adds surface for nothing. `git_in` is already in
  scope and `make_repo` already returns `$repo`, so the new subtest commits the task dir
  itself in two lines — and the commit-before-checkpoint step stays visible in the subtest
  that depends on it.
- **TC3 survives the change.** Under D1, its scenario — phase b checkpointed, so b is
  tracked, carries a's anchor, *and* is terminal — still refuses, now under both terms.
  Only its `like($err, qr/already tracked/)` assertion needs its expected wording updated
  (it is a STDERR assertion, and D2 keeps the line on STDERR, so the capture does not
  move). The BACKLOG entry's framing that TC3 "pins the buggy premise" is too strong; it
  pins a case where the two guards agree.
- **TC2 survives unchanged**, because D2's no-successor path stays silent. If that
  decision is ever revisited, `unlike($err, qr/review anchor/i)` at
  `t/checkpoint-anchor.t:393` and the subtest's own name are the second casualty.
- Rows 2 and 3b of the truth table have no subtest today and each should gain one. Row 3b
  is the regression guard for the invariant term 2 restores; without it the suite would be
  green for the same reason it is green today.

## Decomposition Check
- [ ] **Time**: No — one guard condition, one output line, two subtests.
- [ ] **People**: No.
- [ ] **Complexity**: No — one function, one file.
- [ ] **Risk**: No — the risky direction (moving an anchor forward) is pinned by TC3 plus
      the new row-2 subtest.
- [ ] **Independence**: D2 is separable but is three lines in the same function.

**Verdict**: 0 signals. No decomposition.

## Validation
- [ ] Design review completed
- [ ] Architecture approved by team
- [ ] Integration points verified

## Plan Review — design

Plan revision reviewed: `9cdaf0e86f16c8cf6f92084a63bafbaba6dc7c8e`
Run key: `9cdaf0e86f16`

### Security Review

**State**: findings

Summary: D1 replaces the trackedness guard with an anchor-presence test, which drops the "successor already checkpointed" case (truth-table row 3b) — a re-checkpointed earlier phase can then write a later sha into an already-committed successor, narrowing its re-review window past its own content, and the changeset helper's too-new/is-a-checkpoint validators pass it; guard on status_is_terminal($next) as well and split row 3 in the table and tests.

Report: `implementation-guide/254-bugfix-fix-the-review-anchor-tracked-file-guard/plan-reviews/design/9cdaf0e86f16/security.md`

### Best-Practice Review

**State**: findings

Summary: the new per-checkpoint anchor-outcome line is aimed at a progress stream the helper does not have, and if it lands on stdout the test harness discards it and an existing negative assertion starts passing vacuously

Report: `implementation-guide/254-bugfix-fix-the-review-anchor-tracked-file-guard/plan-reviews/design/9cdaf0e86f16/best-practice.md`

### Improvements Review

**State**: findings

Summary: per-checkpoint anchor output collides with an existing subtest asserting silence and lands on the stderr stream the task plan already ruled insufficient; the field-based guard also drops the same-phase re-run refresh, which is the safe choice but is presented as costing nothing

Report: `implementation-guide/254-bugfix-fix-the-review-anchor-tracked-file-guard/plan-reviews/design/9cdaf0e86f16/improvements.md`

### Robustness Review

**State**: findings

Summary: guarding on parsed-anchor-only lets a malformed anchor line be overwritten (a window-narrowing clobber), and the new per-run outcome line merges anomalous silent exits with routine ones, leaves its output stream unnamed, and breaks a second subtest the plan does not list

Report: `implementation-guide/254-bugfix-fix-the-review-anchor-tracked-file-guard/plan-reviews/design/9cdaf0e86f16/robustness.md`

### Misalignment Review

**State**: findings

Summary: design leaves the new outcome line's output stream unspecified where the helper uses stderr-only warn, and the promised per-run line contradicts an existing test that asserts silence when there is no successor

Report: `implementation-guide/254-bugfix-fix-the-review-anchor-tracked-file-guard/plan-reviews/design/9cdaf0e86f16/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four decisions shipped. D1's shape changed twice under review and ended **simpler than
designed**: the two-predicate form ("has no anchor" AND "is not terminal") became a single
`%ANCHORABLE` allowlist, after the security reviewer found the two predicates were drawn
from two sources — `status_is_valid` reads project config, `status_is_terminal` hardcodes —
which diverge on any host that renames its terminal states.

D2 proved itself in production within minutes: the sha-source suffix caught a defect in
`f-implementation-exec.md` itself (review sections nested at `###` where `review_complete`
reads top-level `##`). D3 held — no read-side code was written. D4 held — every failure
path is still a warn or a no-op, never an exit.

The guard truth table was the artefact that carried the task: every row now has a subtest,
and rows 3a, 2 and 3b had none beforehand. Row 3a-ii is recorded as an accepted residual
rather than resolved, and is on the BACKLOG with its candidate fix.

## Lessons Learned
- **A truth table with uncovered rows is the design deliverable that pays.** Naming rows
  3a-i/3a-ii/3b/2 explicitly here is what made "the guard was a proxy for two different
  facts, and false for both" visible before any code was written.
- **Two predicates over two sources is a design smell, not an implementation detail.** The
  divergence was invisible in this repo (its config lists exactly the eight defaults) and
  would have shipped. Designing the term as an allowlist over one source from the start
  would have skipped a review round.
- **D2 was priced as three lines of diagnostic and behaved like a test.** A mechanism whose
  only failure direction is "wider than needed" never goes red; the reporting line is the
  only thing that can distinguish a healthy run from a stalled one.
