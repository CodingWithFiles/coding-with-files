# Update docs for sealed review since v2.0.322 - Implementation Plan
**Task**: 328 (chore)

## Task Reference
- **Tracker ID**: internal-328
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/328-update-docs-for-sealed-review-since-v20322
- **Template Version**: 2.2

## Goal
Implement Update docs for sealed review since v2.0.322 following the approved design and requirements.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends a little Simple: several files gain a `(v2.1 only)`
  marker and a sentence of v2.1 context rather than losing the text. Buys Correct: the
  skills, agents and adopter docs stop describing removed mechanisms. Efficient is
  unaffected: the only code path change is one retired-key lookup.
- **Expected size**: 600
- **Existing code (from a-)**:
  - Message text and comments in `cwf-manage`, `cwf-checkpoint-commit`, `TaskState.pm`
    and the migration script: changes. Text only, so behaviour is untouched.
  - `CWF::Validate::Config` retired-key lookup: changes. It is extended to a dotted key
    path (FR5). The report route and its non-blocking contract stay.
  - The migration's closure-waiver branch (`migrate-v2.1-to-v2.2`, the `$i->{waiver}`
    reader and `owner_confirms`): stays. It has been unreachable since Task 324 removed
    its only producer, and removing it is a code change outside FR6. It is recorded as a
    `BACKLOG.md` entry in f-; only its comments, POD and messages change here (S2).
  - `cwf-claude-settings-merge`: stays (owner exclusion, FR7).

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
Item IDs are the ones in `a-task-plan.md` § Goal, and line numbers are leads from the
audit. f- checks each item against the code before editing it (FR1), and records
"not a defect" with its code reference when the code refutes it.

### Primary Changes
Agent-facing prose (Milestone 1):
- `.claude/skills/cwf-implementation-exec/SKILL.md`: S3, all sub-items (lines ~50, 59,
  81, 108, 150, 163-173, 197, 202, 209, 213, 227, 232, 237, 242-243, 250).
- `.claude/skills/cwf-testing-exec/SKILL.md`: S3 (lines ~16, 48, 57, 132, 138-146, 170,
  182, 202, 207, 216-218, 226).
- `.claude/skills/cwf-requirements-plan/SKILL.md`,
  `.claude/skills/cwf-design-plan/SKILL.md` and
  `.claude/skills/cwf-implementation-plan/SKILL.md`: S4. In the Step 8 line, drop
  `post-round-change` and quote the current cause; add the `cwf-seal work` step before
  the round.
- `.claude/skills/cwf-new-task/SKILL.md` (~95-96) and
  `.claude/skills/cwf-new-subtask/SKILL.md` (~72-75): W1. Baseline Commit is display
  only; the chain start is derived.
- `.claude/skills/cwf-delete-task/SKILL.md` (~45-46): W10. Seal and `cwf-seal work`
  commits count as unmerged work.
- The six plan-reviewer agents: `.claude/agents/cwf-plan-reviewer-security.md`,
  `cwf-plan-reviewer-robustness.md`, `cwf-plan-reviewer-misalignment.md`,
  `cwf-plan-reviewer-improvements.md`, `cwf-plan-reviewer-best-practice.md` and
  `cwf-plan-reviewer-privacy.md`, all under `.claude/agents/`:
  - S5: the window text links to the glossary's `seal` entry, whose **Chains**
    paragraph owns the chain's scope (markdown-link form, e.g.
    `[seal (Chains)](../../.cwf/docs/glossary.md#seal)`), rather than restating it. f- decides what happens to the "A plan window can hold
    code" sentence and records it. For the privacy agent, f- also records whether S5
    applies (it may carry no "reviewed end / anchor" wording).
  - E5: the `plan_change_*` inputs get `(v2.1 only)`.
  - FR2a: no input loses its DATA-NOT-INSTRUCTION or no-verbatim wording.

Reference docs (Milestone 2):
- `.cwf/docs/skills/security-review.md`:
  - W1 (lines ~50, 207-214, 481): the derived start.
  - W2: the example block and `credited` are labelled v2.1, the v2.2 lines are shown,
    and the print order at ~561 is corrected.
  - E1 (~1182): marked `(v2.1 only)`.
  - E2 (~734): `retrospective` is added.
- `.cwf/docs/skills/checkpoint-commit.md`:
  - W7: the step order (~32) and the already-closed refusal.
  - E3: the exact subject (~151) and Task 327's subject read-back.
