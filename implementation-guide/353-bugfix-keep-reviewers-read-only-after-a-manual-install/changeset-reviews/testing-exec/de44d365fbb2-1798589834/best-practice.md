<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 353
     Window start: de44d365fbb2a9fb2cdcb61a322fa8387f0cd11b   Run key: de44d365fbb2-1798589834
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: declined — minor; what stays wrong is one "always" in the help text of a helper that nobody runs outside a repository, and both callers handle the status. A third round costs more than that (Efficient)
- step-back: no — the finding is on words that this fix put beside an older sentence, and nothing in the code changes; reversal: none

# Best-practice review: task 353, testing-exec (second round)

## What I checked

I read the whole changeset: the exit-status wording in `.cwf/scripts/command-helpers/tool-check-seed`, its hash entry, and one renamed subtest in `t/tool-check-seed.t`. I also read:

- the current helper in full, to compare each stated exit status with the code
- the first 480 lines of `t/tool-check-seed.t`, and the later calls of the merge and the comparison by search
- the two callers of `compare-agent-scope`: `scripts/install.bash` (lines 445 to 456) and step 7c of `.claude/skills/cwf-init/SKILL.md`
- the previous round's report for this lens. Its marker names best-practice.

**Sources.** I listed all nine source directories, and each could be listed.

- Read in full: command-line, error-handling, documentation and testing-debugging from the Perl set; interfaces and simplicity from the software-design set.
- Not opened: the rest of those two sets, and the claude-code, golang, postgres, agentic-saas, product-development and requirements sets. This diff is comment and usage text plus a test title, so they have nothing to judge here.

I did not recompute the SHA-256 in the manifest. That is integrity validation, not a best-practice question.

## Consistent with the sources

- **The previous finding is fixed.** For `seed-agent-scope`, the header now puts a failed write under status 4 and "not in a git repository" under status 1.
  - The code agrees. `atomic_write` with `exclusive` and `ensure_parent` with `verify_owner` both exit `EXIT_REFUSED`, and the missing-root error takes the default of 1.
  - The other status 1 path, a text over the layer limit, cannot be reached with the fixed shipped list.
- **`--help` agrees with the header for that subcommand.** It limits "a failed write" under status 4 to `seed-agent-scope`. That is right, because a failed write by `merge-agent-scope` exits 1.
- **The TC-E0 title** no longer claims a check that was removed. The previous report had noted this.

## Findings

1. **The new status 1 wording contradicts "compare-agent-scope always exits 0"**

   The usage text now says "not in a git repository" for status 1 (line 171), directly below "compare-agent-scope always exits 0" (line 170). The header makes the same claim, "0 always" (line 37).

   The code does not keep that promise. `find_git_root() or die_err(...)` (line 598) runs before the subcommand is chosen, so `compare-agent-scope` outside a repository exits 1. The "always" is older than this diff, but the diff now states the condition that disproves it.

   The same edit leaves a smaller ambiguity in the header. `merge-agent-scope` status 4 says "refused, for the conditions above" (line 40), and the list above now ends with "or the write failed" (line 34). A failed write by the merge exits 1, as line 41 and `--help` imply.

   Sources: `~/analysis/perl-best-practices/best-practice-analysis/command-line.md` (190, interface, messages and docs agree) and `~/analysis/perl-best-practices/best-practice-analysis/error-handling.md` (178, document each error a component can emit).

   The effect is small. Both callers already handle a non-zero exit, and both normally run inside a repository, so only a reader of the contract is misled.

   Suggested fix, words only:
   - Move "1 not in a git repository" to the header's shared sentence about status 2, since it holds for every subcommand.
   - Change "always" to "whatever the user's file is like" in both places.
   - In merge status 4, write "for the conditions in $HOME above".

   Closing this without a fix is reasonable if another hash refresh and round cost more than the wording is worth.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the tool-check-seed usage text says compare-agent-scope always exits 0, but it exits 1 outside a git repository, which the newly added status 1 wording now states on the next line
```