<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 303.1
     Window start: 66277c2f469fca9083f533d39b42073cc3c06a6f   Run key: 66277c2f469f-1791925057
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Improvements review: 303.1 b-requirements-plan.md (round 3)**

**What I read.** I read the plan and `a-task-plan.md` (the only prior plan file, marked written) in full. I also read my round-2 report (its marker names improvements) and the changeset. Of the changeset's 14 paths, 13 are under `plan-reviews/**` and are excluded, so this plan file is the only one in scope. There was no code for the FR4(a–e) rubric to cover. I did not open the three plan-source histories because no finding depends on them. In the code I checked `CWF::Validate::PerlConventions` (its `@SCAN_ROOTS` at line 78 is `.cwf/scripts` and `.cwf/lib/CWF`) and counted the I/O primitives in `t/`: 709 `open` calls across 117 files.

**Round 2.** All three findings are resolved in the current file:
- FR12 and AC10 now remove the old `PERL5OPT` enforcement (`check_perl5opt` and its callers, the settings install, the validator messages), or keep it with a stated reason.
- FR2 now decodes `@ARGV` and the standard streams once, at script entry, and environment values where they are used as text. That is the single entry call I proposed.
- FR7's pre-write check is limited to the review-round write and the migration.

**Findings**

1. **The second clause of FR7 still applies to every multi-file run, and no acceptance criterion tests it.** The clause is "any multi-file run that fails part way reports which files it wrote and which it did not", and NFR5 repeats it.
   - **Problem:** every helper that writes more than one file now has to track what it has written and report it on failure. That is a lasting cost in structure. AC5 tests only the refusal before the first write, so this obligation has nothing to check it, and an untested requirement drifts.
   - **Simpler alternative:** the repository's own git state. Every target is a tracked file in the working tree, so `git status` or `git diff` already shows which files a failed run changed. FR3's replace mode means each file is either whole or unchanged.
   - **Fix:** limit the clause to the same two named runs as the pre-write check, and add it to AC5. Or drop it and rely on FR3 plus git.
   - **Trade-off:** reporting from every run is friendlier when a run fails. But it costs code in every multi-file writer, and it protects against a state that git already shows.

The rest is already the smaller option:
- FR8 reuses and replaces the existing readers and writers instead of adding new ones.
- FR11 is now a rule inside the existing `PerlConventions` validator, with its existing exemption style. It is not a new scanner.
- FR9 and FR10 only keep protections that exist today.
- NFR4 and NFR5 are pointers.

One cost needs flagging, though it is not a finding. Because FR11 extends the scan roots to `t/`, about 709 test `open` calls either move to the new method or become named bytes sites. Some of those are fixtures that must write invalid UTF-8 on purpose, which AC4b, AC5 and AC6 need. Including `t/` is owner-decided (the a- plan's success criterion says "tests included"), so I am not proposing a change. But f-'s 8-hour estimate in the a- plan looks low for this, and design should plan it, for example with one test-fixture writer that is a named bytes site.

```cwf-review
state: findings
summary: the requirement that every multi-file run report which files it wrote before failing is unscoped and has no acceptance test; git status plus atomic replace already show that, so limit it to the review-round write and migration or drop it
```