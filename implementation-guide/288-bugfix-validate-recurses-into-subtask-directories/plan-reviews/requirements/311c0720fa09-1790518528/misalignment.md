<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 288
     Plan revision: 311c0720fa09c3ab4f15969d15bcef2b53c3a3cd   Run key: 311c0720fa09-1790518528
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- FR3 label names the wrong clamp: applied. NFR4 names `clamp_task_path`, with a fixed placeholder on failure.
- FR5(f) invents a term: applied. It now uses the glossary's task-path when the start is the task root.

**Misalignment review: Task 288 requirements plan (round 2)**

I read the plan as it stands, last round's misalignment report, the committed and worktree change records, and the alignment set. The set reports `defects: 1`: the `central-template-pool` applies-when line is truncated. That entry is not engaged here, so the defect does not affect this review. The entries I applied were `perl.md` (§ Directory enumeration), `hash-updates.md`, `standing-requirements.md`, `decimal-hierarchical-numbering.md` and the glossary. Three of the four cited source histories were refused on path shape. I read the current code directly instead (`.cwf/lib/CWF/TaskPath.pm`, `.cwf/lib/CWF/TaskLayout.pm`, `.cwf/lib/CWF/Validate/Workflow.pm`, `.cwf/lib/CWF/Validate/Consistency.pm`), so no finding depends on history I did not have.

**Last round's findings, checked against the current file**
- **Existing walkers not named:** fixed. The owner's shared-walker decision names every existing walker, puts the migrations in a BACKLOG follow-up, and FR5 places the new facility in the task-path layer.
  - FR5(d) reuses `_list_dir`'s contract: an absent start is empty, and an unreadable start fails with `$UNREADABLE_PREFIX`.
  - FR5(c) matches the pattern `enumerate_tasks` already uses: report the unreadable directory and continue.
  - FR5(g) and FR2's `/^\d/` rule quote `perl.md` correctly on keeping each walker's name rule its own.
- **Duplicate unreadable-directory report with Consistency:** now a stated, owner-scoped trade-off in FR3, closed by the follow-up. That is acceptable.
- **`clamp_task_path` not named:** last round this was marked n/a because no subtask label was printed. The rewrite brings it back (finding 1).

**Findings**

1. **The FR3 directory label names the wrong clamp.** NFR4 says the FR3 violation's directory label "is clamped under the off-set report's never-echo policy". The off-set report clamps with `CWF::TaskLayout::clamp_name` (`Workflow.pm:151`, `:157`). That function rejects `/` (`TaskLayout.pm:92`). A nested subtask label such as `288-x/288.1-y/288.1.1-z` would therefore always fail it, and every FR3 label would be withheld. The utility built for exactly this is `CWF::TaskLayout::clamp_task_path` (`TaskLayout.pm:96-105`). It has the same never-echo contract and applies it one path segment at a time. Fix: in NFR4, name `clamp_task_path` as the clamp for the FR3 label (the directory's path relative to the task root). Name `clamp_name` only if the label is a bare directory name.

2. **FR5(f) invents a term the glossary already has.** "Its path relative to the start" is a **task-path** when the walk starts at the task root. The glossary defines that term (`.cwf/docs/glossary.md` § task-path), and it is the key that stored task references and the phase-baseline store already use. FR5(f) exists so the follow-up "can key on paths rather than re-resolving by number". Fix: say the relative path is the task-path when the start is the task root, and use that term. This ties the walker's output to the existing identifier contract and avoids a parallel notion of path.

Everything else fits the existing codebase:
- The scope exclusions are explicit.
- The Constraints follow `hash-updates.md` and `perl.md`.
- The standing requirements are copied verbatim.
- FR5(e) sorts at each level, as `_list_dir` already does.

```cwf-review
state: findings
summary: the subtask unreadable-directory label is specified under clamp_name's policy, which rejects '/' and would withhold every nested label — clamp_task_path is the existing utility; the walker's relative path should be named as the glossary's task-path
```