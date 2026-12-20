<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 330
     Window start: 276401552df93f52d9e336dafb5b854d90e96489   Run key: 276401552df9-1797789022
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; Correct: the test now reads the signals directly, so a timeout reaches the assertion that names it

I checked the diff against the helpers it depends on: `CWF::TaskLayout::{plan_file_of,resolve,compare}`, `CWF::TaskState::{status_get,state_done,state_achievable}`, `CWF::MarkdownParser::find_field_line` and `correlate_signals`. I read the code only and ran no tests; this lens needed no run result.

**Production code (`.cwf/lib/CWF/TaskContextInference.pm`): sound.** Doubtful cases keep the task counted, which is the safe direction, because an inconclusive result makes the write guard deny.

- **No `a-` entry, a missing directory, or one that can be listed but not searched:** `plan_file_of` uses `lstat` and returns undef, so the answer is "not cancelled".
- **Symlinked, FIFO, unreadable, non-UTF-8 or statusless phase file:** `status_get` returns `Unknown`, which is not in `%NO_WORK`. The task still counts and the read does not block.
- **Entries of the wrong file type under an expected name:** `compare` files these under `missing` with a reason other than `absent`. The diff adds them back to the list, so a planted symlink cannot drop out of the check.
- **Off-set phase files:** these are included, so In Progress work outside the type's set still counts.
- **Undeterminable layout:** handled explicitly before the arrayrefs are dereferenced, so undef is never dereferenced.
- **Project-defined or differently cased statuses:** not in the set, so the task counts.
- **`all` over an empty list is true:** this is reachable only if the `a-` file vanishes between the two reads, and the effect is one refresh without that task.
- **Progress condition changed from `defined` to truthy:** a zero was already removed by the `score > 0` filter after ranking, so the winner is the same.
- **Excluding before ranking:** this exposes the second-ranked task instead of silencing the signal, so a real disagreement is not hidden.
- **Warnings:** `_carp_once` removes duplicates per directory, so the extra `compare` call adds no noise.
- **`List::Util::all`:** core, and the codebase already uses it.

The trade-off (a few repeated reads, only for tasks still open, against the active task being hidden) fits the standing requirements. The guard-widening effect is recorded in the requirements as put to the owner.

**Tests:** file times are set explicitly, the unreadable-file cases skip where permissions are not enforced, and the working directory is restored on failure. One assertion cannot do what its label says.

## Findings

1. **The FIFO test's "returns within the alarm" assertion cannot fail on a timeout**
   Location: `t/taskcontextinference.t`, subtest "Task 330 TC-11" (lines 767-775). The ALRM handler dies with `timeout`, but the call under test is `infer_task_context`, whose body runs inside its own `eval`. That `eval` rethrows only broken-tree errors. It turns anything else into a warning and a `confidence => 'error'` hash. If a FIFO did block, `$@` in the test would be empty and "returns within the alarm" would pass. The regression is still caught, because the next assertion would get undef instead of `['3','9']`, but it would be reported as "the task still counts", which points at the wrong cause. The Task 289.2 test this copies calls `_infer_phase` directly, so its alarm does reach the test. Either call `get_all_signals()` under the alarm and assert on recency's top, or drop the first assertion and name the timeout in the second one's label.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the cancelled-task check keeps a task counted on every doubtful file; one minor test flaw: the named-pipe test's timeout assertion can never fail because inference catches the alarm itself, though the next assertion still catches a hang
```