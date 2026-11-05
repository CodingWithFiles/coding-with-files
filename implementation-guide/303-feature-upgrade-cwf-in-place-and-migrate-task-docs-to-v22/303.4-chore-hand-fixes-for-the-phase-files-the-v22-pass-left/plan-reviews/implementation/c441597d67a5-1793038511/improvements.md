<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation   Task: 303.4
     Window start: c441597d67a5e55c4e1cd4209618a583c749807e   Run key: c441597d67a5-1793038511
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — 303.4.1's report mode names the confirmed sub-cause; `reason-fill.pl` only maps it to a sentence; the table is the provisional sentence vocabulary

**What I read:** the d- plan in full, and both prior files listed as written (a-task-plan.md and b-requirements-plan.md), also in full. There is no c- design plan: a chore has none, so it was absent from the enumeration. I read the round-1 improvements report, and its marker names the improvements lens. I also read the whole changeset. I did not read the parent's plans or 303.3's d- this round, because nothing in this round's findings depends on them. I did not open the two plan-source histories. Instead I grepped the migration script itself (`.cwf/scripts/migrations/migrate-v2.1-to-v2.2`).

**Round-1 findings, checked against the current file.** All three have been applied:
1. The "Useful" bullet now says the shipped change confirms the sub-cause itself, and that this repository's reasons come from a scratch script.
2. `open-phase-rounds.pl` has been dropped.
3. The two reused scripts are checked against 303.3's recorded hashes rather than having their fixtures re-run.

**What I checked against the codebase.** The migration calls `CWF::TaskState::closure_refusal` in scalar context and records only the class (lines 321–324). Settling an item by reason is a single flag, `by_reason` (lines 259 and 302). This means 303.4.1, as now scoped ("the migration itself confirms, from `closure_refusal`'s detail and the phase's history, that the phase closed before the rule"), has to build a shipped sub-cause classifier.

**Finding 1: the sub-cause classifier gets built twice.** This is in the Scratch-only `reason-fill.pl` entry and its seven-row table, Step 0.2's `reason-fill.pl` fixtures, and "What 303.4.1 must deliver".
- After this round's changes, 303.4.1's shipped migration and the scratch `reason-fill.pl` both classify each closure item from the class, the `closure_refusal` detail and file-text checks.
- They can disagree. Suppose `reason-fill.pl` writes a sentence for an item that 303.4.1 decides does not qualify. Then Step 5.4 ("no open item remains") stops the task.
- The d- table also settles in advance which sub-causes get a reason. The plan itself says that choice is "303.4.1's security decision".
- **Fix (simpler alternative):** add one more outcome to "What 303.4.1 must deliver": the report-mode record names the confirmed sub-cause on each qualifying closure item, for example in `found:` or a sibling line. `reason-fill.pl` then only maps that sub-cause to its fixed sentence. Unqualified items, and owner reasons from `owner-reasons.tsv`, are handled as now.
- **What it removes:** `reason-fill.pl`'s own `closure_refusal` call, its file-text checks, and its "two rows match" and "class differs from `found:`" fixtures. The table in d- becomes just the sentence vocabulary, and the sub-cause rows come from 303.4.1.
- **Sequencing:** this works because Step 5 runs after Step 4, when 303.4.1 is already merged.
- **Trade-off:** you lose an independent cross-check between two classifiers. But a disagreement can only stop the task, and it would be found anyway by Step 5.4's report-mode re-run. On the other side, you get one definition of each sub-cause instead of two, fewer fixtures, and 303.4.1's security decision is no longer pre-empted. Under R3 this alternative should win, though by a small margin, since the scratch copy is one-off.

**No other findings.** I weighed `record-gate.pl` and kept it. It checks `reason-fill.pl`'s output independently of that script, as `rename-gate.pl` does for the renames, and it also checks the hand-typed owner reasons. The Step 1 measurement run in a throwaway clone also stays: it has to happen before the Step 2 decision commit, which b- AC2 requires before any hand change.

```cwf-review
state: findings
summary: the closure sub-cause classifier would be built twice, once in the shipped migration change and again in the scratch reason-filling script, and the two can disagree; have the migration record the confirmed sub-cause and let the script only map it to a sentence
```