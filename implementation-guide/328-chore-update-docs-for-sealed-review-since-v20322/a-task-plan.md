# Update docs for sealed review since v2.0.322 - Plan
**Task**: 328 (chore)

## Task Reference
- **Tracker ID**: internal-328
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/328-update-docs-for-sealed-review-since-v20322
- **Baseline Commit**: 788ddfac3bc1deb9cd15d40964c3b6f525138163
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Update docs for sealed review since v2.0.322

**Why (intent):** Tasks 324–327 replaced how CwF reviews and closes phases (git seal
commits, a chain start derived from history, a reviewed j-, agent close at the round
limit), but much of the documentation still describes the pre-seal mechanisms. Agents
follow skill and agent prose literally, so stale steps send them into refusals. Adopters
upgrading from v2.0.322 get no warning that their first task's start is refused, and they
still read about a closure waiver that no longer exists. The next release should not
ship that.

**Explicit request:** "do everything in those lists except for `cwf-claude-settings-merge:115
still grants routes for the deleted cwf-record-code-review-disposition.` in a new chore
task", plus the owner's answer to the scope question: "Include all 1–7" (the extra
audit items E1–E7 below). The lists, from the three-way docs audit of
`v2.0.322..788ddfac`, are:

*Ship-blocking*
- S1. `INSTALL.md` Upgrading: no upgrade note. After upgrading, the first task's start,
  and the start after a fresh clone or a host squash-merge, is refused ("its checkpoints
  branch has no seal (made before seals)", `Seal.pm:603`). The owner must run
  `! cwf-seal waive <num> start --start=… --end=…`.
- S2. Dead "closure waiver" text: `INSTALL.md:225-227`, `:510-518`; `cwf-manage` output
  (`:1168`), header and POD; the glossary entry "closure waiver (migration)".
- S3. Exec skills (`cwf-implementation-exec`, `cwf-testing-exec`):
  - "Stage … any changed files": wrong now, because closure refuses work that no seal covers.
  - The "Alt: return to …" routes: they now hit the already-closed refusal.
  - "Checkpoint anchor does not advance": the anchor is no longer written.
  - `**State**` section and on-main instructions: written as current, but only v2.1 uses them.
  - "Untracked files excluded": wrong, closure refuses on untracked files.
  - "Exit 3 or 4 (testing-exec only)", "a round in which **no** lens recorded…",
    "Do NOT block on `findings` … user decides", "prose after the round" (f-/g- files
    are not in the exec chain), "result recorded in f-/g-".
  - `cwf-testing-exec:16` "the anchor knows it": the lens set is enforced when a seal is judged.
- S4. Plan skills (requirements, design, implementation) cite the removed
  `post-round-change` refusal, and they have no `cwf-seal work` step before a round.
- S5. The five `cwf-plan-reviewer-*` agents describe the old window ("last reviewed end
  or the phase's anchor … can hold code"). The window now runs from the tip seal to HEAD
  and covers the a–e phase files only.

*Wrong, nobody stuck*
- W1. Baseline Commit described as the chain start: `cwf-new-task` (:95-96),
  `cwf-new-subtask` (`--baseline-commit`), `security-review.md` (:50, :207-214, :481).
- W2. `security-review.md`:
  - The example output and the `credited` reasons are v2.1 only.
  - :561 says the range is printed before the waiver is written; it is printed after. The same applies to glossary :1719.
- W3. glossary:
  - "plan chain is b–e": it is b, c, d, though its work under review is a–e.
  - The checkpoints branch is "for reference and audit only": the start verification now needs it.
  - The round limit resets only on a waiver: a start seal resets it too.
- W4. `versioning-standard.md`: the retrospective sequence leaves out the j- privacy round and the squash refusal; :51 `max_review_rounds` stems leave out `retrospective`.
- W5. `session-hygiene.md`: :167-169 describes the removed `review_runs_unaccounted` report, and :44-47 the v2.1 in-file lens sections.
- W6. `wf-phase.md:42-50`: describes a sidecar review-reports file that no code writes.
- W7. `checkpoint-commit.md`: gives an old step order and does not mention the already-closed refusal.
- W8. `retrospective-extras.md:31` lists only d-, f- and g- for `--workflow`.
- W9. `alignment-review.md:226` says "no baseline commit"; it should name the derived start.
- W10. `cwf-delete-task` does not say that seal and `cwf-seal work` commits count as unmerged work.

*Missing for adopters*
- M1. Retired keys `workflow.closure.refuse-on-states`, `preserve-cutover-task` and
  `round-binding-cutover-task` have no "Retired" entry in `CWF-PROJECT-SPEC.md`, and
  validate gives no notice for them.
- M2. `cwf-seal`, owner-only `waive`, is missing from `COMMANDS.md` and the README.
- M3. `cwf.reviewSigning` is documented only inside `security-review.md`; there is no `INSTALL.md` step.
- M4. `phases/retrospective.md` does not say that j- is reviewed.
- M5. The README features list and the CLAUDE.md architecture overview do not mention sealed review.

*Code leftovers*
- C1. `TaskState.pm`: the comment at :1690 names `review_runs_unaccounted`; the POD at :3204-3205 says a Re-review record lets one more round open.
- Excluded by the owner: `cwf-claude-settings-merge:115` (routes for the deleted
  `cwf-record-code-review-disposition`).

*Extra audit items (owner: include all)*
- E1. `security-review.md:1182`, and the `cwf-checkpoint-commit` warning text it
  mirrors (:121-124, :270-271): "a bad `**State**` line reads the lens as unreviewed".
  This holds for v2.1 only.
- E2. `security-review.md:734` `{phase_stem}` list leaves out `retrospective`.
- E3. `checkpoint-commit.md:151`: the manual subject must be exact, and Task 327's subject read-back is undocumented.
- E4. The glossary "squash commit" entry does not say it is the next task's chain start, or what it must satisfy.
- E5. The plan-reviewer agents' `plan_change_*` inputs are not labelled v2.1 only.
- E6. The glossary index lacks `code-review waiver`, `owner route` and `over-cap halt`.
- E7. `stop-hooks-framework.md` (:153-156, :261) says "ten" reviewers and gives a
  5-name changeset matcher. Privacy reviewers have existed since Task 317.

<!-- Useful? and Existing code touched: see `planning.md`, "Objectives prompt".
     Leave the Explicit request line as written; answer each item below it. -->
**Useful?** Yes. The cost is one docs task of a few hours. The alternative is a release
whose skills send agents into refusals (S3–S5) and whose install guide leaves the first
upgraded task stuck with no route (S1).
- Ship-blocking S1–S5: each one is a refusal or a dead end that an agent or adopter hits
  in normal use.
- Wrong W1–W10: readers act on false explanations. The cost is later confusion, not a
  stuck run.
- Missing M1–M5: adopters cannot find the owner's routes or the signing option, and
  removed keys go silently ignored.
- Code leftovers C1: misleading comments for the next maintainer. Cheap to fix.
- Extra E1–E7: same classes as above. E6 and E7 predate the release; the owner chose to
  include them.
**Existing code touched:**
- `.claude/skills/` (exec, plan, new-task, new-subtask, delete-task) and
  `.claude/agents/cwf-plan-reviewer-*.md`.
- Under `.cwf/docs/`: skills, glossary, abstractions, conventions, and workflow docs.
- `INSTALL.md`, `COMMANDS.md`, `README.md`, `CLAUDE.md`, `CWF-PROJECT-SPEC.md`.
- Message text and comments in `.cwf/scripts/cwf-manage`,
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit` and `.cwf/lib/CWF/TaskState.pm`.
- `CWF/Validate/Config.pm`, if M1 gets a validate notice.
- `.cwf/security/script-hashes.json` for every hash-tracked file edited.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] An agent following any phase skill or plan-reviewer agent in a v2.2 task meets no
      instruction that the closure gate, `cwf-checkpoint-commit` or `cwf-seal` contradicts.
