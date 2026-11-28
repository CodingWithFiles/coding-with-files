<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 313
     Window start: e2af042a2eb1935036f88cec583f44ab4b01575b   Run key: e2af042a2eb1-1795820695
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — the compare uses diff -rq with no -x and drops only exact Only-in lines for the kept paths (Correct)
- robustness-2: applied — the compare runs against rehearse-tip before every post-update owner line, --write included (Correct)
- robustness-3: applied — the FR3 list covers stdout, stderr, the migration record's options and not_counted text, and TaskState's closure-refusal text, each with its source line (Correct)
- robustness-4: applied — each unexpected dry-run item is classed as builder or migration defect before anything changes (Correct)
- robustness-5: applied — each dry run uses a fresh rehearsal/dry-<n>/ repo (Correct)
- robustness-6: applied — rehearse-tip is set at the start of g- and each restart; owner decision: the target is the last commit outside 313's phase files (Correct)
- robustness-7: applied — each FR1 test is run on the tip and re-run after any f- fix (Correct)
- robustness-8: applied — the dry run also runs v2.0.308's task-stack and validate from git archive, or records that it cannot (Efficient)

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/d-implementation-plan.md` (implementation, first round).

**What I checked**
- The plan against c- D2–D7 and b- FR1–FR3 and NFR5.
- `migrate-v2.1-to-v2.2`: its output paths, report-mode writes, `--base-dir` and the `options` items.
- The `v2.0.308` and HEAD `install.bash` `CWF_PAIRS` lists and their generated files.
- The `v2.0.308` `compose_round`, which does write per-lens detail, so the fixture shape is sound.
- The test fixture shapes in `t/migrate-v21-to-v22.t`.

**Context**
- The changeset holds only the c- and d- plan files, so there was no code to apply a changeset rubric to.
- The prior design-phase robustness findings are reflected in c- D6.
- Two of the d- steps do not carry them through correctly (findings 1 and 2).

## Findings

1. **The installed-code compare, written as `diff -r` with set-asides, hides tampering in shipped scripts.**
   - **Where:** Step 5, "the installed-code compare (… `diff -r` per `CWF_PAIRS` pair, setting aside the kept runtime files and `.cwf/version`)".
   - **What is wrong:** `diff -r` can set files aside only with `-x`/`-X`, which match basenames anywhere in the tree. Both archives ship `.cwf/scripts/command-helpers/task-stack` and `.cwf/scripts/command-helpers/context-manager.d/version`. So `-x task-stack -x version` also drops the task-stack helper, which is executable code, from the very check meant to catch tampered code before the owner runs it unsandboxed.
   - **Fix:** set aside by exact path. Run `diff -rq` with no `-x`, then drop only the exact `Only in` lines for `.cwf/version`, `.cwf/task-stack`, `.cwf/tool-check/bash/settings.local.json` and `.cwf/sandbox-violations.log`. Any other line stops the leg.
   - Grade: Correct, important

2. **Step 5 drops c- D6's post-update compare, so the owner's last two lines run tip code nothing checked.**
   - **Where:** Step 5 lists the compare once, before `update`. c- D6 says that after `update` "the same compare runs against the `rehearse-tip` commit before each later owner line".
   - **What is wrong:** Leg A's closure-reason commit and `--write` run in the owner's shell against the leg's updated `.cwf/`, which the agent can write. No line verifies that tree first.
   - **Fix:** add an owner line, run before each post-update owner line, that does the compare against `git archive rehearse-tip^{commit}` from this repository, using the tip's `CWF_PAIRS`. Apply the path-exact set-aside from finding 1.
   - Grade: Correct, important

3. **The FR3 remedy list misses the remedies an owner is most likely to follow.**
   - **Where:** Step 2, "the `tree_line`, `die` and `display` strings".
   - **What is wrong:** that rule misses several groups of remedy text:
     - The judgement items' `options =>` text. These reach the owner through the migration record (`record_text`), not stdout: closure waiver "commits the record, and re-runs", phase-open "finish the phase … or --exclude", unclassifiable, owner-record.
     - The `not_counted` "give a reason for this refusal" text.
     - Plain `print` lines ("then re-run", "commit it, then run --write").
     - `print STDERR` and `warn` lines.
     - The closure-refusal route text from `CWF::TaskState`, which the `options` text points the owner to.
   - **Fix:** list every string that reaches the owner, whether on stdout, on stderr or in the migration record. Include the `options`/`not_counted` text and the `CWF::TaskState` closure-refusal messages.
   - Grade: Correct, important

4. **The dry run always blames the builder, so a migration defect would be fixed away in the fixture.**
   - **Where:** Step 4, "Any other item: change the builder and re-run". Compare the Goal, "Fix in f- whatever FR3 or the dry run finds wrong".
   - **What is wrong:** the step has no rule for telling a fixture defect from a migration defect. An unexpected item caused by the migration itself (for example a wrong closure class, or a missing reseal) would be fixed by changing the input until it passes. That hides exactly what FR2 is meant to show.
   - **Fix:** for each unexpected item, record whether the builder broke a shape `t/migrate-v21-to-v22.t` pins (then it is a builder fix) or the migration mishandled a pinned shape (then it is a migration fix with a test, per NFR3).
   - Grade: Correct, important

5. **A dry-run re-run reads the previous run's output.**
   - **Where:** Step 4, "change the builder and re-run".
   - **What is wrong:** report mode writes `implementation-guide/.migrations/v2.2/<tree>.md` into the working tree (`write_record`, line 205). The next run reads it back through `record_state`, and it can print "the migration record differs from HEAD". A re-run on the same repo then shows lines the fixture did not cause.
   - **Fix:** make each re-run use a fresh throwaway repo under `rehearsal/`, created with the tmp-paths guard. The step names no location for that repo at all.
   - Grade: Correct, minor

6. **The tip is tagged in f-, and f-'s own commits then move the branch tip past it.**
   - **Where:** Step 3, "tag `rehearse-tip` at this branch's tip", together with b- NFR5 ("target sha … must equal the branch tip at the end of g-").
   - **What is wrong:** the FR1 table, the FR3 results and the f- checkpoint are all committed after Step 3. So AC2's target sha can never equal the final tip, and nothing tells g- to re-take the clone.
   - **Fix:** say that `src/` is fetched and `rehearse-tip` moved at the start of g-, after the f- checkpoint, and before each restart. If commits that only touch phase files are to be allowed past the target, say so as a decision for the owner, not silently.
   - Grade: Correct, important

7. **The FR1 evidence is read from each subtask's g-, not from the combined tree.**
   - **Where:** Step 1, "read from that subtask's g-".
   - **What is wrong:** FR1 requires the evidence "on the final combined tree". A subtask's g- record shows a pass at that subtask's commit only, and an f- fix can change it.
   - **Fix:** run each named test on the tip (`prove` on the named file) and record that result next to the subtask's g- reference. Re-run after any f- fix.
   - Grade: Correct, minor

8. **The dry run does not exercise the first gate the fixture meets in the rehearsal.**
   - **Where:** Step 4. Compare c- D5 and D6 ("a refused seed is a fixture defect"; the first `validate` after the starting install).
   - **What is wrong:** the dry run uses only the tip's migration. Task 900 first meets `v2.0.308`'s `task-stack push` and `validate`. A rejection there is found only after an owner install, and NFR5 then restarts both legs with fresh installs.
   - **Fix:** in the throwaway repo, also run `v2.0.308`'s `task-stack` and `validate`, taken from `git archive v2.0.308`, against the built task before g-. If that cannot be done without a full install, say so.
   - Grade: Efficient, minor

```cwf-review
state: findings
findings: 8
security: 1,2
summary: the pre-update diff -r compare can only set files aside by basename, so it also skips the shipped task-stack helper; the post-update compare is dropped, so the owner's closure commit and --write run unchecked tip code; the FR3 remedy list misses the migration record's options text; the dry run always blames the fixture; the target tag predates f- commits
```