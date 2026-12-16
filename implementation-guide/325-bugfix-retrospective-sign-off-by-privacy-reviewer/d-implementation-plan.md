# Retrospective sign-off by privacy reviewer - Implementation Plan
**Task**: 325 (bugfix)

## Task Reference
- **Tracker ID**: internal-325
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/325-retrospective-sign-off-by-privacy-reviewer
- **Template Version**: 2.2

## Goal
Implement Retrospective sign-off by privacy reviewer following the approved design and requirements.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends Simple (about 90 production lines: the bookkeeping check
  and the j post-seal rule), and buys Correct: a task closes without a routine
  waiver, and j-'s text is read for private data. Efficient is roughly level (one
  reviewer run per task).
- **Expected size**: 180
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

Expected size counts added plus deleted production lines (about 90 added, about 20
edit-lines on changed lines), plus docs that count as production under the changeset
rules (about 70). b- NFR3's cap is ≤150 net added production lines.

**Departure from c- (review round 1 of this phase):** c- D7, the j round cutover, is
dropped. Closure gates only the task being closed, and validate's round rule
(`_agent_close_violation`) returns nothing for a phase with no rounds, so a closed
task is never judged on j. j joins `%KEEPS_ROUNDS{'2.2'}` outright. The cost: j- of a
closed v2.2 task shows as having no rounds in status; a task in another repo that is
mid-j- at upgrade runs the privacy round. Also dropped: the producer's early refusal
(c- D3). The seal check in `records` is the one gate. At j-, c- D7 and D3 are marked
superseded by this note, not deleted.

**Amendment (reopened by the owner, after round 3):** the privacy-round procedure must
be reachable by an agent running an *old* retrospective skill. In a CwF upgrade task
the new closure code is live by j-, but whether Claude Code has reloaded the edited
skill depends on its version, so neither can be assumed. Two runtime channels carry
it:
- `retrospective-extras.md` § "Privacy round (Step 9a)" holds the whole procedure.
  The sections an old skill already reaches (the checkpoint-commit section and
  § "Checkpoints Branch and Squash (Step 10)") open by sending the agent there when j-
  has no j seal.
- The closure refusal for j with no j seal names that section as its first route,
  and the waiver line second. It is printed by code at the exact point the old
  skill reaches, whichever skill is loaded.
The skill patch's Step 9a is a pointer to the section, not a copy of it.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/WorkflowFiles.pm`: `%ROUND_LETTER{changeset}` gains
  `retrospective => 'j'` (c- D1).
- `.cwf/lib/CWF/TaskState.pm` (c- D1, D6):
  - `%KEEPS_ROUNDS{'2.2'}` gains `j` (line 1086).
  - `%PHASE_LENS_OVERRIDE{j} = ['Privacy']`, and the MAP-declaration comment above
    it (line 815) names the retrospective skill.
  - `expected_lenses`: j keeps Privacy whatever the vintage. j's only lens is
    Privacy, and an adopter's task numbers can sit below `PRIVACY_LENS_CUTOVER`, so
    dropping it would leave j an empty set.
  - `finding_resolution_refusal`: for j, a tip round with any findings lens
    returns `(REFUSAL_FINDING_UNRESOLVED, {route => 'owner'})`.
  - `_limit_decision`: any j finding at the limit gives `owner` (condition `flags`).