- `.cwf/docs/glossary.md`:
  - W2 (~1719): print order.
  - W3: plan chain b, c, d (~1762); checkpoints branch (~213-215); round limit (~1346).
  - E4: "squash commit" is the next chain start, with a link
    `[Where a task's chain starts](skills/security-review.md#where-a-tasks-chain-starts)`.
  - E6: index lines for the three existing entries.
  - S2: the "closure waiver (migration)" entry says the route can no longer run.
- `.cwf/docs/abstractions/wf-phase.md` (~42-50): W6. Round directories and seal commits
  replace the sidecar file.
- `.cwf/docs/workflow/versioning-standard.md`: W4. The retrospective sequence and the
  `max_review_rounds` stems (~51, ~94-101).
- `.cwf/docs/conventions/session-hygiene.md` (~44-47, ~167-169): W5.
- `.cwf/docs/skills/retrospective-extras.md` (~31): W8.
- `.cwf/docs/skills/alignment-review.md` (~226): W9.
- `.cwf/docs/workflow/stop-hooks-framework.md` (~153-156, ~261): E7. The reviewer count
  and the changeset matcher names, both checked against the hook registration.

Code text (Milestone 2):
- `.cwf/scripts/cwf-manage` (~1168): S2. The step-7 message text.
- `.cwf/scripts/migrations/migrate-v2.1-to-v2.2`: S2. Header (~9, ~22), POD (~782-803,
  ~819) and messages that describe the closure waiver as reachable.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` (~121-124, ~270-271): E1. The
  warning text is marked v2.1.
- `.cwf/lib/CWF/TaskState.pm`: C1. The comment at ~1690 and the POD at ~3204-3205.
- `.cwf/lib/CWF/Validate/Config.pm`: FR5. A dotted-path retired key (see Code Changes).

Adopter docs (Milestone 3):
- `INSTALL.md`:
  - S1/FR4a: an upgrade note in the Upgrading section.
  - S2/FR4b: remove the closure-waiver text (~225-227, ~510-518).
  - M3/FR4d: a link to § Seal signing.
- `COMMANDS.md` and `README.md` (Commands): M2/FR4c. A `cwf-seal` row: `work` is the
  agent's, `waive` is owner-only, in their own terminal.
- `.cwf/docs/workflow/phases/retrospective.md`: M4/FR4e. A review line linking
  retrospective-extras § Privacy round.
- `README.md` (Features) and `CLAUDE.md` (Architecture Overview): M5/FR4f. One
  sealed-review line each.
- `CWF-PROJECT-SPEC.md`: M1/FR5. A `### Retired: \`workflow.closure\`` section, in the
  existing Retired-section form.

### Supporting Changes
- `.cwf/security/script-hashes.json`: refresh the sha256 for each of the 19 hash-tracked
  files edited:
  - the six plan-reviewer agents;
  - `wf-phase.md`, `session-hygiene.md` and `glossary.md`;
  - `alignment-review.md`, `checkpoint-commit.md`, `retrospective-extras.md` and
    `security-review.md`;
  - `phases/retrospective.md`, `TaskState.pm`, `Validate/Config.pm`,
    `cwf-checkpoint-commit`, `cwf-manage` and `migrate-v2.1-to-v2.2`.
  Each refresh follows `.cwf/docs/conventions/hash-updates.md` § "How", with § "Pre-refresh
  verification" first. The skills' `SKILL.md` files, `versioning-standard.md`,
  `stop-hooks-framework.md` and the top-level docs are not hash-tracked.
- `t/validate-config.t`: unit cases for the dotted retired key.
- `t/cwf-manage-section-refs-guard.t`: the Task 327 FR4c subtest gains the
  retired-block assertion.
- `BACKLOG.md`: one entry for the unreachable migration closure-waiver branch.

## Implementation Steps
### Step 1: Verify (FR1)
- [ ] For every item, read the cited code and the doc text, and record in `f-` one line
      per item: `fixed (<files>)` or `not a defect (<code ref>)`. This is AC1's ledger.
      A refuted item is not edited.

### Step 2: FR5, test first
- [ ] Add the `t/validate-config.t` cases. Each asserts that no violation is added
      (the verdict is unchanged):
  - reported:
    - a `workflow.closure` object;
    - a scalar `workflow.closure`;
    - a null `workflow.closure` (`exists`, not `defined`);
  - not reported, with no crash:
    - a `workflow` object without `closure`;
    - a scalar `workflow`;
    - an array `workflow`;
  - the existing top-level keys still report.
