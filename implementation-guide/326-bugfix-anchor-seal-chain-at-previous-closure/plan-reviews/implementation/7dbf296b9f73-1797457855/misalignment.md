<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 326
     Window start: 7dbf296b9f7329263ee00bab9cc27f3a85dfe313   Run key: 7dbf296b9f73-1797457855
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; `seals_judge` yields the effective version (headers or history), which goes through `shared_rounds`; `closure` keeps `keeps_rounds(<that version>, $letter)` (Correct)
- misalignment-2: applied — minor; the fixture builds its seal message with `CWF::Seal::_message` and its task tree with `create_task_dir`; only the commit plumbing is local (Correct)
- misalignment-3: applied — minor; `resolve_anchor`'s else branch calls `baseline_get` with its undef-on-absent policy, as the open backlog item asks; the helper's hash is refreshed anyway (Simple)

## Misalignment review: 326 d-implementation-plan.md

**What I checked.** I read the plan, the alignment set and the changeset window. The window changes only the d- and c- plan files, so there is no code to check. I compared the plan against the current `Seal.pm`, `TaskState.pm`, `checkpoints-branch-manager`, `alignment-resolve`, `t/lib/CWFTest/Fixtures.pm` and BACKLOG.md.

**What already lines up:**
- **Reuse of existing helpers.** `origin` is exported from the existing `_replay`/`_take_gone`. `first_v22` generalises `_first_raise`, and `_migration_commit_why` calls it rather than keeping a copy. `start_of` uses the existing `get_parent` (`CWF::TaskPath`).
- **`checkpoints-branch-manager verify`.** D6 extends the existing `verify` subcommand and keeps "today's checks". It does not add a second one.
- **Hash-tracking claim.** I checked the plan's claim that all twelve listed files are hash-tracked against `.cwf/security/script-hashes.json`, and it is true. Refreshing each hash in the same commit matches `hash-updates.md`.
- **Squash-subject matcher.** No existing matcher fits the D2 mark, so writing a new one in Perl is not a reinvention. ActiveHours and `delete` match only "Complete … phase" subjects.
- **Callers that stay.** `baseline_get` and `baseline_from_lines` keep live callers: `cwf-active-hours`, `Upstream.pm:121` and the v2.1 paths. Nothing becomes dead code.
- **Alignment set.** Its header reports one defect: `central-template-pool` has a truncated `applies-when`. That entry does not apply here, because no template or phase set changes, so the defect does not weaken this review.

## Findings

1. **`seals_judge` restates the v2.2 test instead of building on `shared_rounds`/`keeps_rounds`**
   - **Where:** Step 3, "wire it into `closure`'s early return and `task_context`", and the `Seal.pm` bullet in Files to Modify.
   - **What is wrong:** Today two existing predicates own this decision.
     - `task_context` refuses v2.1 through `CWF::TaskState::shared_rounds($version)`.
     - `closure`'s early return uses `keeps_rounds(detect_format(...), $letter)`, which also decides per letter.
     - `shared_rounds` is documented as "the one statement" of the v2.2 rule.
   - **Why it matters:** D9 defines `seals_judge` as "headers read 2.2, or `first_v22` finds 2.2", which is a second statement of that rule. The plan does not say whether it replaces these calls or sits beside them. If `closure`'s early return becomes just `seals_judge`, the per-letter test in `keeps_rounds` is lost.
   - **Fix:** State that `seals_judge` supplies the effective version, from the headers or from history, and passes it through `shared_rounds`. `closure` should keep `keeps_rounds(<that version>, $letter)` for the letter.

   Grade: Correct, minor

2. **The fixture hand-builds a seal commit instead of using the production message format**
   - **Where:** Step 2, rewriting `baseline_line` with `commit-tree`/`update-ref` to make the task-900 tree and a j waiver seal on `chore/900-fixture-checkpoints`.
   - **Why a hand-built seal is justified:** `waive_seed`/`cwf-seal waive` cannot be used. After this change `seal_waiver` → `task_context` → `start_of` would refuse for task 900, which has no prior closure.
   - **What is wrong:** A seal message written out as a literal in `Fixtures.pm` is a second copy of `CWF::Seal::_message`'s trailer format. `verify_squash` tests would then pass against a copy that can drift from the real format. The same applies to the task-900 a-task-plan. `Fixtures.pm` already has `create_task_dir`/`create_task_chain` for this.
   - **Fix:** Build the seal message with `CWF::Seal::_message` and the task tree with `create_task_dir`. Keep only the commit plumbing (`commit-tree`/`update-ref`) in the fixture.

   Grade: Correct, minor

3. **`resolve_anchor` keeps its inline Baseline Commit regex even though the plan edits that function**
   - **Where:** Step 5, `alignment-resolve` `resolve_anchor`. D7 says "`ctx->{baseline}` when `seals_judge`, else the line".
   - **What is wrong:** `resolve_anchor` parses the line with its own regex. It is one of the three callers that the open BACKLOG item "Move the three inline Baseline Commit parsers onto TaskState::baseline_get" names. That item was deferred only because it would have meant touching unrelated hashed helpers. This plan edits this function and refreshes this helper's hash anyway, so that reason does not apply here.
   - **Fix:** In the else branch, call `baseline_get` and keep the existing undef-on-absent policy. Otherwise, record why not. This slightly widens scope, so the author or owner decides.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 3
summary: seals_judge restates the v2.2 rule beside shared_rounds/keeps_rounds and could drop keeps_rounds' per-letter check; fixture hand-writes a seal message instead of using Seal::_message; resolve_anchor keeps an inline Baseline Commit regex though edited
```