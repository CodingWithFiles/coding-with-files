<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 348
     Window start: d94465633b4af7a39b707e8e1e33c0cee3e80958   Run key: d94465633b4a-1798466487
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; the reference section keeps what a reader of the values needs and links to the glossary for the rest (Simple)

## What I checked

I read the whole changeset and the previous round's report, whose marker names this lens. I then read the code and text around each change:
- `_compact_ledger` and `_compact_lines` in `.cwf/lib/CWF/ArtefactHelpers.pm`
- `ledger_entry_text`, `read_ledger` and `read_ledger_entry` in `.cwf/lib/CWF/Common.pm`
- the header of the SubagentStart hook
- the glossary's "launch ledger" entry
- the "Run attribution" section of `security-review.md`
- the compaction tests in `t/artefacthelpers.t`

I ran no tests; this grant only reads and searches.

**The previous finding is fixed.** `_compact_lines` now gives every line one key, and the two-case handling is gone. By reading, behaviour is unchanged for both kinds of line:
- A capture-record line is its own key. Identical lines share a run id, and so an age.
- A ledger line is keyed by its reviewer id.
- The existing record tests and the Task 348 subtest (readable and oversize) cover both.

**Reuse is otherwise good.** Compaction still has one implementation, used by the ledger and the capture record. The two comment pointers now use the link form already used in `.cwf/lib/CWF/TaskState.pm` line 4217, and they point to the one table of values instead of copying it. The remaining code changes are comments and recorded hashes.

**Considered, not raised.** `_compact_ledger` calls `_compact_lines` with the same arguments on two paths. That predates this window and the diff does not touch it.

One small duplication remains in the documentation.

## Findings

1. **The two facts about `agent_id` are explained in full in two documents, and this diff had to rewrite both**

   Location: `.cwf/docs/skills/security-review.md`, lines 539-547, and `.cwf/docs/glossary.md`, lines 814-825 (the "launch ledger" entry).

   Both passages say that the design rests on two undocumented facts. Both explain that losing the first makes every reviewer unattributed at once. Both explain that breaking the second makes a genuine report count as late and go missing. The diff corrects the second point in each file separately, and `security-review.md` grows by two lines to do so.

   The glossary entry already holds the full explanation and already links to the "Run attribution" section for the values. The `security-review.md` paragraph could keep only what a reader of the values needs, and link back for the rest. For example:

   > `ledger-unavailable` is the standing guard for `agent_id` staying the same from start to stop. Nothing guards the other fact the ledger rests on, that an id is not given to a different reviewer: see [launch ledger](../glossary.md#launch-ledger).

   This saves about five lines and leaves one place to correct next time. The loss is that a reader of `security-review.md` follows a link to learn what a reused id would cause. My search of `t/` for the paragraph's key phrases found no test that pins it. The file's recorded hash would need refreshing.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the code reuses existing helpers and the earlier compaction simplification is in place; the two undocumented facts about reviewer ids are still explained in full in both the glossary and the security review guide, where a link would do
```