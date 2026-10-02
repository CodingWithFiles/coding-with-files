<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 290
     Review anchor: 1cdc3001281934283bc6660180ce2573b3c41b4c   Run key: 1cdc30012819-1790969739
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- Overlapping open BACKLOG entry ("One unreadable-directory handler in TaskPath, not one per caller"): put to the owner (trim or retire at j-).
- Helpers not beside `is_broken_tree`, `is_unreadable` undocumented: applied — moved and documented.
- Literal prefix in `t/`: accepted, deliberate pinning (FR4).

---

I read the whole changeset and the alignment set. The set reports `dropped: 0` and `defects: 1`: `central-template-pool` has `applies-when-truncated`. That entry's visible condition (templates, phase sets) is not touched by this diff, so the defect makes no practical difference here. It is still a defect, so this review rests on a set known to be incomplete.

**Entries checked (their applies-when is met)**
- `.cwf/docs/conventions/hash-updates.md`: met. All 12 edited registered files are re-recorded in the same change (sha256 only, no permission keys changed). `docs/conventions/perl.md` is not registered.
- `docs/conventions/perl.md`: met.
  - The new `t/unreadable-error.t` follows it: `#!/usr/bin/env perl`, `use utf8;`, core modules only.
  - TaskPath already loads `Scalar::Util`.
  - The convention text was updated to describe the new type, and no stale wording remains.
- `docs/conventions/design-alignment.md`: met, since named symbols are removed. A repo-wide grep (implementation-guide excluded) finds `$UNREADABLE_PREFIX` / `unreadable_detail` only in `CHANGELOG.md` (history, correct to leave) and in `BACKLOG.md` (see finding 1).
- `.cwf/docs/glossary.md`: no term affected.

The other entries (session-hygiene, shell-hygiene, tmp-paths, worktree, subagent-tool-selection, the abstractions and metaphors, commit-messages, cross-doc-references, git-path-output) do not apply to this diff.

**Reuse and abstraction**
The change reuses the existing typed-exception pattern well:
- `CWF::TaskPath::Unreadable` copies `BrokenTree`'s shape: an inline package, `overload '""'` with `fallback`, and a `blessed && isa` predicate.
- The naming parallels the existing helpers: `unreadable` / `is_unreadable` / `trap_unreadable` against `broken_tree` / `is_broken_tree` / `rethrow_if_broken`.
- `diag_path` is reused and centralised in the constructor.
- Each call site keeps its file's existing style: Core.pm imports, other files fully qualify.
- Decision 3 (Core.pm and PhaseSetHistory keep `rethrow_if_broken`) is justified: Core.pm resets `$!`/`$?` and PhaseSetHistory maps to a token.
- Leaving the warn-once dedups alone is a recorded owner decision (b-plan, "Out of scope"). I don't raise it.

**Findings (advisory)**

1. **An open BACKLOG entry is mostly done by this task but not reconciled.** `/home/matt/repo/coding-with-files/BACKLOG.md:12134` ("One unreadable-directory handler in TaskPath, not one per caller") lists the same trap sites and asks for "a blessed exception carrying a `kind` and `detail`". That is exactly what this diff delivers.
   - d-plan line 102 classes the remaining BACKLOG mentions as "historical records". This entry is not history: it is open work.
   - Its unfinished parts now read wrongly. Its PerlConventions guard row names `index($err, $CWF::TaskPath::UNREADABLE_PREFIX)`, a symbol that no longer exists, and its `== 0` anchoring bullet no longer applies.
   - The one part still live, the `eval { …; 1 } or` form instead of reading success from `$@`, is left mixed inside this diff. The TaskPath traps, `delete` and `_task_record` use `or`. `Validate/Consistency.pm` (`trap_unreadable($@) if $@`), `cwf-checkpoint-commit` `phase_files`, `Backlog.pm` and `TaskContextInference.pm` still test `$@`.
   - This is the owner's call: either cut the entry down to what is still open (the eval form, and a guard row against matching the literal prefix text), or close it. Leaving it as is leaves a duplicate that points at deleted names.

2. **The predicate is not next to its sibling or documented like it, against NFR3 and d-plan Step 2.** NFR3 says "its predicate beside `is_broken_tree`, documented as `BrokenTree` is", and Step 2 says "beside `BrokenTree`".
   - In `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskPath.pm`, the `Unreadable` package sits beside `BrokenTree` (~line 627). But `unreadable`, `is_unreadable` and `trap_unreadable` are at ~157–191, where the deleted prefix block was, about 400 lines from `broken_tree` / `rethrow_if_broken` / `is_broken_tree` (~540–566).
   - `is_unreadable` has no header comment, while `is_broken_tree` has one.
   - Moving the three subs next to the broken-tree trio would make the two kinds of error read as one pattern.

3. **Minor: the literal prefix now appears 7 times in `t/`.** The package comment calls the overload "the prefix text's one home", which holds for `.cwf/lib` + `.cwf/scripts` (FR1 AC1). The literal is now repeated in `t/taskpath.t` (×5), `t/workflowfiles.t`, `t/task-workflow-delete-containment.t` and `t/lib/CWFTestShim/BrokenTreeAt.pm`.
   - The deleted delete-containment comment ("the live wording, so TC-1d cannot go stale") gave the reason for the old variable.
   - The plan accepts this (pinned text, d-plan Supporting Changes). I'm noting that the repetition is deliberate test pinning, not a second source of truth.

```cwf-review
state: findings
summary: the typed unreadable error copies the BrokenTree pattern correctly, but an open BACKLOG entry asking for the same refactor is left pointing at deleted names, and the new predicate and trap helpers sit far from is_broken_tree, without its doc comment, against the plan's "beside" requirement
```