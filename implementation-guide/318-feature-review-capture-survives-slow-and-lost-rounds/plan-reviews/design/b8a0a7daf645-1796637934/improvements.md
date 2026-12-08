<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 318
     Window start: b8a0a7daf64554c508c6ef36767d90759f8decc4   Run key: b8a0a7daf645-1796637934
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — markers are archived by run id in the scratch parent (D2); the ledger format stays as it is; rejected option (d) records why.
- improvements-2: applied — membership stays in CWF::ReviewCapture as a widened belongs_to_run (D1).
- improvements-3: applied — D5 extracts the TaskStack lock steps into one primitive; TaskStack::with_lock wraps it.

## Inputs read
- Plan: `c-design-plan.md`, read in full. Prior plans: `a-task-plan.md` and `b-requirements-plan.md` (both written), read in full.
- Previous phase's improvements report (`plan-reviews/requirements/cd3e4b3ca03f-1796635650/improvements.md`): read in full. Its marker names the improvements lens, for the requirements phase. Its one finding asked for FR3's refresh to extend `review-report-preserve`'s existing same-run re-run instead of being a new writer. It is marked applied, and D4 in this plan confirms that. I am not raising it again.
- `prior_round_lens_review`: none, because this is the first round.
- `changeset_file`: I checked only its file list. It holds two diffs, for `b-` and `c-`, and no code paths, so the changeset rubric had nothing to apply to.
- `plan_source_history`: not read. None of my findings depends on that history. Entries #3, #5 and #6 were refused by the helper for their path shape, and I did not need them.
- Code checked:
  - `Common.pm`: lines 1020–1292, covering the marker grammar, `read_run_marker`, `ledger_entry_text`, `read_ledger` and `read_ledger_entry`.
  - `ArtefactHelpers.pm`: `begin_review_run` and `_compact_ledger`.
  - `ReviewCapture.pm`: `belongs_to_run` and the start of `capture_report`.
  - `ReportPreserve.pm`: `preserved_run_dir`.
  - `TaskStack.pm`: `with_lock`.
  - A search for `flock` across `.cwf/`.

## Assessment
The core choice holds up as the simplest: membership is decided by the launch record, and age is checked only when a reviewer joins. It reuses the ledger that Task 273 built, and the rejected options (a longer TTL, a keepalive, recording late reports directly) are rejected for sound reasons. The refresh reuses the existing re-run path. FR7 and FR11 reuse the existing parser pass and the cutover check based on task number. The `refreshed:` field adds to the round-file grammar, but it is warranted: FR3 requires the round record to show what the refresh took in, and if the original record and the refresh go into the same checkpoint commit, git history would not show it. I have three smaller findings.

## Findings

1. **Two mechanisms answer one question: "given a run id, what is its task and its marker?"**
   - Where: Key Decisions, launch ledger ("gains `task=<num>`"). Also D2 (markers archived at `<leaf>/review-runs/<run-id>`) and D1's `late-unplaceable` ("entry has no `task=`").
   - The ledger gains a `task=` field only because the archived marker is stored under the task's scratch folder (the leaf), and code cannot find that folder without the task number. The code at `Common.pm:1220–1223` deliberately leaves task out of the ledger because the marker the run id names already holds it. Every marker already records `task=` and `phase=`.
   - Alternative: archive each marker in the shared scratch folder, at `review-runs/<run-id>`. A late capture then goes from the run id to the archived marker, reads the task and phase from it, and writes into the task's folder as D2 already does.
   - What this removes: the change to the ledger format, the extra parsing path that keeps two-field lines readable, and one of the conditions that triggers `late-unplaceable`. The ledger hook and `_compact_ledger` keep their current format.
   - Trade-off: the shared folder gains a directory that needs pruning. `begin_review_run` already applies the retention bound there for the ledger, and the plan currently states no bound at all for `review-runs/` (NFR5). The tmp-paths exception for `review-runs/` would describe a location in the shared folder instead of in the task folder.

   Grade: Simple, minor

2. **`run_membership` moves into `CWF::Common`, but its only caller is the capture path.**
   - Where: D1 ("`CWF::Common::run_membership` … Called by the capture path") and Interface Design.
   - `run_attribution` and `preserved_run_dir` only read the marker with the age limit waived, so nothing else calls the new function. `CWF::ReviewCapture::belongs_to_run` already makes exactly this ledger-against-marker decision, and its comments explain which way each failure is meant to fall.
   - Alternative: widen `belongs_to_run` so it returns `current`, `late`, `unledgered` or a refusal token instead of a boolean. Keep it in `ReviewCapture`, next to the fail-open reasoning that governs it.
   - Trade-off: `Common` is where the marker and ledger readers live, so either location is defensible. Moving the function separates that reasoning from the code it explains, and NFR3 does not need it, because no second caller exists.

   Grade: Simple, minor

3. **The lock helper choice is left as "write it only if none fits", but none fits as it stands.**
   - Where: Interface Design, `CWF::Common::with_lock`, and D5.
   - `TaskStack::with_lock` (`TaskStack.pm:215`) only takes an exclusive lock, on one hard-coded file, and dies when it times out. D5 needs both shared and exclusive modes, any lock file, and to carry on unlocked when it times out. `cwf-manage`'s `acquire_update_lock` is a second flock routine that already exists, so D5's helper would be the third.
   - Alternative: decide now to take `TaskStack::with_lock`'s open, check and poll steps out into one helper that takes the path, the mode and the time bound. Make `TaskStack::with_lock` a thin wrapper over it. All lock files are then handled the same way, including the lock-file check at `Validate/PerlConventions.pm:206`.
   - Trade-off: this touches `TaskStack`, which this task otherwise does not change, and adds one more retest. Against that, it avoids a third hand-written copy of an idiom that must be secure (opening with no symlink following and checking for a regular file).

   Grade: Simple, minor

```cwf-review
state: findings
findings: 3
summary: the design adds a task field to the launch ledger only to find a marker archive it could key by run id in the shared scratch folder; it moves round membership to a new shared-module function whose only caller is the capture module; and it leaves open whether to add a third copy of the file-lock routine instead of extracting the existing one
```