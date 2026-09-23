<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: implementation   Task: 280
     Plan revision: c1dfc529fd16ab781435e9dbec9b6fc2c97e09a4   Run key: c1dfc529fd16-1790107204
     Over cap: n/a
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 Baseline absent (101/252) or unreachable: applied — mtime pre-filter off, run continues, stated on the diagnostics line; tests.
- 2 Non-object JSON and pre-check dereference: applied — counted `malformed`; `message` type-checked before `message.content`; fixtures.
- 3 Impossible dates: applied — `timegm` croak converted to a shape change; fixture.
- 4 Sort tie-break and readdir order: applied — explicit `(t, line index)` key; file names sorted; equal-timestamp test.
- 5 No-recognised-kinds per file: applied — global rule with refusal and counter-case tests.
- 6 Untested refusals and boundary parsing: applied — missing/unopenable projects dir, missing HOME, empty CLAUDE_CONFIG_DIR; zero-boundaries rule stated and tested; `parse_boundaries` tests for dedup, unknown stem, retrospective subject, number near-misses.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/280-feature-hours-based-estimation-and-active-hours/d-implementation-plan.md` (implementation lens).

**Inputs.** The prior-lens report (design phase) is marked robustness. All seven of its findings were applied in `c-design-plan.md`, and the plan carries most of them through as tests: out-of-order sort, mixed-branch gap owner, the open phase after all phases close, lexical cwd confinement, and vanished files counted as `unreadable`. This is the first round on this plan file, so there is no change record for it. I did not need the source-history artefacts.

**What I checked.**
- The design's D-A to D-E sections against the plan's Steps 3 to 6.
- The checkpoint subject format (`cwf-checkpoint-commit:130`, and the real `Complete retrospective — …` subjects in the log).
- Whether the a-plans carry `**Baseline Commit**`.
- Whether any live transcript lacks every used kind. I counted `type` values only. There are 0 of 46.

Findings:

1. **The baseline is undefined for most existing tasks.** Step 6 takes the mtime pre-filter's baseline from the a-plan's `**Baseline Commit**`. But 101 of the 252 `a-task-plan.md` files have no such field, and a recorded commit can also be unreachable (a GC'd rebase). The plan does not say what happens in either case: refusal, no mtime pre-filter, or a fallback such as the earliest boundary. It has no test for either. Fix: state the rule in Step 6. Keeping it conservative means dropping the mtime pre-filter, not refusing, because the other pre-filter still bounds the work. Add both cases to the Step 6 tests.

2. **Valid JSON that is not an object escapes the shape check and becomes a crash.** JSON::PP accepts a bare scalar or an array by default (`allow_nonref`). A line such as `3` or `[]` decodes successfully, and the `->{type}` dereference then dies with a non-`shape change:` message. Step 6 re-throws that as a bug, so the user gets exit 255 instead of a counted skip. The same crash follows if a used key is dereferenced before its type is checked, e.g. `message` as a string before `message.content`. Fix: in Step 3, count a non-hash decode as `malformed` (or a shape change, but say which), type-check `message` before reaching into it, and add fixtures for both.

3. **A date that fails `timegm` is not a shape change.** A timestamp can pass the ASCII regex and still name an impossible date (month 13, day 40). `Time::Local::timegm` then croaks with its own message, and Step 6 re-throws that as a bug. Fix: wrap the conversion and turn its failure into `shape change: timestamp on <kind> …`. Add a fixture.

4. **The sort order is not pinned, which puts FR3 determinism at risk.**
   - Step 4 says entries are "sorted first with markers kept" but names no tie-break. The design requires a stable sort with file order breaking ties. Perl's `sort` is stable only under `use sort 'stable'`, and equal timestamps are common, so a turn end tied with a prompt can resolve differently. Fix: sort on `(t, line index)` explicitly.
   - `readdir` order is unsorted, and the design's "stops at the first shape change" makes the reported file depend on it. Fix: sort file names in `list_transcripts`.
   - The "two runs identical" test cannot catch either problem, because both runs see the same `readdir` order.

5. **The "no recognised entry kinds" test is per file, where the design's rule is global.** Step 3 tests "a file with no used-kind entry … is 'no recognised entry kinds'". D-E applies that rule when files were read but no used-kind entry was found at all. A per-file rule would refuse the whole run on one benign file that passes the `/<num>-` pre-filter but holds only ignored kinds. Fix: test the aggregate rule and add a counter-case where one such file sits among normal files and the run succeeds.

6. **Refusal paths and boundary edge cases in the design have no step or test.**
   - The design lists "unreadable transcript directory" as an exit-1 refusal, but the Step 6 exit-1 list omits it. A missing `<config root>/projects/`, a missing `HOME` with `CLAUDE_CONFIG_DIR` also unset, and an empty `CLAUDE_CONFIG_DIR` are also untested.
   - Zero boundaries (a task before its first checkpoint) is untested. The "last boundary's phase" in the open-phase rule is then undefined, so state the rule.
   - Boundary parsing is untested:
     - de-duplication of cherry-picked `(letter, time)` pairs;
     - an unknown stem counted in `unknown_stems`;
     - the retrospective subject with its `— …` suffix, which matches only the `\b` pattern and not `… phase$`.

   Fix: add these to the Step 5 and Step 6 test lists.

Everything else is sound for this lens: tests come before each unit, only `shape change:` is caught and everything else is re-thrown, handle-based open checks cover symlinks and FIFOs, confinement is lexical, and the live run is framed as evidence, not an assertion.

```cwf-review
state: findings
summary: tasks with no recorded baseline commit (101 of 252) have no defined baseline; non-object JSON lines and impossible dates crash as bugs instead of being counted or flagged as shape changes; the tie-break in the sort and the transcript read order are unpinned, so determinism rests on luck; the no-recognised-kinds check is per-file where the design's is global; zero-boundary, missing-projects-dir and checkpoint-dedup/retrospective-subject cases are untested
```