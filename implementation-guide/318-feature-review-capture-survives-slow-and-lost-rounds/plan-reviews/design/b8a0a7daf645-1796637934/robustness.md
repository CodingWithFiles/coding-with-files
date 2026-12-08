<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 318
     Window start: b8a0a7daf64554c508c6ef36767d90759f8decc4   Run key: b8a0a7daf645-1796637934
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — D5: the capture's membership decision and write share one exclusive hold; the record step holds its shared lock from classify to the round-file write; a capture that times out holds its report as late; the record step refuses capture-busy on timeout.
- robustness-2: applied — D4 enumerates the phase's held reports, takes in only the latest round's, refuses each superseded one by name, and exits 0 only when nothing is held.
- robustness-3: applied — compaction never drops a line younger than retention; held reports and their lines share the retention; the record bound is sized from the worst case (Data Models).
- robustness-4: applied (minimum) — deleting an unreadable ledger now logs the possible misattribution, and D9 lists "captured unledgered into the current round".
- robustness-5: applied — a boundary that cannot take its lock skips compaction and logs it; it never rewrites unlocked.
- robustness-6: applied — a failed archive fails the boundary before the marker is written; an unresolvable task directory falls to current, logged (D1).
- robustness-7: applied — D9 lists scratch cleared by a reboot or tmp cleaning.

Robustness review of `./implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/c-design-plan.md` (design, first round).

**What I checked**
- **Inputs.** I read the prior-phase report (`plan-reviews/requirements/cd3e4b3ca03f-1796635650/robustness.md`). Its marker names the robustness lens. Its three findings reached b- (FR2 to FR5), and the design carries them: held store and retention (D2, D3), the superseded and Finished refusals (D4), and locks (D5).
- **Changeset.** It contains only b- and c- phase files, so there was no code for the changeset rubric. I did not need the cited-source histories.
- **Code read.**
  - `begin_review_run` and `_compact_ledger` (`.cwf/lib/CWF/ArtefactHelpers.pm`, lines 238–404).
  - `belongs_to_run` and `capture_report` (`.cwf/lib/CWF/ReviewCapture.pm`, lines 178–370).
  - `classify_dir` (`.cwf/lib/CWF/SecurityReview.pm`, line 422). Its `readdir` is non-recursive, so D2's claim that subdirectories are never read as reports holds.
  - `preserve_round` (`.cwf/lib/CWF/ReportPreserve.pm`, line 607).
  - `$RECORD_MAX_BYTES` (65536) in `.cwf/lib/CWF/Common.pm`.
  - The `flock` pattern in `.cwf/lib/CWF/TaskStack.pm`.

The design's overall direction is sound. Membership by launch record moves the system toward the robust end. The remaining problems are in lock scope, which round the refresh can reach, and eviction coherence.

## Findings

1. **A capture can pass the "round file absent" test, then land in the scratch slot after the record step has judged the round. The report is then lost silently, not held.**
   D1 calls a report `current` when the run's round file does not exist. D5 has the record step take the shared capture lock only for its classify. D5 also lets either side proceed unlocked after a timeout. The design never says that the membership decision and the slot write happen inside one exclusive hold.

   Two interleavings lose the report:
   - A capture decides `current`. The record step then classifies and writes the round file. The capture then writes the slot.
   - The record step classifies and releases the lock. A capture arrives before the round file is written, still sees `current`, and writes the slot.

   In both cases the report is neither recorded nor held, `held_reports` never sees it, and the FR4 notice is silent. This contradicts D5's own claim that the lens's report "becomes late" (FR9).

   Fix:
   - The capture path makes the `run_membership` decision and the write inside one exclusive capture-lock hold.
   - The record step holds its shared lock from classify until the round file is written.
   - If the record step times out on the lock, it writes the round file before releasing nothing it does not hold, so any later capture sees the round file and is held.
   - Add a test that interleaves a capture with the record step.

   Grade: Correct, important

2. **The refresh takes its round from the phase file's `Run key:`, so it cannot reach a superseded round's held report, and the `refresh-superseded` guard can never fire.**
   D4 step 1 reads the phase file's current `Run key:`, which is by definition the latest round. Step 2's "refuse unless latest" therefore never triggers.

   Suppose R+1 has been recorded and R's report is held. The refresh looks in R+1's held directory, finds nothing and exits 0 with `refresh-nothing-held`. FR3 instead requires it to refuse, leave R's report held and report it. FR3's acceptance test ("a refresh of a superseded round … refuse[s]") is not reachable as designed.

   Fix: have the refresh enumerate `held_reports($task, phase)`. Take in only the reports whose run key equals the phase's latest round. Refuse with `refresh-superseded` and name each of the others. Exit 0 only when nothing at all is held for the phase.

   Grade: Correct, important

