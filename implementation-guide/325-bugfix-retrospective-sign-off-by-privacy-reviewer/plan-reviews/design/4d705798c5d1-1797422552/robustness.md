<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 325
     Window start: 4d705798c5d1b194a64189b1b8e9f58adec8fac6   Run key: 4d705798c5d1-1797422552
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; the baseline read is removed, so a key set after upgrade reaches every task (Correct)
- robustness-2: applied — important; removed with it; `keeps_rounds` gets `num` and reads the cutover through `_configured_cutover`, whose cache is per key as today (Correct)
- robustness-3: applied — minor; a j cutover below the privacy-lens cutover is invalid and falls back to the default, with a test (Correct)

## Robustness review: design plan, Task 325 (third round)

**What I read:** the plan, my previous round's report (its marker names robustness), and the changeset. The changeset holds only `c-design-plan.md`, so there is no code to check against the changeset rubric. On the code side I read `TaskState.pm`: the cutover functions (lines 238–271), `baseline_get` (lines 870–908), `keeps_rounds` / `round_letter` (lines 1104–1125) and `expected_lenses` (lines 830–839). I also read `Seal.pm`'s context builder (lines 180–201) and searched the v2.1→v2.2 migration for `Baseline`. I did not need the source-history artefacts.

**Last round's findings:** all three are applied in the plan as it stands.
- D7 now names every direct `keeps_rounds` caller and adds tests for them.
- D2 lists the fourth entry, the project config, and the complement excludes it.
- The validate note now tells adopters what to do.

**New this round:** the plan reads the j cutover from the task's Baseline Commit. That rule is new, and it causes the three findings below.

## Findings

1. **Reading the cutover from the baseline cancels the adopter fix the plan adds in the same edit**
   D7's validate note tells an adopter whose tasks are numbered above 325 to "set the key to the next task number before upgrading". But D7 now reads the key from `cwf-project.json` as it was committed at each task's Baseline Commit. Every task the adopter created before the upgrade has a baseline whose config does not contain the key. Those tasks therefore get the shipped default, 325. So for an adopter upgrading at task 500:
   - every closed task from 325 to 499 is still judged as having an unreviewed j-;
   - every task in flight still needs a j round.
   That is the exact outcome the note exists to prevent. Setting the key before upgrading only affects tasks created after it is set.
   **Fix:** choose a rule that both stops a task from switching off its own round and lets an adopter set the key afterwards. One option: when the baseline's config does not contain the key, use the committed value at HEAD, unless this task's own range (baseline to worktree) changed the key, in which case use the default. Whatever the rule, add a test: key absent at the baseline and set later, for a task numbered above 325.
   Grade: Correct, important

2. **The baseline read has no defined behaviour when it fails, and `keeps_rounds` is not given what it needs to do the read**
   - **The interface cannot do the read.** The new signature is `keeps_rounds($version, $letter, num => N)`. It carries no task path and no baseline, so it cannot run "read at the Baseline Commit". The three direct callers the plan lists (`Seal::closure`, `_at_limit`, `third_round_refusal`) pass only `num`.
   - **Failure cases are not covered.** The plan says nothing about:
     - a Baseline Commit that is absent or malformed (`baseline_get` returns `absent` or `malformed`; the v2.1→v2.2 migration never writes the line, so an adopter's migrated v2.2 tasks have none);
     - a baseline commit missing from the object store (shallow clone);
     - a config file at the baseline that is missing or does not parse.
   - **Why it matters:** `round_letter` and `round_family` run on non-gate paths too (status-aggregator, validate, control). If they die there, status and validate break for every v2.2 task. If they silently pick a value, the round may be switched off.
   - **The cache needs a new key.** The cutover cache (`%_cutover_cache`) is keyed by config key only. Values read per baseline must be cached per baseline sha, or a validate run will judge every task by the first task's value.
   **Fix:**
   - Pass the cutover value itself (or the task path) to `keeps_rounds`, worked out once by a single helper from the path.
   - State what each failure case falls back to. The existing rule is that a malformed value falls back to the shipped default, never "off". Make sure no non-gate caller dies on these cases.
   - Key the cache by baseline sha.
   - Name tests for an absent baseline and an unreadable baseline.
   Grade: Correct, important

3. **A j cutover set below 318 leaves j with no lenses to record**
   `expected_lenses` drops Privacy for tasks numbered below `PRIVACY_LENS_CUTOVER` (318). j's set is `['Privacy']` only. If a project sets `retrospective-round-cutover-task` below 318, j keeps rounds for tasks 300–317 but has no expected lens. The seal then hits the empty-set guard, or passes with nothing reviewed, and the plan defines neither outcome. The value is otherwise valid (it is numeric), so the existing malformed-value fallback does not catch it.
   **Fix:** set the effective j cutover to at least 318, or treat a lower value as invalid so it falls back to the default. Add a test for it.
   Grade: Correct, minor

Files:
- `./implementation-guide/325-bugfix-retrospective-sign-off-by-privacy-reviewer/c-design-plan.md` (D7, Interface Design)
- `./.cwf/lib/CWF/TaskState.pm` (lines 238–271, 830–839, 870–908, 1104–1125)
- `./.cwf/lib/CWF/Seal.pm` (lines 196–199)
- `./.cwf/scripts/migrations/migrate-v2.1-to-v2.2`

```cwf-review
state: findings
findings: 3
summary: reading the j cutover from each task's baseline config means an adopter cannot set it for tasks created before the upgrade, so the stated remedy fails; the baseline read has no defined fallback for a missing or unreadable baseline and keeps_rounds is not passed what it needs to perform it; a j cutover set below the privacy-lens cutover gives j an empty lens set
```