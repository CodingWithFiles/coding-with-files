<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 303.1.4
     Window start: 69b7b675fb758a186db73f8d24a5c59e3fb1522b   Run key: 69b7b675fb75-1792254071
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Robustness review of `d-implementation-plan.md`, round 6 (implementation). This round's subject is Step 1b's sink runner, checked against b- FR10/AC12 in the changeset.

**Last round's findings.** All four are dealt with in the current file:
- 1 (invalid-byte fixtures turning into valid text): fixed. Step 1b now has a byte-payload sweep that traces each hit through local wrappers and names the known sites.
- 2 (negative-assertion audit scoped to the wrong files): fixed. The audit now covers all of `t/` and includes `\x80`–`\xFF` escapes.
- 3 (`capture_text` stdin unspecified): no longer applies. `capture_text` is gone, and `run_cmd`'s `stdin` is now text that the runner encodes.
- 4 (decode failure hiding the exit status): fixed. The die names the command, the stream and the exit status, and a sink death rethrows with the status appended.

**Changeset.** The changeset holds no code: only BACKLOG.md and the task's docs. The mechanical findings are harmless: the advisory paths are new files, `path:line` cites or a brace-glob, and the `_shell_quote` hits are the two subs Step 3 deletes plus historical docs.

**What I checked in the code.**
- `t/lib/CWFTest/Fixtures.pm:176-207`: the current `run_cmd` uses tempfiles plus `waitpid`, with no pipes.
- `.cwf/lib/CWF/IO.pm`: `capture_cmd` (566-642), `_open_ro`/`read_text` (168-250). `'absent'` means ENOENT only, so the new `read_file` returns undef exactly where the plan says.
- `text_sink`'s `FB_QUIET` incremental decode with a 3-byte tail limit is correct. It uses the same strict `UTF-8` as `decode_text`, so the two cannot disagree on what is valid.
- Feeding stdin from a tempfile rules out the write/read deadlock, and the merge-order check is deterministic because both streams share one descriptor.

**Findings**

1. **A die inside the read loop that does not come from a sink either leaks the child or hangs the suite.** (Step 1b, "The sink runner", last sentence.)
   - The cleanup the plan specifies ("the parent closes the pipes, reaps, and rethrows") covers only a sink that dies mid-stream.
   - Existing callers wrap `run_cmd` in `alarm` timeouts whose handler dies: `t/status-aggregator-walker.t:71-74,159-162`, through `CWFTest::StatusTree::agg` (`t/lib/CWFTest/StatusTree.pm:89`), which guards the aggregator against looping forever on a self-loop symlink.
   - In the new runner that die lands in the `IO::Select` loop. If the cleanup does not cover it, the child keeps running and the pipe fds stay open.
   - If the cleanup does cover it, "close pipes, reap" blocks for good on a silent hung child: closing the pipe only sends SIGPIPE to a child that writes, so the test's timeout guard becomes a suite hang. Today the alarm interrupts `waitpid` and the test fails.
   - Fix:
     - Run the whole read loop under the cleanup, including the end-of-stream `undef` calls.
     - Kill the child before reaping: TERM, then KILL if it is still alive. Rethrow with the status appended.
     - Treat an empty `can_read` or a `sysread` that fails with EINTR as a retry, and any other `sysread` error as a die, never as end of stream. Otherwise truncated output reads as a clean run.
     - Add an AC12 case: an `alarm` that dies during a silent `sleep` child returns promptly and leaves no child behind.

2. **`record_sink` does not say whether its records are text or bytes.** (Step 1b, "Sink factories".)
   - FR10 makes text the default, but `record_sink($sep, \&each)` is defined only over chunks. Fed by the runner's raw `sysread` chunks, it would hand `each` bytes.
   - A caller that compares a record to a non-ASCII literal then gets bytes compared with text. For a negative assertion that comparison always passes, which is exactly what the Step 1b audit exists to stop.
   - Fix: state whether `record_sink` decodes, for example by optionally composing over `text_sink`'s decoder or with an explicit `bytes` flag. Add a split-mid-character record to the AC12 case.

3. **Minor: options that contradict each other are not refused.**
   - With `stderr => 'merge'` plus `stderr_sink`, the sink is never called. A test that checks that sink's buffer with `unlike`/`is ''` then passes without checking anything.
   - Fix: croak on that combination, as `run_cmd` already croaks on an unknown key.

The rest is sound for robustness: the step order, tests written first, `read_file`'s undef only on ENOENT, the environment passed through unchanged for the scrub tests, and the checked `waitpid`.

```cwf-review
state: findings
summary: the new pipe-based test runner cleans up only when a sink dies, so an alarm timeout during a silent hung child either leaks it or, if reaped without a kill, hangs the suite; the record sink leaves text-versus-bytes unstated, which reopens silent negative-assertion passes
```