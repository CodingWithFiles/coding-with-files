<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 302.5
     Review anchor: 034f0e9d92f4ec012803e7ad44d1c52071646e1c   Run key: 034f0e9d92f4-1791805608
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied [new code: round 2's symref ordering and convergence claim] — the doc now says the ordering covers one level, that any `update-ref` error means a ref was left, and that an empty preview does not prove a dangling symref gone (it holds no object). The "should list nothing" claim is dropped.

I reviewed round 2's fixes-only diff from `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-302.5/security-review-changeset-implementation-exec.out`. I compared it with how `sweep_refs` handles the same failure (`/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/checkpoints-branch-manager` lines 176–219) and with `CWFTest::Fixtures::mode_guard` / `permissions_enforced` (`/home/matt/repo/coding-with-files/t/lib/CWFTest/Fixtures.pm` lines 252–281). One low-severity finding, on the manual delete command.

**What holds up:**
- **`TaskState.pm` `_end_accepted` (diff line 81):** `// ROUND_NONE` swaps a literal for the constant. `ROUND_NONE` is `'none'` (TaskState.pm:120), so behaviour is unchanged and there is one less literal to drift.
- **Walker test (diff lines 194–207):** the `SKIP:` count of 3 matches the three assertions. The guard sits in an inner block, so the mode is restored before the assertions run, and also if `chmod … or die` unwinds. `mode_guard` takes the mode from the directory rather than assuming 0700. This is better than the old `return pass(...)` and the bare `chmod 0700`, which skipped the restore if `agg` died.
- **Glossary link (diff lines 40–41):** `#the-changeset-context-block` resolves (security-review.md:327), and "What this exposes" is a bold lead-in inside that section (line 371). The link is correct.
- **Manual delete command (diff lines 57–68):**
  - **Preview:** a separate preview line is fail-safe. A literal `<task-re>` left unreplaced sits inside single quotes and matches nothing.
  - **Escape warning:** it is accurate. Unescaped, `3.5` also matches `refs/cwf/305/` and `refs/cwf/315/`.
  - **Ordering:** `sort -r -k3` does put symrefs first. A non-symref line's third field is blank or empty, a leading prefix of any `refs/…` target, so it sorts lower under both C and locale collation, and `-r` moves the symrefs to the front.
  - **Ref-name splitting:** ref names cannot contain whitespace, so `read -r o r s` splits them safely.
  - **Races:** refs that move between the preview and the delete are refused by the old-value argument.

**Finding:**

1. **Chained symrefs slip past the new "list nothing" check (diff lines 59–61 and 68).** Sorting on field 3 only puts symrefs ahead of plain refs. Among symrefs the order is reverse-lexicographic by target name, not by dependency.
   - **Example:** take a chain `refs/cwf/<task>/m → refs/cwf/<task>/a → refs/cwf/<task>/z`. `a` (target `z`) sorts before `m` (target `a`), so `a` is deleted first. `m` is then left pointing at a deleted ref, and its delete with old value `$o` fails.
   - **Why the check misses it:** `for-each-ref` does not list a symref whose target ref is gone, the very case the `sweep_refs` comment at lines 196–198 describes. So the new instruction "the preview run again afterwards should list nothing" passes while the ref is still there. The only sign is the `update-ref` error printed during the loop.
   - **Context:** the old text ("re-run until it lists nothing") had the same blind spot, and the automated sweep has the same ordering limit. The sweep does at least report the failed delete in `@left`. Symrefs under `refs/cwf/` are hand-made only, so this is an edge case.
   - **Cheapest fix:** say in the doc that the ordering covers one level of symref only, and that any `update-ref` error during the loop means a ref was not deleted. Building a dependency-ordered delete is not worth the extra complexity (R3).

The suggested fix is advisory; you decide whether to act on it.

```cwf-review
state: findings
summary: manual keepalive-ref delete orders symrefs only ahead of plain refs, so a symref-to-symref chain can leave a dangling ref that for-each-ref stops listing, and the new "preview again should list nothing" check passes over it; other fixes are sound
```