<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 303.1
     Window start: edf523918e0fa6c08d87f631d35e54b851adfe14   Run key: edf523918e0f-1791926870
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Robustness review of the 303.1 design plan (`c-design-plan.md`), fix round 3.

**What I read.** I read the plan in full, the changeset and the round-2 robustness report; the report's marker names robustness. Outside `c-design-plan.md`, the changeset holds only excluded `plan-reviews/**` files, so it carried no code for the rubric. I checked the new text against `.cwf/lib/CWF/Common.pm` and `.cwf/scripts/hooks/pretooluse-planning-write-guard`.

**Round-2 findings: three of the four are settled in the current file.**
1. **Settled.** `capture_cmd` now keeps today's contract: `-1` on a spawn failure, `$stdout` in scalar context, and the existing `-1` handlers stay (D6, D9, interface table).
2. **Settled.** Reads use the four-slot shape `(undef, $why, undef, $detail)` (D6 and the table).
3. **Not settled.** `read_context_block` now requires list context, but the fix introduced finding 1 below.
4. **Settled.** For `pod2usage`, the plan now relies on `Pod::Text` honouring the `:encoding` layer. d- verifies that on the oldest supported Perl, and a fallback `raw_handle($fh, …)` works on STDERR too. `print_bytes` now says it flushes first.

**New findings**

1. **D6 puts `read_context_block` into a shape it does not have, and the mismatch would silently defeat truncation detection.**
   - Today it returns `(\@lines, undef, $ended, $task)` on success (`Common.pm:1537`). Slot 2 is the "ended" flag, not a stat ref. It also has a failure reason, `not-artefact` (`:1526`), that is missing from D6's `$why` list.
   - D6 says it follows the `($value, undef, \@stat)` shape, "so slot 2 is always the stat". The interface table says "as today". The two contradict each other.
   - Callers read slot 2 as `$ended`: `Common.pm:1590` and `ReportPreserve.pm:540`; `security-review-classify:250` takes only `$lines, $why`.
   - If the implementation follows D6, slot 2 becomes a stat array ref, which is always true. A context block cut off before `# changeset-context: end` would then read as complete. Nothing fails loudly.
   - *Fix:* take `read_context_block` out of D6's shape sentence. State its own contract: `(\@lines, undef, $ended, $task)` or `(undef, $why)`, list context required. Add `not-artefact` to its reasons, and add a test that a truncated block reports not-ended.

2. **D14's `$SIG{__DIE__}` handler would turn the hook's deliberately caught errors into denies, and it still misses load-time failures.**
   - A `__DIE__` handler also fires for a `die` inside an `eval`. The guard hook relies on local evals for flows it handles itself:
     - `eval { JSON::PP->new->decode($raw) }` at :130: a bad payload falls through to the tool-name gate.
     - `eval { infer_task_context() }` at :124: the error is returned to the caller.
     - Library code also uses `eval { require … }` and similar probes internally.
   - A handler that emits a deny and exits would deny in every such case. That changes decisions FR10 says must stay unchanged, and at worst blocks every Edit and Write.
   - Installing the handler "before `init_script()`" means installing it at run time, after the `use` lines. A compile-time failure in loading `CWF::IO`, which `CWF::Common` will now pull in, still exits 255. That is a non-2 exit, so the tool runs.
   - *Fix:* specify a top-level `eval { main(); 1 } or deny(...)` with no global `__DIE__` handler. Or, if a handler is kept, it must act only when `defined $^S && !$^S`. To cover load failures, install a fail-closed handler in a `BEGIN` block before the `use` lines.
   - The AC6 case should then cover three things: a forced die at load time, a forced die at run time, and a malformed payload whose outcome is unchanged from today.

```cwf-review
state: findings
summary: the context-block reader is forced into the stat-in-slot-2 read shape although its slot 2 is the "block ended" flag, so a truncated block would read as complete; the gating hook's global die handler also fires inside its own deliberate evals, turning handled cases into denies, and misses module-load failures
```