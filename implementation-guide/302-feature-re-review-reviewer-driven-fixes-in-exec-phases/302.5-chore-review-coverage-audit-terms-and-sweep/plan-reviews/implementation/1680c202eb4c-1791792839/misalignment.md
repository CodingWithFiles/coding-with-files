<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 302.5
     Plan revision: 1680c202eb4c3750abf1c9183b453834601b721d   Run key: 1680c202eb4c-1791792839
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied [new code: the walk became a caller in round 11] — both callers named, with where each validates the number; the walk's call is under `eval { …; 1 }` and prints `not listed` on a croak.

Misalignment review: 302.5 implementation plan (`/home/matt/repo/coding-with-files/implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.5-chore-review-coverage-audit-terms-and-sweep/d-implementation-plan.md`)

**Verdict:** one minor finding. Otherwise the plan reuses what already exists and introduces no parallel primitives.

**What I checked against the code**
- **Gates:** `create`'s gates (`nonterminal_children` / `format_blocked`, `refuse_task_record_gaps`) are at `checkpoints-branch-manager` L40-45. The plan moves them into a shared `create_gates`, so `sweep` cannot drift from `create`. The usage strings are at L134/L141, as the plan says.
- **`j-` gate:** it reads the phase set through `CWF::TaskLayout::compare` and `status_get`, the same route as `SubtaskGate::_blocking_phases`. It also honours the `determined` flag from the phase-set contract (`central-template-pool.md`).
- **`round_shape`:** it merges three existing copies of the "every lens terminal" rule:
  - `security-review-changeset` L1447-1449, where it is hand-coded;
  - `TaskState.pm` L2759 and L2919.

  `_end_accepted` (L1759-1760) accepts only `terminal` and `partial`, so changing `none` to `evidence-free` changes no behaviour. The `ROUND_*` constants already exist (L115-118).
- **Owner record:** it is judged by calling the gate's own `owner_round_record` (L2630), not by a second copy of the rule. Runs come from the existing `_phase_runs` (L2611).
- **Git calls:** they use `CWF::Common::capture_git`, as `perl.md` requires. The walker's own `_git_line` returns only the first line, so it is rightly not used. The hooks-off pattern matches `@NO_HOOKS` (`security-review-changeset` L206).
- **No existing helper reinvented:** `TaskPath` has no prefix or descendant test on task numbers (`find_descendants` reads the filesystem; `_ancestry_ok` checks paths). So `ref_in_task` and `cwf_ref_patterns` are new, and sitting beside `cwf_ref` (L130) is the right place for them.
- **Glossary:**
  - The four inbound links to the notice heading are at L466, L714, L1376 and L1405, as the plan says.
  - The `cwfref` entry name matches the BACKLOG requirement (BACKLOG.md L9805).
  - "keepalive ref" matches the phrase `security-review-changeset` already prints (L809, L1215).
- **Backlog:** `backlog-manager retire` accepts `--note-file`. Retiring under `--task=302` departs from the usual retire-under-current-task rule, but the plan states and justifies the departure.
- **Docs that name the helper:** only `retrospective-extras.md`, `session-hygiene.md` and, once edited, `security-review.md`. All three are in the plan (`design-alignment.md`).
- **Owner decisions:** the `sweep` subcommand and the per-task `keepalive refs:` line are owner decisions and were not re-examined.
- **Dead-code heuristics:**
  - No config knob or extension point is added.
  - `ref_in_task` has one caller. Putting it in the module is justified by the plan's statement that the helper's dispatch cannot be loaded by a test.
  - `phase_review_audit` is not exported.
  - No JSON fields are added that nothing reads.

**Finding**

1. **`cwf_ref_patterns` has two callers, but the plan says it has one** (Files to Modify, `TaskPath.pm` bullet). The plan says "Its one caller has already validated the number (`parse_branch` on `$TASK_NUM_RE`), so a refusal here is a caller fault". But Decision 3 and the `status-aggregator-v2.1` bullet add a second caller: the walk, which calls `capture_git(… cwf_ref_patterns($num))` once per task.
   - The walk's number does not come from `parse_branch`.
   - The plan wraps only the `phase_review_audit` call in `eval`, not this one. The croak is therefore justified only for the sweep's caller. For the walk it is never stated, and the walk is meant to fail wide (NFR5).
   - **Fix:** name both callers. State where the walk's `$num` is validated: it comes from the `CWF::TaskPath` enumeration, which already passes `$TASK_NUM_RE`. Either note that the croak therefore cannot be reached from the walk, or put the call under the same `eval` and fixed token the audit uses.

**Degradations**
- The alignment set header shows `defects: 1` (`central-template-pool`, applies-when truncated). I read the full condition from the file: it applies here, and the plan honours it.
- Of 7 plan source paths, 4 histories were supplied. The other 3 are ref names or refused shapes, not files, and my assessment did not depend on them.
- The plan file already contains an earlier round's Plan Review section, although the caller described this as the first round. I judged only the file as it stands now.

```cwf-review
state: findings
summary: the plan reuses the existing subtask gate, phase-set reader, owner-record judge, git capture wrapper and hooks-off pattern; one gap: the new ref-pattern function's croak is justified only for the sweep, yet the status walk also calls it without an eval
```