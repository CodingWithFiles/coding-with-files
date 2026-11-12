<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 305
     Window start: 4b256ab3fc9098558b10eae828198900bf2adf98   Run key: 4b256ab3fc90-1794411418
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — as best-practice-1.
- robustness-2: applied — integrity_set dies on a missing, undecodable or non-object manifest; never a shrunk set.
- robustness-3: applied — no findings: key or no ## Findings heading leaves state valid with an unreadable count (owner at the limit), so cached agents still classify.
- robustness-4: applied — a security index that is 0, duplicated or above the count makes the count unreadable.
- robustness-5: applied — v2.1 tasks answer not-at-limit; v2.1 d-, f- and g- keep today's refusals.
- robustness-6: applied — the glossary integrity-relevant file entry names the settings.local.json permission case; f- records its frequency. (b- AC2 already reads "each dropped finding has its Author Response line".)

I reviewed `/home/matt/repo/coding-with-files/implementation-guide/305-feature-apply-the-fr8-review-round-stopping-rule/d-implementation-plan.md` as it stands now, against c- D1–D9 and the code it changes. I found two important problems and four minor ones.

**What I checked**
- **Predecessor (design-phase robustness report):** its marker names robustness. All seven findings show as applied in c-, and d- carries them through: the union manifest set, `lstat` classes, records-only readers, the one-probe gate, the Findings-section scope, and the Author Response line form. None is re-raised here.
- **Changeset:** it holds only the c- and d- plan files. There is no code in it, so the FR4(a–e) rubric had nothing to apply to.
- **Code:** in `.cwf/lib/CWF/TaskState.pm` I read `closure_refusal`'s round gates (lines 3008–3026), `_probe_post_round` and `$PROBE_OUT_RE` (3089, 3159–3185), and `_plan_round_refusal`. I also read `CWF::Validate::Security::verified_paths` (lines 345–370) and `CWF::SecurityReview::_valid_verdicts`. I checked the `security-review-changeset` imports, confirmed that all 12 named test files exist, and found that `git check-ignore` is not used anywhere in `.cwf/` today.
- **Plan-source histories:** I did not read them. No finding depends on them.

## Findings

1. **`ignored_digest` will misread `git check-ignore`'s exit codes (important).**
   - `git check-ignore` exits 1 when none of the paths it is given is ignored, and 128 on a fatal error. c- D5 says that "exiting with an error writes `ignored unreadable`". Step 2 does not say which exit codes count as an error.
   - The usual "non-zero means fail" reading turns exit 1 into `unreadable`. On any install that does not gitignore `.claude/settings.local.json`, every at-limit phase would then go to the owner (D6 step 3), and the feature would never work there.
   - Nothing in the repo calls `check-ignore` yet, so there is no existing pattern to copy.
   - **Fix:** Step 2 should say that exit 0 or 1 means success (1 means the ignored set is empty) and that any other exit is `unreadable`. e- should test the "nothing ignored" case.

2. **`integrity_set` can fail open on a bad manifest (important).**
   - `verified_paths` returns an empty set when it is given something that is not a hash (line 348). If the copy of `script-hashes.json` at the round's end tree is missing, will not decode, or is not a JSON object, a plain call shrinks the set to the three named files.
   - The probe would then print `integrity 0` while a hashed script was edited after the round, so the plan would allow exactly what step 9 exists to catch.
   - Step 2 and Step 4 do not say what happens when either manifest cannot be read.
   - **Fix:** if either manifest cannot be read or decoded, or is not an object, `integrity_set` dies. The probe then exits non-zero (`_probe_post_round` already maps that to a probe failure) and the phase goes to `owner`/`unreadable`. It must never print `integrity 0` in that case. e- should cover a missing, a corrupt and a non-object manifest at the end tree.

3. **A `findings` report with no `findings:` key, or no `## Findings` heading, has no stated outcome (minor).**
   - D4 makes the key "required with `state: findings`". Step 1 does not say whether a block without it is an invalid verdict (classified `error`, which triggers a correction request) or a valid verdict whose count is unreadable.
   - If it is treated as an invalid verdict, every report from an agent definition that has not been updated yet fails. That covers reviewers launched between Step 1 and Step 6, and this task's own f- and g- reviewers, because agent definitions are cached for the whole session.
   - Current reports also mark findings with bold `**Findings**`, not a `## Findings` heading.
   - **Fix:** say that both cases leave `state` valid and make the count absent or unreadable, which is `owner` at the limit. Test both cases.

4. **`security:` indices are not checked against the count (minor).**
   - Step 1 parses `security: <n>[,<n>...]`, but neither d- nor D6 step 5/6 says what happens to an index of 0, a duplicate, or one above `findings: <n>`.
   - Such an index would designate no real finding, so a real security finding could be dropped while the designation sits on a number that does not exist.
   - **Fix:** `verdict_detail` marks the detail unreadable unless every security index is unique and within 1…count. Test it.

5. **What happens to v2.1 tasks at the limit is not stated (minor).**
   - `closure_refusal` sends v2.1 `d-` through `_plan_round_refusal` and v2.1 `f-`/`g-` through `_post_round_refusal` (lines 3016–3017). Step 4 changes `_post_round_refusal` with no format condition.
   - As written, v2.1 `f-`/`g-` would gain an at-limit branch, while v2.1 `d-` would not and its plan-hash refusal would still stand. D8's validate check covers v2.2 only.
   - **Fix:** say whether `limit_decision` answers `not-at-limit` for v2.1 (the simplest choice, and it keeps FR1 for v2.1). Test a v2.1 `f-` at the limit.

6. **A harness permission grant forces the owner path, and nothing tells the agent why (minor).**
   - `.claude/settings.local.json` is in the integrity set and is written by Claude Code whenever the owner approves a permission. Any approval between the round and the commit changes the ignored digest, and step 8 then sends the phase to the owner.
   - This fails safe, but it will be common, and the at-limit step text in Step 6 does not mention it.
   - **Fix:** the `plan-review.md` and `security-review.md` at-limit steps, and the glossary's `integrity-relevant file` entry, should say this. f- should record how often it happens.

Separately, which may belong to the misalignment lens: c- D3 says that "d- names the AC wording change in `b-`" (AC2's empty-reason check becomes "has its Author Response line"). d- does not name it, so AC2 as written cannot be tested against the design.

```cwf-review
state: findings
findings: 6
security: 2
summary: git check-ignore exit 1 (nothing ignored) would read as an error and send every at-limit phase to the owner; an unreadable or non-object hash manifest yields an empty integrity set and lets a post-round script edit pass as integrity 0
```