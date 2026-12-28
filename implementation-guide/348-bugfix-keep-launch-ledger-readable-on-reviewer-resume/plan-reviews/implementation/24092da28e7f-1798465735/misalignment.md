<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 348
     Window start: 24092da28e7fc8d5ae98b274c742cb9620f82336   Run key: 24092da28e7f-1798465735
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; with improvements-1 (Correct)

I read the plan, the c- and b- plans, the changeset and the alignment set. I then checked each named edit against the live code and documents it touches.

**Alignment set**: 18 entries, 0 dropped, 1 defect (`central-template-pool`, whose applies-when is truncated). That entry is about workflow templates and phase sets, which this plan does not touch, so the defect does not weaken the result.

**Checked and aligned**
- **Reuse**: no new helper, knob or parallel parser. The three edits are to existing functions. `ledger-` plus the reason copies the `marker-$merr` form already used in `run_attribution`. Compaction needs its own line match because it must also work on an oversize file, which `read_ledger` refuses.
- **`_compact_lines`**: it also compacts the capture record, whose lines have no `agent_id`. The plan's "if it has one" keeps those judged alone.
- **Hashes** (`.cwf/docs/conventions/hash-updates.md`): the manifest is listed as a supporting change and refreshed in the same commit. The files it records are the three modules, the three `.cwf/docs` files and the classifier. The two exec skills are not recorded, and "each changed file it lists" covers that.
- **Perl** (`docs/conventions/perl.md`): nothing in the plan departs from it.
- **Stale comments**: every place I found that states the repeated-id or own-epoch rule is named in the plan.
- **c-design-plan.md**: the `ls -ld` fix is sound.

## Findings

1. **"Every value but `ok`" is wrong for the cause this task adds to `ledger-unavailable`**

   Location: Step 3, second item. It tells the author to write that the straggler refusal is silently off for every value but `ok`.

   Design D4 gives the `ledger-unavailable` row a new ordinary cause: every reviewer in the round was resumed from an earlier one. In that case the check is working. Under D1 each such reviewer keeps its launch line, and `belongs_to_run` in `.cwf/lib/CWF/ReviewCapture.pm` (lines 200-207) sends its report to `late` or `late-unplaceable`. The refusal is off only for a reviewer with no launch record, or when the ledger cannot be read. As planned, the reference table would name the resumed round as a cause and then say the check was off for it.

   The related sentence in `.cwf/docs/skills/plan-review.md` line 587 and in both exec skills ("no reviewer in the round has a launch record") is wrong for the same cause. Those reviewers do have a record; it names another run.

   Fix: say that the refusal is off for `ledger-absent`, for an unreadable ledger, and for `ledger-unavailable` when the start hook recorded nothing. Say that it still works when the reviewers were resumed from an earlier round. Drop or correct the "no launch record" sentence where the pointers go in.

   When applying it, note that the exec skills say "stale-report refusal", not "straggler refusal", so the phrase quoted in the plan does not find them. "refusal is silently off" finds all four places: `security-review.md` line 516, `security-review-classify` line 75, `cwf-implementation-exec/SKILL.md` line 205 and `cwf-testing-exec/SKILL.md` line 176.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the plan would document the late-report check as off for every ledger state but ok, yet it still works when a round holds only reviewers resumed from an earlier round
```