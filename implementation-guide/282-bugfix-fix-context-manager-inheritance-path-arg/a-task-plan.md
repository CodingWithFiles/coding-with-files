# fix context-manager inheritance path arg - Plan
**Task**: 282 (bugfix)

## Task Reference
- **Task ID**: internal-282
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/282-fix-context-manager-inheritance-path-arg
- **Baseline Commit**: 9ca7520c5d646c8fea864f9a2b7eb34eb4008271
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Close the BACKLOG entry "context-manager inheritance is documented as taking a path and
accepts only a number", and remove its root cause: CwF uses "task path" for two different
things. Fix the vocabulary once, everywhere, so no detritus remains.

**Why (intent):** `workflow-preamble.md` Step 2 runs at the top of every planning and exec
phase of a subtask, and `cwf-new-subtask` loads its parent's constraints the same way. When
the call errors, the parent-context load degrades to nothing, and a subtask planned without
its parent's constraints looks identical to a top-level task. The deeper cause is the term:
the preamble defines a "task path" as the dotted number, while the word reads as a
directory, and callers (Task 265) pass the directory. Pre-release friction item.

**Explicit request:** item 1 of the pre-release shortlist, widened by the owner
(2026-09-23, owner decision, verbatim in intent):
1. Update **the glossary, etc.** to say that **"task-path" is the name** — either all
   directory-hierarchy elements or just the last element, e.g.
   `1-chore-do-some-chore/1.1-bugfix-fix-some-bug-for-the-chore` or
   `1.1-bugfix-fix-some-bug-for-the-chore`.
2. Say that **"task-num" or "task-number" is the dotted numeric** (similar to semver) for a
   task.
3. **Do a full sweep and clean this up**, so the task is finished once and for all instead
   of leaving detritus around.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

### Measured this phase (2026-09-23, baseline `9ca7520c`)
- `context-manager inheritance 275.2` → full parent structural map.
- `context-manager inheritance implementation-guide/275-…/275.2-…` →
  `Error: Invalid task path format: 275.2-chore-…` (exit non-zero).
- Siblings accept **both** forms: `context-manager hierarchy <dir-path>` resolves
  (`Task: 281 (bugfix)`), and `workflow-manager control --task-path=<dir-path>` answers as
  `--task-path=282` does. `inheritance` is the odd one out.
- `workflow-preamble.md` §Task Path Validation defines "task path" as the dotted number —
  the opposite of the owner's definition — and `cwf-new-subtask/SKILL.md:24,74` uses
  `<parent-path>`, defined nowhere.
- Sweep size: `git grep -i -E 'task[-_ ]?path'` over `.cwf .claude t` and the top-level docs
  (JSON excluded) → **345 hits in ~80 files**, in prose, skill placeholders, CLI flags
  (`--task-path=`), Perl variables, test names, and a module name (`CWF::TaskPath`). Each
  hit holds either a number or a directory name, and must be classified by what it holds,
  not renamed mechanically.

## Success Criteria
- [ ] The glossary defines **task-path** and **task-num** as the owner stated them, and every
      other definition of either term in the installed docs agrees with it or cites it.
- [ ] Every documented `inheritance` / `context-inheritance` call site, followed literally,
      yields the parent's structural map for a subtask, and a top-level task still reports
      "no parent tasks found".
- [ ] After the sweep, every use of either term — prose, placeholder, CLI flag, identifier,
      usage text, error message — names what the value actually holds; a re-run of the sweep
      search finds no use that holds the other kind.
- [ ] Every helper interface an operator or skill can call accepts the forms its documentation
      names, and an argument that names no task fails loudly with the argument quoted —
      never an empty result that reads as "top-level" or "no task".
- [ ] Nothing that worked at the baseline breaks: existing callers (skills, hooks, tests,
      adopter-facing flags) still work, or their break is an owner-approved, documented one.
- [ ] Regression tests pin the corrected `inheritance` contract and the full suite passes.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1 h · c Design: 1 h · d Implementation plan: 1 h
- e Testing plan: 0.5 h · f Implementation: 4 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 9.5 h
**Complexity**: Medium (wide, shallow; the classification of each hit is the work)
**Dependencies**: None beyond existing `context-manager`, `CWF::TaskPath`, `CWF::VersionRouter`.

## Major Milestones
1. **Terms defined**: glossary carries both definitions; the preamble's contrary definition
   is corrected.
2. **`inheritance` fixed**: accepts the forms its docs name; the originating defect closed.
3. **Sweep classified**: every hit listed with what it holds and the action taken (rename,
   keep, alias) — recorded, so the sweep is checkable rather than asserted.
