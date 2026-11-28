<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 313.1
     Window start: d6a5d0cf74b2e0b4a1c8e9a2b88503fcccba71a7   Run key: d6a5d0cf74b2-1795646380
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: yes — round 1's restore shape holds; round 2 tightens it (no word splitting, hooks restore by link, staging the whole update) rather than replacing it; reversal: none
- improvements-1: applied — the local-clone section keeps only the conditions; step 2 holds the origin point (Simple)
- improvements-2: applied — the hooks-off flag is written into the revert as well as the checkout; the blanket sentence names exactly those two (Correct)

Both round-1 improvements findings have been applied. Step 5's duplicate `Recovery:`-hint sentence is gone: line 164 now only links, and the single copy is at lines 253–254. The own-terminal reason now lives only in runbook step 2 (lines 117–119), and both the Quick Install paragraph (lines 86–88) and the recovery section (lines 300–301) link to it. I have not re-raised either.

What I checked in this round's diff:
- **`INSTALL.md` changes: the new undo blocks, step 2's provenance text and the `[ -s "$F" ]` guards.** I compared these with the text around them in the same file. I also compared them with `cwf-manage`'s `$refuse_tampered` message, which the new `BACKLOG.md` entry defers to 313.3 by owner decision, so I am not re-raising it.
- **The `[ -s "$F" ]` guard.** It is used twice and explained once, at lines 313–314. No duplication.
- **`tmp-paths.md`.** The out-of-scope edit and its hash refresh are the smallest change that settles the disagreement. Nothing to reuse.
- **Phase-file and BACKLOG additions.** These are bookkeeping, plus a deferral the owner agreed.
- **Zero-byte root dotfiles in the diff.** These are sandbox null-route mounts, not part of the change.

Two places in the new text state a rule that already has a home, or state it only partly.

## Findings

1. **Step 2's new provenance text says again what the local-clone section already says.** `INSTALL.md` lines 121–125 say the sha256 refusal "catches a release that disagrees with its own manifest, not a hostile one" and that the only origin check is the source conditions. Lines 74–75 already say that the manifest shows a release is "consistent with itself, not where it came from" and that the conditions "stand for its origin", and step 2 links to that section. Pick one home for the point:
   - Keep step 2's version, since it is more general (it also covers the GitHub-URL-at-tag case and the "after the release's own scripts have run" point), and cut lines 74–75 down to the condition list.
   - Or keep lines 74–75 and shorten step 2 to "it runs after the release's own scripts, so it is not an origin check" plus the link.

   This loses nothing: a reader of either copy is one link from the other.
   Grade: Simple, minor

2. **The hooks-off rule in the committed undo is stated as a blanket rule, then written into only one command, and that command is not the one that matters most.** Lines 227–229 say every `git` command below runs with `-c core.hooksPath=/dev/null`. Line 236 then also writes the flag into the `checkout`, while the `git revert` on line 241 is left bare. The `diff` and `log` commands are bare too, and they fire no hooks.

   The uncommitted-undo block (lines 202–207) sets the pattern a reader will learn: the flag goes on exactly the commands that fire hooks. Read that way, the bare `revert` looks exempt, yet it is the one command here that runs commit hooks. Use one form. Either write the flag into the `revert` too and drop the blanket sentence, matching lines 202–207, or drop the one inline copy and rely on the sentence.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: INSTALL.md says twice that the sha256 refusal does not prove a release's origin, and the committed-upgrade undo writes the hooks-off flag into its checkout but not its git revert, which does run commit hooks
```