<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 303.1.4
     Window start: 69b7b675fb758a186db73f8d24a5c59e3fb1522b   Run key: 69b7b675fb75-1792254071
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Misalignment review: 303.1.4 implementation plan (round 6, sink-runner revision)

**Last round's findings:**
1. `capture_text` stdin bytes vs text: moot. `capture_text` is gone. `run_cmd` now takes text `stdin` and `run_cmd_bytes` takes byte `stdin` (Step 1b).
2. `write_file` hand-composing `write_text`: resolved. It now "is `CWF::IO::write_text`" and `write_file_bytes` "is `CWF::IO::write_bytes`".
3. Step 1 contradicting Step 3 on signal numbers: resolved. That bullet is gone.

**Checked and aligned:**
- **Option names.** `chdir`, `stdin` and `stderr => 'merge'` match `capture_cmd`'s `%CAPTURE_OPTS` (`.cwf/lib/CWF/IO.pm:511`). An unknown key croaks, as `capture_cmd` does (`IO.pm:569-571`). Requiring the rename from `cwd` to `chdir` closes last requirements round's misalignment finding.
- **No existing code is reinvented.** `git grep` finds no `IO::Select`, select loop or chunked (`FB_QUIET`) decoder anywhere in `.cwf/` or `t/`. The runner and sinks are new code, not duplicates.
- **`text_sink`'s `Encode::decode`.** It uses the same strict `'UTF-8'` encoding as `decode_text` (`IO.pm:58`). Its `IOExempt` entry names the backlog item `yDIKIun7w6i5NxPg2oYgQA` that moves it into the product.
- **Environment passed through unchanged.** This matches FR10 and the backlog item's requirement that the test runner keep an unscrubbed path. `capture_cmd`'s scrub (`IO.pm:517-530`) is correctly not reused.
- **`stdin` via tempfile.** This keeps the existing `run_cmd` pattern (`t/lib/CWFTest/Fixtures.pm:182-189`). The plan gives a reason for not using `capture_cmd`'s pipe-then-read (the parent never writes and reads at once).
- **Helpers.** `read_file` as `read_text(…, follow => 1)` and `must_read_json` over `read_json` reuse `CWF::IO`. The `append_text` and `write_json` rows in the Step 3 table do too.
- **Alignment set.** It has 1 defect (`central-template-pool`, whose `applies-when` is truncated) and the entry does not apply. `perl.md` (core modules only: `IO::Select` and `Encode` are core), `hash-updates.md` (`PerlConventions.pm` is refreshed in the same commit) and `git-path-output.md` (`git ls-files -z`) apply and are honoured.
- **Changeset rubric.** Outside the plan file the changeset holds only `BACKLOG.md` and `b-requirements-plan.md`, so there is no code in it to check.
- **Mechanical check.** The path advisories are new files or `file:line` references. The remaining `_shell_quote` references are historical docs plus the two `t/` files Step 3 changes.
- **Missing history files.** I read the cited code at HEAD, so the paths dropped by the path cap blocked nothing.

### Findings

1. **`run_cmd` keeps `-1` for a signal while `capture_cmd` and `run_quiet` use `-2`** (Step 1b runner bullet: "`-1` for a signal, as now"; Step 3 "Streams and status").
   - In `CWF::IO`, `-1` means fork failed and `-2` means the child did not exit normally (`IO.pm:556-558`, `IO.pm:656-658`).
   - `CWFTest::Fixtures` already uses that meaning in its own `_git_or_undef` (`t/lib/CWFTest/Fixtures.pm:480`). The rewritten runner in the same module would give `-1` the opposite meaning.
   - The runner is being rewritten now, and FR10 matches `capture_cmd`'s names so that moving it into the product changes nothing. The status codes belong to the same contract.
   - Nothing in `t/` compares a `run_cmd` exit to `-1` (`git grep`). The only `-1` comparison in `t/` is `_git_or_undef`'s, on `run_quiet`. So switching costs nothing today.
   - *Fix:* return `-2` for a child that did not exit normally, as `capture_cmd` does. Update Step 3's "whose `-1` for any abnormal exit" to match. This is minor; the `($exit, $out, $err)` return order, which also differs from `capture_cmd`, is fine to keep given 50 callers.

```cwf-review
state: findings
summary: the rewritten test command runner keeps -1 for a signal-killed child, while CWF::IO's capture_cmd and run_quiet, which the same fixtures module already uses, mean fork failure by -1 and signal by -2; no test depends on -1, so matching costs nothing
```