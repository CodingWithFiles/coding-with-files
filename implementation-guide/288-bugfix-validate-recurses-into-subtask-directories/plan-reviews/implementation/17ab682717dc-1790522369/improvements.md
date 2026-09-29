<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 288
     Plan revision: 17ab682717dcc5a20fe50522580f637fef89855b   Run key: 17ab682717dc-1790522369
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- Three Step 1 lookups can be answered now: applied. The facts are stated in Step 1 (tasklayout.t; _get_dir_max_mtime reads files only; version_compare is `<=>`-style and exported), the directory utime is dropped from Step 3b, and the test file is named.

**Improvements review: `d-implementation-plan.md` (Task 288), implementation, round 2**

**Inputs**
- **Prior plans:**
  - `a-task-plan.md`: read in part (Goal through Decomposition Check).
  - `b-requirements-plan.md`: read in part (Goal through Acceptance Criteria).
  - `c-design-plan.md`: read in part (up to and including Decomposition Check, D1–D7 in full).
- **Last round's improvements report** (marker names this lens): both of its findings are applied in the current file.
  - The walker now uses one prefixed-croak channel.
  - AC12 is committed to `t/cwf-manage-phase-set-history.t`.
- **Design-phase improvements report** (marker names this lens): both of its text findings are applied in c-. d- does not bring either back.
- **Change records:** I read both whole.
  - The committed record is the round-1 file.
  - The worktree record adds the D6/D7 work: the `clamp_status_value`, `_label`/`_check_file` and recency-sort sketches, Steps 3a/3b, a Step 1 check list, two more manifest entries and two more BACKLOG retirements.
  - I reviewed the whole file, not only the diff.
- **Source histories:** I did not read the six supplied histories. My finding depends only on the current code, which I read directly:
  - `TaskContextInference.pm:375-512`;
  - `TaskPath.pm` (`version_compare`, `@EXPORT_OK`);
  - the `t/` files that test the clamps;
  - TC-8a in `t/taskcontextinference.t`.
- Two histories were refused on path shape. My assessment did not need either.

**Assessment**
The additions are as small as FR7 and FR8 allow:
- one exported clamp beside the existing two;
- one private label helper, shared by both label cases;
- a sort/filter change confined to `:405-413`;
- the existing `_build_fixture` + `utime` test pattern is reused.

I weighed two alternatives:
- **Filter before sorting.** It is marginally cheaper, but it would stop mirroring the progress signal at `:448-449`. Consistency wins.
- **Sort on mtime alone.** The design round already rejected this under R2.

Neither is a finding.

**Finding (advisory, R3/R2)**

1. **Step 1 leaves three lookups to f-, and each can be answered now. One answer removes work from Step 3b.** The places are Step 1's first bullet, Step 3b's "`utime` both the files **and their directories**", and Supporting Changes' "`t/tasklayout.t`, or whichever test file covers `clamp_name`".
   - **`_get_dir_max_mtime`** (`TaskContextInference.pm:492-512`) takes the max `stat` mtime of the **regular files directly inside** the task directory (`next unless -f $path`). It never uses the directory's own mtime.
     - Fix: drop the directory `utime` from Step 3b. TC-8a already `utime`s files only (`t/taskcontextinference.t:410-416`), so follow it exactly.
   - **The clamp tests** are in `t/tasklayout.t`, which already references `clamp_name`/`clamp_task_path`.
     - Fix: name the file and drop the "or whichever … confirm at step 1" hedge.
   - **`version_compare`** (`TaskPath.pm:1298`) is `<=>`-style.
     - It is already in `@EXPORT_OK` (`:30`) and already used in `sort` blocks (`:548`, `:950`).
     - `TaskContextInference.pm:11` already imports from `CWF::TaskPath`, so the import is one more name on that line.
     - Fix: state this and delete the check.
   - **Result:** the Step 1 bullet goes entirely, Step 3b loses a conditional, and the plan stops carrying a "may" into execution.
   - **Trade-off:** none. The facts are settled by reading code, and resolving them now leaves the executor fewer branches.

Apart from this, the plan is already the smaller of the options I weighed.

Relevant files:
- /home/matt/repo/coding-with-files/implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/d-implementation-plan.md
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskContextInference.pm
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskPath.pm
- /home/matt/repo/coding-with-files/t/taskcontextinference.t
- /home/matt/repo/coding-with-files/t/tasklayout.t

```cwf-review
state: findings
summary: three setup checks deferred to execution are already answerable from the code — the task-recency helper uses only its files' mtimes (so ageing directories in the new tie-break test is unneeded work), the clamp tests live in tasklayout.t, and version_compare is a sortable comparator already exported; settle them in the plan
```