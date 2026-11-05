<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation   Task: 303.1.1
     Window start: 5396b2e3ff863363260c8310d4c5b381060b3219   Run key: 5396b2e3ff86-1792040832
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied. The eleven code points are direct review_block_set calls; the one five-lens round through the helper stays.
- improvements-2: applied. one_round takes an optional reports map; no second round driver.
Improvements review of the 303.1.1 implementation plan (d-implementation-plan.md).

**Prior context I read:** I read a-task-plan.md and b-requirements-plan.md in full. There is no c-design-plan in the enumeration, because a chore has none and 303.1's c- is the design. I did not read 303.1's c- or d-, since the closed list does not include them. This was the first round, so there was no prior lens report. I read the changeset in full. Apart from the plan files themselves (b- and d-), it contains no code paths, so I had no code to apply the changeset rubric to. Plan source #6 was not supplied (it was refused on path shape, and is probably `../site-inventory.md`). My assessment did not depend on it.

**What I checked against the code:**
- `review_block_set` (TaskState.pm:1892–1935) and `_read_normalised_for_write` (:5739). The reader already refuses symlinks and refuses input that is not UTF-8, naming the file in each case. It returns `[split /^/, $text]`, so an empty file gives `[]` and keeping the empty-file croak is correct. Reusing it is the smallest correct fix, and it meets NFR3.
- `review-report-preserve:396–397` (`read_regular` followed by `verdict_summary`). Decoding at the caller with `FB_CROAK` follows the existing pattern in Common.pm:1625/1683, WorkflowFiles.pm:750 and Backlog.pm:161. No shared decode helper exists that would justify adding one.
- `$LINE_BREAKING` (Common.pm:23). Adding a sibling `qr//` that is exported the same way is the minimum. Putting it in Common.pm is justified because 303.1.2's `scrub_summary` will reuse it.
- `t/v22-rounds.t`: `one_round` (:311) and `v22_repo` (:287). There is a limit of three rounds per phase: the test at :393 shows a fourth round needs the owner.

On the code side, the plan is already the smaller of the options. Both findings are in Step 1 (the tests).

**Finding 1 — AC2's table-driven subtest runs eleven full review rounds when one direct call each would do (Step 1, AC2 second half).**
- **What's wrong:** each of the eleven code points gets its own two-lens round. Each round runs `security-review-changeset` and `review-report-preserve` as subprocesses. The three-round-per-phase limit means each round also needs a fresh `v22_repo`, which runs `git init` and a baseline commit. That is eleven repo setups and about 22 helper subprocesses to test one regex in the summary gate. That gate is a pure check inside `review_block_set`.
- **What to do:** run the eleven-code-point table as direct `review_block_set` calls on a plain temp phase file, one lens per code point, and assert that `**State**` and `Report:` are present and `Summary:` is absent. AC3 already calls `review_block_set` directly, so the test file gains no new pattern. Keep the single five-lens end-to-end round, which covers `\xFF` plus U+202E, U+E0041 and U+FDD0. That round still proves the decode at `:396` and the gate work together through the real helper.
- **Trade-off:** the direct calls do not go through `review-report-preserve` for every code point. The path a code point takes there does not vary, though: decode, then `verdict_summary`, then the gate. The end-to-end round already exercises it. The gain is a faster `prove` run on every future run, and a test that does not depend on the round-limit mechanics. **R3, R4.**

**Finding 2 (minor) — `rounds_with` is a second round helper next to `one_round` (Step 1, first bullet).**
- **What's wrong:** `one_round` hard-codes a single security report and `--expect=security` (:321–329). A new helper built on top of it would either duplicate that setup or wrap it awkwardly.
- **What to do:** give `one_round` an optional `reports => {lens => bytes}` argument. It would default to the current security body, and its `--expect` would be derived from the map's keys. Existing callers stay unchanged, and the test file keeps a single round driver.
- **Trade-off:** this adds one optional argument to a shared helper instead of a new sub. With Finding 1 applied, the only multi-lens caller left is the five-lens round, which makes a separate helper even harder to justify. **R3.**

Everything else is as small as it can be: the three code files, the hash refresh, the inventory rows the b- Constraints require, and the Step 4 grep-gated repair, which is conditional and does nothing today.

```cwf-review
state: findings
summary: code changes are minimal and reuse the existing strict UTF-8 reader, but the test plan spins up eleven separate repos and full review rounds to check one character-class gate that direct calls would cover, and adds a second round helper where an optional argument to the existing one would do
```