3. **The line caps can evict a held report's evidence, or a still-open run's ledger entry, before the 72-hour retention. The first raises a false tamper signal; the second misattributes the report to another round.**
   D3 and the Data Models compact the ledger and the capture record "by retention **and** a line cap, oldest first". The held report itself is removed only by retention (Data Flow step 4). Two cases break:
   - **Capture record.** Its line for a still-retained held report can be capped out. The refresh then refuses that report as `source-untrusted`, which reads as tampering for what is ordinary eviction. This works against the "never smooth" constraint: it adds noise that trains the reader to ignore the signal.
   - **Ledger.** A capped-out entry turns a late reviewer into `unledgered`. If that happens within the current round's join limit, the reviewer is captured into the current round (finding 4).

   Fix, either of:
   - Size each cap from the worst-case line count within retention, and state that number.
   - Make the eviction coherent: never cap out a line younger than retention, but log and refuse compaction instead. Or, when a held report's capture-record line is capped, remove the held report with a logged reason in the same step.

   Add both cases to AC3's seeded-many-rounds test.

   Grade: Correct, important

4. **The `unledgered` fallback is still a misattribution path, and the design adds no bound or listing for it.**
   `_compact_ledger` deletes a ledger it cannot read at the run boundary (`ArtefactHelpers.pm` lines 361–371). That turns every in-flight reviewer of the previous round into `unledgered`. Under D1, an unledgered reviewer within the current marker's join limit is captured into the **current** round. Its verdict then occupies that lens's slot, and under the monotonic rule it refuses the current round's genuine report ("a verdict is not an upgrade over a verdict"). The Goal forbids exactly this: crediting a verdict to the wrong round, and losing one.

   Fix, at minimum:
   - The unreadable-ledger removal logs a line naming the possible misattribution.
   - D9's discard list gains "captured unledgered into the current round".

   Better: when the capture record already shows a different run's line for this reviewer, hold an `unledgered` report rather than placing it in the current slot.

   Grade: Correct, minor

5. **A run boundary that times out on the exclusive lock should skip compaction, not rewrite unlocked.**
   D5 lets the boundary "proceed" after its 5 s or capture-lock bound. Proceeding means a temp-and-rename rewrite that can drop a concurrent append: the very loss FR5 targets. The stderr line reports a timeout, not which entry was lost, so FR5's "detected" is only approximate.

   Compaction is not urgent. The caps tolerate a skipped boundary, so skipping removes the race entirely at no cost. The capture hook's 2 s unlocked fallback can stay as it is, since NFR4 requires fail-open there.

   Grade: Correct, minor

6. **Two failure directions are unstated: the marker archive write failing, and the capture hook failing to check for the round file.**
   - **Archive write.** D2 has `begin_review_run` archive the marker into `<leaf>/review-runs/`, but does not say what happens if that write fails. If the boundary proceeds, every late report of that run later becomes `late-unplaceable` and is discarded. State that a failed archive fails the boundary before the marker is written, as the existing marker-text failure does.
   - **Round-file check.** D1's "round file does not exist" test needs the task directory in the repository (see `preserve_round`'s `round_file_path($run->{task_dir}, …)`), resolved from a hook. Say which way an unresolvable task directory or an unreadable path falls (`current` or `late`), and log it.

   Grade: Correct, minor

7. **D9's list of discard paths omits scratch being cleared.**
   The held store and the archived markers live in the scratch leaf under `/tmp`. A reboot or routine tmp cleaning removes them with no log, inside the 72-hour retention. My requirements round raised this, and the design does not mention it. Add it to D9's list (and to FR13's doc) so the bound is stated honestly.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 7
summary: a capture can be judged part of the open round and still write its report after the record step has read it, so the report is lost silently instead of held; the refresh reads only the latest round so a superseded round's held report cannot be reached; line-cap eviction can drop a held report's evidence or a ledger entry before retention, giving a false tamper refusal or a misattribution
```