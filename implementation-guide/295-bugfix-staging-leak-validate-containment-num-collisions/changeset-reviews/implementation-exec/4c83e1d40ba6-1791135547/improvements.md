<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 295
     Review anchor: 4c83e1d40ba646379e92c86913d6bd1c9225c886   Run key: 4c83e1d40ba6-1791135547
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Improvements review: Task 295, implementation-exec

**What I checked**

- **Private index.** No other code in the repo uses `GIT_INDEX_FILE`. `CWF::Common`'s env scrub already keeps it (`Common.pm:300`), so no new plumbing was needed. Nothing in the repo offers an "unlink unless ENOENT" helper. The scratch-resolution block was moved, not copied. The new `POSIX::_exit(127)` matches the existing fork/exec pattern at `Common.pm:287`; round 1 declined folding `git_check` into that function, so I have not raised it again.
- **Collision check.** It reuses `enumerate_tasks`, `trap_unreadable` and `diag_path` correctly. `trap_unreadable` rethrows non-unreadable errors (`TaskPath.pm:472`), which fits the fail-closed intent. `task_root` and `refuse_create` merge copies that already existed instead of adding new ones. I did not ask for `find_base_dir` instead of `task_root`: it walks up relative paths, which is different behaviour.
- **Validator containment.** The `%VALIDATOR_CATEGORY` map has to live in `cwf-manage`, because no validator module exposes its category and a module that fails to load can't supply one.
- **Already declined, not raised again:** table-driven validator calls, a shared copier test fixture, and `index_sha` vs `compute_file_sha256`.

**Findings (advisory)**

1. **Ten copies of `require` that `_run_validator` could do itself** (`cwf-manage`, every `_run_validator(X => sub { require CWF::Validate::X; ... })` call site). The wrapper already gets the module name from `$name`; it builds `file => "CWF::Validate::$name"` from it. Doing `require "CWF/Validate/$name.pm"` inside the wrapper's own `eval` would:
   - remove ten `require` lines and shrink each closure to one line;
   - make "a module that will not load costs only its validator" a property of the wrapper, not something each call site has to remember.

   This is not the table-driven option round 1 declined: the closures stay, so the two Security calls are unchanged. The added `require` in `_manifest_records` stays, because it runs outside the wrapper. (R3)

2. **The `'unknown'` default sits in two places.** `_run_validator` has `$err = 'unknown' unless defined $err && length "$err"`, while `_error_line` (`cwf-manage:1240`) already defaults `// 'unknown'`, but for undef only. Handling the empty-string case inside `_error_line` removes the wrapper's line and gives the same result to the other two `_error_line` callers that this diff makes render `internal-error: …` or the baseline line: the phase-set `$internal_error` closure and the baseline fallback. (R3, R1 consistency)

3. **`PhaseSetHistory::violations` cleans an already-clean detail** (`PhaseSetHistory.pm:547`, new). `check()` already stores `detail => _first_line($err)` for `internal-error` (`PhaseSetHistory.pm:97`), so:
   - the second `_first_line` pass does nothing;
   - `// 'unknown'` can never fire, because that detail is never undef.

   Meanwhile a die with an empty value renders as `internal-error: ` with nothing after it, while `_run_validator` renders `internal-error: unknown`. So the row shapes this round set out to converge still differ in that case. Use `$r->{detail}` as-is and apply the empty-means-`unknown` rule in one place (finding 2's `_error_line`, or at line 97). (R3, R1)

4. **Optional: the "freed number" reasoning exists in three copies, and this diff had to edit all three:**
   - `.claude/skills/cwf-new-task/SKILL.md`
   - the `CWF/TaskPath.pm:1390` comment
   - the `task-workflow.d/next-num` header

   Two of those edits also needed hash refreshes. The duplication predates this task, but this diff shows what it costs. The `next-num` header could point to TaskPath's next-number comment instead of restating it. (R2, R3)

Files: `/home/matt/repo/coding-with-files/.cwf/scripts/cwf-manage`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/PhaseSetHistory.pm`, `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/task-workflow.d/next-num`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskPath.pm`

```cwf-review
state: findings
summary: each validator call site repeats a require the wrapper could do from its name; the empty-error 'unknown' default sits in two places and the phase-set row cleans an already-clean detail yet still prints a blank detail where the wrapper prints 'unknown'
```