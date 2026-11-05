<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 303.1.2
     Window start: de76c45d14652a00bd12a5bec29546c62e08654d   Run key: de76c45d1465-1792049931
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

misalignment-1: raised. Whether cwf-detect-merges and cwf-check-tree-symlinks stay library-free (perl.md exception) is the owner's call.
misalignment-2: applied. The cwf-markdown-reader reference doc help-text section is updated in the Step 3 commit that converts the script, hash refreshed.
**Misalignment review: 303.1.2 implementation plan (`d-implementation-plan.md`)**

**What I checked.** I read the plan against all 18 entries in the alignment set. The set reports `defects: 1`: the `applies-when` for `central-template-pool` is truncated. That doesn't matter here, because the plan touches no templates. I also checked the plan against the dead-code plan-time heuristics and the `security-review-changeset` changeset. I did not open the three plan-source histories (`Fixtures.pm`, `cwf-agent-shared-rules.md`, `t/common.t`). The plan's use of those files is specific enough to check against HEAD, so the commit history wasn't needed.

**Where the plan is aligned:**
- **`CWF::IO`:** it moves the existing helpers rather than writing new ones. The originals stay until their last caller has moved, which states which copy dies, as the parallel-implementation heuristic requires.
- **Git capture:** `capture_git` stays the git-capture path required by `perl.md`.
- **Hash records:** hash refresh and mode restore happen in each commit (`hash-updates.md`).
- **Temp files:** `tempdir` is used only for process-private files, and task scratch stays with `scratch_dir` (`tmp-paths.md`). The design rounds already settled this.
- **FR5:** it reuses the changeset's existing `# note` record and `record_free_text_ok` rather than adding a new record type.

**Mechanical findings (0a), adjudicated:**
- The two `[path-high]` findings are shorthand, not wrong paths. `task-workflow.d/create:20` and `context-manager.d/location:14` use the same short script names as `site-inventory.md` and the rest of the plan.
- The `[symbol]` findings are expected, since deleting those symbols is this task's own work. b- AC5's grep in Step 6 is the check that they are gone.

**Findings**

1. **Step 4 (and Step 3's `init_script()` in all 61 scripts) breaks a recorded `perl.md` exception without mentioning it.**
   - **What is wrong:** `docs/conventions/perl.md` (the "Capturing git" bullet, lines 154–158) records one exception: `cwf-detect-merges` keeps a local `capture_git` on purpose. It is launched during `cwf-manage update`, and a library dependency would make a half-written lib tree kill it at compile time, during the very migration its always-exit-0 contract protects. Step 4 moves `cwf-detect-merges:47` onto the library `capture_git`/`run_quiet`, and Step 3 puts `init_script()` (from `CWF::IO`) at the top of it. Neither step mentions the exception. 303.1's c- (line 47) and `site-inventory.md` (lines 146 and 370) don't either.
   - **Second case:** `cwf-check-tree-symlinks` has no library dependency today. Its header (lines 21–24) says it runs from `bash install.bash` and from `cwf-manage` on update, outside the harness environment. Step 3 also gives it `init_script()`.
   - **Scope:** `context-manager`, `task-workflow` and `workflow-manager` are also library-free today, but the plan acknowledges their added load cost by measuring their start-up time (NFR1).
   - **What to do:** decide per script whether the update/install-path exception still holds.
     - If it holds, leave these two scripts out of `init_script()` and the `capture_git` move, list them as deliberate exceptions alongside the 303.1.3 exemption set, and adjust the 61-script count.
     - If it is being dropped, say why the half-written-lib-tree hazard no longer applies (for example, because of how update now stages the lib tree), and add the deletion of the `perl.md` exception paragraph to the docs work.

   This overturns an owner-recorded convention, so it should go to the owner as a decision.

2. **Step 3's `pod2usage` → `pod_usage` change will leave a hashed reference doc out of date, and the change isn't recorded anywhere.**
   - **What is wrong:** `.cwf/docs/reference/cwf-markdown-reader.md` § "Help text" (lines 176–181) describes `cwf-markdown-reader` calling `pod2usage` with `-exitval => 'NOEXIT'` and `-noperldoc => 1`, plus an audit built on that call. Step 3 replaces the call. `site-inventory.md` §10 lists only line 88 of this doc, so the docs work in 303.1.3 will not pick up lines 176–181.
   - **What to do:** add lines 176–181 to the inventory's §10 row for this doc (per the plan's own rule that a wrong row is corrected in the commit that converts it). Alternatively, update the doc in the Step 3 commit that converts `cwf-markdown-reader`, refreshing its hash.

```cwf-review
state: findings
summary: moving cwf-detect-merges and cwf-check-tree-symlinks onto the shared library breaks perl.md's recorded exception that update-path helpers stay library-free, without noting it; replacing pod2usage leaves the markdown-reader reference doc's help-text section stale and outside the doc-update list
```