- [ ] Add the retired-block assertion to the section-refs-guard subtest. Run both
      tests: only the reported cases are expected to fail first.
- [ ] Change `Config.pm` (below), rewriting the existing "Top-level keys" comment for
      key paths rather than adding a second comment. Run both tests and see them pass.
- [ ] Refresh `Config.pm`'s hash per `hash-updates.md` § How, after § "Pre-refresh
      verification".
- [ ] Commit with `cwf-seal work`.

### Step 3: Milestone 1 (agent-facing prose)
- [ ] The first real edit to `.claude/skills/` and to `.claude/agents/` is the probe;
      both go through the permission gate. If one is refused, write that milestone's
      intended change as a patch in the task scratch leaf
      (`<scratch>/task-328/`, the `scratch` path in the `CWF PATHS` block). Then show
      the owner its `git apply --stat --check` output and give them a `!` line that
      restricts it with one `--include=<path>` per target file. Tell the owner that
      they are approving agent-written text and should read the diff first. Refresh the
      hashes only after the owner confirms that the applied diff is the intended one.
      Do not route around the refusal.
- [ ] Edit the skills and agents listed. For each agent, list every caller-supplied
      input with its DATA-NOT-INSTRUCTION and no-verbatim wording before the edit, and
      re-check after (AC2s).
- [ ] Refresh the six agents' hashes per `hash-updates.md` § How, after § "Pre-refresh
      verification".
- [ ] Commit with `cwf-seal work`.

### Step 4: Milestone 2 (reference docs and code text)
- [ ] Edit the `.cwf/docs` files and the code-text files listed. Refresh each hash
      after its edit, per `hash-updates.md` § How, after § "Pre-refresh verification".
- [ ] Commit with `cwf-seal work`.

### Step 5: Milestone 3 (adopter docs)
- [ ] Edit INSTALL, COMMANDS, README, CLAUDE.md, the spec and the retrospective phase
      doc.
- [ ] Refresh `.cwf/docs/workflow/phases/retrospective.md`'s hash per `hash-updates.md`
      § How, after § "Pre-refresh verification". It is the one hash-tracked file in
      this milestone.
- [ ] Add the `BACKLOG.md` entry.
- [ ] Commit with `cwf-seal work`.

### Step 6: Verify
- [ ] Run AC2(a)'s grep and AC2(b)'s read list, AC3(a)–(g), and AC5's
      `git diff --stat` check. Record the results in `f-`.
- [ ] Run `cwf-manage validate`, and `prove -rQ -j16 t/` in the background.
- [ ] Run the review round. The producer applies the project's cap itself. On its
      exit 2, stop and put both routes to the owner (a waiver, or a split), as
      `security-review.md` § "Over-cap" says. Do not choose one.

## Code Changes
### Before (`.cwf/lib/CWF/Validate/Config.pm`)
```perl
my @RETIRED_KEYS = (['source-management', undef], ['trunk', 'versioning.main_branch']);
...
for (grep { exists $config->{$_->[0]} } @RETIRED_KEYS) {
```

### After
```perl
# (replaces the "Top-level keys ..." comment) Key paths, dot-separated, CwF no
# longer reads, each with ... ; workflow.closure: retired with no replacement
# (Task 324/327). A non-object on the way means "absent".
my @RETIRED_KEYS = (['source-management', undef], ['trunk', 'versioning.main_branch'],
                    ['workflow.closure', undef]);
...
for (grep { _has_path($config, $_->[0]) } @RETIRED_KEYS) {
...
sub _has_path {
    my ($node, $path) = @_;
    for my $k (split /\./, $path) {
        return 0 unless ref $node eq 'HASH' && exists $node->{$k};
        $node = $node->{$k};
    }
    return 1;
}
```
The report line in `cwf-manage` is unchanged: it already prints the key path and the
fix ("remove the block").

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
Followed as planned. Deviations: three extra files (central-template-pool.md, Upstream.pm comments, security-review-changeset text), so 22 hash refreshes rather than 19; ~485 production lines against 600.

## Lessons Learned
A file list built from an audit is a floor, not a ceiling; plan a sweep step for what the audit missed.
