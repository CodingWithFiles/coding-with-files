<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 322
     Window start: 96873a9b41d5a8b3bcd183379968e495d3d2a933   Run key: 96873a9b41d5-1796901710
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: no — the findings are leftovers of the removal (a fixture, a stale name, a hand-copied command) and two pass 1 slips in the oversize refusal and the set-aside frame; none questions the design, which pass 2's planning already reversed; reversal: none
- improvements-1: applied — minor; TC-15's rest fixture becomes a `blank` record; the `restore` allowed case in t/trust-files.t is removed.
- improvements-2: applied — minor; `privacy_fix` passes only `reason`, `key` and `not_latest`.
- improvements-3: applied — minor; the latest-round branch ends with the owner-choice pointer and says only to name the breach record (the window form); the doc and the two skills link to the procedure instead of spelling the command.

## Improvements review: implementation-exec (Task 322)

I read the whole changeset, then checked each new helper and string against what was already in the codebase.

Most of the changeset reuses existing code:
- `unlink_guarded` is the existing `_unlink_guarded` made public. It is not a new sweep.
- `run_record_names()` is the one list of run-record names. The probe exclusion, `run_record_denies()`, `_is_run_record_file` and the history scrub are all built from it. TrustFiles keeps its own copy because the hook does not load TaskState, and `t/trust-files.t` checks that copy against the list. This is the same arrangement the owner-route names already use.
- `context_block_records` splits the existing renderer in two, so the size check and the writer render the same lines.
- `up_source_of` turns an existing test fixture into a parameterised one instead of copying it.
- Moving the block-only check before `git apply` removes the old `-s && !block_only` guard.

Three things are not on the findings list:
- `private_findings` has only one caller now (`discard_plan`). The waiver closure's privacy check (pending Steps 2.3–2.6) is planned to use it. If those steps don't, fold it back into `discard_plan`.
- The four `rest-*` denies in `.claude/settings.json` protect nothing now. They are already recorded as the owner's step.
- Outside this lens: `checkpoint-commit.md`, the glossary and both exec skills describe behaviour that is not in the code yet: the waiver of a round with no record, `record-deleted`, and the "covered by the owner's waiver" lines. The f- file says this is deliberate.

## Findings

1. **Test code from the removed rest route is still there**
   - `t/security-review-changeset.t` TC-15 (around lines 2637 and 2643) still creates a `rest-abcabcabcabc-1700000000` file and checks it appears in the changeset ("and its rest detail").
   - FR5's acceptance criterion says nothing under `t/` names `rest-<run-key>`. The f- file's Pass 2 § 2.2 says the FR5 grep finds the rest route only in `.claude/settings.json`, which is wrong.
   - Fix: replace the fixture with a `blank` record. TC-15 covers `discarded` and `migrated` but not `blank`, so the swap also closes that gap.
   - `t/trust-files.t:107` (`ls a/plan-reviews/design/restore`) only existed to show that the `rest-*` pattern did not over-match. With the pattern gone, the case checks nothing in particular and can go too.

   Grade: Simple, minor

2. **`cwf-checkpoint-commit` passes inputs the refusal text never reads**
   - In `privacy_fix`, the detail hash passed to `CWF::TaskState::closure_refusal_explain(REFUSAL_ROUND_END_UNUSABLE, …)` includes `task`, `family` and `phase`.
   - That refusal reads only `reason`, `key` and `not_latest` (`TaskState.pm` around lines 4636–4659).
   - The three keys are left over from pass 1, when this refusal printed a filled-in rest command. Remove them.

   Grade: Simple, minor

3. **The new refusal text writes out the waiver command instead of pointing to the one procedure, and the copy is already wrong**
   - Every other owner route in `closure_refusal_explain` ends with `$OWNER_CHOICE_TEXT` (`TaskState.pm:205`). That points to "Putting an owner choice" in `security-review.md`, the one place the recorder's arguments are defined.
   - The new branch for the latest round (`TaskState.pm:4647–4654`) writes out `cwf-record-code-review-disposition --question --round=$key --window=<breach record> --from-changeset=<.out>` itself.
   - The same string appears in `checkpoint-commit.md:166` and in both exec skills: four copies.
   - All four have already drifted from the procedure. They leave out `--file=<wf-file>`, and they combine `--round` with `--window`, which the procedure gives as two separate argument forms (`security-review.md:646–647`).
   - Fix: reuse `$OWNER_CHOICE_TEXT`, with one sentence saying to name the breach record (the window form). In the docs and skills, link to the procedure instead of repeating the arguments.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 3
summary: a test still creates and asserts the removed rest-route record; checkpoint closure passes three refusal inputs nothing reads; the new record-absent refusal hand-copies the waiver command into four places instead of pointing to the owner-choice procedure, and the copies already omit the phase file argument
```