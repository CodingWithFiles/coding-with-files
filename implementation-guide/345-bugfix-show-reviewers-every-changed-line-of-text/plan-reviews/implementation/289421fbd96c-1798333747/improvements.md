<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation   Task: 345
     Window start: 289421fbd96cf04efbd0cc79a880d6df0136a699   Run key: 289421fbd96c-1798333747
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; the count is a `note not-shown <n>` record, with a legend line that says what the number means, and c- D3 follows. The reader check goes (Simple)
- improvements-2: applied — minor; measured: `hash-object` without `-w` succeeds under `core.safecrlf=true` on mixed line endings, so the setting goes (Simple)

**What I read**
- **In full:** the d- plan, a-, b- and c- (all written), the design-phase improvements report, the changeset, the shared rules, `.cwf/lib/CWF/Common.pm` and `security-review-changeset`.
- **In part:** `plan-round-resolve` (header, plan-change and source-history captures), `PerlConventions.pm` (exemption table, call matcher), `CWF/IO.pm` (block reader, child environment), `alignment-resolve` (block handling).
- **Not read:** the eight source histories. No finding turns on how the code got here. Four more cited paths were not supplied (path cap), and I needed none of them.
- **Prior round:** none, this is the first round on this file.
- **Tools:** you asked for Read, not Bash. I ran three read-only `grep` commands to find line numbers before switching to Read only. I ran no git experiments.

## Assessment

The plan follows c- closely, and both functions have two callers. I weighed these smaller routes, and they lose:
- **One numstat instead of two in `count_production_lines`:** the credit passes no exclusions, so its first pass equals its count unless something was marked. Reusing it saves one short call, but gives one of three callers a different flow.
- **Marking all cited files in one `check-attr` call (Step 5):** this saves up to seven calls. But one failure would then cost every cited file its history, where today each path fails alone.
- **Always looking for `smudge` in `refuse_clean_filters`, with no option:** this would newly refuse smudge-only drivers in the end-tree staging, which b- FR3 says stays as it is.
- **Dropping Step 4:** it serves only rounds not under a seal, which b- says means deprecated v2.1 tasks. The owner named that deliverable and b- states the cost, so I do not propose cutting it.

Two small reductions remain.

## Findings

1. **The `not-shown` count can use the block's existing `note` record**
   - **Where:** Step 3, and c- D3 and its Interface Design entry.
   - **What is wrong:** the step adds a new record type, with its own argument and render branch in `context_block_records`. That sub already renders `# note <token> <word>`, each word scrubbed, and the `upstream-*` notes already carry a token and a value this way. The body is now made before the size check, so the count is known when the notes are assembled.
   - **What to do:** add `['not-shown', $n]` to the notes when the count is not 0. Pass it both to the size check and to the final render, because the code builds those two lists separately. Keep the legend line that says the content was not shown, as `agent-closed` has its own legend lines. Update c- D3 to match.
   - **The reader check in Step 3 can go either way:** I read both readers. `read_context_block` keeps any line that starts with `#`, and `changeset_is_block_only` in `alignment-resolve` skips every line before the terminator. Neither parses record names, so both forms are accepted.
   - **What it loses:** the line reads `# note not-shown 2` instead of `# not-shown 2 files`, so the legend has to carry the unit. If you judge that a security disclosure deserves its own record, keep it and drop only the reader check.

   Grade: Simple, minor

2. **`core.safecrlf=false` in the round trip probably guards against nothing**
   - **Where:** Step 4, the round trip per file.
   - **What is wrong:** as I recall git's source, `hash-object` applies the `core.safecrlf` check only when it writes the object (`-w`), and `cat-file --filters` converts the other way and never applies it. D5's round trip uses neither `-w` nor `add`. If so, the setting can never make it fail.
   - **Not settled:** this is from memory, not measured. It needs one run of `git hash-object --path` without `-w`, on mixed line endings, with `core.safecrlf=true` and `core.autocrlf=input`, on git 2.43.
   - **What to do:** measure it first. If the command succeeds, leave the setting out. If it fails, keep the setting and add a test that fails without it, since the plan names none.
   - **What it loses:** protection if a later git version applied the check without `-w`. That failure would be a refusal with git's own error, so nothing would be hidden.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: Plan is near minimal; two small cuts: carry the count of files not shown to reviewers in the context block's existing note record instead of a new record type, and drop the safecrlf override if a measurement confirms hashing without writing never applies it.
```