- [ ] An adopter upgrading from v2.0.322 can read, before their first task, that its
      start will be refused, and which owner command clears it.
- [ ] No live doc, script message or comment describes a removed mechanism as current:
      the Review Anchor writer, the `closure:` waiver, `post-round-change`,
      `review_runs_unaccounted`, the Baseline Commit as chain start, or a sidecar
      review-reports file. v2.1 paths are labelled as v2.1.
- [ ] Every item S1–S5, W1–W10, M1–M5, C1 and E1–E7 is fixed or has a recorded owner
      decision. The one item the owner excluded is left untouched.
- [ ] The test suite and `cwf-manage validate` are green.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.4 h · b Requirements: 0.4 h · c Design: n/a · d Implementation plan: 0.6 h
- e Testing plan: 0.3 h · f Implementation: 3.0 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.3 h · **Total**: 5.5 h
**Complexity**: Medium (wide, shallow: ~30 files, each fix small, every claim to be
checked against code)
**Dependencies**: The code at 788ddfac as ground truth; the three audit reports, whose
content is restated in the Goal.

## Major Milestones
1. **Agent-facing prose fixed**: skills and agents (S3–S5, W1, W10, E5).
2. **Reference docs fixed**: `.cwf/docs` (W2–W9, E1–E4, E6, E7), plus the code comments and
   message text (S2 script part, C1, E1 code part).
