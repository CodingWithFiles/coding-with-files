<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 302.6
     Plan revision: d15e3ad02e158f2248596738bd7b46e02ccc1921   Run key: d15e3ad02e15-1791880416
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — migrated trees pass the witness via their record; before the first commit the header is trusted (accepted risk); the counted A commit is the oldest after the newest delete.
- robustness-2: applied — no writes while an item is open; items are resolved under v2.1 first; an unverifiable record is replaced by fixed text that grants nothing.
- robustness-3: applied — a v2.2 record replaces the block; migrated history counts zero and stays valid when a phase is reopened; later real rounds allowed.
- robustness-4: applied — stderr only (with best-practice-1).
- robustness-5: applied — ranges removed from the notes.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/c-design-plan.md` (design, fix round 4), including the amended files in `amended-files-c4.diff`.

**Inputs.** Both predecessor reports are marked as the robustness lens. All six round-3 findings are reflected in the current file:
- D10 now composes everything and checks it before writing.
- Files with several blocks keep all of them.
- The blank record shadows earlier runs.
- The migration covers whole trees, and `create` refuses a subtask under a non-current parent.
- `previous_round` no longer reads the run marker.
- A first-commit witness was added.

The worktree change to the plan is only a Status flip. I reviewed the whole file. Code checked: every task's `a-task-plan.md` header (all 292 carrying one say `2.1`), and `task-workflow`, which never commits.

**Findings**

1. **D9's first-commit witness refuses every migrated task.** D9 refuses a task whose header differs from the top-level `a-task-plan.md` header as first committed. D10 step 4 rewrites a v2.1 tree's headers to `2.2`, but the first commit still says `2.1`. So every migrated tree hits `format-version-changed` at every dispatch point, and FR11's acceptance ("reads under v2.2") cannot pass. Two related gaps:
   - A new task's `a-task-plan.md` is not committed until its `a-` checkpoint (`task-workflow create` does not commit). Until then the witness finds nothing, and the design only covers "first commit cannot be read" as a shallow-clone refusal. A status walk or `control` call before that checkpoint would be refused.
   - `--diff-filter=A` finds several commits for a path that was deleted and re-created. The design does not say which one counts.

   Fix: accept exactly one 2.1→2.2 transition when it is backed by the committed migration record for that tree, and refuse any other change. Define what happens before the task's first commit (for example, trust the header until `a-` is committed, recorded as an accepted residual). Pin which `A` commit counts. Test a migrated fixture reading cleanly under v2.2.

2. **The mechanical commit can leave a tree no tool will read, and an open item may never close.** D10's "plan, then write" promises a byte-identical tree on refusal. But step (1) commits code's changes while judgement items are still open. Two problems follow:
   - **No tool reads the tree.** If headers are written last and an item is open, the tree holds v2.2 blocks and records under `2.1` headers. D9 refuses that as a downgrade, and only the migration may read it. The usual judgement item, a phase In Progress, Testing or Blocked, can only be resolved by running that phase's skill. Its helpers then refuse the tree, so the item can never close.
   - **Some items have no permitted fix.** An old owner or round record that fails verification becomes a judgement item ("anything else its checks refuse"). The agent cannot legitimately make an owner record verify, and NFR4 forbids re-sealing by hand. A re-run lists the item again, so the tree never completes, short of `--exclude`.

   Fix: say whether a tree with open items gets any mechanical writes. The simplest robust rule: it gets none; the items are resolved under v2.1, then the migration re-runs. For each item kind, list the allowed options, including one for an unverifiable record, such as re-sealing it in code as fixed text that grants nothing and listing it. Test both cases.

3. **The rules for v2.2 review blocks and blank records break the first time a migrated phase is reopened.** Three rules collide:
   - D3a no longer says whether a v2.2 round's preserve replaces the block or appends one.
   - D10 lets earlier blocks stand only "in a phase whose latest record is a migration record".
   - The amended FR11 keeps "blank records … valid only in a phase with no other v2.2 round record".

   When a migrated `b-`/`c-` is reopened (as D12 does to parent phases), its first new round makes the blank record invalid. The blank record then stops shadowing the old run directories, which come back as unusable rounds. The same new round makes the earlier converted blocks invalid too. A native v2.2 phase with several rounds is undefined if preserve appends.

   Fix:
   - State that a v2.2 preserve either replaces the block or appends one.
   - Restate the blank record's validity as "shadows the runs before it; later real rounds are allowed", in both FR11 and D10.
   - Keep converted blocks valid after a later round.
   - Say whether a reopened migrated `d-`'s re-sealed records count toward the round limit. With 302.5's 21 rounds, any amendment would stop at the limit at once.
   - Test a reopened migrated `c-` and `d-`.

4. **D13's deprecation notice can corrupt helper output that skills parse.** The dispatch points that print it include `control` (`ask-user` / `owner-choice:` lines), the producer (`prior_round_lens_review[<lens>]:` lines) and `plan-round-resolve`. D13 does not name a stream. A notice on stdout would break those parsers and FR12's "otherwise behaves as before". Fix: send it to stderr, and add a test that parses each helper's output on a v2.1 fixture with the notice present.

5. **The parent amendments disagree on how far 302.6's decisions reach.** This is minor:
   - Parent `c-` D-K says 302.6's D0–D12.
   - 302.6's own D12 says D0–D13.
   - Parent `b-` FR16 and parent `d-` say FR1–FR11, but FR12 now exists.

   A later reader cannot tell whether the deprecation is part of the supersession. Fix: cite D0–D13 and FR1–FR12 throughout.

Findings 1–3 leave R1 open on the migration and the v2.2 read path. Finding 4 is an R1 risk in the v2.1 path. Finding 5 is a consistency fix.

```cwf-review
state: findings
summary: the first-commit version check refuses every migrated task, since migration changes the header the first commit still records as 2.1; committing mechanical changes with open judgement items leaves trees no tool will read, and unverifiable records have no permitted fix; reopening a migrated phase voids its blank record and earlier converted blocks; the deprecation notice may corrupt parsed helper output
```