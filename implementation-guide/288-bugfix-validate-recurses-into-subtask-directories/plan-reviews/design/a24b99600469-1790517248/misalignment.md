<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 288
     Plan revision: a24b99600469d558a623d1ef401c63537823ff16   Run key: a24b99600469-1790517248
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- Cite perl.md's sanction of the hand-rolled /^\d/ walker: applied. The revised design cites perl.md § Directory enumeration for keeping the name rule the caller's.
- Match Consistency's fix wording: applied (D5).
- Symlink filter misattributed to Consistency::validate: applied. It now names `_collect_nodes` (`Consistency.pm:95`).

**Misalignment review: Task 288 design plan (first round)**

The predecessor report's marker names the misalignment lens (requirements plan). The author applied all three of its findings here: D1 names the existing walkers and explains why neither is reused, D3 builds on Consistency's `**Readable**` violation, and D5 uses `clamp_task_path`. None of them is re-raised.

What I checked: the plan against the alignment set, which has 0 dropped entries and 1 defect (the `central-template-pool` applies-when text is truncated, but that entry does not apply to this change). The entries that apply are `perl.md`, `hash-updates.md` and `decimal-hierarchical-numbering.md`. I also applied the dead-code plan-time heuristics and read the current code:
- `.cwf/lib/CWF/Validate/Workflow.pm`
- `.cwf/lib/CWF/Validate/Consistency.pm:81-139`
- `.cwf/lib/CWF/TaskPath.pm:208-217`
- `.cwf/lib/CWF/TaskLayout.pm:88-105`

The source histories supplied (`design.md`, `workflow-steps.md`) have nothing to do with this change. The modules the design depends on were not in the derived citation set. I read them at HEAD, and no finding depends on history.

The design is well aligned. It reuses `_is_workflow_file`, `_check_file`, `_violation`, `parse_dirname`, `clamp_task_path`, the `**Readable**` field and the `mode_guard`/`permissions_enforced` fixtures. It adds no exports and no knobs. The one new sub has a single caller, which a recursion needs, so the single-callsite heuristic does not apply. The plan states the parallel-walker question and resolves it. Findings, all minor:

1. **D1 argues from the wrong authority and leaves out the convention that settles it.** It justifies the hand-rolled walker by rejecting a `parse => 0` option on `list_task_dirs`. But `docs/conventions/perl.md` § Directory enumeration (lines 62-70) already approves exactly this: use `list_task_dirs` only when you are asking its question, and it names `CWF::Validate::Workflow`'s `/^\d/` walker as deliberately hand-rolled. **Fix:** cite `perl.md` in D1's rationale, so the implementation and exec reviewers find the decision already settled by convention rather than argued afresh. The same section says "croak on any other `opendir` failure". D3 reports a violation instead of croaking, which matches Consistency's trap in effect, and D3 should say so in one clause.

2. **D5 says "one vocabulary" but only the field name matches.** Consistency's violation uses a set fix sentence ("Cannot read task directory <label> — its subtree was NOT validated. Fix the directory's permissions or remove it, then re-run.") and the fallback label "task <num> (directory name not printable)". D5 specifies its own fallback, "(unprintable subtask directory under …)", and only paraphrases the fix text. **Fix:** make the fix sentence the same as Consistency's apart from the label. Keep the different fallback, since an unparseable name has no `<num>`, but say that this is why it differs.

3. **D2 misattributes the symlink filter (nit).** D2 says "`Consistency::validate` filters top-level symlinks with `!-l` at every level". The filter is in `Consistency::_collect_nodes` (`Consistency.pm:95`). D3's coupling comment and tests depend on this rule, so name the sub correctly so the comment points at the code it is coupled to.

The Constraints section correctly applies `hash-updates.md`. The Technology Stack follows `perl.md` (core modules only, `opendir`/`readdir`).

```cwf-review
state: findings
summary: design reuse is sound; minor: cite perl.md's explicit sanction of Workflow's hand-rolled /^\d/ walker, and match Consistency's unreadable-directory fix wording rather than only its field name
```