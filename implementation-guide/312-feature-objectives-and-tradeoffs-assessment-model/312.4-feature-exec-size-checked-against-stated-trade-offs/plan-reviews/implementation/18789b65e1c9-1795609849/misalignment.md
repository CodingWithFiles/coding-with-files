<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 312.4
     Window start: 18789b65e1c936a0cffd2e081cb71e401b130f22   Run key: 18789b65e1c9-1795609849
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: yes — round 1 made every caller of `rule_matches` two-tree; that changed the normal run (untracked and masked paths) and needed a stop-and-decide fallback; reversal: the two-tree form is now used only by the measure, via an optional `$end`, and the normal run is byte-identical
- misalignment-1: applied — the two-tree command keeps `-z` and the NUL split; Step 2 says only `$end` is new (Correct)
- misalignment-2: applied — f-'s committed status is read with `cat-file -e` then `cat-file blob HEAD:<rel>`, as `plan-round-resolve` does (Correct)

## Misalignment review: 312.4 d-implementation-plan (round 2)

I read the plan, the alignment set (18 entries, 1 defect: the `central-template-pool` applies-when is truncated; it does not matter here because no template is renamed and no type set changes), the changeset, the mechanical findings, my round-1 report and my c- report. The marker on both reports names misalignment.

Both round-1 findings are applied in the current file:
- Step 2 turns `rule_matches` into a two-tree diff, moves `CWF::Upstream::classify` into `assemble_rules`, and says what `$end` is for each caller.
- Step 6 now has the per-file pre-refresh check from `hash-updates.md`.

The new citations exist where the plan says they do:
- `CWFTest::Fixtures` has `create_git_repo`, `write_file`, `isolate_git`, `commit_all` and `install_cwf`.
- `v22_repo` is in `t/v22-rounds.t:325`.
- `CWF::TaskState::status_of_lines` is at `TaskState.pm:608`.
- `capture_cmd` accepts `stderr => 'discard'` (`IO.pm:544`).
- The mandatory phase-stem check (`security-review-changeset:348`) explains Step 3's preset.

The mechanical advisories are expected: two new files, a ref namespace, and the `CWFTest::Fixtures` typo, which is already fixed. Two small alignment points remain.

## Findings

1. **Step 2's rewritten `rule_matches` command drops the `-z` the current code has**
   Step 2 specifies the new match as `diff --name-only $anchor $end -- :(top,glob)<rule>`. The existing call (`security-review-changeset:2130`) passes `-z` and splits the output on NUL, as `docs/conventions/git-path-output.md` requires for any git call that emits paths. If the refactor follows the plan text literally, paths that contain spaces, quotes or non-ASCII bytes will no longer match, and an exclusion rule could quietly narrow. Fix: write the command as `diff --name-only -z $anchor $end -- :(top,glob)<rule>`, or say that only the end argument changes.
   Grade: Correct, minor

2. **Step 4 reads f- at HEAD with `git show`, where both existing `status_of_lines` callers use `cat-file blob`**
   The plan reads f-'s committed status with `git show HEAD:<f- file>`. The established pattern for reading a file's bytes at HEAD is `cat-file blob HEAD:<rel>`, used by `migrate-v2.1-to-v2.2:266` (the other caller of `status_of_lines`) and by `plan-round-resolve:424`. `plan-round-resolve` also runs `cat-file -e` first, so that a path missing at HEAD is told apart from a failed read. `git show` is the porcelain form, and its output for a blob can change with config. Fix: use `cat-file blob HEAD:<rel>` through the git capture, as the siblings do, and map a missing blob to `f- not closed`, or to whichever token the design assigns.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the rewritten rule-matching diff omits the NUL-separated output the current code and the git-path convention require; the committed f- status read uses porcelain git show where both existing readers use cat-file blob
```