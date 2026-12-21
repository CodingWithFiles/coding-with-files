<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 331
     Window start: 9aa94d23f99dcad40ae354be52bb0f4f4f7a7948   Run key: 9aa94d23f99d-1797842218
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; Correct: after the checkpoint (round limit), FR8 makes a plain run rewrite a detached `HEAD`'s commit as one more tip, so `HEAD` always has a rewritten commit to name; AC10 adds a detached `HEAD` no ref reaches, run without options. c-'s review covers it.
- robustness-2: applied — minor; Correct: after the checkpoint, the lost-file rule covers the map as well as the report, as misalignment-1. The map-free alternative is not taken: with robustness-1's fix a plain run may keep a commit only `HEAD` reaches, so "`HEAD` reachable from a ref" would fail a correct DEST.
- step-back: no — robustness-1 and -2 and misalignment-1 refine round 2's FR8 rather than reverse it, and best-practice-1 and improvements-1 restructure without removing anything; nothing in FR8 can be removed, since the owner chose the fix; reversal: none

Robustness review: requirements plan, Task 331 (`./implementation-guide/331-feature-add-refs-and-identity-options-to-history-scrub/b-requirements-plan.md`). Third round.

**What I checked.** I checked last round's two findings against the current file. Both are applied. FR8 and AC10 now cover the detached `HEAD`, FR6 lists it as an exception, and FR5 and AC6 define a malformed report, an empty report and a pre-change report. I then compared FR8 with `rewrite_clone` (lines 222–301), `write_report` (357–373) and `verify` (1050–1100) in `./.cwf/scripts/command-helpers/cwf-history-scrub`. The changeset diff confirmed what changed this round. I did not need the source-history artefacts. The one refused input (`#1`, refused for its path shape) is not a file this lens depends on.

**What is sound.** FR1–FR7 still give a closed set of stops that fail closed, and FR5's report rules are now exact. FR8 adds two gaps, both in the new detached-`HEAD` rule.

## Findings

1. **FR8 does not say what happens when no ref reaches a detached `HEAD`'s commit and `--refs-from` is not used.** `rewrite_clone` builds its rewrite tips from `for-each-ref` output only (lines 263–272). A commit that only `HEAD` reaches is therefore never rewritten, and the map has no new commit for it. FR8's "names the rewritten commit for the one it named" assumes there is one. With `--refs-from`, FR2 stops this case. Without it, nothing does. If the mirror clone carries that commit, `HEAD` keeps it and its old ancestors reachable after `gc --prune=now`, which is the residue FR8 exists to remove. `verify`'s unreachable-object check cannot see it, because `HEAD` counts as reachable.
   - Fix: in FR8, state one rule for a plain run. Either add a detached `HEAD`'s commit to the rewrite tips, or stop before anything is rewritten, as FR2 does for a selection.
   - Test: add an AC10 case of a detached `HEAD` that no ref reaches, run without options, and assert that rule.
   Grade: Correct, important

2. **The FR8 `verify` check depends on the map file, and the plan does not say what a missing or malformed map does.** Today `verify` reads only the report; the map (`DEST/.git/cwf-history-scrub/map`) is written but never read back. FR8 makes `verify` look up `HEAD` in the map. FR5 closed the lost-report hole, so that a missing artefact cannot switch a check off. A lost or malformed map now reopens the same hole for the `HEAD` check.
   - Fix: either have FR8's check fail on a missing, unreadable or malformed map, as FR5 does for the report, or base the check on something without that dependency. For example, `verify` could fail when a detached `HEAD`'s commit is not reachable from any ref. That check needs no map and also covers finding 1 (`Simple`).
   - Test: add to AC10 the chosen behaviour for a removed or malformed map.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
security: 1
summary: a detached HEAD whose commit no ref reaches is never rewritten on a plain run, so it keeps old history in DEST unseen by verify; the new HEAD check depends on a map file whose loss would silently disable it
```