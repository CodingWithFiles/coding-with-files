<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 331
     Window start: 63e9db6df6f9ac3d9cd80f3a3fe767d65b380115   Run key: 63e9db6df6f9-1797843927
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; Correct: each new git call names its wrapper (`git_read` for selection reads, `pinned_git` with its exit code read for `detached_head()`, the new `git_quiet` for the reflog and gc), as security-1 and security-2.
- misalignment-2: applied — minor; Correct: `verify_roots` runs `split_headers` on each commit and tag it reads, so `verify` sees the same values, continuations joined, as the rewrite.
- misalignment-3: applied — minor; Correct: as improvements-2.

Misalignment review of `./implementation-guide/331-feature-add-refs-and-identity-options-to-history-scrub/d-implementation-plan.md` (implementation), first round on this file.

**Inputs.** I read the whole plan, the changeset (the d- fill-in plus the post-checkpoint c- edits), and the alignment set: 18 entries, 0 dropped, 1 defect (a truncated `applies-when` on `central-template-pool`, which doesn't apply here). I also read the design-phase misalignment report. Its marker names this lens. Both of its findings show as applied in the c- diff: `verify_roots` now collects identities from data it already holds, and the exit-2/exit-1 split is stated consistently. Sources #4 and #5 were refused for their path shape, and I did not need them. I checked the plan against `.cwf/scripts/command-helpers/cwf-history-scrub`: option parsing, `stop`/`fail2`/`note`, `git_read`/`git_ok`, `rewrite_clone`, `split_headers`, `rewrite_commit`/`rewrite_tag`, `transform_text`/`transform_name`/`transform_ref`, `verify` and `verify_roots`. I also checked `CWF::Privacy::scan`/`fix_clear` and `t/lib/CWFTest/Fixtures.pm` (`create_git_repo` with `unborn`, `commit_all` with an epoch).

**Aligned:**
- Options follow the `--reseal-broken` refusal for `verify`.
- `check-ref-format` follows `transform_ref`.
- The memo follows `transform_name`.
- The report kind goes through `note`, and the strict reads extend `verify`'s existing `read_bytes`.
- The D3 check reuses `verify`'s existing `rev-list --objects --all` listing.
- `scan(... 'message', file => ...)` matches `%MODE_ARGS`.
- `fix_clear`, called directly rather than through `transform_text`, avoids `remap_hex` on identity parts.
- The hash refresh follows hash-updates.md.
- The test fixture uses existing helpers.

## Findings

1. **The new git calls don't say which of the tool's two git wrappers they go through**
   Step 3 (`detached_head`, `select_refs`) and Step 5 list git commands but don't name a wrapper. The tool has two, and the choice matters:
   - `git_read`/`pinned_git` is pinned, with no replace refs, grafts or shallow file. Its comment says "pinned as every history read is". `for-each-ref --contains` walks history, so an unpinned call can answer from grafted ancestry.
   - `git_read` stops on any non-zero exit. `symbolic-ref -q HEAD` exits 1 as its answer on a detached `HEAD`, so `detached_head()` needs `pinned_git` directly, as lines 201 and 296 do.
   - `git_ok` puts git's stderr into the stop message. Step 3's new `reflog expire` and `gc` after the delete transaction would go through it. That conflicts with the plan's opening line that no message holds a ref name (FR7). The same holds for today's lines 294–295, which Step 5 leaves as they are.

   Fix: state that `detached_head` uses `pinned_git` and reads its exit code, and that `select_refs`' reads use `git_read`. State whether the selection path's `reflog`/`gc` go through `git_ok` as they are, or get a fixed message the way the ref transactions do.
   Grade: Correct, minor

2. **D5's identity collection should reuse `split_headers`, as D2 does**
   Step 7 has `verify_roots` take `author`/`committer`/`tagger` from the commit and tag data it already reads. Today `verify_roots` parses that data with anchored regexes, one for `tree` (line 1125) and one for `object`/`type` (line 1133). D2 gets its values through `split_headers` in `rewrite_commit`/`rewrite_tag`. `split_headers` joins continuation lines with `\n`, and that is exactly the case Steps 4 and 7 stop or fail on. A per-line regex in `verify_roots` would see a different value from the one D2 redacted, and would never see a `\n`.

   Fix: have Step 7 say that `verify_roots` runs `split_headers` on each commit and tag it reads, and takes the identity values from that.
   Grade: Correct, minor

3. **Wrong cross-reference: "The parsed map feeds Step 7"**
   Step 6 bullet 2 says the parsed map feeds Step 7. In fact the map feeds the reachable-old-commit check in Step 6 bullet 3 (D3). Step 7 (D5) is driven by the report's `option\tidentities` line and by `verify_roots`' identity values, and never reads the map.

   Fix: change it to "the parsed map feeds the check below, and the parsed report feeds Step 7".
   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: new git calls do not say which wrapper they use (pinned reads for --contains, pinned_git for symbolic-ref's exit-1 answer, git_ok leaking stderr into stop messages); the identity collection in verify should parse headers with split_headers as the rewrite does; one cross-reference says the map feeds the identity scan when it feeds the old-commit check
```