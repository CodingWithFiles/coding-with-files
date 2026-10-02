<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 289.5
     Plan revision: d06670b1f491a31f624b2e25495bf44b5af921b4   Run key: d06670b1f491-1790927379
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 report_label distinctness: rejected as a requirement change; the reason is recorded in FR2 — the tree invariant makes number sequences unique for any unreadable subtree a sound tree can produce.
- 2 FR5 should follow the status view's split: applied — FR5 names it and keeps the Core.pm pairing comment true.
- 3 stripper gaps and wider effect: applied — FR6 names the contexts (including unterminated POD) and states the effect on the other source rules is intended.

The plan mostly follows existing code. Three requirements claim more than the helpers they reuse actually deliver, or leave out a precedent the code already has.

**What I checked.** I read the plan against the alignment set, the parent's item list in a-task-plan.md § Goal, and the helpers the plan names:
- `TaskPath::unreadable_detail`, `rethrow_if_broken`, `skipped_subtree_text` and `enumerate_tasks`
- `TaskLayout::report_label`
- `PerlConventions::_strip_pod_and_comments`
- `record-phase-sets` and the status view's exit codes.

**What is aligned.**
- NFR3 says to reuse the existing helpers instead of writing new message parsing at each site.
- The Constraints section refreshes sha256 entries in the same commit, which matches `.cwf/docs/conventions/hash-updates.md`.
- The four standing requirements appear word for word, per `.cwf/docs/conventions/standing-requirements.md`.
- The plan stays on core modules, per `docs/conventions/perl.md`.
- FR1's case of a checkout path containing whitespace is already handled by `unreadable_detail`, whose greedy last-" at " strip is at TaskPath.pm:179.

**Findings**

1. **FR2 and AC2 promise more than `report_label` gives.** FR2 says "two different withheld paths give two different violations", and NFR3 says to use `report_label` to get there. But `report_label` (TaskLayout.pm:131–144) only makes two labels differ when the *task numbers that parse* differ. Two withheld paths with no number that parses, or the same numbers, both come out as `(unprintable task path)` with the same bracket. AC2 only tests the case where the numbers differ. Fix one of two ways:
   - reword FR2 to the helper's actual contract ("distinct whenever their parseable task numbers differ"); or
   - state that `report_label` itself must change, and that this also affects the two task-tree validators that already use it.

2. **FR5 does not cite the status view's existing split.** The status view already separates the two cases:
   - it exits `EX_ERROR` (1) with "cannot read the task root" at StatusAggregator/Core.pm:185;
   - it exits `EX_UNREADABLE` (3) for a partly unreadable tree.

   A comment at Core.pm:31–32 says record-phase-sets uses 3 "for the same partial condition", so the two tools are meant to stay paired. In record-phase-sets, 1 is already `EX_USAGE` (line 44), so its numbers cannot simply match the status view's. FR5 should name the status view's root-unreadable/partial split as the pattern to follow, and should require the pairing comment in Core.pm to stay true. Without that, the design is free to pick a code with nothing to anchor it.

3. **FR6 claims more than the stripper NFR3 names can do.** FR6 says the trap line counts "only where Perl runs it" and that a copy after `__END__`/`__DATA__` does not count. The stripper NFR3 points to, `_strip_pod_and_comments` (PerlConventions.pm:667–694), has three gaps:
   - it does not handle `__END__`/`__DATA__` at all;
   - it only removes POD blocks that close with `=cut`;
   - it only drops whole-line comments, and describes itself as "heuristic, not a full Perl parser".

   Two things follow:
   - If the stripper is extended, every `@SOURCE_RULES` row and the git-capture check in `_check_file` see different input too. NFR4's "stricter, never looser" covers only the hook check. The requirements should say whether that wider effect is intended, or whether the `__END__` cut is limited to the hook check.
   - Either narrow FR6 and AC6 to the forms the reused stripper actually handles, or add the POD case with no closing `=cut` to AC6.

**Gaps in my inputs**
- The alignment set reports `defects: 1`: the applies-when for `central-template-pool` (`.cwf/docs/abstractions/central-template-pool.md`) was truncated. FR2 touches phase-set history only for labelling, so I judged it not applicable, but I could not read the full condition.
- `plan_source_history[#1]` was refused because of its path shape. None of the findings above depended on it.

```cwf-review
state: findings
summary: reused helpers fall short of the stated guarantees — report_label only separates withheld paths whose parsed task numbers differ, and the POD/comment stripper ignores __END__ and POD with no closing =cut; record-phase-sets' new exit code ignores the status view's existing root-unreadable/partial split
```