4. **Sweep applied and green**: renames done, compat preserved where decided, full suite and
   `cwf-manage validate` pass, hashes updated through the sanctioned path.

## Risk Assessment
### High Priority Risks
- **Risk 1: Interface break.** `--task-path=` is a CLI flag on helpers skills and hooks call,
  and in adopters' muscle memory; `CWF::TaskPath` is a module name other modules `use`.
  Renaming either breaks callers in this repo and downstream.
  - **Mitigation**: Decide per interface (Open Decisions) whether to rename, alias, or keep;
    enumerate every caller before changing any interface; full suite after.
- **Risk 2: Misclassification.** A mechanical rename turns a correct `task_path` (holding a
  directory) into a wrong `task_num`, or the reverse — reproducing the defect in a new place.
  - **Mitigation**: Classify each hit by reading what it holds; record the classification
    (Milestone 3) so review can check it.

### Medium Priority Risks
- **Risk 3: Two-backend drift.** `context-inheritance-v2.0`/`-v2.1` share the argument shape;
  a form accepted by one and not the other re-creates the bug per format.
  - **Mitigation**: Resolve the argument once, before dispatch, if design allows; test both.
- **Risk 4: Widened input, weakened validation.** The preamble's number-only validation exists
  to keep shell-metacharacter input from scripts. Accepting a task-path widens the grammar.
  - **Mitigation**: The accepted task-path grammar is as strict as the number one (anchored,
    no metacharacters); tested with hostile input.
- **Risk 5: Scope overlap.** `detect_version`'s no-task default is owned by the "Status sweep
  picks one aggregator version" BACKLOG entry.
  - **Mitigation**: Rename-only there; its behaviour stays that entry's concern.
- **Risk 6: Review cap.** A wide changeset may exceed the review cap.
  - **Mitigation**: Keep the change shallow; decide in design whether exec review needs to be
    split.

## Dependencies
- None external. Must not absorb or contradict the "Status sweep picks one aggregator
  version…" entry (`detect_version` defaulting).

## Constraints
- Core Perl only; hashed scripts keep recorded permissions (ceiling) after edit;
  `script-hashes.json` updated through the sanctioned path, never smoothed.
- Historical task files under `implementation-guide/` are records, not live surface — out of
  sweep scope (they describe the vocabulary of their time).
- No personal names; British spelling in prose.

## Open Decisions
- **Interfaces that take a number but are named `task-path`** (e.g. `--task-path=282`,
  `cwf-checkpoint-commit {task-path}`): rename to `task-num`, rename with a deprecated alias,
  or accept both forms under the existing name? Which one removes the detritus without breaking
  adopters?
- **Should every task-taking helper accept both a task-path and a task-num?** Siblings already
  do; is that the contract to state, or should each interface take exactly one kind?
- **`CWF::TaskPath` module name**: does it resolve task-paths (name is right) or task-nums, or
  both? Rename, split, or keep?
- **Accepted task-path grammar**: full hierarchy (`1-…/1.1-…`), leaf only (`1.1-…`), with or
  without the `implementation-guide/` prefix, absolute paths? Which are accepted, and how is each
  validated?
- **Where the `inheritance` argument is resolved**: the trampoline before version dispatch, or
  each backend? Is there a shared resolver the siblings already use?
- **Term for "either"**: do skills need a word for "a task-path or a task-num" (e.g. a task
  reference), or does every call site name one kind?

## Decomposition Check
- [ ] **Time**: ~1.5 days — under a week.
- [ ] **People**: One.
- [x] **Complexity**: Three concerns — vocabulary/docs, the `inheritance` fix, and interface
      renames with compat.
- [ ] **Risk**: Interface break is the risk, but it is managed by enumeration, not isolation.
- [x] **Independence**: The `inheritance` fix could ship alone; the sweep depends on the
      definitions.

2 of 5 signals triggered. **Recommendation: do not decompose.** The owner asked for the job to
be finished once rather than in pieces, the concerns share one set of definitions, and splitting
would reintroduce the interim state where the definitions and the code disagree. Revisit at
design if the interface-rename decision turns out large, or if exec review exceeds the cap.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four success criteria met; see `j-retrospective.md`. Scope grew at planning to include
D13 (one branch producer) and D14 (dead-code removal), both owner decisions.

## Lessons Learned
Each plan was amended once with the owner's plan-review decisions. The "sweep classified"
milestone paid off: it made the sweep a checkable count.
