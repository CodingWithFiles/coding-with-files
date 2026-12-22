<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 333
     Window start: 9804671588d55e70299cfc9d6b67213519d83114   Run key: 9804671588d5-1797941194
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — important; Validate::Templates added to the list; the accepted cases run the real helper with the templates present (Correct)
- misalignment-2: applied — minor; same fix as improvements-1 (Efficient)
- misalignment-3: applied — minor; the step names phase_letter_of, letter_family, round_phase and preserved_rel (Simple)

Misalignment review of `./implementation-guide/333-bugfix-closure-gate-bypassed-without-checkpoint-commit/d-implementation-plan.md` (implementation), round 1.

**What I checked**
- The plan as it stands, plus the small post-closure edits to b- and c- shown in the changeset.
- The alignment set: 18 entries, `dropped: 0`, `defects: 1`. The defect is central-template-pool's truncated `applies-when`. No workflow-file template or phase set changes here, so it does not affect this review. I judged the plan against these entries:
  - `.cwf/docs/glossary.md`
  - `.cwf/docs/conventions/hash-updates.md`
  - `.cwf/docs/conventions/standing-requirements.md`
  - `docs/conventions/design-alignment.md`
  - `docs/conventions/git-path-output.md`
  - `docs/conventions/perl.md`
- Code read by inspection; nothing was run. In `.cwf/lib/CWF/`: `Seal.pm`, `Privacy.pm` (`verify_running`), `Common.pm`, and the relevant parts of `TaskState.pm`, `TaskLayout.pm`, `TaskPath.pm`, `WorkflowFiles.pm` and `PhaseSetHistory.pm`. Also `cwf-privacy-check`, `cwf-checkpoint-commit`, `control` and INSTALL.md § 4.
- The prior-phase report. Its marker names misalignment, design. Both of its findings are applied: `commit_closed_refusal` returns closure's (cause, route) pair, and INSTALL.md § 4 is in scope. Neither is re-raised.
- I did not read the per-file source histories. My findings rest on the current code.

**Aligned**
- The `_git` options extend the existing wrapper. `capture_cmd` already supports `stdin`, so passing it through is reuse.
- `_masked_same` generalises `_j_masked_same`. `review_record_masked` accepts any letter a-j.
- The untracked rule is extracted from `changed_since` rather than copied.
- `verify_squash`, `keeps_rounds` and `checkpoint_stem` are reused as they are.
- The hook part name, slot, template copy and manifest key follow `docs/conventions/design-alignment.md` and the privacy part.
- Path reads use `-z`.
- Hashes are refreshed in the same commit as each edit.
- The b- and c- edits agree with each other and with this plan.

## Findings

1. **The `verify_running` module list omits `CWF::Validate::Templates`, which the judgement loads lazily**
   Where: Step 5, first item ("every module the judgement loads lazily (`Seal PhaseSetHistory TaskState TaskLayout TaskPath Versioning Backlog DirWalk GitHooks`)").
   What is wrong: the call path is `task_context` → `seals_judge` → `CWF::TaskPath::detect_format` → `_layout_names('2.1')` → `CWF::TaskLayout::version_vocabulary` → `V21::pool_linked_names` → `CWF::WorkflowFiles::pool_linked_names_from_dir`. That last sub does `require CWF::Validate::Templates` at `.cwf/lib/CWF/WorkflowFiles.pm:529`, outside its `eval`. No listed module, nor `CWF::Privacy`, loads it. After `verify_running`, its `@INC` hook dies on any `.cwf/lib` module not already loaded. The plan's outer `eval` then turns that die into a refusal, so every checkpoint commit of a reviewed phase would be refused, including `cwf-checkpoint-commit`'s own.
   Fix: add `CWF::Validate::Templates` to the list. The accepted-checkpoint cases in `t/commit-closure.t` must run the real helper with `verify_running` active and `.cwf/templates` present in the fixture. Without the templates, the type directory's `opendir` fails first and the lazy load is never reached, so the test would pass while the real install fails.
   Grade: Correct, important

2. **`commit_closed_refusal` rebuilds the HEAD context that `phase_close_state` already holds**
   Where: Step 2, last item (`task_context` at HEAD for the start), and Step 3 (`phase_close_state` calls it).
   What is wrong: `phase_closed` already builds `task_context($task, start => 0)`, which `phase_close_state` inherits. That includes the `_origin` history replay and the seal-log read. Calling `commit_closed_refusal($task, $letter, $sha)` then repeats both, only to get the start. c-'s Constraints say a `control` call pays one `task_context_at` and one end-mode `closure`; this adds a second full HEAD context.
   Fix: let `commit_closed_refusal` take an optional existing context (for example `ctx => $ctx`) and fill in only the missing start with `$ctx->{baseline} //= start_of($ctx, $level)`. `_on_parent_walk` already uses that pattern. The hook, which has no context yet, still builds one.
   Grade: Efficient, minor

3. **The checkpoint step does not name the existing owners of the stem-to-round mapping and the review-directory layout**
   Where: Step 4, "Checkpoint" item ("the letter by the stem", `<family>-reviews/<round phase>/`).
   What is wrong: both facts already have one home. `CWF::WorkflowFiles::phase_stem_of` and `phase_letter_of` read a phase file name. `CWF::TaskState::letter_family` and `round_phase` give the family and round phase. `CWF::Common::preserved_rel(family => ..., phase => ...)` composes the directory, and its comment says the layout is spelled there so it keeps one home. As written, the step invites a second hand-built composition in `CWF::Seal`.
   Fix: name these functions in the step. Take the letter from the matching file name in the object's tree, and the review directory from `preserved_rel`. `CWF::TaskState::stem_round` is not a fit, because it reads the format from the working tree.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 3
summary: the commit helper's verified-module list omits the template validator that format detection loads lazily, so every reviewed checkpoint commit would be refused; the closed reading also builds the task's HEAD context twice, and the review-directory path should come from its existing shared helper
```