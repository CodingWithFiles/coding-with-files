<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 291
     Plan revision: c31c5441e5c31884f444a078d69a1caf81400188   Run key: c31c5441e5c3-1790980418
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 lint exists as row 8: applied (FR9), including the row comment and the perl.md update.
- 2 TaskLayout opendir: applied. Other modules' raw opendir stays out of scope, as now.
- 3 perl.md enumeration text: applied. Updated with FR9.
- 4 perl.md walker contract: applied (FR3).
- 5 closure_refusal attach point: applied. OD2 names it as the attachment point.
- 6 WarningBaseline: applied. OD2 names it with the contract conflict, and design picks the smaller option.
- 7 reuse @SCAN_ROOTS: applied (FR10).

Misalignment review of `/home/matt/repo/coding-with-files/implementation-guide/291-chore-simplify-walker-and-delete/b-requirements-plan.md` (requirements).

I checked the plan against these alignment-set entries: `standing-requirements.md`, `docs/conventions/perl.md`, `hash-updates.md`, `git-path-output.md` and `design-alignment.md`. I also checked it against the code it changes. Set degradation: `defects: 1` (the `central-template-pool` applies-when field was truncated). It does not affect this plan, because no template or phase set changes. The R1–R4 block matches the canonical text.

**Findings**

1. **FR9 restates a lint that already exists.** `.cwf/lib/CWF/Validate/PerlConventions.pm` row 8 (`task_tree_listing`, Task 289.4) already reports any task-tree listing outside `CWF::TaskPath`. It matches calls to `list_task_dirs`/`read_task_level` and exempts `TaskPath.pm`. FR9 reads as a new check. It actually extends row 8 in two ways: it catches more listing forms than direct calls, and it ends the `TaskPath.pm` exemption.
   - Fix: write FR9 as a change to row 8, a widened pattern plus a narrowed exemption. Do not add a new rule. OD3 should start from that row.
   - The row's comment and `docs/conventions/perl.md` (around lines 97–102) say that `opendir`/`File::Find` walkers are "not caught; review is the guard there". Both must be updated in the same change.

2. **FR9 would flag a listing site that exists today, and FR3 doesn't cover it.** `.cwf/lib/CWF/TaskLayout.pm` `compare` (around line 488) calls `opendir` directly on a task directory. Task 289.4 kept that on purpose. Under FR9's wording, "lists a directory of the task tree other than through the walker's single listing point", it is a violation. AC3's "the tree as shipped passes" then means either migrating it or writing an exemption, and the plan names neither.
   - Fix: list every current site that FR9 would catch, and decide for each one whether it migrates or is exempt.
   - Many other `opendir` sites are not task-tree listings: templates, agents, hooks, transcripts, `alignment-resolve`. FR9 should say how "task tree" is told apart from those. The a-plan raised this as an open decision, and the b-plan dropped it.

3. **FR9 conflicts with the documented enumeration convention.** `docs/conventions/perl.md` § Directory enumeration names `opendir`/`readdir` as the sanctioned idiom. Row 6's fix message says "Enumerate with opendir/readdir". FR9 makes the same idiom a violation for task trees. The requirements should name both texts as affected so they are changed together, not left pointing the other way.

4. **The FR1/FR2 walker contract is documented in a convention that the plan doesn't name.** `perl.md` (around lines 68–91) describes `walk_task_tree` as leaving "which directories to descend into" to the caller's required `select`. It also cites `CWF::Validate::Workflow`'s `/^\d/` select as a worked example. FR1/FR2 remove `select`, so that text and the example become wrong. Add the `perl.md` update to FR1–FR3. AC1 should also list the current `select` callers that must move to include/exclude or to filtering the returned nodes: `Validate::Workflow`, `Validate::Consistency`, `TaskPath` (two sites, one of them `delete_blockers`).

5. **FR11 should attach to the existing closure gate.** `CWF::TaskState::closure_refusal` / `closure_refusal_explain` (`.cwf/lib/CWF/TaskState.pm:1175`) is already the single gate that both `cwf-set-status` and `cwf-checkpoint-commit` consult. Its `REFUSAL_*` classes and its detail→message rendering already do what FR11's "refusal states the net and how to record a sign-off" describes.
   - Fix: OD2 should name this as the default attachment point, a new refusal class there, and should not offer "set-status/checkpoint-commit or validate" as if both were open.
   - Validate is a weaker home. It reports and does not gate closure, so FR11's "cannot be closed" would not hold there.

6. **OD2 omits the nearest existing sign-off mechanism and its contract.** Task 287's `CWF::WarningBaseline` + `CWF::CommittedStore` + `CWF::PhaseBaseline` already record an owner acknowledgement in committed form, keyed exactly by `{kind, task, item}`. FR12's "covers the net it was given for" maps onto `item`.
   - However, `WarningBaseline`'s stated contract forbids declaring an "approvals kind baselinable". An SLOC sign-off is an approval.
   - Fix: OD2 should name this mechanism. It should say explicitly whether to reuse it (which needs a contract change) or why a separate record in the task's files is justified. Otherwise the design may build a second acknowledgement store without that decision having been made.

7. **FR10's "production code" duplicates an existing scope definition.** `PerlConventions.pm` `@SCAN_ROOTS` (`.cwf/scripts`, `.cwf/lib/CWF`) already says which code counts as CwF production Perl. FR10's `.cwf/lib` + `.cwf/scripts` is nearly the same set. Since FR10 already accepts R3, FR10 should state that the helper reads the same definition rather than a second hand-kept list that can drift.

Minor: AC3 should test the extended row 8 through the existing `PerlConventions` fixture pattern rather than a new harness. That follows from finding 1 and needs no separate action.

The delete deliverable (FR4–FR8) relies on git's own state rather than adding new machinery. That fits the alignment set. The design will need `git-path-output.md` (`-z`) and `hash-updates.md`, and the a-plan already names `-z`.

```cwf-review
state: findings
summary: the lint already exists as PerlConventions row 8, as written it would flag TaskLayout's deliberate task-dir opendir, and the SLOC gate ignores the existing TaskState closure_refusal gate and the Task 287 owner-baseline store
```