<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 289
     Plan revision: 7d7d6d2847b841c605607ca00477f53685e7169c   Run key: 7d7d6d2847b8-1790762555
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 FR2/NFR3 reverse perl.md's hand-rolled allowance: applied — FR2 narrowed to identity and decisions; deliberate grammars stay with a stated reason; NFR3 allows one-level listers.
- 2 FR7 vs `_diag_path` policy: applied — FR7 names both policies; `cwf-manage:681` dropped as a gap.
- 3 name the clamp functions / replace `_clamp_status`: applied — Constraints.
- 4 FR3 overrides number-derived parentage: applied — "which rule wins" stated; leak entry is a 289.1 deliverable; validate violation left to design.

Misalignment review of `/home/matt/repo/coding-with-files/implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/b-requirements-plan.md` (requirements).

**What I checked.** I checked the plan against the alignment set entries whose conditions apply: perl.md, decimal-hierarchical-numbering, standing-requirements, hash-updates and the glossary. I also checked it against the code the plan builds on: `CWF::TaskPath` (`walk_task_tree`, `list_task_dirs`, `list_md_files`, `_diag_path`, `$UNREADABLE_PREFIX`), the clamp helpers in `CWF::TaskLayout` and `SubtaskGate::_clamp_status`. The standing requirements match the source file exactly. The plan builds on `walk_task_tree` and the one-level primitives rather than writing new ones, which is correct. The alignment set reports 1 defect (the central-template-pool `applies-when` was truncated). That entry does not bear on this plan. Three source-history artefacts were not supplied because of the path cap. I read the files they would have covered directly at HEAD, so no finding depends on them.

**Findings**

1. **FR2 and NFR3 contradict perl.md's rule on per-site naming, and the plan does not say so.** `docs/conventions/perl.md` (lines 62–81) says `walk_task_tree` "leaves the name rule to the caller's required `select`". It also says a site with a deliberately different grammar "should stay hand-rolled". It names two such sites: `CWF::Validate::Workflow`'s top-level loop (`/^\d/`) and `CWF::TaskContextInference`'s phase-file matcher (`/^[a-j]-.*\.md$/`). The plan conflicts with this in three places:
   - FR2 ("every walker recognises the same set of task directories") requires one name rule everywhere.
   - NFR3 ("the only other directory listers are the one-level primitives") would bring those hand-rolled one-level listers under the primitives.
   - The 289.3 row puts exactly those two sites in scope, plus `Backlog.pm` and `cwf-checkpoint-commit`.

   NFR3 only says perl.md "names them", which reads as an addition, not a reversal. **Fix:** do one of two things.
   - Narrow FR2 and NFR3 to the gaps the audit found (`resolve_num`'s `[a-z]+`, status's `[a-z]+`, `find_children` re-resolution). Keep deliberately different grammars and one-level listers hand-rolled, as perl.md allows.
   - Or state openly that perl.md's rule is being changed, and list which sites lose their exemption and why.

2. **FR7 and NFR2 conflict with the existing error-path policy in `_diag_path`, without saying so.** `.cwf/lib/CWF/TaskPath.pm:106-112` records a deliberate choice: unreadable-directory croaks use `_diag_path` (control bytes replaced with `?`), and specifically *not* `clamp_name`. The reason given is that the refusal must name the path, and `clamp_name` withholds names it cannot vouch for. The plan conflicts with this in two ways:
   - The audit treats `cwf-manage:681` ("only control characters replaced") as a gap, yet that is the same policy as `_diag_path`.
   - FR7 requires error text to be "clamped or withheld", while NFR2 requires every message to name the directory "(clamped)". Under `clamp_name` those two cannot both hold for an unsafe name.

   **Fix:** name which of the existing policies applies to error text. Use `_diag_path` for diagnostics that must name a path, and `clamp_name`/`clamp_task_path` for report and violation text. If `_diag_path` is to be tightened, the requirement should say so; otherwise it will fight the documented decision.

3. **FR7 says "the project's clamp rules" but does not name them, and the gate fix should reuse the existing one.** The rules already exist as exported functions: `CWF::TaskLayout::clamp_name`, `clamp_task_path` and `clamp_status_value` (TaskLayout.pm:89-121, the last added in Task 288 for exactly this Status case). `SubtaskGate::_clamp_status` (SubtaskGate.pm:314) is a second, weaker copy: it only collapses whitespace and truncates. AC8's "Status value with an ESC byte is withheld by the gate" should be met by replacing `_clamp_status` with `clamp_status_value`, not by patching it. `PhaseSetHistory::_clamp` already wraps `clamp_name` the same way. **Fix:** name these functions in FR7, and add "`SubtaskGate` uses `clamp_status_value`" to 289.1's sites.

4. **FR3 contradicts the decimal-hierarchical-numbering abstraction, and the plan does not record it.** `.cwf/docs/abstractions/decimal-hierarchical-numbering.md` says parentage "is derived by string arithmetic, never stored". It also says there is "no way for the recorded hierarchy to disagree with the directory layout". FR3 makes directory containment decide parentage for the gate, `delete` and the status view, so `5/6.1-…` counts as 5's child. Failing closed on `delete` and the gate is sound. But this is a case the abstraction says cannot happen, and its "Where it leaks" section does not list it. **Fix:**
   - Make the requirement state which rule wins: the directory decides for safety decisions, and the number decides for identity and resolution.
   - Add a leak entry to the abstraction doc, since a changed hierarchy-resolution file falls under its `applies-when` condition.
   - Decide whether a misnumbered child is also a `validate` violation. At present nothing flags it.

```cwf-review
state: findings
summary: plan imposes one name rule and routes all listers through the shared primitives, reversing perl.md's allowance for hand-rolled grammars without saying so; conflicts with the documented error-path naming policy; should reuse clamp_status_value instead of patching the gate's weaker copy; lets directory layout override number-derived parentage without recording the leak
```