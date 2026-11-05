<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 303.1.1
     Window start: 5396b2e3ff863363260c8310d4c5b381060b3219   Run key: 5396b2e3ff86-1792040832
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied. The helper-level block-unwritable test uses the \xFF phase file; symlink and empty are direct calls only. The POD names non-UTF-8 as the main cause and empty/symlink as a change after the roster read; wf-unreadable and roster-unreadable already cover the earlier stops.
- robustness-2: applied. FB_CROAK | LEAVE_SRC.
- robustness-3: applied. Grep limited to [a-j]-*.md phase files; one fix-enc pass per file, described; a file still listed, or a match on a bound line, stops for the owner.
- robustness-4: applied. Supporting Changes now says Step 1.
I reviewed the plan against `TaskState.pm`, `Common.pm`, `SecurityReview.pm`, `review-report-preserve` and the b- requirements. The changeset window holds only the b- and d- plan files, so there was no code in it to apply the security rubric to.

The core fix holds up:
- Moving `review_block_set` to `_read_normalised_for_write` gives it the decode the other writers use. That reader refuses symlinks and malformed UTF-8 (FB_CROAK) and is already paired with `_write_normalised`'s encode.
- `masked_free_text_ok` converts back to octets before its 500-octet cap, so the decoded summary meets the same mask on the write side (`:1908`) and the read side (`:2209`, `:2301`). There is no mismatch between writer and reader.
- The Step 4 grep pattern catches every lead byte a double encoding can produce: all of them map to `C3 xx` followed by `C2 xx`.

Findings:

1. **AC3's case through the helper cannot reach the block write** (Step 1, AC3; Step 2, the POD text). `review-report-preserve` locates the wf file with `review_wf_file` (TaskState.pm `:2492-2509`), which returns `wf-symlink` for a symlinked phase file. `recorded_skipped_or_exit` (`:424-426`) then exits 1 with `wf-unreadable` before `review_block_set` is called. An empty wf file also never gets there: `wf_lens_set` finds no roster and exits 1 with `roster-unreadable`. As written, the assertion "symlink → `block: refused (block-unwritable)`, exit 3" will fail. The fix:
   - Use the `\xFF` wf file as the case run through the helper. It passes `read_regular` and the ASCII roster parse, then fails in `_read_normalised_for_write`'s decode, so it is the one cause that really produces `block-unwritable`.
   - Keep the symlink and empty cases as direct `review_block_set` calls, which the plan already has.
   - Correct the `block-unwritable` POD (FR5). Through the helper, the symlink and empty causes appear as `wf-unreadable` and `roster-unreadable`. Put their hand fixes under those causes, or say that `block-unwritable` covers them only if the file changes between the roster read and the write. Otherwise the recovery text sends the owner to the wrong cause.

2. **The decode drops `LEAVE_SRC`** (Step 2, `review-report-preserve:396`). Without `LEAVE_SRC`, `decode('UTF-8', $body, FB_CROAK)` modifies `$body` in place. That does no harm today because `$body` is not used again, but it is a trap for the next edit, and it differs from the module's own idiom (`FB_CROAK | LEAVE_SRC`, TaskState.pm `:5769`). Use the same flags and import `LEAVE_SRC`.

3. **Step 4's repair has no bound or spec** (Step 4). The step says to repair with the scratch `fix-enc.pl` "until it lists nothing", but that script is neither in the repo nor described in the plan. Neither is its handling of a match that sits on a sealed or digested line. That check only happens afterwards, in the `git diff` step. State that the repair undoes exactly one layer of encoding per pass, and that a file still matching after one pass, or any match on a bound line, stops for the owner rather than looping. Also limit the grep to the phase files (`[a-j]-*.md`), not a recursive sweep of the task directories, which would also pick up preserved reports.

4. **Minor consistency point.** Under Supporting Changes the tests are "(Step 2)", but they are Step 1 in the steps list. Align them so the tests-first order is not misread.

```cwf-review
state: findings
summary: the symlink and empty-file refusals through review-report-preserve are caught earlier as wf-unreadable or roster-unreadable (exit 1), so the planned block-unwritable exit-3 test and recovery text are wrong; also the decode lacks LEAVE_SRC and the encoding-repair loop has no bound
```