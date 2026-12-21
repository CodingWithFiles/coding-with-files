<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 332
     Window start: 5a4ecfb981d7f76d3d972721b370508d51291290   Run key: 5a4ecfb981d7-1797870511
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: declined — minor; right, and d- takes it up: one lookup, undef with no work tree, shared by the three existing users; editing c- for it costs a third full round over one line; remains: D4's trade-off line says one more git call (Efficient)
- step-back: no — one point raised by three lenses, about a line added in round 1's fix; reversal: none

## Scope and inputs

- **Read in full:** the design plan, the task plan, the requirements plan, the changeset, my lens's round 1 report, `cwf-privgrep` and the shared rules. I also read `pinned_git` in `./.cwf/lib/CWF/Common.pm`.
- **Not opened:** the four source-history artefacts. No conclusion here depends on them.
- **Probes:** I ran none this round. The claim that listings are complete when run from the top is the plan's own record.

## Round 1 findings, checked against the current plan

- **Run git from the top (improvements-1):** applied. D4 now uses `pinned_git`'s existing directory argument. The two per-listing options are gone, and only the submodule setting remains as an option.
- **One pass in the scan loop (improvements-2):** applied. The component overview and the interface section agree, and the ordering rule is gone.

## Assessment

The design is close to the smallest that meets the requirements.

- **D1:** one entry form replaces a filter in each reader. A separate name pass is rejected for a sound reason, as it would not meet FR2.
- **D2:** one collector is the smallest change that meets FR1 and FR2.
- **D3:** two parsers replace four. Going to one would mean listing trees by diffing against an empty tree, which is harder to read for no gain.

One reduction remains, and it comes from the D4 text added this round.

## Findings

1. **D4 adds a fourth lookup of the repository top, where one shared lookup could replace the three already there**

   *Where:* D4, trade-offs: "one more git call per run".

   *What is wrong:* `cwf-privgrep` already asks git for `--show-toplevel` in three places:
   - `own_name` (line 368)
   - `user_locations` (line 546)
   - `baseline` (line 827)

   As written, D4 adds another. The scanner would then hold four copies of one fact, each with its own handling of "no top".

   *Alternative, using code already in the file:* one small function that looks up the top once, keeps it, and returns undefined when there is none. Each user then keeps the behaviour it has now:
   - `git_ok` and the direct `pinned_git` calls in `tree_entries` fall back to `.`.
   - `own_name` and `user_locations` return undefined.
   - `baseline` stops with a fault.

   The stated trade-off then goes away: a normal scan makes fewer git calls than today, not one more. It also helps the 40-net-line goal (NFR3).

   *Trade-off:* it touches three functions the bug does not need changed, each by a line or two. `own_name` uses `capture_git` where the others use `pinned_git`. The flags `pinned_git` adds concern replaced objects, grafts and pathspecs, so they should not change this answer. I reasoned that and did not test it. If the owner prefers a narrower diff, reusing the lookup in `git_ok` and `baseline` alone is still better than a fourth copy.

   *Do:* say in D4 that the top is looked up once and shared with the three existing users, and correct the trade-off line.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: running git from the repository top adds a fourth lookup of that directory to the scanner; one shared lookup could serve the three existing users too and make fewer git calls than today; the rest of the design is already the smaller option and both earlier findings are applied
```