<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 303.1.1
     Window start: 9bf400c96e1f2005e5202086371c31f845c79890   Run key: 9bf400c96e1f-1792014885
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied - AC4 requires no match, under LC_ALL=C.
- robustness-2: applied - FR5 requires the block-unwritable POD to name the three refusal causes and their hand fix.
I found two small problems with the requirements plan. Both prior robustness findings have been applied. Nothing else in the plan is a robustness problem.

**Last round's findings, checked against the current file**
- **#1 is applied.** FR4 now includes `\p{Default_Ignorable_Code_Point}`, and AC2 tests U+3164 and U+034F.
- **#2 is applied.** AC2 tests U+E0041 (a tag character) and U+FDD0 (a noncharacter), and FR4 says that what counts as unassigned depends on the Perl version.
- Renumbering FR5–FR7 to FR5–FR6 and AC3–AC6 to AC3–AC5 left every cross-reference consistent: NFR2, NFR4, NFR5 and the AC back-references.
- Moving the `scrub_summary` change out of scope matches your decision. The Constraints row hands it to 303.1.2.

**What I checked in the code**
- **Line-break filter.** After the summary is decoded, `$LINE_BREAKING` (`Common.pm:23`) is `[\p{Cc}\p{Zl}\p{Zp}]`. It still catches C1 controls (such as U+0085) and U+2028/U+2029 as characters, so FR2 opens no line-break gap.
- **Phase-file reader.** `_read_normalised_for_write` (`TaskState.pm:5739`) already refuses symlinks and non-UTF-8 files. It returns an empty list for an empty file, so FR5 is right to require that `review_block_set` keeps its empty-file refusal (`TaskState.pm:1914`).
- **Callers.** `review_block_set` has one caller, `review-report-preserve:400`. Report paths come from ASCII-only slugs (`generate_slug`), so the `Report:` line cannot be double-encoded.

**Findings**

1. **AC4 is not mechanically testable.** It allows matches that are "legitimate text", which makes it a judgement call, and there is nothing to exempt. With `LC_ALL=C`, the AC4 pattern currently finds no match in any `.md` file in 303, 303.1 or 303.1.1. Because AC4 is the final check for the repair the unfixed a–e rounds need, the exception would let a missed mojibake pass.
   - **Fix:** drop "that is not legitimate text" so AC4 requires no match. Also pin the locale (`LC_ALL=C grep -P …`) so the pattern matches bytes rather than characters.

2. **FR5 adds two new ways for the block write to be refused, but the documented recovery doesn't list them.** A phase file that is not valid UTF-8 or is a symlink is now refused after the round has been recorded. The helper then reports `block-unwritable` and exits 3. The POD for `block-unwritable` (`review-report-preserve:792`) lists the causes as "two blocks, a block a heading cuts short, or the write failed", then says to fix the file by hand and re-run. The new causes only fall under "the write failed", and an empty file is not listed either.
   - **Fix:** extend FR5 or NFR2 to name these causes in the `block-unwritable` POD, so the owner knows the hand fix (decode the file or replace the symlink) and the re-run path.

```cwf-review
state: findings
summary: the double-encoding cleanup check exempts matches judged legitimate, which makes it subjective though no phase file holds one today; and the newly refused cases (phase file not UTF-8, a symlink) are missing from the documented recovery for an unwritable review block
```