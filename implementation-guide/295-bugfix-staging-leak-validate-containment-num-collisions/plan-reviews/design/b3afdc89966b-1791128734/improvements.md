<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 295
     Plan revision: b3afdc89966b4c84af575db5185c00a81a15c57c   Run key: b3afdc89966b-1791128734
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 drop the END block entirely: applied — no exit-time cleanup; the private index is unlinked-then-copied at the start of the next run instead.
- 2 note containment unspecified: applied — one sibling `_run_note`, gated on `%validator_ok`.

**Inputs.** I read in full the plan (`c-design-plan.md`) and both written prior files, `a-task-plan.md` and `b-requirements-plan.md`. I also read `prior_lens_review` in full: its marker names the improvements lens for the requirements plan. All three of its findings show as applied in the current plans: the private index (D1), the merged validator requirement, and the dropped branch-collision check. `prior_round_lens_review` and `plan_change_committed` are none, since this is the first round. `plan_change_worktree` was not supplied because the file is untracked. I did not read any `plan_source_history`, because nothing in this lens depends on how those files changed. Entry #2 was refused by the caller ("path shape"), and this lens did not need it.

I checked the plan against the code in three files: `.cwf/scripts/command-helpers/security-review-changeset` (lines 266–293, 437–477 and 1525–1544), `.cwf/scripts/cwf-manage` (lines 25–44 and 818–1163), and `.cwf/scripts/command-helpers/template-copier-v2.1` (`settle_destination`, `construct_destination` and `main`). I also checked `CWF::TaskPath::resolve_any` and `enumerate_tasks`.

**Findings**

1. **D1 converts the END block into an `unlink`, but the END block can be removed entirely.** Today the END block (`security-review-changeset:284-293`) exists only to undo the live-index `add -N`. Under D1 nothing needs undoing, and D1 already concedes that a leftover private index "is harmless and is overwritten by the next run". Keeping an END block for the `unlink` keeps four other things alive:
   - the `$MAIN_PID` guard;
   - `@UNTRACKED_TO_RESET`;
   - the 18-line rationale comment;
   - `git_check`'s warning comment about the guard (lines 1536–1539).

   It also forces D1's argument for rejecting `File::Temp`.
   - **What to do:** delete the END block, `$MAIN_PID`, `@UNTRACKED_TO_RESET` and the `git_check` comment. Write the private index to its fixed per-step scratch name and leave it there.
   - **Trade-off:** one index-sized file stays in the per-task 0700 scratch directory until the next run of that step. That directory already keeps the per-step `.out` changeset files. In return there is no exit-time code path at all, which suits an R3 (Simple) bugfix, and a future fork site in the script has no guard to remember.

2. **D2 makes each advisory note contained, but does not say how, and the obvious reading repeats the pattern D2 rejects for validators.** D2 says "A note that dies costs its line plus one stderr line (phase-baseline precedent)". That applies to roughly six note blocks (`cwf-manage:1013-1019` and `1063-1132`). The precedent at `cwf-manage:941-960` is a hand-written `eval`, rethrow, `_error_line` and stderr block. Copying it per note gives six copies of the same lines, which is what D2 itself rejects as "eleven copies of the same eight lines".
   - **What to do:** name one mechanism. Either a small sibling of `_run_validator` (label plus coderef, returning nothing, writing the stderr line), or a single `eval` around the whole notes section.
   - **Trade-off:** the single `eval` is the smaller change, but one faulty note drops the notes after it. The helper keeps every other note, at the cost of one more sub. I would take the helper, since `_run_validator` already establishes the shape.

**Weighed and not raised:**
- **Keeping `use CWF::Validate::Security` at compile time.** This would drop the `require` moves in `fix-security` and `_manifest_records` and the "_manifest_records succeeded" arm of the reader gate. It loses on two counts: FR2 explicitly puts a Security load failure in scope, and a compile-time failure would stop every other validator from reporting.
- **Reusing `resolve_any` for D3.** Its ambiguity and fail-closed handling do not express FR7's re-run exemption or FR6's naming of the unreadable path. One `enumerate_tasks` walk inside the copier, as D3 has it, is the smaller option.

D3, D4, the scratch-dir move and the `require` conversion are otherwise minimal, and they reuse existing code: the `internal-error` shape, `_error_line`, `rethrow_if_broken`, `enumerate_tasks`, `diag_path`, and `exit 2`.

```cwf-review
state: findings
summary: the staging-leak fix keeps an exit-time cleanup block, fork guard and comments only to delete a scratch index the design already calls harmless to leave; advisory-note containment is unspecified and risks six hand-copied evals the design rejects for validators
```