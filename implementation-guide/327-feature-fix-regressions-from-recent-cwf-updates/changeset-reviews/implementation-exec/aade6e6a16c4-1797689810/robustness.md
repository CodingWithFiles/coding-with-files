<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 327
     Window start: aade6e6a16c4d1be2860dba688f1adc32b58267f   Run key: aade6e6a16c4-1797689810
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; as misalignment-1 (Correct)
- robustness-2: applied — minor; the subject check reads git's exit code, removes the message file first, and prints a route (Correct)

## Robustness review: Task 327, implementation-exec changeset (round after ed6d60732bad-1797688836)

I read the whole changeset and checked the code around each code hunk: `CWF::Seal` (`locate`, `_blob`, `_squash_mark`, `chain_of`), `WorkflowFiles::phase_letter_of`/`phase_stem_of`, `CWF::Common::capture_git` and `CWF::IO::capture_cmd` (return shape, env scrub), the rest of `cwf-checkpoint-commit`, `control` against `TaskState::owner_question`, the Refusal `""` overload, `ActiveHours::parse_boundaries`, and how `cwf-exec-size` reads a committed phase status.

The prior round's marker names the robustness lens. Both of its findings are addressed:
- **Hand-made first commit read as a squash.** `_closed_by_squash` now also needs a Finished `j-retrospective.md` in the origin's tree, and a test covers a `Task 7: start the task` first commit. Every task type I sampled has a j- file, so a real squash does not lose this route.
- **Subject-rewriting hook loop.** `cwf-checkpoint-commit` now compares HEAD's subject after the commit and exits 1. The commit-msg hook test covers it.

**What holds up**
- **`phase_closed`.** It now takes a file name and dies on a non-phase name. Both callers fail closed on a die: `control` answers `ask-user` and checkpoint-commit exits 4. Dropping the old `readdir` existence check loses nothing, because both callers already confirmed the file exists.
- **`control`.** The agent-close line is suppressed only when `$ld[0] eq 'agent-close'`, and in that state that line is the only thing `owner_question` returns, so no other question is hidden. A closed phase that still has an open finding on its own tip seal now asks the owner, which was the intent, and a test covers it. A closed phase whose records cannot be read now dies through `refusal_exit` rather than continuing. That is the safe direction.
- **ActiveHours.** `// (... ? 'retrospective' : next)` sits directly in the `for` body and not inside a sub or block, so `next` behaves as before.
- **security-review-changeset.** `"$e"` uses the Refusal overload, so the route is now shown. A non-object error no longer risks a method call on a plain string.

## Findings

1. **`_closed_by_squash` reads the j- status with its own regex instead of the shared status parser.** At `CWF/Seal.pm` `_closed_by_squash` (diff lines 263-270), the test is `/^\*\*Status\*\*: Finished[ \t]*$/m` over the whole blob. `CWF::TaskState::status_of_lines` already does this job for committed blobs: `cwf-exec-size` `f_closed` uses it to read f-'s committed status, and it is scoped to the Status section like `status_get`. The two can disagree:
   - **CRLF line endings.** The `[ \t]*$` fails before `\r`, so a real squash never reads closed. `control` then answers "Finished but not yet committed" and checkpoint-commit would allow a second close.
   - **A stray match.** A `**Status**: Finished` line anywhere in j-, such as a fenced example, satisfies the guard even when the real Status is not Finished.

   Fix: split the blob into lines and test `status_of_lines(\@lines) eq 'Finished'`. That is one statement of the rule rather than two that can drift apart.

   Grade: Correct, minor

2. **The new post-commit subject check exits early without cleaning up, and can name the wrong cause.** At `cwf-checkpoint-commit` (diff lines 332-338), three problems:
   - It ignores `capture_git`'s exit code; only the first return value is kept. A failed `git log` gives empty output and is reported as "a commit-msg hook rewrote it?". It still fails safe, but the cause is wrong.
   - It exits 1 before the `--message-file` unlink. The script's own comment at that unlink says a left-over file "would be committed as the next phase's message". It also skips the closing `cwf-manage validate`.
   - It gives no route. The commit has already landed, so re-running adds another empty commit and fails the same way. The reader is not told that the fix is to remove or adjust the hook, or to correct the subject.

   Fix: check `$code`, unlink the message file before exiting, and add a `route:` line in the style the script already uses.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: squash detection hand-rolls the retrospective-status regex (CRLF or fenced lines misjudge it) instead of the shared status parser; the post-commit subject check ignores git's exit code, leaves the message file behind and names no route
```