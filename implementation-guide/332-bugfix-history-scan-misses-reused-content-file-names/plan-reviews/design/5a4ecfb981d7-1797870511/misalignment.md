<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 332
     Window start: 5a4ecfb981d7f76d3d972721b370508d51291290   Run key: 5a4ecfb981d7-1797870511
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: declined — minor; right, and d- takes it up: one lookup, undef with no work tree, shared by the three existing users; editing c- for it costs a third full round over one line; remains: D4's trade-off line says one more git call (Efficient)
- step-back: no — one point raised by three lenses, about a line added in round 1's fix; reversal: none

I reviewed the design plan as it stands now against `.cwf/scripts/command-helpers/cwf-privgrep`, `CWF::Common::pinned_git`, the requirements, the alignment set, and last round's report and changeset. The alignment set has `dropped: 0` and `defects: 1`: the `applies-when` text of `central-template-pool` is truncated. That entry covers templates and phase sets, so it does not affect this plan.

**Last round's finding is resolved.** D4 now runs history, tree and index reads from the repository top, through the directory argument `pinned_git` already has. The index listing is covered, and the message and working-tree scans keep the caller's directory. `pinned_git`'s own comment says its directory is "usually the git root", so this is its intended use.

**Still aligned**
- **Reuse:** the plan extends `tree_entries`, `committed_files`, `scan_blobs`, `scan_batch` and the masking in `scan_file`. The new scan-loop wording (batches as now, findings in listing order) fits the existing `scan_batch` loop.
- **Plan-time heuristics:** the raw change reader serves the staged and history scans. The entry collector serves the commit walk and the ref-named objects. Neither has a single caller, and no parallel parser is left behind.
- **Conventions that apply:** nothing contradicts `docs/conventions/git-path-output.md`, `docs/conventions/perl.md` or `.cwf/docs/conventions/hash-updates.md`.

I did not read the four supplied source histories. No conclusion here depends on them.

## Findings

1. **D4 adds another lookup of the repository top to a script that already has three**

   Where: D4, Trade-offs ("one more git call per run").

   - **What is wrong:** `cwf-privgrep` already runs `rev-parse --show-toplevel` in `own_name` (when a terms file is read), `user_locations` (every command except `redact`) and `baseline`. D4 needs the same value for every git read and accounts for it as an extra call, so the script would have four separate lookups of one fact.
   - **What to do:** have D4 say that the top is looked up once per run and that these three places use that value. The added call then replaces existing ones, and the trade-off goes away.
   - **What to preserve:** with no work tree, `own_name` and `user_locations` return undef and `baseline` stops. The shared value must therefore stay undef in that case, and only the git reads fall back to the current directory. If the shared value were `.`, `user_locations` would stop returning undef, and undef is what makes every location match count as the user's own.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the plan adds a fourth separate lookup of the repository top directory to the privacy scanner, which already has three; one lookup per run, left undefined when there is no work tree, would serve them all
```