- `.cwf/lib/CWF/Seal.pm` (c- D2–D6):
  - `chain_specs` gains `'bookkeeping'` and `'non-bookkeeping'`.
  - New `bookkeeping_offenders($ctx, $from, $to)`. Offenders are:
    - every non-bookkeeping path (`-z --no-renames`);
    - the project config when `differs_beyond_version` holds;
    - `a-task-plan.md` when its Baseline Commit differs between the ends, or is
      absent or unparseable at either end.
  - `records`: for a j review seal, computes the offenders as
    `eval { $off = bookkeeping_offenders(...); 1 } or do { my $err = $@; … }`, so an
    empty list is a clean range, not a failure. Non-empty
    → that seal's `problem`; a failure (unreachable Start, unreadable blob) →
    `problem` "the j range cannot be read: …". One bad seal never stops the chain
    walk.
  - `_round_problem`: a recorded lens outside the phase's full set
    (`expected_lenses($letter, PRIVACY_LENS_CUTOVER)`) is a problem. The
    vintage-filtered set stays for the existing "missing" check, so a task below 318
    that records Privacy still passes.
  - `seal_waiver`: for j, one spec (`:(top)` less both `*-reviews/` trees) with
    `--no-renames`, so the owner sees the j- prose being waived. Joining the two
    new lists would not work: git applies `:(exclude)` across the whole list.
  - `changed_since` accepts an explicit spec list as well as a chain name.
  - `closure`:
    - (a) `limit_decision` before `finding_resolution_refusal`; the refusal text
      comes from `owner_question`, plus the waiver line.
    - (b) for letter j and for the squash, when the chain tip is a j seal (review
      or waiver), the D5 comparison: `changed_since` over `:(top)`, less the seal's
      round directory for a review seal, then the masked `j-retrospective.md`
      filtered out; the untracked refusal is kept.
    - (c) for letter j, and for the squash, when the exec tip is not a j seal
      (review or waiver): a second `changed_since` call over the bookkeeping spec,
      merged with the chain's own (one call would let the chain's `:(exclude)`
      entries hide the bookkeeping paths). Any change refuses, so a j- that touches
      only phase-file prose cannot close unread. The route names
      retrospective-extras.md § "Privacy round (Step 9a)" first and the waiver line
      second.
    - (d) a failing newest j seal's `problem` appended to the cause.
  - Every path list in a new message goes through `CWF::Common::printable` (the
    `records` problem text and the closure cause).
- `.cwf/lib/CWF/Versioning.pm`: new exported `differs_beyond_version($a, $b)`
  (octets or undef for absent). It decodes each side with `CWF::IO::decode_text`
  plus `JSON::PP`, deletes `versioning.last_released`, drops an emptied
  `versioning`, and compares the canonical encodings with `eq`. Identical octets
  skip the comparison. An absent side decodes as `{}`, as `project_config_at` does,
  since a project may have no config and `bump_to` creates one. Invalid UTF-8 or
  invalid JSON differs. A comment states the invariant this
  relies on: every consumer of `cwf-project.json` decodes with JSON::PP, which
  keeps the last of duplicate keys, so a decoded comparison is what every reader
  sees.
- `.cwf/scripts/command-helpers/security-review-changeset`: for
  `--phase-stem=retrospective`, `@CHAIN` = `chain_specs($rel, 'bookkeeping')`.
- `.cwf/scripts/command-helpers/checkpoints-branch-manager`: `closure(..., 'j',
  squash => 1)`.

### Supporting Changes
- `.cwf/docs/skills/retrospective-extras.md`: the D8 step order; a new § "Privacy
  round (Step 9a)" holding the whole procedure; the checkpoint-commit section and
  § "Checkpoints Branch and Squash (Step 10)" open with "no j seal yet → § Privacy
  round first"; the checkpoint commit stages `j-retrospective.md` plus the j round
  directory.