3. **Adopter docs**: INSTALL, COMMANDS, README, CLAUDE.md and the spec (S1, S2, M1–M5).
4. **Verified**: re-grep for the removed terms comes back clean, suite and validate green.

## Risk Assessment
### High Priority Risks
- **Risk 1: A fix restates the audit's claim and the claim is wrong.** The audits were
  model output, and I have spot-checked only four.
  - **Mitigation**: check each item against the code it cites before editing. An item
    the code refutes is recorded as "not a defect", not edited.
- **Risk 2: Deleting v2.1 text breaks adopters whose in-flight tasks are still v2.1.**
  The v2.1 readers were kept on purpose.
  - **Mitigation**: label v2.1 paths as v2.1 rather than deleting them, unless the code
    path itself is gone.

### Medium Priority Risks
- **Risk 3: The skill files under `.claude/skills/` cannot be written from the sandbox**
  (they are deny-listed for writes).
  - **Mitigation**: write to them outside the sandbox through the permission gate, or
    give the owner one `!` line. Find out early in f-.
- **Risk 4: Hash churn.** Every edited tracked file needs its sha256 recorded.
  - **Mitigation**: use the existing hash-update helper; run validate at each
    milestone.
- **Risk 5: Size.** ~35 items over ~30 files may exceed the review cap.
  - **Mitigation**: commit the work in milestone-sized seal ranges.

## Dependencies
- Nothing outside this repo. No other task depends on this one, except that the next
  release should wait for it.

## Constraints
- Docs and message text only, plus M1's possible validate notice. No behaviour change.
- British spelling in prose; CwF terms as the glossary defines them.

## Open Decisions
- M1: should retired `workflow.closure.*` keys get a `cwf-manage validate` notice (a code
  change to the retired-keys list), or only a spec "Retired" entry and a CHANGELOG note?
- W2 (glossary :1719 and `security-review.md:561`): correct the docs to "printed after
  writing", or change `cwf-seal` to print the range before writing? The second is a
  behaviour change.
- S3, S5, E5: how should v2.1-only instructions be labelled? Options: inline "v2.1 only",
  move them under a v2.1 heading, or point to the deprecated procedure in `plan-review.md`.
- E6: what should the three glossary entries say? Their wording has to come from the
  code that uses each term.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No, about 5.5 h.
- [ ] **People**: Does this need >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No. It is one concern: make the docs match
      the sealing code.
- [ ] **Risk**: High-risk components that need isolation? No. Docs only.
- [x] **Independence**: Can parts be worked on separately? Yes, by file group. But each
      part is small, and splitting would multiply review rounds.

One signal triggered; no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All four milestones met: every audit item (S, W, C, M and E1–E7) fixed after checking it against the code, none refuted. 1.4 active hours against 5.5 estimated.

## Lessons Learned
The estimate assumed one person reading ~30 files serially; parallel agents, each item checked against code first, cut that by about three quarters.
