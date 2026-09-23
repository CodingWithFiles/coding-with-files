<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 281
     Plan revision: f49fa7ddf6839a1c8f88438692c53043de486d5b   Run key: f49fa7ddf683-1790149810
     Over cap: n/a
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 no-findings widening: applied — preserved-state set stated as unchanged.
- 2 coined terms: applied — glossary terms used (preserved report, report path, launch ledger, run marker); FR6 requires the glossary update.
- 3 launch ledger ignored: applied — NFR4 requires design to assess ledger and marker first; NFR2 requires existing vocabularies.
- 4 retire drops the log item: applied — FR5 splits the capture-log item into its own entry before the retire, and names `backlog-manager retire`.

Misalignment review: requirements plan, Task 281

Inputs: the plan file, the alignment set, `a-task-plan.md`, the glossary, the header and preserve loop of `review-report-preserve`, `plan-review.md`, the capture tests, and the backlog entries the plan folds in. There is no prior-phase lens review and this is the first round on this plan file. The alignment set reports `defects: 1`: the `applies-when` of `central-template-pool` is truncated. That entry does not apply here, because no template changes. I did not read the three `plan_source_history` artefacts because none of my findings depends on them. The standing requirements match `.cwf/docs/conventions/standing-requirements.md` word for word. `hash-updates.md` is honoured by NFR3 and `tmp-paths.md` by NFR5.

Findings:

1. **FR3 and AC2c conflict with the current preservation policy.** `review-report-preserve` (line 373) preserves only `findings` and `error`. A `no findings` lens gets `nothing to preserve (no findings)`, and `plan-review.md` (line 704) documents this as intended. FR3 says "once a report carrying a verdict is captured, it reaches committed-evidence form". Read literally, that now covers `no findings` reports, which is a silent widening of scope. AC2c says verdict-carrying lenses are preserved "exactly as today", but today `no findings` is not preserved at all. **Fix:** make FR3 and AC3a/AC3b name the states they cover, meaning `findings` under the existing policy. If preserving `no findings` is wanted, raise it with the owner as a decision.

2. **The plan coins terms the glossary already defines.** "Committed evidence" is the glossary's **preserved report** (`.cwf/docs/glossary.md:251`, same path layout). It is also wrong under the Task 277 DD0 constraint, since a write at capture time places the file but does not commit it. "Capture slot" is the report path that `review_report_path` in `CWF::Common` already produces. FR2 and FR3 also contradict what that glossary entry currently says: that the report is "copied out of the scratch directory … and committed", that `review-report-preserve` is the "sole producer", and that `findings` and `error` states are preserved. **Fix:** use the glossary's term, and add a requirement to update the glossary entries for preserved report, acknowledgement and (if FR4 touches it) launch ledger in the same change.

3. **FR4 and NFR4 do not mention the attribution records that already exist.** The **launch ledger** (`glossary.md:525`; `subagentstart-changeset-review-ledger`, read by `CWF::ReviewCapture`) and the run marker already record, per `agent_id`, which run a capture belongs to. The glossary (`glossary.md:661`) also already separates writer markers from provenance records. NFR4's "second, separately named record" invites a third parallel scratch record next to the marker and the ledger. **Fix:** require the design to assess extending the ledger and `CWF::ReviewCapture` before adding a new record. NFR2 should also say that new causes are added to the existing closed vocabularies: the preserve helper's cause list and the classifier's `run-attribution:` tokens, not a new set.

4. **FR5 would retire part of an entry that no requirement covers.** The folded entry *reviewer reports sit in /tmp between capture and preserve; capture log has no timestamps* (`BACKLOG.md:10899`) also carries a second item: `.cwf/changeset-review-capture.log` has no timestamps and no rotation. No FR covers it, and `backlog-manager retire` moves the whole entry. **Fix:** put it to the owner as a decision: either split the log item into its own entry before retiring, or add a requirement for it. AC4 should also name `backlog-manager retire` as the retirement mechanism rather than a hand edit of `CHANGELOG.md`.

The rest of the plan is consistent with what already exists. NFR3's single writer matches the preserve helper and `preserved_report_path`. NFR2's `<lens>: refused (<cause>)` line matches the helper's output. AC3e names backlog entries that exist (`BACKLOG.md:5246`, `:11848`). AC1a fills a real gap: the hand-back tests in `t/pretooluse-changeset-review-capture.t` have no plan-family case, and the fixture pattern for one already exists in `t/subagentstop-changeset-review-capture.t:544-596`.

Relevant paths:
- /home/matt/repo/coding-with-files/implementation-guide/281-bugfix-make-reviewer-reports-recoverable/b-requirements-plan.md
- /home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/review-report-preserve
- /home/matt/repo/coding-with-files/.cwf/docs/glossary.md
- /home/matt/repo/coding-with-files/.cwf/docs/skills/plan-review.md
- /home/matt/repo/coding-with-files/BACKLOG.md

```cwf-review
state: findings
summary: capture-time preservation silently widens to no-findings reports that are deliberately not preserved today; plan coins "committed evidence" instead of the glossary's "preserved report" and needs a glossary update; the provenance requirement ignores the launch ledger; retiring the folded /tmp entry would drop its capture-log timestamp item
```