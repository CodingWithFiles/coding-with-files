<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: implementation   Task: 295
     Plan revision: 21b79f38dab80ac8344346591172761a2488f20c   Run key: 21b79f38dab8-1791129159
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 Security-pair ok-flag last-write-wins: applied — fail-sticky flag; tests e1/e2/e3.
- 2 note range suppresses baseline line: applied — blocks listed; history/baseline output unconditional; test (g) asserts it.
- 3 subtask with unreadable root dies uncaught in construct_destination: applied — shared `refuse_unreadable` used there too; subtask test added.
- 4 `die ''`/`die 0` do not reach the empty branch: applied — overloaded false/empty object case.
- 5 unchecked unlink: applied — non-ENOENT failure fatal.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/d-implementation-plan.md` (implementation).

**Inputs.** The predecessor marker names the robustness lens (design phase). All six of its findings were applied in `c-`, and the plan carries them through: index set up before the first diff, fatal copy, unconditional unlink, per-record re-run skip by num and dirname, the unreadable root routed to FR6, and the baseline gated on Workflow. There is no prior round on this file. I checked the plan against the current code: `security-review-changeset` lines 266-477 and its git call sites, `cwf-manage` lines 820-1143 plus `_error_line` and `_manifest_records`, `template-copier-v2.1` `settle_destination`, `construct_destination` and `main`, and `CWF::TaskPath` `enumerate_tasks`, `resolve_any`, `broken_tree` and `is_unreadable`.

**Verified sound:**
- No git call before line 418 reads the index. They are `rev-parse`, `merge-base`, `diff-tree` and `check-ref-format`, so placing the private index just before `list_changed_files` is enough.
- No library loads a `CWF::Validate::*` module at compile time. `GitHooks` already uses `require`, so changing `use` to `require` really does contain a compile failure.
- `cmd_fix_security` calls nothing in `Security::`, so leaving it out of Step 2 is correct.
- An untrapped broken tree calls `exit 65` from inside `broken_tree`, so D3's `eval` cannot accidentally catch it.

**Findings:**

1. **Step 2: `$validator_ok{Security}` is last-write-wins across the Security pair, so the reader gate can open after `Security::validate` died.** Both `validate` and `validate_install_manifest` go through `_run_validator` under the name `Security`, and each call "sets `$validator_ok{$name}`". If `validate` dies and `validate_install_manifest` succeeds, the flag ends up true, `$reader_verified` holds, and SectionRefs executes a reader that nothing hash-checked. That breaks NFR4, and the design itself says "neither Security validator failed".
   - Fix: make the flag fail-sticky (`$validator_ok{$name} = $ok && ($validator_ok{$name} // 1)`), or use two keys and gate on both.
   - Test: add an (e) variant where only `validate` dies, and one where only `validate_install_manifest` dies. Each must leave the reader stub unspawned.

2. **Step 2: the note-block range `:1063-1132` covers lines that belong to no module.** Lines 1091-1096 print `@phase_set_lines`, `@phase_set_stderr` and `@pb_lines`. If they are wrapped and gated on Workflow, the baseline's "not applied" line is suppressed in exactly the case the baseline gate creates (Workflow failed). Test (g) would likely catch it, but the plan should not invite the mistake.
   - Fix: list the gated blocks one by one (Workflow off-set, unrecorded and malformed-header; Config obsolete keys; Security under-permissive; the SectionRefs counts), and state that the history and baseline line output stays unconditional.

3. **Step 3: FR6 is not reached for a subtask when the task root is unreadable.** For a dotted task-num, `settle_destination` runs `construct_destination`, which calls `resolve_any`, which calls `enumerate_tasks` (`template-copier-v2.1:316`). An unreadable base dies there with `CWF::TaskPath::Unreadable`, before `refuse_identifier_collision` runs. The result is an uncaught die (exit 255, raw message) instead of the named refusal on exit 2. The planned "unreadable task root (FR6)" test only covers the top-level path.
   - Fix: send `is_unreadable` from `construct_destination`'s `resolve_any` to the same FR6 refusal, or run the collision walk before `settle_destination` resolves the parent.
   - Test: add the subtask case.

4. **Step 2 test (a) does not exercise the empty-error branch.** In Perl, `die ''` sets `$@` to "Died at … line N." and `die 0` sets it to "0 at … line N.". Neither is empty or false, so the `unknown` substitution and the guard in the `eval {…; 1}` form go untested. A wrapper that tests `if ($@)` would pass (a) as written.
   - Fix: also die with a blessed object whose overloaded `""` returns `''` and whose `bool` returns false. Assert an `internal-error: unknown` row and that the other validators' output is still there.

5. **Step 1: the private-index `unlink` result is unchecked.** If the unlink fails with anything other than ENOENT (EACCES, or the path is a directory) and there is no live index, git opens the leftover private index. That is the stale reuse that test (e) and the earlier robustness finding 3 exist to rule out.
   - Fix: treat `!unlink($p) && !$!{ENOENT}` like a failed copy: `warn` naming the path and `$!`, then `exit 1`, before `GIT_INDEX_FILE` is exported.

```cwf-review
state: findings
summary: Security-pair success flag is overwritten by the second call so the reader gate can open after Security::validate died; note-gating range would suppress the baseline "not applied" line; subtask creation with an unreadable task root dies uncaught before the collision check; empty-error containment branch untested; private-index unlink failure unchecked allows stale reuse
```