- `.cwf/docs/glossary.md`: the `seal` (chains: j joins exec; bookkeeping sign-off),
  `review window` (j's window) and `round limit` (closure takes the decision)
  entries.
- `.cwf/docs/skills/security-review.md` § "The window": j's window.
- `.cwf/docs/skills/checkpoint-commit.md` § "The closure gate": j is gated, every j
  finding goes to the owner, and the limit decision.
- `.claude/skills/cwf-retrospective/SKILL.md`: a new Step 9a pointing to
  retrospective-extras.md § "Privacy round (Step 9a)", and the checkpoint wording. Owner patch: written to
  `<scratch>/task-325/skill.patch`, and the
  owner applies it.
- `.cwf/security/script-hashes.json`: the sha256 of every hashed file above, refreshed
  in the same commit.
- Tests (new cases only; no existing f-/g- case edited, b- FR6): `t/seal.t`,
  `t/seal-closure.t`, `t/checkpoints-branch-manager.t`, `t/limit-decision-units.t`,
  `t/security-review-changeset.t` (the j producer path).

## Implementation Steps
### Step 1: Data (D1)
- [ ] `%KEEPS_ROUNDS{'2.2'}` gains j; round-table entry; lens override;
      `expected_lenses` keeps Privacy for j.
- [ ] Tests: `round_family('j', <task dir>)` and `(…, <wf file>)` both give
      `changeset`; `expected_lenses('j', 40)` is `['Privacy']`.

### Step 2: The range check (D2–D4)
- [ ] `chain_specs` bookkeeping/non-bookkeeping; `Versioning::differs_beyond_version`;
      `bookkeeping_offenders`.
- [ ] The `records` problem for j seals (inside eval); `_round_problem`'s lens-set
      rule; the j `seal_waiver` path list.
- [ ] Tests. Each of these is an offender:
      - a code path, and a rename into the glob;
      - a non-version config key, and a one-line version-plus-key edit;
      - a config absent at the start and created with a version plus another key;
      - a config unparseable at one end, or invalid UTF-8;
      - a moved baseline, and a- missing or its baseline unparseable at one end.

      None of these is: a version-only bump, a first-ever bump (no `versioning` at
      start), a config absent at the start and created with a version only, no
      bump, a clean range (no problem recorded). A task-40 f round recording Privacy
      passes the lens-set rule. A duplicate-key config is judged by JSON::PP's last-key-wins
      (pinned). A j seal with a non-existent Start fails only that seal. A path with a
      control character prints escaped. A j waiver lists `j-retrospective.md`.

### Step 3: Closure (D5, D6)
- [ ] `limit_decision` in `closure`; the j finding route; the j post-seal rule;
      checkpoints-branch-manager on `j`.
- [ ] Tests:
      - FR8 at the limit: `applied` closes; `raised` refuses with the owner route;
        below the limit, `fix`.
      - j with findings goes to the owner; j clean closes.
      - Post-seal CHANGELOG, Lessons Learned, or Status with trailing text refuse,
        at `closure(j)` and at the squash; the masked lines plus the round
        directory pass; an untracked file refuses.
      - After a j waiver, a Lessons Learned or BACKLOG.md edit refuses at both; a
        Status-only edit passes.
      - A raised version key alongside other config at j- refuses the squash.
      - A refused squash prints the j waiver line, and that waiver clears the squash.
      - A j- that edits only `j-retrospective.md`, Lessons Learned and BACKLOG.md,
        with no round and no waiver, is refused at `closure(j)` and at the squash.
        The refusal names retrospective-extras.md § "Privacy round (Step 9a)" as
        its first route and the waiver line second, and that section exists in the
        doc (the anchor resolves).

### Step 4: Producer
- [ ] `security-review-changeset` j path.
- [ ] Tests: the j window names every bookkeeping path and no code path.

### Step 5: Docs, skill patch, hashes
- [ ] The four docs above; `skill.patch` in scratch; hashes refreshed; `cwf-manage
      validate` clean.

### Step 6: Full suite
- [ ] `prove -rQ -j16 t/`, run in the background; every existing f-/g- test is
      unedited and passes.

## Code Changes
None illustrated: each change is a named branch or table entry in c- D1–D6 and D8, as
amended above. The two new subs' contracts are in c- "Interfaces changed" and above.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Steps followed; size estimate 90 lines, actual 189 net. Closed by two owner waivers.

## Lessons Learned
Estimate review-driven hardening when the change is a security gate.
