<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 342
     Window start: 2a3c4c8fa12eacba6c75a9ec44b72dab104e9952   Run key: 2a3c4c8fa12e-1798199043
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; FR3 says "unusable" (Correct)
- misalignment-2: applied — minor; an unusable layer, damaged or exposed, is refused with the status the installer already continues on. Corner case: one test, two results (Correct)
- misalignment-3: applied — minor; AC7 names both passages (Correct)

# Misalignment review: Task 342 requirements plan (second round)

I read the plan whole and checked it against the alignment set, the hook, `AgentScope.pm`, `CWF::IO`, `KeptPaths.pm`, `tool-check-seed`, its tests, `install.bash` and `tool-check-rules.md`.

**Alignment set:** the header shows `dropped: 0` and `defects: 1` (`central-template-pool`, its `applies-when` text truncated). The plan touches no template or phase set, so this does not weaken the review.

**Source history:** one of the two cited sources was refused for its path shape. I read the cited code directly, so nothing here depends on it.

**Last round:** all three findings are resolved in the current file.
- FR6 and AC6 now cover `seed`.
- The definition of "exposed" names the existing write-bits test and rules out `owned_and_private`.
- AC7 covers the old rationales.

**What aligns:**
- `CWF::IO::read_json` already refuses symlinks and returns the stat of the file it opened, so FR1's "same open file" wording fits an existing helper. It returns no stat when the content does not parse. The design must allow for that in AC2's "both exposed and not JSON" case.
- The install and update code keeps the project-local layers in place. I found no command beyond the three in FR6 that rewrites one.
- The plan states openly that it reverses the Task 253 and Task 256 decisions.
- FR2's exception for a sound project-local layer matches the documented `observe`/`off` route.

## Findings

1. **FR3 protects the main agent only from an exposed layer, although FR2 now denies for a damaged one too.**
   - Where: FR3, compared with FR2 and AC3.
   - What is wrong: FR2 was widened to "unusable", but FR3 still says "never denied because a layer is exposed". AC3 tests every state of AC2, damaged ones included, so the criterion asks for more than its requirement. The damaged case is the one that has gone wrong before: the comment at `AgentScope.pm:556-564` records that one unparseable trusted layer once denied every Bash call, the main agent's included.
   - What to do: change "exposed" to "unusable" in FR3.

Grade: Correct, minor

2. **FR6 does not say what `seed-agent-scope` reports for a private but damaged layer.**
   - Where: FR6's third bullet and AC6.
   - What is wrong: the plan covers a sound layer (already armed) and an exposed one (refused). Today a `0600` file that is not JSON exits 3, "already armed", after a notice that it could not be parsed. `t/tool-check-seed.t:521-525` holds that, and `install.bash:448` then proceeds with no warning. After FR2, that same file denies every bounded call. "A sound existing layer" suggests exit 3 no longer applies, but no other result is given, so the design must guess whether that test changes.
   - What to do: state the result in FR6 and AC6. Either keep exit 3 and have the notice say that bounded calls are denied until the file is repaired, or use exit 4, which the installer already warns on without aborting. Do not use exit 1, which would abort an upgrade.

Grade: Correct, minor

3. **AC7's stale-text sweep misses a passage in `tool-check-rules.md` that gives the wrong repair.**
   - Where: FR7 and AC7.
   - What is wrong: lines 243-247 say that when a project-local layer holding `active:false` becomes unreadable, "re-running `off` restores it". Under FR6, `off` refuses an exposed layer, so that advice fails for the new state. It already fails for a symlink or corrupt JSON, because `read_settings` refuses both. Lines 315-316 also say `--check` exits 0 "when every layer parses", which FR4 makes false for an exposed layer that parses. AC7 looks only for two other claims, so both passages could survive a pass.
   - What to do: extend AC7 to say that no text still advises `on` or `off` as the repair for an unusable layer, or says that a layer which parses is enough for `--check` to exit 0.

Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: The promise that the main agent is never denied covers a layer others can write but not a damaged one, though both now deny subagents; the result of re-seeding over a private but corrupt agent-scope file is unstated while a test holds it as already armed; the rules document would still advise re-running off as a repair, which the seeder refuses
```