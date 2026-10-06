<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 301
     Plan revision: 0a032cdd16fcf64198eaf194376c61075ca19459   Run key: 0a032cdd16fc-1791269763
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 gates before writes: applied — D4 steps 5–6; refusal leaves both files unchanged.
- 2 read-only CHANGELOG fail closed: applied — D12 + Data Flow (structure rules on read-only inputs).
- 3 cross-task UID check: applied — D8 looks up across all tasks; other task refused.
- 4 crashed-retire GLOBAL-004 wording: applied — D12 names `retire --uid --task` repair.
- 5 UID comment position: applied — D1 position is the rule; elsewhere is CHANGELOG-009.
- 6 subtask order independence: applied — D9 restricts claim; D8 refusal names `changelog`.
- 7 bidirectional option test: applied — D11 both directions + doc example smoke test + baseline options kept declared.

I reviewed the design plan `/home/matt/repo/coding-with-files/implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/c-design-plan.md` for robustness. I checked its claims against the baseline code: `cmd_retire`, `cmd_normalise`, `_normalise_one`, `parse_args` and `resolve_entry` in `.cwf/scripts/command-helpers/backlog-manager`, and `_ensure_retired_subsection`, `bootstrap_changelog_entry`, `block_exists_in_retired_tree` and `find_changelog_entry_by_task_num` in `.cwf/lib/CWF/Backlog.pm`.

**Prior review.** The predecessor report is marked robustness / requirements. All 11 of its findings have been carried into this design: mint against the global `%taken`, fixed traversal order, retire's re-run is a no-op, UID-first dedup, retire mints a UID, ambiguity lists UIDs, `--uid` is its own selector, the writer refuses an ambiguous task, and order independence is designed for. None was dropped.

**Source history.** The supplied history of `design.md` changes nothing this lens depends on.

**What holds.** I traced the order-independence claim against `_ensure_retired_subsection`, which inserts after Notable, else after Changes, else at the end. Both orders do give the subsection order `[Changes, Notable, Retired]` and the metadata order `[Status, Impact]`. The normalise reasoning "traversal order equals write order" also holds.

Findings:

1. **D4: the normalise gates must all pass before the first write.**
   - Step 5 says "runs the existing per-file gates and writes BACKLOG, then CHANGELOG". Today `_normalise_one` gates and writes one file at a time.
   - If that interleaving survives, a CHANGELOG gate failure (AC5a–d or a post-validate error) arrives after BACKLOG is already rewritten. That is a half-applied backfill reached through a refusal, not a crash, and the reproducibility argument does not cover refusals.
   - Fix: state that the AC5 and validate gates run for both trees before either `write_tree` call. Add a test where the CHANGELOG gate fails and BACKLOG stays byte-identical.

2. **D2/Data Flow: minting against a CHANGELOG that is read but not written must fail closed.**
   - `add`, `modify --uid` and `resolve_entry` now parse CHANGELOG only to build `%taken` or look up retired blocks.
   - Data Flow says `assert_structure` runs "on every file it will write". That leaves undefined what happens when the read-only CHANGELOG has parse errors.
   - A partial `uid_index` built from a broken tree can mint a UID that already exists, and GLOBAL-004 only finds it afterwards.
   - Fix: say that any file feeding `uid_index` or a retired lookup passes `assert_structure`, and that `add` refuses rather than minting against a partial index.

3. **D8: the already-present check should use UIDs from every task, not only the target task's entry.**
   - Step 3 matches by UID inside the `--task` entry only, as `block_exists_in_retired_tree` does today.
   - UIDs are unique across both files, so suppose a crashed retire is re-run with a different `--task`, or the entry was retired before under another task. The check misses, a second block carrying the same UID is written, and GLOBAL-004 becomes an error.
   - Fix: when the entry has a UID, look it up in `retired_blocks` across every task. A hit under the same task skips the CHANGELOG write, as today. A hit under a different task is refused with "already retired under Task M".

4. **D12: a crash-recoverable retire state is reported as a bare GLOBAL-004 error.**
   - `retire` writes CHANGELOG, then BACKLOG. A crash between the two leaves the entry's UID stored in both files. This is the designed recovery state.
   - `validate` will report it as GLOBAL-004 with no next step, which conflicts with NFR2 ("name the next step").
   - Until the re-run, `modify --uid` resolves to the BACKLOG copy of an entry that has already been retired.
   - Fix: when one occurrence is a BACKLOG entry and the other a retired block, word GLOBAL-004 to name `retire --uid=<uid> --task=<N>` as the repair. Add a test for this state.

5. **D1/D3: where `retired_blocks` looks for a UID comment is unspecified.**
   - D1 places the comment as the first non-blank line, but D3 does not say whether `uid_idx` is found only there or anywhere in the block.
   - If only there, a hand-moved comment, or a `<!-- Note -->` placed above it, makes the block look UID-less. CHANGELOG-008 then fires and `normalise` mints a second comment.
   - If anywhere, the rule has to say which comment wins.
   - Fix: define the rule. A UID-shaped comment anywhere in the block but not in first position should be CHANGELOG-009 (malformed), not "missing", so that normalise never adds a second comment.

6. **D9 (minor): order independence holds only for top-level tasks.**
   - Retire-first on a subtask is refused today: bootstrap supports top-level tasks only (`backlog-manager` lines 594–597). So for subtasks only writer-first works.
   - That is a refusal, not divergent output. But "both orders give the same node" is stated without qualification.
   - Fix: restrict the claim to top-level tasks, or make the subtask retire refusal name `changelog --task=N --title=…` as the next step.

7. **D11 (minor): the FR6 drift test checks only one direction.**
   - It asserts that every `%OPTIONS` name appears in the usage text. It does not catch an option the handler reads but `%OPTIONS` leaves out.
   - With strict `parse_args`, that omission becomes a runtime refusal of an option that works today. The baseline handler reads `all`, `all-items`, `strict`, `dry-run`, `confirm`, `task`, `note` and `h`.
   - Fix: also assert that each option named in the usage text is in `%OPTIONS`. Run the documented invocations from the SKILL and the reference doc as a smoke test.

```cwf-review
state: findings
summary: normalise may write BACKLOG before CHANGELOG's gates pass; minting from an unvalidated read-only CHANGELOG can duplicate UIDs; retire dedups by UID only within the target task; a crashed retire surfaces as a bare duplicate-UID error; where a retired block's UID comment may sit is undefined
```